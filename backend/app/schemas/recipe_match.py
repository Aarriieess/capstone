from pydantic import BaseModel, ConfigDict

class RecipeMatchRequest(BaseModel):
    ingredient_ids: list[int]

class MatchedSubstituteIngredientItem(BaseModel):
    substitute_ingredient_id: int | None = None
    substitute_name: str | None = None
    substitute_quantity: float | None = None
    substitute_unit: str | None = None


class MatchedIngredientItem(BaseModel):
    ingredient_id: int
    name: str
    quantity: float | None = None
    unit: str | None = None
    is_core_ingredient: bool = True
    substitute_ingredient: MatchedSubstituteIngredientItem | None = None
    status: str

class RecipeMatchedItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    
    recipe_id: int
    name: str
    servings: int
    cook_time_minutes: int
    meal_type: list[str] | str
    difficulty: str

    completeness: float
    total_core_count: int
    matched_core_count: int

    matched_ingredients: list[MatchedIngredientItem]
    missing_ingredients: list[MatchedIngredientItem]


class RecipeMatchResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    
    recipes: list[RecipeMatchedItemResponse]
    total_matches: int