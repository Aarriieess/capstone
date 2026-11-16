from datetime import datetime, timedelta, timezone
import hmac
import secrets
from uuid import UUID, uuid4
from fastapi import HTTPException
import jwt

from app.models import User, RefreshToken, UserPreferences
from app.core.email import send_verification_email
from app.core.security import decode_token, hash_token, create_refresh_token, hash_password, verify_password, create_access_token
from sqlalchemy.orm import Session
def register_user(
    db: Session, 
    email: str, 
    password: str, 
    display_name: str
) -> User:
    email = email.strip().lower()
    existing_user = db.query(User).filter(User.email == email).first()

    if existing_user:
        raise HTTPException(status_code=409, detail="Email is already registered.")
    
    hashed_password = hash_password(password)
    new_user = User(
        email=email,
        password_hash=hashed_password,
        display_name=display_name,
    )

    db.add(new_user)
    db.flush()

    user_prefs = UserPreferences(user_id=new_user.user_id)
    db.add(user_prefs)

    code = _issue_verification_code(new_user)
    db.commit()

    send_verification_email(new_user.email, code)
    db.refresh(new_user)

    return new_user   

def authenticate_user(
    db: Session, 
    email: str, 
    password: str
) -> User:
    email = email.strip().lower()
    user = db.query(User).filter(User.email == email).first()

    if not user or not verify_password(password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid credentials.")
    
    if not user.is_active:
        raise HTTPException(status_code=403, detail="Account is inactive.")
    
    if not user.is_email_verified:
        raise HTTPException(status_code=403, detail="Email not verified. Please verify your email before logging in.")
    
    return user 

def create_session_tokens(
    db: Session, 
    user: UUID, 
    token_family: UUID | None = None 
) -> tuple[str, str]:
    if token_family is None:
        token_family = uuid4()
    
    access_token = create_access_token(user_id = user)
    refresh_token = create_refresh_token(user_id = user, family_id = token_family)

    exp_refresh = decode_token(refresh_token)["exp"]
    expires_at = datetime.fromtimestamp(exp_refresh, tz = timezone.utc)

    new_refresh_token = RefreshToken(
        token_hash = hash_token(refresh_token), 
        user_id = user, 
        token_family = token_family,
        expires_at = expires_at
    )

    db.add(new_refresh_token)
    db.commit()

    return access_token, refresh_token

def rotate_refresh_token(
    db: Session, 
    raw_refresh_token: str
) -> tuple[str, str]:
    hash_refresh_token = hash_token(raw_refresh_token)
    db_token = db.query(RefreshToken).filter(RefreshToken.token_hash == hash_refresh_token).first()

    if not db_token:
        raise HTTPException(status_code=401, detail="Invalid or revoked token.")
    
    if db_token.is_revoked:
        db.query(RefreshToken).filter(
            RefreshToken.token_family == db_token.token_family
            ).update({'is_revoked': True})
            
        db.commit()
        raise HTTPException(status_code=401, detail="Token reuse detected. Session terminated.")

    now = datetime.now(timezone.utc)
    expires_at = db_token.expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)

    if expires_at <= now:
        db_token.is_revoked = True
        db.commit()
        raise HTTPException(status_code=401, detail="Refresh token has expired.")

    try:
        payload = decode_token(raw_refresh_token)
    except jwt.InvalidTokenError:
        db_token.is_revoked = True
        db.commit()
        raise HTTPException(status_code=401, detail="Invalid or expired refresh token.")

    if payload.get("type") != "refresh":
        raise HTTPException(status_code=401, detail="Invalid token type.")

    user = db.query(User).filter(User.user_id == db_token.user_id).first()
    if not user or not user.is_active:
        raise HTTPException(status_code=403, detail="Account is inactive.")
    
    db_token.is_revoked = True
    db.commit()
    return create_session_tokens(db, db_token.user_id, token_family=db_token.token_family)

def revoke_refresh_token(
    db: Session, 
    raw_refresh_token: str
) -> None:
    hash_refresh_token = hash_token(raw_refresh_token)
    db_token = db.query(RefreshToken).filter(RefreshToken.token_hash == hash_refresh_token).first()

    if db_token:
        db_token.is_revoked = True
        db.commit()

def delete_user_account(db: Session, user: User) -> None:
    db.delete(user)
    db.commit()

def _issue_verification_code(user: User) -> str:
    code = f"{secrets.randbelow(1_000_000):06d}"

    user.verification_code_hash = hash_token(code)
    user.verification_expires_at = datetime.now(timezone.utc) + timedelta(minutes=15)

    return code

def verify_user_email(db: Session, email: str, code: str) -> None:
    email = email.strip().lower()
    user = db.query(User).filter(User.email == email).first()

    if user and user.is_email_verified:
        return

    now = datetime.now(timezone.utc)

    if (
        user is None 
        or user.verification_code_hash is None
        or user.verification_expires_at is None
    ):
        raise HTTPException(status_code=400, detail="Invalid or expired verification code.")

    expires_at = user.verification_expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)

    if (
        expires_at <= now
        or not hmac.compare_digest(
            hash_token(code.strip()),
            user.verification_code_hash
        )
    ):
        raise HTTPException(status_code=400, detail="Invalid or expired verification code.")

    user.is_email_verified = True
    user.verification_code_hash = None
    user.verification_expires_at = None
    db.commit()

def resend_verification_code(db: Session, email: str) -> None:
    email = email.strip().lower()
    user = db.query(User).filter(User.email == email).first()

    if user and not user.is_email_verified:
        code = _issue_verification_code(user)
        db.commit()
        send_verification_email(user.email, code)

