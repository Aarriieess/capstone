from fastapi import HTTPException
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.models.ingredients import Ingredient
from app.models.recipe_ingredients import RecipeIngredient
from app.schemas.ingredients import QuickAddResponse


def validate_active_ingredient_ids(db: Session, ingredient_ids: list[int]) -> None:
    """Validate that all provided ingredient_ids exist and are active in the catalog."""
    unique_ids = set(ingredient_ids)
    if not unique_ids:
        return

    active_rows = (
        db.query(Ingredient.ingredient_id)
        .filter(
            Ingredient.ingredient_id.in_(unique_ids),
            Ingredient.is_active.is_(True),
        )
        .all()
    )
    found_ids = {row[0] for row in active_rows}
    invalid_ids = sorted(unique_ids - found_ids)
    if invalid_ids:
        raise HTTPException(
            status_code=400,
            detail=f"Unknown or inactive ingredient_ids: {invalid_ids}",
        )


def get_quick_add_ingredients_data(
    db: Session,
    include_detectable: bool = False,
) -> QuickAddResponse:
    # 1. Basics row (Salt, Black Pepper, Cooking Oil, Water)
    basics = (
        db.query(Ingredient)
        .filter(Ingredient.name.in_(["Salt", "Black Pepper", "Cooking Oil", "Water"]))
        .all()
    )

    # 2. Detectable IDs set from ingredient_detection_labels
    detectable_ids = set(
        r[0] for r in db.query(IngredientDetectionLabel.ingredient_id).all()
    )

    # 3. Top non-detectable core ingredients ranked by frequency in curated recipes
    non_detectable_items = (
        db.query(Ingredient)
        .join(RecipeIngredient)
        .filter(
            Ingredient.is_active.is_(True),
            ~Ingredient.ingredient_id.in_(detectable_ids),
            RecipeIngredient.is_core_ingredient.is_(True),
        )
        .group_by(Ingredient.ingredient_id)
        .order_by(func.count(RecipeIngredient.recipe_id).desc())
        .limit(10)
        .all()
    )

    # 4. Common detectable ingredients (used on manual entry path)
    detectable_items = []
    if include_detectable:
        detectable_items = (
            db.query(Ingredient)
            .join(RecipeIngredient)
            .filter(
                Ingredient.is_active.is_(True),
                Ingredient.ingredient_id.in_(detectable_ids),
                RecipeIngredient.is_core_ingredient.is_(True),
            )
            .group_by(Ingredient.ingredient_id)
            .order_by(func.count(RecipeIngredient.recipe_id).desc())
            .limit(10)
            .all()
        )

    return QuickAddResponse(
        basics=basics,
        non_detectable=non_detectable_items,
        detectable=detectable_items,
    )
