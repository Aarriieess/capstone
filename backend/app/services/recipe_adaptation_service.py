from fastapi import HTTPException
from sqlalchemy.orm import Session, joinedload
from app.models.recipes import Recipe
from app.schemas.recipe_detail import (
    AdaptedIngredientItem,
    RecipeDetailResponse,
    SubstituteOption,
    RecipeVideoResponse,
)
from app.services.nutrition_service import get_nutrition_tags
from app.services.pricing_service import calculate_ingredient_cost
from app.models.recipe_ingredients import RecipeIngredient
from app.models.ingredients import Ingredient
from app.models.substitutes import Substitute
from app.models.user_preferences import UserPreferences

def adapt_recipe(
    recipe: Recipe,
    confirmed_ingredient_ids: list[int] | set[int],
    desired_servings: int | None = None,
    substitutions: dict[int, int] | None = None,
    final: bool = False,
) -> RecipeDetailResponse:

    servings = desired_servings if (desired_servings and desired_servings > 0) else recipe.servings
    scale_factor = servings / recipe.servings
    user_available = set(confirmed_ingredient_ids)
    subs_map = substitutions or {}

    available, missing_core, missing_opt = _categorize_ingredients(
        recipe.recipe_ingredients, user_available, subs_map, scale_factor
    )

    missing_cost, total_dish_cost = _calculate_costs(
        recipe.recipe_ingredients, missing_core, subs_map, scale_factor
    )

    allergens = _collect_allergens(recipe, available)
    allergen_sources = _collect_allergen_sources(recipe, available)

    dietary_patterns = [d.value for d in recipe.dietary_pattern]

    calories = float(recipe.nutrition.calories) if recipe.nutrition else None   
    protein_g = float(recipe.nutrition.protein_g) if recipe.nutrition else None
    fat_g = float(recipe.nutrition.fat_g) if recipe.nutrition else None
    carbohydrates_g = float(recipe.nutrition.carbohydrates_g) if recipe.nutrition else None
    nutrition_tags = get_nutrition_tags(recipe.nutrition)

    instructions = recipe.instructions if final else None
    video = RecipeVideoResponse.model_validate(recipe.video) if (final and recipe.video) else None

    diff_val = recipe.difficulty.value if hasattr(recipe.difficulty, "value") else str(recipe.difficulty)
    meal_val = [m.value for m in recipe.meal_type] if isinstance(recipe.meal_type, list) else str(recipe.meal_type)

    return RecipeDetailResponse(
        recipe_id=recipe.recipe_id,
        name=recipe.name,
        description=recipe.description,
        base_servings=recipe.servings,
        desired_servings=servings,
        cook_time_minutes=recipe.cook_time_minutes,
        difficulty=diff_val,
        meal_type=meal_val,
        category=recipe.category.value if hasattr(recipe.category, "value") else str(recipe.category),
        available_ingredients=available,
        missing_core_ingredients=missing_core,
        missing_optional_ingredients=missing_opt,
        allergens=allergens,
        allergen_sources=allergen_sources,
        is_allergen_verified=bool(recipe.is_allergen_verified),
        dietary_patterns=dietary_patterns,
        calories=calories,
        protein_g=protein_g,
        fat_g=fat_g,
        carbohydrates_g=carbohydrates_g,
        nutrition_tags=nutrition_tags,
        missing_cost=missing_cost,
        total_dish_cost=total_dish_cost,
        instructions=instructions,
        video=video,
    )

