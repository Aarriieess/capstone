# SakaLuto Backend

FastAPI backend for SakaLuto (PostgreSQL, SQLAlchemy 2.0, Alembic, YOLOv8).

## Running tests

Tests always run against an isolated PostgreSQL database (`sakaluto_test` by default via `TEST_DATABASE_URL` in [`app/core/config.py`](app/core/config.py)) so the development database (`sakaluto`) is never modified.

In [`tests/conftest.py`](tests/conftest.py):
- `pytest` aborts immediately if the configured test database name does not end with `_test`.
- If `sakaluto_test` does not exist yet, it is created automatically, migrated to `alembic upgrade head`, and seeded with the sample dataset.
- User and session tables are truncated after every test for test isolation.

From the `backend/` directory (with the virtual environment activated):

```powershell
pytest
```

