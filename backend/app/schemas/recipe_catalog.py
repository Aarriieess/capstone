from pydantic import BaseModel, ConfigDict

class RecipeCatalogItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    recipe_id: int
    name: str
    description: str | None = None
    servings: int
    cook_time_minutes: int
    meal_type: list[str]
    category: str
    difficulty: str
    dietary_patterns: list[str] = []
    nutrition_tags: list[str] = []
    calories: float | None = None
    estimated_cost: float | None = None
    image_url: str | None = None
    recommendation_reason: str | None = None


class RecipeCatalogResponse(BaseModel):
    recipes: list[RecipeCatalogItem]
    total: int
    excluded_safety_count: int = 0
    excluded_safety_reasons: list[str] = []