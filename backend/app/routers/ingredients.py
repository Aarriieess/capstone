from fastapi import APIRouter, Depends, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.dependencies import get_current_user
from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.models.ingredients import Ingredient
from app.models.recipe_ingredients import RecipeIngredient
from app.models.users import User
from app.schemas.ingredients import IngredientResponse, QuickAddResponse

router = APIRouter()


@router.get("/quick-add", response_model=QuickAddResponse)
def get_quick_add_ingredients(
    include_detectable: bool = Query(
        default=False,
        description="Whether to also include common detectable ingredients for manual entry",
    ),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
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


@router.get("", response_model=list[IngredientResponse])
def get_ingredients(
    q: str | None = Query(default=None, description="Optional search term for ingredient name"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> list[Ingredient]:
    query = db.query(Ingredient).filter(Ingredient.is_active.is_(True))

    if q and q.strip():
        search_term = f"%{q.strip()}%"
        query = query.filter(Ingredient.name.ilike(search_term))

    return query.order_by(Ingredient.name.asc()).limit(50).all()
