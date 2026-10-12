"""Tests proving C5 queries work as specified (Task D5).

Validates:
1. Hard filter query with PostgreSQL array overlap (allergen) and contains (dietary pattern).
2. Completeness calculation for core ingredients, including valid substitutes.
3. Quick-add query for non-scannable ingredients ranked by usage.
"""

import pytest
from sqlalchemy import desc, func, not_, select
from sqlalchemy.orm import Session

from app.db.session import SessionLocal
from app.models.enums import AllergenType, DietaryPattern
from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.models.ingredients import Ingredient
from app.models.recipe_ingredients import RecipeIngredient
from app.models.recipes import Recipe
from app.models.substitutes import Substitute


@pytest.fixture
def db():
    session = SessionLocal()
    try:
        yield session
    finally:
        session.close()


def test_hard_filter_allergen_overlap(db: Session):
    """Hard filter: Recipes containing any allergen the user avoids must be completely excluded."""
    # User avoids PEANUT
    query = select(Recipe).where(not_(Recipe.allergy.overlap([AllergenType.PEANUT])))
    safe_recipes = db.execute(query).scalars().all()
    safe_names = {r.name for r in safe_recipes}

    # Beef Kare-Kare has Peanut allergen; must NOT be present
    assert "Beef Kare-Kare" not in safe_names
    # Adobong Manok does not have Peanut allergen; must be present
    assert "Adobong Manok" in safe_names

    # User avoids SHELLFISH
    query_shellfish = select(Recipe).where(not_(Recipe.allergy.overlap([AllergenType.SHELLFISH])))
    safe_shellfish = db.execute(query_shellfish).scalars().all()
    shellfish_safe_names = {r.name for r in safe_shellfish}

    # Sinigang na Hipon (shrimp) and Beef Kare-Kare (bagoong) must be excluded
    assert "Sinigang na Hipon" not in shellfish_safe_names
    assert "Beef Kare-Kare" not in shellfish_safe_names
    assert "Adobong Manok" in shellfish_safe_names


def test_hard_filter_dietary_pattern(db: Session):
    """Hard filter: Recipes must satisfy all dietary patterns requested by the user."""
    # User is VEGETARIAN
    query_veg = select(Recipe).where(Recipe.dietary_pattern.contains([DietaryPattern.VEGETARIAN]))
    veg_recipes = db.execute(query_veg).scalars().all()
    veg_names = {r.name for r in veg_recipes}

    # Adobong Kangkong and Tortang Talong are vegetarian
    assert "Adobong Kangkong" in veg_names
    assert "Tortang Talong" in veg_names
    # Meat dishes must NOT be in vegetarian results
    assert "Adobong Manok" not in veg_names
    assert "Adobong Baboy" not in veg_names
    assert "Beef Kare-Kare" not in veg_names

    # User is HALAL
    query_halal = select(Recipe).where(Recipe.dietary_pattern.contains([DietaryPattern.HALAL]))
    halal_recipes = db.execute(query_halal).scalars().all()
    halal_names = {r.name for r in halal_recipes}

    # Pork dishes must NOT be in halal results
    assert "Adobong Baboy" not in halal_names
    # Chicken and vegetable dishes are halal
    assert "Adobong Manok" in halal_names
    assert "Adobong Kangkong" in halal_names


def test_completeness_calculation_with_substitutes(db: Session):
    """Completeness formula: (available core + substituted core) / total core ingredients."""
    # Fetch Adobong Manok
    recipe = db.execute(select(Recipe).filter_by(name="Adobong Manok")).scalar_one()

    # Core ingredients for Adobong Manok: Chicken, Garlic, Soy Sauce, Vinegar (total 4)
    core_items = [
        ri for ri in recipe.recipe_ingredients if ri.is_core_ingredient
    ]
    total_core = len(core_items)
    assert total_core == 4

    # Case A: User has Chicken and Garlic only -> 2 / 4 = 0.50
    user_ingredient_ids = {ri.ingredient_id for ri in core_items if ri.ingredient.name in ("Chicken", "Garlic")}
    available_core = sum(1 for ri in core_items if ri.ingredient_id in user_ingredient_ids)
    assert available_core == 2
    completeness_a = available_core / total_core
    assert completeness_a == 0.50

    # Case B: User has Chicken, Garlic, Soy Sauce, AND Calamansi (substitute for Vinegar)
    calamansi = db.execute(select(Ingredient).filter_by(name="Calamansi")).scalar_one()
    user_ingredient_ids_b = user_ingredient_ids | {
        ri.ingredient_id for ri in core_items if ri.ingredient.name == "Soy Sauce"
    } | {calamansi.ingredient_id}

    available_core_b = 0
    substituted_core_b = 0

    for ri in core_items:
        if ri.ingredient_id in user_ingredient_ids_b:
            available_core_b += 1
        else:
            # Check if any active substitute is in user's ingredients
            has_sub = any(
                sub.substitute_ingredient_id in user_ingredient_ids_b and sub.is_active
                for sub in ri.substitutes
            )
            if has_sub:
                substituted_core_b += 1

    assert available_core_b == 3  # Chicken, Garlic, Soy Sauce
    assert substituted_core_b == 1  # Calamansi for Vinegar
    completeness_b = (available_core_b + substituted_core_b) / total_core
    assert completeness_b == 1.0  # 100% complete with substitute!


def test_quick_add_non_scannable_ingredients(db: Session):
    """Quick-add query: Ingredients without a detection label ranked by core usage."""
    # Non-scannable ingredients = ingredients NOT in ingredient_detection_labels
    query = (
        select(
            Ingredient.name,
            func.count(RecipeIngredient.recipe_ingredient_id).label("usage_count"),
        )
        .outerjoin(IngredientDetectionLabel, Ingredient.ingredient_id == IngredientDetectionLabel.ingredient_id)
        .join(RecipeIngredient, Ingredient.ingredient_id == RecipeIngredient.ingredient_id)
        .where(
            IngredientDetectionLabel.detection_label_id.is_(None),  # not scannable
            RecipeIngredient.is_core_ingredient.is_(True),
        )
        .group_by(Ingredient.name)
        .order_by(desc("usage_count"))
    )

    results = db.execute(query).all()
    assert len(results) > 0

    # Top non-scannable core ingredients should include pantry essentials like Soy Sauce and Vinegar
    names_ranked = [r[0] for r in results]
    assert "Soy Sauce" in names_ranked
    assert "Vinegar" in names_ranked
