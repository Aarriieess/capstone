from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.db.session import get_db
from app.dependencies import get_current_user
from app.models.user_preferences import UserPreferences
from app.models.users import User
from app.schemas.preferences import UserPreferencesResponse, UserPreferencesUpdate

router = APIRouter()

@router.get("/me/preferences", response_model=UserPreferencesResponse)
def get_preferences(
    current_user: User = Depends(get_current_user), 
    db: Session = Depends(get_db)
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

    user_preference = current_user.preferences
    
    if user_preference is None:
        user_preference = UserPreferences(user_id=current_user.user_id)
        db.add(user_preference)

    update_data = body.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        if field in ("allergy", "dietary_pattern") and isinstance(value, list) and len(value) == 0:
            value = None
        setattr(user_preference, field, value)

    db.commit()
    db.refresh(user_preference)
    return user_preference
