from sqlalchemy.orm import Session, joinedload
from app.models.recipes import Recipe
from app.models.recipe_ingredients import RecipeIngredient
from app.schemas.recipe_match import MatchedIngredientItem, RecipeMatchedItemResponse, RecipeMatchResponse

def calculate_recipe_match(recipe: Recipe, user_available_ingredient_ids: set[int]) -> RecipeMatchedItemResponse  | None:
    matched_ingredients: list[MatchedIngredientItem] = []
    missing_ingredients: list[MatchedIngredientItem] = []
    
    
    for recipe_ingredient in recipe.recipe_ingredients:
        ingredient_id = recipe_ingredient.ingredient_id

        if ingredient_id in user_available_ingredient_ids:
            matched_ingredients.append(
                MatchedIngredientItem(
                    ingredient_id=ingredient_id,
                    name=recipe_ingredient.ingredient.name,
                    quantity=recipe_ingredient.quantity,
                    unit=recipe_ingredient.unit,
                    is_required=recipe_ingredient.is_required,
                )
            )
        else:
            missing_ingredients.append(
                MatchedIngredientItem(
                    ingredient_id=ingredient_id,
                    name=recipe_ingredient.ingredient.name,
                    quantity=recipe_ingredient.quantity,
                    unit=recipe_ingredient.unit,
                    is_required=recipe_ingredient.is_required,
                )
            )

    total_required = sum(1 for ingredient in recipe.recipe_ingredients if ingredient.is_required)
    matched_required = sum(1 for item in matched_ingredients if item.is_required)

    if total_required == 0:
        match_percentage = 100.0
    else:
        match_percentage = round((matched_required / total_required) * 100, 1)

    if len(matched_ingredients) == 0:
        return None
    
    return RecipeMatchedItemResponse(
        recipe_id=recipe.recipe_id,
        name=recipe.name,
        servings=recipe.servings,
        cook_time_minutes=recipe.cook_time_minutes,
        meal_type=recipe.meal_type,
        difficulty=recipe.difficulty,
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