def _categorize_ingredients(
    recipe_ingredients,
    user_available: set[int],
    subs_map: dict[int, int],
    scale_factor: float
) -> tuple[list[AdaptedIngredientItem], list[AdaptedIngredientItem], list[AdaptedIngredientItem]]:
    available_ingredients: list[AdaptedIngredientItem] = []
    missing_core_ingredients: list[AdaptedIngredientItem] = []
    missing_optional_ingredients: list[AdaptedIngredientItem] = []

    ri_by_id = {ri.recipe_ingredient_id: ri for ri in recipe_ingredients}
    for ri_id in subs_map:
        if ri_id not in ri_by_id:
            raise HTTPException(
                status_code=400,
                detail=f"Invalid recipe_ingredient_id {ri_id} for this recipe.",
            )

    for ri in recipe_ingredients:
        base_qty = float(ri.quantity) if ri.quantity is not None else None
        scaled_qty = round(base_qty * scale_factor, 2) if base_qty is not None else None

        chosen_sub_id = subs_map.get(ri.recipe_ingredient_id)
        selected_sub: SubstituteOption | None = None

        if chosen_sub_id is not None:
            matched_sub = next(
                (
                    sub for sub in ri.substitutes
                    if sub.is_active
                    and sub.substitute_ingredient_id == chosen_sub_id
                    and sub.substitute_ingredient_id in user_available
                ),
                None,
            )
            if not matched_sub:
                raise HTTPException(
                    status_code=400,
                    detail=(
                        f"Invalid or unavailable substitute {chosen_sub_id} "
                        f"for recipe ingredient {ri.recipe_ingredient_id}."
                    ),
                )
            status = "SUBSTITUTED"
            sub_qty = round(float(matched_sub.quantity) * scale_factor, 2) if matched_sub.quantity else None
            selected_sub = SubstituteOption(
                substitute_ingredient_id=matched_sub.substitute_ingredient_id,
                name=matched_sub.substitute_ingredient.name,
                quantity=sub_qty,
                unit=str(matched_sub.unit.value) if matched_sub.unit else None,
            )
        elif ri.ingredient_id in user_available:
            status = "AVAILABLE"
        else:
            status = "MISSING"

        possible_subs: list[SubstituteOption] = []
        for sub in ri.substitutes:
            if sub.is_active and sub.substitute_ingredient_id in user_available:
                sub_qty = round(float(sub.quantity) * scale_factor, 2) if sub.quantity else None
                possible_subs.append(
                    SubstituteOption(
                        substitute_ingredient_id=sub.substitute_ingredient_id,
                        name=sub.substitute_ingredient.name,
                        quantity=sub_qty,
                        unit=str(sub.unit.value) if sub.unit else None,
                    )
                )

        raw_item_cost = calculate_ingredient_cost(ri.ingredient.prices, scaled_qty, ri.unit)
        estimated_cost = round(raw_item_cost, 2) if raw_item_cost is not None else None

        item = AdaptedIngredientItem(
            recipe_ingredient_id=ri.recipe_ingredient_id,
            ingredient_id=ri.ingredient_id,
            name=ri.ingredient.name,
            quantity=scaled_qty,
            unit=str(ri.unit.value) if ri.unit else None,
            is_core_ingredient=ri.is_core_ingredient,
            status=status,
            estimated_cost=estimated_cost,
            selected_substitute=selected_sub,
            possible_substitutes=possible_subs,
        )

        if status in ("AVAILABLE", "SUBSTITUTED"):
            available_ingredients.append(item)
        elif ri.is_core_ingredient:
            missing_core_ingredients.append(item)
        else:
            missing_optional_ingredients.append(item)

    return available_ingredients, missing_core_ingredients, missing_optional_ingredients

def _calculate_costs(
    recipe_ingredients,
    missing_items: list[AdaptedIngredientItem],
    subs_map: dict[int, int],
    scale_factor: float,
) -> tuple[float | None, float | None]:
    ri_by_id = {ri.recipe_ingredient_id: ri for ri in recipe_ingredients}

    total_missing: float | None = 0.0
    for item in missing_items:
        ri = ri_by_id[item.recipe_ingredient_id]
        cost = calculate_ingredient_cost(ri.ingredient.prices, item.quantity, ri.unit)
        if cost is None:
            total_missing  = None
            break
        total_missing += cost

    total_dish: float | None = 0.0
    for ri in recipe_ingredients:
        if not ri.is_core_ingredient:
            continue

        chosen_sub_id = subs_map.get(ri.recipe_ingredient_id)
        if chosen_sub_id:
            sub = next((s for s in ri.substitutes if s.substitute_ingredient_id == chosen_sub_id), None)
            if sub:
                sub_qty = round(float(sub.quantity) * scale_factor, 2) if sub.quantity else None
                cost = calculate_ingredient_cost(sub.substitute_ingredient.prices, sub_qty, sub.unit)
            else:
                cost = None
        else:
            scaled_qty = round(float(ri.quantity) * scale_factor, 2) if ri.quantity else None
            cost = calculate_ingredient_cost(ri.ingredient.prices, scaled_qty, ri.unit)

        if cost is None:
            total_dish = None
            break
        total_dish += cost

    missing_cost = round(total_missing, 2) if total_missing is not None else None
    dish_cost = round(total_dish, 2) if total_dish is not None else None

    return missing_cost, dish_cost

