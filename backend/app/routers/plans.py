from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.dependencies import get_current_user
from app.models import User, PlanStatus
from app.schemas.plans import (
    UserRecipePlanResponse, 
    UserRecipePlanCreateRequest, 
    MarketListItemResponse, 
    MarketListItemToggleRequest
) 
from app.services.plan_service import (
    list_plans, 
    create_or_update_plan, 
    complete_plan, 
    delete_plan, 
    list_market_items, 
    toggle_market_item
)

router = APIRouter()

@router.get("/me/plans", response_model=list[UserRecipePlanResponse])
def get_plans(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    status: PlanStatus | None = Query(default=None)
): 
    return list_plans(db, current_user,status)

@router.post("/me/plans", response_model=UserRecipePlanResponse, status_code=201)
def create_plans(
    body: UserRecipePlanCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> UserRecipePlanResponse: 

    return create_or_update_plan(db, current_user, body)

@router.post("/me/plans/{plan_id}/complete", response_model=UserRecipePlanResponse)
def mark_plan_complete(
    plan_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> UserRecipePlanResponse:
    return complete_plan(db, current_user, plan_id)

@router.delete("/me/plans/{plan_id}", status_code=204)
def remove_plan(
    plan_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return delete_plan(db, current_user, plan_id)

@router.get("/me/market-list", response_model=list[MarketListItemResponse])
def get_market_items(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    return list_market_items(db, current_user)


@router.patch("/me/market-list/{item_id}", response_model=MarketListItemResponse)
def update_market_item_check(
    item_id: int,
    body: MarketListItemToggleRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> MarketListItemResponse:
    return toggle_market_item(db, current_user, item_id, body.is_checked)