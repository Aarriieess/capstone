"""Pytest configuration and isolated test database setup (sakaluto_test)."""

import os
from pathlib import Path
import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text
from sqlalchemy.engine import make_url
from sqlalchemy.orm import sessionmaker

from app.core.config import get_settings
from app.core.rate_limit import limiter
from app.db import session as db_session
from app.db.seed import DEFAULT_SAMPLE_DATA_DIR, seed_database
from app.main import app
from app.models.ingredients import Ingredient
from app.models.recipes import Recipe

limiter.enabled = False


def verify_test_user(email: str) -> None:
    """Mark a registered test user as email-verified directly in the test DB."""
    from app.models.users import User

    with db_session.SessionLocal() as db:
        user = db.query(User).filter(User.email == email.strip().lower()).first()
        if user is not None:
            user.is_email_verified = True
            user.verification_code_hash = None
            user.verification_expires_at = None
            db.commit()


def _ensure_test_database() -> str:
    settings = get_settings()
    test_db_url = settings.test_database_url
    if not test_db_url:
        pytest.exit(
            "ABORTING: TEST_DATABASE_URL / DATABASE_URL is not configured.",
            returncode=1,
        )

    url = make_url(test_db_url)
    db_name = url.database or ""
    if not db_name.endswith("_test"):
        pytest.exit(
            f"ABORTING: Test database name '{db_name}' does not end with '_test'. "
            "Tests must never run against the dev database.",
            returncode=1,
        )

    admin_url = url.set(database="postgres")
    admin_engine = create_engine(admin_url, isolation_level="AUTOCOMMIT")
    try:
        with admin_engine.connect() as conn:
            exists = conn.execute(
                text("SELECT 1 FROM pg_database WHERE datname = :db_name"),
                {"db_name": db_name},
            ).scalar()
            if not exists:
                conn.execute(text(f'CREATE DATABASE "{db_name}"'))
    finally:
        admin_engine.dispose()

    return test_db_url


@pytest.fixture(scope="session", autouse=True)
def setup_test_database():
    """Create sakaluto_test if missing, run migrations, and seed baseline data."""
    test_db_url = _ensure_test_database()

    # Point DATABASE_URL in process env to test_db_url so Alembic and get_settings() use it
    os.environ["DATABASE_URL"] = test_db_url

    backend_dir = Path(__file__).resolve().parents[1]
    alembic_cfg = Config(str(backend_dir / "alembic.ini"))
    alembic_cfg.set_main_option("script_location", str(backend_dir / "migrations"))
    command.upgrade(alembic_cfg, "head")

    test_engine = create_engine(test_db_url, pool_pre_ping=True)
    TestSessionLocal = sessionmaker(bind=test_engine, autoflush=False, autocommit=False)

    db_session.engine = test_engine
    db_session.SessionLocal = TestSessionLocal

    with TestSessionLocal() as session:
        # Ensure catalog ingredients start at ID 3 (matching C5 sample test expectations)
        session.execute(text("TRUNCATE TABLE refresh_tokens, user_preferences, users RESTART IDENTITY CASCADE"))
        session.execute(
            text(
                "TRUNCATE TABLE ingredient_prices, recipe_videos, recipe_nutrition, "
                "substitutes, recipe_ingredients, recipes, ingredient_detection_labels, ingredients "
                "RESTART IDENTITY CASCADE"
            )
        )
        session.execute(text("SELECT setval(pg_get_serial_sequence('ingredients', 'ingredient_id'), 2, true)"))
        session.commit()
        seed_database(session, DEFAULT_SAMPLE_DATA_DIR, clean=False)

    yield

    test_engine.dispose()


@pytest.fixture(autouse=True)
def isolate_test_data(monkeypatch):
    """Isolate each test by clearing user/session rows before and after each test."""
    limiter.enabled = False
    monkeypatch.setattr("app.services.auth_service.send_verification_email", lambda *args, **kwargs: None)
    yield
    if db_session.SessionLocal is not None:
        with db_session.SessionLocal() as session:
            session.execute(
                text("TRUNCATE TABLE refresh_tokens, user_preferences, users RESTART IDENTITY CASCADE")
            )
            session.commit()


@pytest.fixture
def client():
    return TestClient(app)
