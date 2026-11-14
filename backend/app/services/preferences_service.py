from datetime import datetime, timezone

from sqlalchemy.orm import Session

from app.catalogs.preference_options import (
    ALLERGEN_OPTIONS,
    DIETARY_PATTERN_OPTIONS,
    INGREDIENT_CATEGORY_OPTIONS,
    NUTRITION_GOAL_OPTIONS,
)
from app.models.user_preferences import UserPreferences
from app.models.users import User
from app.schemas.preferences import PreferencesOptionsResponse, UserPreferencesUpdate
from app.services.ingredients_service import validate_active_ingredient_ids


def get_preference_options() -> PreferencesOptionsResponse:
    return PreferencesOptionsResponse(
        allergens=ALLERGEN_OPTIONS,
        dietary_patterns=DIETARY_PATTERN_OPTIONS,
        ingredient_categories=INGREDIENT_CATEGORY_OPTIONS,
        nutrition_goals=NUTRITION_GOAL_OPTIONS,
    )


def update_user_preferences(
    db: Session,
    current_user: User,
    body: UserPreferencesUpdate,
) -> UserPreferences:
    user_preference = current_user.preferences

    if user_preference is None:
        user_preference = UserPreferences(user_id=current_user.user_id)
        db.add(user_preference)

    update_data = body.model_dump(exclude_unset=True)
    privacy_consent = update_data.pop("privacy_consent", None)

    if "avoided_ingredient_ids" in update_data and update_data["avoided_ingredient_ids"]:
        unique_ids = list(dict.fromkeys(update_data["avoided_ingredient_ids"]))
        validate_active_ingredient_ids(db, unique_ids)
        update_data["avoided_ingredient_ids"] = unique_ids

    list_fields = ("allergy", "dietary_pattern", "avoided_ingredient_ids", "avoided_categories")
    for field, value in update_data.items():
        if field in list_fields and isinstance(value, list) and len(value) == 0:
            value = None
        setattr(user_preference, field, value)

    if privacy_consent is True and user_preference.privacy_consent_at is None:
        user_preference.privacy_consent_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(user_preference)
    return user_preference
