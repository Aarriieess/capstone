import hashlib
from datetime import datetime, timedelta, timezone
from uuid import UUID, uuid4
import bcrypt
import jwt
from app.core.config import get_settings

def hash_password(plain_password: str) -> str:
    password_bytes = plain_password.encode("utf-8")
    salt = bcrypt.gensalt()
    hashed = bcrypt.hashpw(password_bytes, salt)
    return hashed.decode("utf-8")

def verify_password(plain_password: str, hashed_password: str) -> bool:
    return bcrypt.checkpw(
        plain_password.encode("utf-8"),
        hashed_password.encode("utf-8")
    )

def create_access_token(user_id: UUID) -> str:
    settings = get_settings()

    payload_dict: dict = {
        "sub": str(user_id),
        "type": "access",
        "jti": str(uuid4()),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.access_token_expire_minutes),
        "iat": datetime.now(timezone.utc)
    }

    token = jwt.encode(payload_dict, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)
    return token

def create_refresh_token(user_id: UUID, family_id: UUID) -> str:
    settings = get_settings()

    payload_dict: dict = {
        "sub": str(user_id),
        "family": str(family_id),
        "type": "refresh",
        "jti": str(uuid4()),
        "exp": datetime.now(timezone.utc) + timedelta(days=settings.refresh_token_expire_days),
        "iat": datetime.now(timezone.utc)
    }

    token = jwt.encode(payload_dict, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)
    return token

def decode_token(token: str) -> dict:
    settings = get_settings()

    return jwt.decode(
        token,
        settings.jwt_secret_key,
        algorithms=[settings.jwt_algorithm]
    )

def hash_token(raw_token: str) -> str:
    return hashlib.sha256(raw_token.encode("utf-8")).hexdigest()
    



