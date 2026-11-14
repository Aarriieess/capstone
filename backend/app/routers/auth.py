from app.models.users import User
from app.services.auth_service import revoke_refresh_token
from app.services.auth_service import create_session_tokens
from app.services.auth_service import rotate_refresh_token
from app.schemas.auth import TokenResponse
from app.schemas.auth import UserLoginRequest
from fastapi import APIRouter, Depends, Request
from sqlalchemy.orm import Session
from app.db.session import get_db
from app.schemas.auth import UserRegisterRequest, UserResponse, TokenRefreshRequest
from app.services.auth_service import register_user, authenticate_user, delete_user_account
from app.dependencies import get_current_user
from app.core.rate_limit import limiter

router = APIRouter()

@router.post("/register", response_model=UserResponse, status_code=201)
def register(body: UserRegisterRequest, db: Session = Depends(get_db)):
    return register_user(db, body.email, body.password, body.display_name)


@router.post("/login", response_model=TokenResponse, status_code=200)
@limiter.limit("5/minute")
def login(
    request: Request, 
    body: UserLoginRequest, 
    db: Session = Depends(get_db)):
    user = authenticate_user(db, body.email, body.password)
    
    access_token, refresh_token = create_session_tokens(db, user.user_id) 
    return TokenResponse(
        access_token = access_token,
        refresh_token = refresh_token,
        token_type = "bearer"
    )


@router.post("/refresh", response_model=TokenResponse, status_code=200)
@limiter.limit("10/minute")
def refresh_token(
    request: Request,
    body: TokenRefreshRequest, 
    db: Session = Depends(get_db)):
    new_access_token, new_refresh_token = rotate_refresh_token(db, body.refresh_token)
    
    return TokenResponse(
        access_token=new_access_token,
        refresh_token=new_refresh_token,
        token_type="bearer"
    )
   

@router.post("/logout", status_code=204)
def logout(body: TokenRefreshRequest, db: Session = Depends(get_db)):
    return revoke_refresh_token(db, body.refresh_token)
    

@router.get("/me", response_model=UserResponse, status_code=200)
def get_me(current_user: User = Depends(get_current_user)):
    return current_user

@router.delete("/me", status_code=204)
def delete_user(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)):
    delete_user_account(db, current_user)