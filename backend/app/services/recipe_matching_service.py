from numpy import append
from app.models import Ingredient
from app.models import NutritionGoal
from sqlalchemy import not_
from app.models import User, Substitute, UserPreferences
from sqlalchemy.orm import Session, joinedload
from app.models.recipes import Recipe
from app.models.recipe_ingredients import RecipeIngredient
from app.schemas.recipe_match import MatchedSubstituteIngredientItem, MatchedIngredientItem, RecipeMatchedItemResponse, RecipeMatchResponse
from app.services.nutrition_service import calculate_nutrition_score, get_nutrition_tags
from app.services.pricing_service import calculate_budget_score, calculate_missing_core_cost

def generate_recommendation_explanation(
    matched_core: int,
    total_core: int,
    substitutions_used: int,
    nutrition_goal: NutritionGoal | str | None,
    nutrition_score: float | None,
    budget: float | None,
    missing_core_cost: float | None
) -> str:
    parts: list[str] = []

    parts.append(f"Matches {matched_core}/{total_core} core ingredients")
    if substitutions_used > 0:
        parts.append(f"{substitutions_used} substituted")
    
    if nutrition_goal is not None and nutrition_score is not None and nutrition_score > 0:
        goal_name = (
            nutrition_goal.value 
            if hasattr(nutrition_goal, "value") 
            else str(nutrition_goal)
            ).replace("_", " ").title()

        parts.append(f"aligns with your {goal_name} goal")
    
    if budget is not None:
        if missing_core_cost is not None:
            if missing_core_cost <= budget:
                parts.append(f"within your ₱{budget:.2f} budget (est. ₱{missing_core_cost:.2f} to complete)")
            else:
                parts.append(f"estimate ₱{missing_core_cost:.2f} to complete (exceeds ₱{budget:.2f} budget)")
        else:
            parts.append("missing ingredient cost is unavailable")

    if nutrition_goal is None and budget is None:
        parts.append("Safe for your dietary preferences with no allergen conflicts.")

    return "; ".join(parts) + "."

def calculate_recipe_match(
    recipe: Recipe,
    user_available_ingredient_ids: set[int],
    nutrition_goal: NutritionGoal | str | None = None,
    budget: float | None = None,
    avoided_ingredient_ids: set[int] | None = None,
    avoided_categories: set[str] | None = None 
) -> RecipeMatchedItemResponse | None:
    matched_ingredients: list[MatchedIngredientItem] = []
    missing_ingredients: list[MatchedIngredientItem] = []
    avoided_ids = avoided_ingredient_ids or set()
    avoided_cats = avoided_categories or set()

    for recipe_ingredient in recipe.recipe_ingredients:
        ingredient_id = recipe_ingredient.ingredient_id 
        sub_item = None

        if ingredient_id in user_available_ingredient_ids:
            status = "AVAILABLE"
        else:
            for sub in recipe_ingredient.substitutes:
                sub_ing = sub.substitute_ingredient
                is_sub_avoided = (
                    sub.substitute_ingredient_id in avoided_ids
                    or (sub_ing and sub_ing.category and sub_ing.category.value in avoided_cats)
                )
                if is_sub_avoided:
                    continue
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

    nutrition_tags = get_nutrition_tags(recipe.nutrition)
    nutrition_score = calculate_nutrition_score(recipe.nutrition, nutrition_goal) if nutrition_goal is not None else None

    missing_core_cost = calculate_missing_core_cost(recipe.recipe_ingredients, user_available_ingredient_ids)
    budget_score = calculate_budget_score(missing_core_cost, budget) if budget is not None else None

    meal_type_val = [m.value for m in recipe.meal_type] if isinstance(recipe.meal_type, list) else str(recipe.meal_type)
    difficulty_val = recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty)

    score = calculate_final_score(
        completeness, 
        nutrition_score, 
        budget_score, 
        has_nutrition_goal=nutrition_goal is not None, 
        has_budget=budget is not None
    )

    substitutions_used = sum(1 for item in matched_ingredients if item.status == "SUBSTITUTED")
    explanation = generate_recommendation_explanation(
        matched_core,
        total_core,
        substitutions_used,
        nutrition_goal,
        nutrition_score,
        budget,
        missing_core_cost
    )

    if matched_core == 0:
        return None

    category_val = recipe.category.value if hasattr(recipe.category, "value") else str(recipe.category)
    dietary_patterns_list = [p.value if hasattr(p, "value") else str(p) for p in (recipe.dietary_pattern or [])]
    if "VEGAN" in dietary_patterns_list and "VEGETARIAN" in dietary_patterns_list:
        dietary_patterns_list.remove("VEGETARIAN")

    return RecipeMatchedItemResponse(
        recipe_id=recipe.recipe_id,
        name=recipe.name,
        servings=recipe.servings,
        cook_time_minutes=recipe.cook_time_minutes,
        meal_type=meal_type_val,
        difficulty=difficulty_val,
        category=category_val,
        dietary_patterns=dietary_patterns_list,
        matched_ingredients=matched_ingredients,
        missing_ingredients=missing_ingredients,
        total_core_count=total_core,
        matched_core_count=matched_core,
        completeness=completeness,
        score=score,
        nutrition_score=nutrition_score,
        budget_score=budget_score,
        missing_core_cost=missing_core_cost,
        nutrition_tags=nutrition_tags,
        explanation=explanation
    )

