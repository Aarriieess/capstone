from datetime import datetime
from uuid import UUID
from pydantic import BaseModel, ConfigDict
from app.models.enums import AllergenType, DietaryPattern, IngredientCategory, NutritionGoal


class UserPreferencesResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: UUID
    dietary_pattern: list[DietaryPattern] | None = None
    allergy: list[AllergenType] | None = None
    nutrition_goal: NutritionGoal | None = None
    avoided_ingredient_ids: list[int] | None = None
    avoided_categories: list[IngredientCategory] | None = None
    privacy_consent_at: datetime | None = None


class UserPreferencesUpdate(BaseModel):
    dietary_pattern: list[DietaryPattern] | None = None
    allergy: list[AllergenType] | None = None
    nutrition_goal: NutritionGoal | None = None
    avoided_ingredient_ids: list[int] | None = None
    avoided_categories: list[IngredientCategory] | None = None
    privacy_consent: bool | None = None


class PreferenceOptionItem(BaseModel):
    value: str
    label: str
    description: str | None = None


class PreferencesOptionsResponse(BaseModel):
    allergens: list[PreferenceOptionItem]
    dietary_patterns: list[PreferenceOptionItem]
    ingredient_categories: list[PreferenceOptionItem]
    nutrition_goals: list[PreferenceOptionItem]