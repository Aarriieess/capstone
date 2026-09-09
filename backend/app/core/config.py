"""Environment-based application configuration."""

from dataclasses import dataclass
from os import getenv
from pathlib import Path

from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parents[2] / ".env")


@dataclass(frozen=True)
class Settings:
    database_url: str | None


def get_settings() -> Settings:
    return Settings(database_url=getenv("DATABASE_URL"))
