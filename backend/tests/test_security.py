import pytest
from uuid import uuid4
from app.core.config import get_settings
from app.core.security import (
    hash_password,
    verify_password,
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_token,
)

def test_password_hashing_and_verification():
    raw_password = "SecurePassword123!"
    hashed = hash_password(raw_password)

    # Verify: hash is not plain text
    assert hashed != raw_password
    assert verify_password(raw_password, hashed) is True
    assert verify_password("WrongPassword123!", hashed) is False

def test_create_and_decode_tokens():
    user_id = uuid4()
    family_id = uuid4()

    access_token = create_access_token(user_id)
    access_payload = decode_token(access_token)
    assert access_payload["sub"] == str(user_id)
    assert access_payload["type"] == "access"
    assert "exp" in access_payload

    refresh_token = create_refresh_token(user_id, family_id)
    refresh_payload = decode_token(refresh_token)
    assert refresh_payload["sub"] == str(user_id)
    assert refresh_payload["family"] == str(family_id)
    assert refresh_payload["type"] == "refresh"

def test_token_hashing():
    token_sample = "sample_refresh_token_string"
    h1 = hash_token(token_sample)
    h2 = hash_token(token_sample)

    assert h1 == h2
    assert len(h1) == 64
    assert hash_token("different_string") != h1 


def test_missing_jwt_secret_key_raises_runtime_error(monkeypatch):
    """get_settings() must fail fast if JWT_SECRET_KEY is missing or empty."""
    monkeypatch.setenv("JWT_SECRET_KEY", "")
    with pytest.raises(RuntimeError, match="JWT_SECRET_KEY"):
        get_settings()
