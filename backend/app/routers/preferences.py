from fastapi import HTTPException
from app.schemas.preferences import UserPreferencesResponse, UserPreferencesUpdate
from fastapi import Depends
from fastapi import APIRouter
from app.dependencies import get_current_user
from app.models.users import User
from app.models.user_preferences import UserPreferences
from sqlalchemy.orm import Session
from app.db.session import get_db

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
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    body: UserPreferencesUpdate = None,
    ) -> UserPreferencesResponse:

    user_preference = current_user.preferences
    
    if user_preference is None:
        user_preference = UserPreferences(user_id=current_user.user_id)
        db.add(user_preference)

    update_data = body.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        setattr(user_preference, field, value)

    db.commit()
    db.refresh(user_preference)
    return user_preference              
        

    
        







    