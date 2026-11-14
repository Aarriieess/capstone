from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.dependencies import get_current_user
from app.models.users import User
from app.schemas.preferences import (
    PreferencesOptionsResponse,
    UserPreferencesResponse,
    UserPreferencesUpdate,
)
from app.services.preferences_service import get_preference_options, update_user_preferences

router = APIRouter()


@router.get("/preferences/options", response_model=PreferencesOptionsResponse)
def list_preference_options(
    current_user: User = Depends(get_current_user),
) -> PreferencesOptionsResponse:
    return get_preference_options()


@router.get("/me/preferences", response_model=UserPreferencesResponse)
def get_preferences(
    current_user: User = Depends(get_current_user),
) -> UserPreferencesResponse:
    if current_user.preferences is None:
        raise HTTPException(status_code=404, detail="Preferences not found.")
    return current_user.preferences


@router.put("/me/preferences", response_model=UserPreferencesResponse)
def update_preferences(
    body: UserPreferencesUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserPreferencesResponse:
    return update_user_preferences(db, current_user, body)
