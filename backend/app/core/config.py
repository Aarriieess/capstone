"""Environment-based application configuration."""

from dataclasses import dataclass
from os import getenv
from pathlib import Path

from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parents[2] / ".env")


@dataclass(frozen=True)
class Settings:
    database_url: str | None
    jwt_secret_key: str | None
    jwt_algorithm: str
    access_token_expire_minutes: int
    refresh_token_expire_days: int


def get_settings() -> Settings:
    return Settings(
        database_url=getenv("DATABASE_URL"),
        jwt_secret_key=getenv("JWT_SECRET_KEY", ""),
        jwt_algorithm="HS256",
        access_token_expire_minutes=15,
        refresh_token_expire_days=7
    )