def _collect_allergens(
    recipe: Recipe, 
    available_ingredients: list[AdaptedIngredientItem]
    ) -> list[str]:
    allergens = set(a.value for a in recipe.allergy)
    ri_by_id = {ri.recipe_ingredient_id: ri for ri in recipe.recipe_ingredients}
    
    for item in available_ingredients:
        if item.status == "SUBSTITUTED" and item.selected_substitute:
            ri = ri_by_id.get(item.recipe_ingredient_id)
            if ri:
                sub = next(
                    (s for s in ri.substitutes if s.substitute_ingredient_id == item.selected_substitute.substitute_ingredient_id),
                    None
                )
                if sub and sub.substitute_ingredient.allergy:
                    for a in sub.substitute_ingredient.allergy:
                        allergens.add(a.value)
    
    return sorted(list(allergens))

def _collect_allergen_sources(
    recipe: Recipe,
    available_ingredients: list[AdaptedIngredientItem],
) -> dict[str, list[str]]:
    sources: dict[str, list[str]] = {}

    def _add_sources(ing: Ingredient) -> None:
        if not ing.allergy:
            return
        label = f"{ing.name} ({ing.allergen_source_note})" if ing.allergen_source_note else ing.name

        for a in ing.allergy:
            code = a.value if hasattr(a, "value") else str(a)
            if code == "NONE":
                continue
            bucket = sources.setdefault(code, [])
            if label not in bucket:
                bucket.append(label)

    for ri in recipe.recipe_ingredients:
        _add_sources(ri.ingredient)

    ri_by_id = {ri.recipe_ingredient_id: ri for ri in recipe.recipe_ingredients}
    for item in available_ingredients:
        if item.status == "SUBSTITUTED" and item.selected_substitute:
            ri = ri_by_id.get(item.recipe_ingredient_id)
            if ri:
                sub = next(
                    (
                        s
                        for s in ri.substitutes
                        if s.substitute_ingredient_id == item.selected_substitute.substitute_ingredient_id
                    ),
                    None,
                )
                if sub:
                    _add_sources(sub.substitute_ingredient)

    return sources

    
def get_recipe_with_details(db: Session, recipe_id: int) -> Recipe:
    recipe = (
        db.query(Recipe)
        .filter(Recipe.recipe_id == recipe_id, Recipe.is_active == True)
        .options(
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.ingredient)
                    .joinedload(Ingredient.prices),
            joinedload(Recipe.recipe_ingredients)
                .joinedload(RecipeIngredient.substitutes)
                    .joinedload(Substitute.substitute_ingredient)
                        .joinedload(Ingredient.prices),
            joinedload(Recipe.nutrition),
            joinedload(Recipe.video),
        )
        .first()
    )
    if not recipe:
        raise HTTPException(status_code=404, detail="Recipe not found")
    return recipe

def ensure_recipe_safe_for_user(recipe: Recipe, prefs: UserPreferences | None) -> None:
    if prefs is None:
        return

    if prefs.allergy:
        recipe_allergens = {a.value if hasattr(a, "value") else str(a) for a in (recipe.allergy or [])}
        if not recipe.is_allergen_verified or (recipe_allergens & set(prefs.allergy)):
            raise HTTPException(
                status_code=403,
                detail="Recipe conflicts with your allergy preferences.",
            )

    if prefs.dietary_pattern:
        recipe_diets = {d.value if hasattr(d, "value") else str(d) for d in (recipe.dietary_pattern or [])}
        if not set(prefs.dietary_pattern).issubset(recipe_diets):
            raise HTTPException(
                status_code=403,
                detail="Recipe conflicts with your dietary preferences.",
            )

    avoided_ids = set(prefs.avoided_ingredient_ids or [])
    avoided_cats = set(prefs.avoided_categories or [])
    
    if avoided_ids or avoided_cats:
        has_avoided = any(
            ri.ingredient_id in avoided_ids
            or (ri.ingredient.category and ri.ingredient.category.value in avoided_cats)
            for ri in recipe.recipe_ingredients
        )
        if has_avoided:
            raise HTTPException(
                status_code=403,
                detail="Recipe contains an ingredient or category you avoid.",
            )
            
