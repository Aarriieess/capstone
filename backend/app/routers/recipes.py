from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from app.db.session import get_db
from app.dependencies import get_current_user
from app.models import User
from app.schemas.recipe_detail import RecipeAdaptRequest, RecipeDetailResponse
from app.schemas.recipe_match import RecipeMatchRequest, RecipeMatchResponse
from app.schemas.recipe_catalog import RecipeCatalogResponse
from app.services.ingredients_service import validate_active_ingredient_ids
from app.services.recipe_adaptation_service import (
    adapt_recipe, 
    get_recipe_with_details, 
    ensure_recipe_safe_for_user,
)
from app.services.recipe_matching_service import find_recipe_matches
from app.services.recipe_catalog_service import get_recipe_catalog

router = APIRouter()

@router.post("/match", response_model=RecipeMatchResponse)
def match_recipes(
    body: RecipeMatchRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
) -> RecipeMatchResponse:
    validate_active_ingredient_ids(db, body.ingredient_ids)
    budget = body.budget
    return find_recipe_matches(db, body.ingredient_ids, current_user, budget)

@router.get("/catalog", response_model=RecipeCatalogResponse)
def get_all_recipes(
    q: str | None = Query(default=None),
    meal_type: str | None = Query(default=None),
    category: str | None = Query(default=None),
    difficulty: str | None = Query(default=None),
    nutrition_tag: str | None = Query(default=None),
    max_budget: float | None = Query(default=None, gt=0),
    sort: str = Query(default="default"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> RecipeCatalogResponse:
    return get_recipe_catalog(
        db=db,
        current_user=current_user,
        q=q,
        meal_type=meal_type,
        category=category,
        difficulty=difficulty,
        nutrition_tag=nutrition_tag,
        max_budget=max_budget,
        sort=sort,
    )
    
@router.get("/{recipe_id}", response_model=RecipeDetailResponse)
def get_recipe_details(
    recipe_id: int,
    ingredient_ids: list[int] = Query(default=[]),
    desired_servings: int | None = Query(default=None, gt=0, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> RecipeDetailResponse:
    validate_active_ingredient_ids(db, ingredient_ids)
    recipe = get_recipe_with_details(db, recipe_id)
    ensure_recipe_safe_for_user(recipe, current_user.preferences)

    return adapt_recipe(
        recipe=recipe,
        confirmed_ingredient_ids=ingredient_ids,
        desired_servings=desired_servings,
        substitutions={},
        final=False,
    )

@router.post("/{recipe_id}/adapt", response_model=RecipeDetailResponse)
def adapt_recipe_endpoint(
    recipe_id: int,
    body: RecipeAdaptRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> RecipeDetailResponse:
    validate_active_ingredient_ids(db, body.ingredient_ids)
    recipe = get_recipe_with_details(db, recipe_id)
    ensure_recipe_safe_for_user(recipe, current_user.preferences)
    
    return adapt_recipe(
        recipe=recipe,
        confirmed_ingredient_ids=body.ingredient_ids,
        desired_servings=body.desired_servings,
        substitutions=body.substitutions,
        final=body.final,
    )
