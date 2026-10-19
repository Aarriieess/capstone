from sqlalchemy import not_
from app.models import User, Substitute
from sqlalchemy.orm import Session, joinedload
from app.models.recipes import Recipe
from app.models.recipe_ingredients import RecipeIngredient
from app.schemas.recipe_match import MatchedSubstituteIngredientItem, MatchedIngredientItem, RecipeMatchedItemResponse, RecipeMatchResponse


def calculate_recipe_match(
    recipe: Recipe,
    user_available_ingredient_ids: set[int]
) -> RecipeMatchedItemResponse | None:
    matched_ingredients: list[MatchedIngredientItem] = []
    missing_ingredients: list[MatchedIngredientItem] = []

    for recipe_ingredient in recipe.recipe_ingredients:
        ingredient_id = recipe_ingredient.ingredient_id 
        sub_item = None

        if ingredient_id in user_available_ingredient_ids:
            status = "AVAILABLE"
        else:
            for sub in recipe_ingredient.substitutes:
                if sub.is_active and sub.substitute_ingredient_id in user_available_ingredient_ids:
                    sub_item = MatchedSubstituteIngredientItem(
                        substitute_ingredient_id=sub.substitute_ingredient_id,
                        substitute_name=sub.substitute_ingredient.name,
                        substitute_quantity=float(sub.quantity) if sub.quantity is not None else None,
                        substitute_unit=str(sub.unit.value) if sub.unit else None,
                    )
                    status = "SUBSTITUTED"
                    break
            else:
                status = "MISSING"

        unit_str = str(recipe_ingredient.unit.value) if recipe_ingredient.unit else None

        item = MatchedIngredientItem(
            ingredient_id=ingredient_id,
            name=recipe_ingredient.ingredient.name,
            quantity=float(recipe_ingredient.quantity) if recipe_ingredient.quantity is not None else None,
            unit=unit_str,
            is_core_ingredient=recipe_ingredient.is_core_ingredient,
            substitute_ingredient=sub_item,
            status=status
        )

        if status in ("AVAILABLE", "SUBSTITUTED"):
            matched_ingredients.append(item)
        else:
            missing_ingredients.append(item)

    total_core = sum(1 for ri in recipe.recipe_ingredients if ri.is_core_ingredient)
    matched_core = sum(1 for item in matched_ingredients if item.is_core_ingredient)
    completeness = round(matched_core / total_core, 4) if total_core > 0 else 0.0

    meal_type_val = [m.value for m in recipe.meal_type] if isinstance(recipe.meal_type, list) else str(recipe.meal_type)
    difficulty_val = recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty)

    if len(matched_ingredients) == 0:
        return None

    return RecipeMatchedItemResponse(
        recipe_id=recipe.recipe_id,
        name=recipe.name,
        servings=recipe.servings,
        cook_time_minutes=recipe.cook_time_minutes,
        meal_type=meal_type_val,
        difficulty=difficulty_val,
        matched_ingredients=matched_ingredients,
        missing_ingredients=missing_ingredients,
        total_core_count=total_core,
        matched_core_count=matched_core,
        completeness=completeness,
    )

def find_recipe_matches(
    db: Session,
    ingredient_ids: list[int],
    current_user: User
) -> RecipeMatchResponse:
    available_ids = set(ingredient_ids)
    prefs = current_user.preferences

    query = (
        db.query(Recipe)
        .filter(Recipe.is_active == True)
        .options(
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.ingredient),
                
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.substitutes)
                    .joinedload(Substitute.substitute_ingredient),
        )
    )

    if prefs is not None:
        if prefs.allergy:
            query = query.filter(not_(Recipe.allergy.overlap(prefs.allergy)))

        if prefs.dietary_pattern:
            query = query.filter(Recipe.dietary_pattern.contains(prefs.dietary_pattern))
    
    recipes = query.all()
        
    matched_recipes: list[RecipeMatchedItemResponse] = []

    for recipe in recipes:
        match_result = calculate_recipe_match(recipe, available_ids)
        if match_result:
            matched_recipes.append(match_result)
    
    matched_recipes.sort(key=lambda r: r.completeness, reverse=True)

    return RecipeMatchResponse(recipes=matched_recipes, total_matches=len(matched_recipes))