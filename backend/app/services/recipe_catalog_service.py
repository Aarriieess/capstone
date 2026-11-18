import random
from sqlalchemy.orm import Session, joinedload

from app.models import Ingredient, Recipe, RecipeIngredient, User
from app.schemas.recipe_catalog import RecipeCatalogItem, RecipeCatalogResponse
from app.services.nutrition_service import calculate_nutrition_score, get_nutrition_tags
from app.services.pricing_service import calculate_ingredient_cost
from app.services.recipe_matching_service import _safety_exclusion_reason


def _compute_base_cost(recipe: Recipe) -> float | None:
    total = 0.0
    for ri in recipe.recipe_ingredients:
        if not ri.is_core_ingredient:
            continue
        cost = calculate_ingredient_cost(
            ri.ingredient.prices,
            float(ri.quantity) if ri.quantity is not None else None,
            ri.unit,
        )
        if cost is None:
            return None
        total += cost
    return round(total, 2)


def get_recipe_catalog(
    db: Session,
    current_user: User,
    q: str | None = None,
    meal_type: str | None = None,
    category: str | None = None,
    difficulty: str | None = None,
    nutrition_tag: str | None = None,
    max_budget: float | None = None,
    sort: str = "default",
) -> RecipeCatalogResponse:
    recipes = (
        db.query(Recipe)
        .filter(Recipe.is_active.is_(True))
        .options(
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.ingredient)
                .joinedload(Ingredient.prices),
            joinedload(Recipe.nutrition),
            joinedload(Recipe.video),
        )
        .all()
    )

    prefs = current_user.preferences
    nutrition_goal = prefs.nutrition_goal if prefs else None
    excluded_reasons: list[str] = []
    scored_items: list[tuple[tuple, RecipeCatalogItem]] = []

    q_norm = q.strip().lower() if q and q.strip() else None
    meal_norm = meal_type.strip().upper() if meal_type and meal_type.strip() else None
    cat_norm = category.strip().upper() if category and category.strip() else None
    diff_norm = difficulty.strip().upper() if difficulty and difficulty.strip() else None
    tag_norm = nutrition_tag.strip().lower() if nutrition_tag and nutrition_tag.strip() else None

    for recipe in recipes:
        reason = _safety_exclusion_reason(recipe, prefs)
        if reason:
            excluded_reasons.append(reason)
            continue

        recipe_meals = [m.value for m in (recipe.meal_type or [])]
        recipe_cat = recipe.category.value if hasattr(recipe.category, "value") else str(recipe.category)
        recipe_diff = recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty)
        tags = get_nutrition_tags(recipe.nutrition)

        if meal_norm and meal_norm not in recipe_meals:
            continue
        if cat_norm and recipe_cat.upper() != cat_norm:
            continue
        if diff_norm and recipe_diff.upper() != diff_norm:
            continue
        if tag_norm and not any(t.lower() == tag_norm for t in tags):
            continue
        if q_norm:
            haystack = " ".join(
                [recipe.name, recipe.description or "", *(ri.ingredient.name for ri in recipe.recipe_ingredients)]
            ).lower()
            if q_norm not in haystack:
                continue

        estimated_cost = _compute_base_cost(recipe)
        if max_budget is not None and (estimated_cost is None or estimated_cost > max_budget):
            continue

        recommendation_reason: str | None = None
        if sort == "best_for_me":
            if nutrition_goal:
                goal_raw = nutrition_goal.value if hasattr(nutrition_goal, "value") else str(nutrition_goal)
                goal_label = goal_raw.replace("_", " ").title()
                recommendation_reason = f"Matches your {goal_label} goal"
            elif tags:
                recommendation_reason = f"Safe for you • {tags[0]}"
            else:
                recommendation_reason = "Safe for your diet & allergies"

        item = RecipeCatalogItem(
            recipe_id=recipe.recipe_id,
            name=recipe.name,
            description=recipe.description,
            servings=recipe.servings,
            cook_time_minutes=recipe.cook_time_minutes,
            meal_type=recipe_meals,
            category=recipe_cat,
            difficulty=recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty),
            dietary_patterns=[d.value for d in (recipe.dietary_pattern or [])],
            nutrition_tags=tags,
            calories=float(recipe.nutrition.calories) if recipe.nutrition else None,
            estimated_cost=estimated_cost,
            image_url=recipe.video.thumbnail_url if recipe.video else None,
            recommendation_reason=recommendation_reason,
        )

        if sort == "quickest":
            order_key = (recipe.cook_time_minutes, recipe.recipe_id)
        elif sort == "price_asc":
            order_key = (
                estimated_cost if estimated_cost is not None else float("inf"),
                recipe.recipe_id,
            )
        elif sort == "price_desc":
            order_key = (
                0 if estimated_cost is not None else 1,
                -(estimated_cost if estimated_cost is not None else 0.0),
                recipe.recipe_id,
            )
        elif sort == "best_for_me":
            n_score = calculate_nutrition_score(recipe.nutrition, nutrition_goal)
            order_key = (-n_score, random.random())
        else:
            order_key = (recipe.recipe_id,)

        scored_items.append((order_key, item))

    scored_items.sort(key=lambda pair: pair[0])
    items = [item for _, item in scored_items]

    return RecipeCatalogResponse(
        recipes=items,
        total=len(items),
        excluded_safety_count=len(excluded_reasons),
        excluded_safety_reasons=excluded_reasons,
    )