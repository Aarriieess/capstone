from datetime import datetime, timedelta, timezone
from uuid import uuid4

from app.core.rate_limit import limiter
from app.db import session as db_session
from app.models import RefreshToken, User
from conftest import verify_test_user


def test_register_success(client):
    unique_email = f"test_{uuid4().hex[:8]}@example.com"
    payload = {
        "email": unique_email,
        "password": "StrongPassword123!",
        "display_name": "Test User",
    }
    response = client.post("/auth/register", json=payload)

    assert response.status_code == 201
    data = response.json()
    assert data["email"] == unique_email
    assert data["display_name"] == "Test User"
    assert "user_id" in data
    assert data["is_active"] is True
    # Crucial security check: password must NEVER be in the response
    assert "password" not in data
    assert "password_hash" not in data


def test_register_duplicate_email_fails(client):
    unique_email = f"dup_{uuid4().hex[:8]}@example.com"
    payload = {
        "email": unique_email,
        "password": "StrongPassword123!",
        "display_name": "Dup User",
    }
    # First registration succeeds
    first_response = client.post("/auth/register", json=payload)
    assert first_response.status_code == 201

    # Second registration with same email must fail with 409
    second_response = client.post("/auth/register", json=payload)
    assert second_response.status_code == 409


def test_register_short_password_fails(client):
    payload = {
        "email": f"short_{uuid4().hex[:8]}@example.com",
        "password": "123",  # Less than 8 chars
        "display_name": "Short Pass User",
    }
    response = client.post("/auth/register", json=payload)
    assert response.status_code == 422


def test_register_missing_display_name_fails(client):
    """Schema v3 requires display_name NOT NULL on registration."""
    payload = {
        "email": f"noname_{uuid4().hex[:8]}@example.com",
        "password": "StrongPassword123!",
    }
    response = client.post("/auth/register", json=payload)
    assert response.status_code == 422


def test_login_success_and_access_me(client):
    email = f"login_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    # 1. Register
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Login User"},
    )
    verify_test_user(email)

    # 2. Login
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    assert login_res.status_code == 200
    tokens = login_res.json()
    assert "access_token" in tokens
    assert "refresh_token" in tokens
    assert tokens["token_type"] == "bearer"

    # 3. Access protected /me endpoint using the access token
    headers = {"Authorization": f"Bearer {tokens['access_token']}"}
    me_res = client.get("/auth/me", headers=headers)
    assert me_res.status_code == 200
    assert me_res.json()["email"] == email
    assert me_res.json()["display_name"] == "Login User"

    # Also verify canonical top-level GET /me route alias per Spec §3.9
    top_me_res = client.get("/me", headers=headers)
    assert top_me_res.status_code == 200
    assert top_me_res.json()["email"] == email


def test_login_invalid_password_fails(client):
    email = f"fail_{uuid4().hex[:8]}@example.com"
    client.post(
        "/auth/register",
        json={"email": email, "password": "CorrectPassword123!", "display_name": "Fail User"},
    )

    # Attempt login with wrong password
    res = client.post("/auth/login", json={"email": email, "password": "WrongPassword123!"})
    assert res.status_code == 401


def test_protected_endpoint_without_token_fails(client):
    # No Authorization header
    res = client.get("/auth/me")
    assert res.status_code in [401, 403]

    # Invalid garbage token
    res_bad = client.get("/auth/me", headers={"Authorization": "Bearer invalid.token.payload"})
    assert res_bad.status_code == 401


def test_refresh_token_rotation_and_reuse_detection(client):
    email = f"refresh_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    # 1. Register & Login
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Refresh User"},
    )
    verify_test_user(email)
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    tokens_v1 = login_res.json()
    r_token_1 = tokens_v1["refresh_token"]

    # 2. First refresh (Rotation) -> Succeeds and gives v2 tokens
    refresh_res = client.post("/auth/refresh", json={"refresh_token": r_token_1})
    assert refresh_res.status_code == 200
    tokens_v2 = refresh_res.json()
    r_token_2 = tokens_v2["refresh_token"]
    assert r_token_2 != r_token_1

    # 3. Reuse Detection: Presenting r_token_1 again MUST fail (it was already rotated!)
    reuse_res = client.post("/auth/refresh", json={"refresh_token": r_token_1})
    assert reuse_res.status_code == 401

    # 4. Family Revocation: Because reuse was detected, r_token_2 is now also revoked
    compromised_res = client.post("/auth/refresh", json={"refresh_token": r_token_2})
    assert compromised_res.status_code == 401


def test_logout_revokes_token(client):
    email = f"logout_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    # 1. Register & Login
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Logout User"},
    )
    verify_test_user(email)
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    refresh_token = login_res.json()["refresh_token"]

    # 2. Logout (Revoke) -> Returns 204 No Content
    logout_res = client.post("/auth/logout", json={"refresh_token": refresh_token})
    assert logout_res.status_code == 204

    # 3. Attempting to refresh with the revoked token must fail
    refresh_res = client.post("/auth/refresh", json={"refresh_token": refresh_token})
    assert refresh_res.status_code == 401


