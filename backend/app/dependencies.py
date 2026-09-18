from fastapi import Depends, HTTPException
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session
import jwt

from app.db.session import get_db
from app.models import User
from app.core.security import decode_token


def get_current_user(token: str = Depends(HTTPBearer()), db: Session = Depends(get_db)) -> User:
    raw_token = token.credentials

    try:
        payload = decode_token(raw_token)
    except jwt.InvalidTokenError:
        raise HTTPException(status_code=401, detail="Invalid authentication token")

    if payload.get("type") != "access":
        raise HTTPException(status_code=401, detail="Invalid token type")

    user_id = payload.get("sub")
    user = db.query(User).filter(User.user_id == user_id).first()

    if not user or not user.is_active:
        raise HTTPException(status_code=403, detail="Account is inactive")

    return user