def find_recipe_matches(
    db: Session,
    ingredient_ids: list[int],
    current_user: User,
    budget: float | None = None
) -> RecipeMatchResponse:
    available_ids = set(ingredient_ids)
    prefs = current_user.preferences

    query = (
        db.query(Recipe)
        .filter(Recipe.is_active == True)
        .options(
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.ingredient)
                    .joinedload(Ingredient.prices),

            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.substitutes)
                    .joinedload(Substitute.substitute_ingredient),

            joinedload(Recipe.nutrition),
                    
        )
    )

    nutrition_goal = prefs.nutrition_goal if prefs else None
    
    
    
    recipes = query.all()
        
    matched_recipes: list[RecipeMatchedItemResponse] = []

    avoided_ids = set(prefs.avoided_ingredient_ids or []) if prefs else set()
    avoided_cats = set(prefs.avoided_categories or []) if prefs else set()
    excluded_safety_reasons: list[str] = []

    for recipe in recipes:
        reason = _safety_exclusion_reason(recipe, prefs)
        if reason:
            excluded_safety_reasons.append(reason)
            continue
            

        match_result = calculate_recipe_match(
            recipe, 
            available_ids, 
            nutrition_goal, 
            budget, avoided_ids, 
            avoided_cats
        )

        if match_result:
            matched_recipes.append(match_result)
    
    matched_recipes.sort(key=sort_key)

    return RecipeMatchResponse(
        recipes=matched_recipes, 
        total_matches=len(matched_recipes),
        excluded_safety_count=len(excluded_safety_reasons),
        excluded_safety_reasons=excluded_safety_reasons

    )

def calculate_final_score(
    completeness: float,
    nutrition_score: float | None,
    budget_score: float | None,
    has_nutrition_goal: bool,
    has_budget: bool
) -> float:

    ns = nutrition_score or 0.0
    bs = budget_score or 0.0

    if has_nutrition_goal and has_budget:
        return round(0.60 * completeness + 0.25 * ns + 0.15 * bs, 4)

    if has_nutrition_goal:
        return round(0.70 * completeness + 0.30 * ns, 4)

    if has_budget:
        return round(0.75 * completeness + 0.25 * bs, 4)

    return round(completeness, 4)

def sort_key(r: RecipeMatchedItemResponse):
    subs_count = sum(1 for item in r.matched_ingredients if item.status == "SUBSTITUTED")
    cost_key = r.missing_core_cost if r.missing_core_cost is not None else float("inf")
    diff_order = {"EASY": 0, "MEDIUM": 1, "HARD": 2}
    diff_key = diff_order.get(str(r.difficulty).upper(), 99)

    return (
        -r.score,
        subs_count,
        cost_key,
        len(r.missing_ingredients),
        diff_key,
        r.cook_time_minutes,
        r.recipe_id
    )

def _safety_exclusion_reason(recipe: Recipe, prefs: UserPreferences | None) -> str | None:
    if prefs is None: 
        return None

    if prefs.allergy and not recipe.is_allergen_verified:
        return f"{recipe.name} (Unverified allergen status)"
    
    overlap = set(prefs.allergy or []) & {a.value if hasattr(a, "value") else str(a) for a in (recipe.allergy or [])}
    
    if overlap:
        sources: list[str] = []
        for ri in recipe.recipe_ingredients:
            ing_allergens = {
                a.value if hasattr(a, "value") else str(a)
                for a in (ri.ingredient.allergy or [])
            }
            if ing_allergens & overlap:
                sources.append(ri.ingredient.name)
        allergen_str = ", ".join(sorted(overlap))
        source_str = ", ".join(sources) if sources else "recipe ingredients"
        return f"{recipe.name} ({allergen_str} — {source_str})"

    if prefs.dietary_pattern:
        user_diets = set(prefs.dietary_pattern)
        recipe_diets = {d.value if hasattr(d, "value") else str(d) for d in (recipe.dietary_pattern or [])}
        missing_diets = sorted(user_diets - recipe_diets)

        if missing_diets:
            return f"{recipe.name} (Not {', '.join(missing_diets)})"
    
    avoided_ids = set(prefs.avoided_ingredient_ids or []) if prefs else set()
    avoided_cats = set(prefs.avoided_categories or []) if prefs else set()

    for ri in recipe.recipe_ingredients:
        if (ri.ingredient_id in avoided_ids 
        or (ri.ingredient.category and ri.ingredient.category.value in avoided_cats)):
            return f"{recipe.name} (Contains avoided ingredient: {ri.ingredient.name})"
    
    return None 

  


            