def test_refresh_expired_token_fails(client):
    """Expired refresh token in DB must be rejected with 401."""
    email = f"exp_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Exp User"},
    )
    verify_test_user(email)
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    refresh_token = login_res.json()["refresh_token"]

    with db_session.SessionLocal() as db:
        db_tok = db.query(RefreshToken).first()
        db_tok.expires_at = datetime.now(timezone.utc) - timedelta(minutes=5)
        db.commit()

    res = client.post("/auth/refresh", json={"refresh_token": refresh_token})
    assert res.status_code == 401
    assert "expired" in res.json()["detail"].lower()


def test_refresh_inactive_user_fails(client):
    """Refresh token belonging to a deactivated user must be rejected with 403."""
    email = f"inact_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Inactive User"},
    )
    verify_test_user(email)
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    refresh_token = login_res.json()["refresh_token"]

    with db_session.SessionLocal() as db:
        user = db.query(User).filter(User.email == email).first()
        user.is_active = False
        db.commit()

    res = client.post("/auth/refresh", json={"refresh_token": refresh_token})
    assert res.status_code == 403
    assert "inactive" in res.json()["detail"].lower()


def test_login_rate_limiting_returns_429(client):
    """Exceeding 5 login attempts per minute must return 429 Too Many Requests."""
    email = f"rate_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Rate User"},
    )

    limiter.reset()
    limiter.enabled = True
    try:
        for _ in range(5):
            res = client.post("/auth/login", json={"email": email, "password": "WrongPassword123!"})
            assert res.status_code == 401

        sixth_res = client.post("/auth/login", json={"email": email, "password": "WrongPassword123!"})
        assert sixth_res.status_code == 429
    finally:
        limiter.reset()
        limiter.enabled = False


def test_delete_me_erases_user_and_preferences(client):
    """DELETE /auth/me must erase the user account and invalidate subsequent /auth/me calls."""
    email = f"delete_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    reg = client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Delete User"},
    )
    assert reg.status_code == 201
    verify_test_user(email)

    login = client.post("/auth/login", json={"email": email, "password": password})
    assert login.status_code == 200
    token = login.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    delete_res = client.delete("/auth/me", headers=headers)
    assert delete_res.status_code == 204

    me_res = client.get("/auth/me", headers=headers)
    assert me_res.status_code == 403

    login_after = client.post("/auth/login", json={"email": email, "password": password})
    assert login_after.status_code == 401


def test_login_unverified_user_returns_403(client):
    """Unverified users must be blocked from logging in with 403 Forbidden."""
    email = f"unverified_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    reg = client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Unverified User"},
    )
    assert reg.status_code == 201
    assert reg.json()["is_email_verified"] is False

    login_res = client.post("/auth/login", json={"email": email, "password": password})
    assert login_res.status_code == 403
    assert "verified" in login_res.json()["detail"].lower()


def test_verify_email_flow_unlocks_login(client, monkeypatch):
    """Register -> capture 6-digit OTP -> POST /auth/verify-email -> POST /auth/login succeeds."""
    sent_codes: dict[str, str] = {}
    monkeypatch.setattr(
        "app.services.auth_service.send_verification_email",
        lambda to_email, code: sent_codes.__setitem__(to_email, code),
    )

    email = f"verify_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    reg = client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Verify User"},
    )
    assert reg.status_code == 201
    assert email in sent_codes
    assert len(sent_codes[email]) == 6

    verify_res = client.post(
        "/auth/verify-email",
        json={"email": email, "code": sent_codes[email]},
    )
    assert verify_res.status_code == 200

    login_res = client.post("/auth/login", json={"email": email, "password": password})
    assert login_res.status_code == 200
    assert "access_token" in login_res.json()


def test_verify_email_wrong_or_expired_code_returns_400(client, monkeypatch):
    """Wrong or expired verification codes must return 400 Bad Request."""
    sent_codes: dict[str, str] = {}
    monkeypatch.setattr(
        "app.services.auth_service.send_verification_email",
        lambda to_email, code: sent_codes.__setitem__(to_email, code),
    )

    email = f"badcode_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Bad Code User"},
    )

    wrong_code = "000000" if sent_codes[email] != "000000" else "999999"
    wrong_res = client.post("/auth/verify-email", json={"email": email, "code": wrong_code})
    assert wrong_res.status_code == 400

    with db_session.SessionLocal() as db:
        user = db.query(User).filter(User.email == email).first()
        user.verification_expires_at = datetime.now(timezone.utc) - timedelta(minutes=1)
        db.commit()

    expired_res = client.post(
        "/auth/verify-email",
        json={"email": email, "code": sent_codes[email]},
    )
    assert expired_res.status_code == 400


def test_resend_verification_issues_new_working_code(client, monkeypatch):
    """POST /auth/resend-verification issues a new 6-digit code that verifies the account."""
    sent_codes: list[str] = []
    monkeypatch.setattr(
        "app.services.auth_service.send_verification_email",
        lambda to_email, code: sent_codes.append(code),
    )

    email = f"resend_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Resend User"},
    )
    assert len(sent_codes) == 1

    resend_res = client.post("/auth/resend-verification", json={"email": email})
    assert resend_res.status_code == 200
    assert len(sent_codes) == 2

    verify_res = client.post(
        "/auth/verify-email",
        json={"email": email, "code": sent_codes[-1]},
    )
    assert verify_res.status_code == 200

    login_res = client.post("/auth/login", json={"email": email, "password": password})
    assert login_res.status_code == 200
