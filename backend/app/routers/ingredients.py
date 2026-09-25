from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.dependencies import get_current_user
from app.models.ingredients import Ingredient
from app.models.users import User
from app.schemas.ingredients import IngredientResponse

router = APIRouter()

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
