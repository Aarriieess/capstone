"""Environment-based application configuration."""

from dataclasses import dataclass
from os import getenv
from pathlib import Path
from sqlalchemy.engine import make_url

from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parents[2] / ".env")


@dataclass(frozen=True)
class Settings:
    database_url: str | None
    test_database_url: str | None
    jwt_secret_key: str
    jwt_algorithm: str
    access_token_expire_minutes: int
    refresh_token_expire_days: int
    preferences_encryption_key: str
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_from: str = ""


def _derive_test_database_url(database_url: str | None) -> str | None:
    if not database_url:
        return None
    url = make_url(database_url)
    return url.set(database="sakaluto_test").render_as_string(hide_password=False)


def get_settings() -> Settings:
    database_url = getenv("DATABASE_URL")
    test_database_url = getenv("TEST_DATABASE_URL") or _derive_test_database_url(database_url)
    jwt_secret_key = (getenv("JWT_SECRET_KEY") or "").strip()
    preferences_encryption_key = (getenv("PREFERENCES_ENCRYPTION_KEY") or "").strip()
    smtp_host = (getenv("SMTP_HOST") or "").strip()
    smtp_port = int(getenv("SMTP_PORT") or "587")
    smtp_user = (getenv("SMTP_USER") or "").strip()
    smtp_password = (getenv("SMTP_PASSWORD") or "").strip()
    smtp_from = (getenv("SMTP_FROM") or smtp_user).strip()

    if not jwt_secret_key:
        raise RuntimeError("JWT_SECRET_KEY must be set and non-empty.")

    if not preferences_encryption_key:
        raise RuntimeError("PREFERENCES_ENCRYPTION_KEY must be set and non-empty.")

    return Settings(
        database_url=database_url,
        test_database_url=test_database_url,
        jwt_secret_key=jwt_secret_key,
        jwt_algorithm="HS256",
        access_token_expire_minutes=15,
        refresh_token_expire_days=7,
        preferences_encryption_key=preferences_encryption_key,
        smtp_host=smtp_host,
        smtp_port=smtp_port,
        smtp_user=smtp_user,
        smtp_password=smtp_password,
        smtp_from=smtp_from
    )
