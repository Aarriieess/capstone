from app.services.recipe_matching_service import find_recipe_matches
from app.schemas.recipe_match import RecipeMatchResponse, RecipeMatchRequest
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.dependencies import get_current_user
from app.models.users import User

router = APIRouter()

@router.post("/match", response_model=RecipeMatchResponse)
def match_recipes(
    body: RecipeMatchRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
) -> RecipeMatchResponse:
    budget = body.budget
    return find_recipe_matches(db, body.ingredient_ids, current_user, budget)
