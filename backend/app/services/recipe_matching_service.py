from sqlalchemy.orm import Session, joinedload
from app.models.recipes import Recipe
from app.models.recipe_ingredients import RecipeIngredient
from app.schemas.recipe_match import MatchedIngredientItem, RecipeMatchedItemResponse, RecipeMatchResponse

# TODO: Recipe matching logic is temporary legacy V1 code for app/test boot.
# It will be completely rewritten in C6-C8 to use foods-to-avoid hard filters,
# core completeness = (available + substituted core) / total core,
# dynamic ranking weights, and deterministic tie-breaking without match_percentage.
def calculate_recipe_match(recipe: Recipe, user_available_ingredient_ids: set[int]) -> RecipeMatchedItemResponse  | None:
    matched_ingredients: list[MatchedIngredientItem] = []
    missing_ingredients: list[MatchedIngredientItem] = []

    for recipe_ingredient in recipe.recipe_ingredients:
        ingredient_id = recipe_ingredient.ingredient_id
        unit_str = str(recipe_ingredient.unit.value) if recipe_ingredient.unit else None

        item = MatchedIngredientItem(
            ingredient_id=ingredient_id,
            name=recipe_ingredient.ingredient.name,
            quantity=float(recipe_ingredient.quantity) if recipe_ingredient.quantity is not None else None,
            unit=unit_str,
            is_core_ingredient=recipe_ingredient.is_core_ingredient,
        )

        if ingredient_id in user_available_ingredient_ids:
            matched_ingredients.append(item)
        else:
            missing_ingredients.append(item)

    # In v3, is_core_ingredient replaces is_required for counting completeness.
    total_core = sum(1 for ingredient in recipe.recipe_ingredients if ingredient.is_core_ingredient)
    matched_core = sum(1 for item in matched_ingredients if item.is_core_ingredient)

    if total_core == 0:
        match_percentage = 100.0
    else:
        match_percentage = round((matched_core / total_core) * 100, 1)

    if len(matched_ingredients) == 0:
        return None

    meal_type_val = [m.value for m in recipe.meal_type] if isinstance(recipe.meal_type, list) else str(recipe.meal_type)
    difficulty_val = recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty)

    return RecipeMatchedItemResponse(
        recipe_id=recipe.recipe_id,
        name=recipe.name,
        servings=recipe.servings,
        cook_time_minutes=recipe.cook_time_minutes,
        meal_type=meal_type_val,
        difficulty=difficulty_val,
        matched_ingredients=matched_ingredients,
        missing_ingredients=missing_ingredients,
        matched_ingredients_count=len(matched_ingredients),
        match_percentage=match_percentage,
    )

def find_recipe_matches(db: Session, ingredient_ids: list[int]) -> RecipeMatchResponse:
    available_ids = set(ingredient_ids)

    recipes = (
        db.query(Recipe)
        .filter(Recipe.is_active == True)
        .options(
            joinedload(Recipe.recipe_ingredients).joinedload(RecipeIngredient.ingredient)
        )
        .all()
    )

    matched_recipes: list[RecipeMatchedItemResponse] = []
    for recipe in recipes:
        match_result = calculate_recipe_match(recipe, available_ids)
        if match_result:
            matched_recipes.append(match_result)
    
    matched_recipes.sort(key=lambda r: r.match_percentage, reverse=True)

    return RecipeMatchResponse(recipes=matched_recipes, total_matches=len(matched_recipes))