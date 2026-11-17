from typing import Any
from pydantic import BaseModel, ConfigDict, Field
from app.models.enums import RecipeCategory

class SubstituteOption(BaseModel):
    substitute_ingredient_id: int
    name: str
    quantity: float | None
    unit: str | None

class AdaptedIngredientItem(BaseModel):
    recipe_ingredient_id: int
    ingredient_id: int
    name: str
    quantity: float | None
    unit: str | None
    is_core_ingredient: bool
    status: str
    estimated_cost: float | None = None
    selected_substitute: SubstituteOption | None = None
    possible_substitutes: list[SubstituteOption] = []

class RecipeAdaptRequest(BaseModel):
    ingredient_ids: list[int] = []
    desired_servings: int | None = Field(default=None, gt=0, le=50)
    substitutions: dict[int, int] = {}
    final: bool = False

class RecipeVideoResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    video_url: str
    youtube_video_id: str
    channel_name: str
    video_title: str
    thumbnail_url: str | None = None

class RecipeDetailResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    recipe_id: int
    name: str
    description: str | None = None
    base_servings: int
    desired_servings: int
    cook_time_minutes: int
    difficulty: str
    meal_type: list[str] | str
    category: RecipeCategory | str | None = None

    available_ingredients: list[AdaptedIngredientItem]
    missing_core_ingredients: list[AdaptedIngredientItem]
    missing_optional_ingredients: list[AdaptedIngredientItem]

    allergens: list[str]
    allergen_sources: dict[str, list[str]] = {}
    is_allergen_verified: bool = True

    dietary_patterns: list[str]
    calories: float | None = None
    protein_g: float | None = None
    fat_g: float | None = None
    carbohydrates_g: float | None = None
    nutrition_tags: list[str]
    missing_cost: float | None
    total_dish_cost: float | None
    instructions: list[Any] | None = None
    video: RecipeVideoResponse | None = None
