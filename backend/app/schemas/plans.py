from pydantic import BaseModel, Field
from datetime import datetime
from app.models.enums import PlanStatus

class MarketListItemResponse(BaseModel):
    market_item_id: int
    plan_id: int
    recipe_id: int
    recipe_name: str
    ingredient_id: int
    ingredient_name: str
    needed_quantity: float | None = None
    needed_unit: str | None = None
    package_summary: str | None = None
    price_source: str | None = None
    price_date: str | None = None
    estimated_cost: float | None = None
    is_checked: bool = False

class UserRecipePlanCreateRequest(BaseModel):
    recipe_id: int
    status: PlanStatus = PlanStatus.SAVED
    desired_servings: int | None = Field(default=None, gt=0, le=50)
    selected_substitutions: dict[int, int] = {}
    available_ingredient_ids: list[int] = []

class UserRecipePlanResponse(BaseModel):
    plan_id: int
    recipe_id: int
    recipe_name: str
    image_url: str | None = None
    status: PlanStatus
    desired_servings: int
    selected_substitutions: dict[str, int] = {}
    estimated_cost: float | None = None
    created_at: datetime
    completed_at: datetime | None = None
    market_items: list[MarketListItemResponse] = []

class MarketListItemToggleRequest(BaseModel):
    is_checked: bool