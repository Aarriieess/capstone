from pydantic import BaseModel, ConfigDict


class RecipeMatchRequest(BaseModel):
    ingredient_ids: list[int]


class MatchedIngredientItem(BaseModel):
    ingredient_id: int
    name: str
    quantity: float | None = None
    unit: str | None = None
    is_core_ingredient: bool = True


class RecipeMatchedItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    
    recipe_id: int
    name: str
    servings: int
    cook_time_minutes: int
    meal_type: list[str] | str
    difficulty: str
    matched_ingredients: list[MatchedIngredientItem]
    missing_ingredients: list[MatchedIngredientItem]
    matched_ingredients_count: int
    match_percentage: float


class RecipeMatchResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    
    recipes: list[RecipeMatchedItemResponse]
    total_matches: int