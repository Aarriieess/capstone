from collections import Counter
from datetime import datetime, timezone

from fastapi import HTTPException
from sqlalchemy.orm import Session, joinedload

from app.models import MarketListItem, PlanStatus, User, UserRecipePlan
from app.models.enums import Unit
from app.models.ingredient_prices import IngredientPrice
from app.schemas.plans import (
    MarketListItemResponse,
    UserRecipePlanCreateRequest,
    UserRecipePlanResponse,
)
from app.models.recipes import Recipe
from app.services.pricing_service import (
    cheapest_cover,
    get_compatible_prices_for_ingredients,
    to_base_unit,
)
from app.services.recipe_adaptation_service import (
    ensure_recipe_safe_for_user,
    get_recipe_with_details,
)


def _build_package_breakdown(
    prices: list[IngredientPrice],
    amount_needed: float | None,
    unit: Unit | None,
) -> tuple[float | None, str | None, str | None, str | None]:
    if amount_needed is None or unit is None or amount_needed <= 0:
        return None, None, None, None

    need_base, target_dim = to_base_unit(amount_needed, unit)
    if target_dim == "UNKNOWN":
        return None, None, None, None

    compatible = get_compatible_prices_for_ingredients(prices, target_dim)
    if not compatible:
        return None, None, None, None

    pack_labels: dict[tuple[float, float], str] = {}
    packs: list[tuple[float, float]] = []
    for p in compatible:
        base_size, _ = to_base_unit(float(p.amount), p.unit)
        price_val = float(p.price)
        packs.append((base_size, price_val))
        amt_str = f"{float(p.amount):g}"
        unit_str = p.unit.value if hasattr(p.unit, "value") else str(p.unit)
        pack_labels[(base_size, price_val)] = f"{amt_str} {unit_str}"

    best_cost, used, _ = cheapest_cover(need_base, packs)
    counts = Counter(used)
    summary = " + ".join(
        f"{qty} × {pack_labels[pack]}" for pack, qty in counts.items()
    )
    first = compatible[0]
    source_str = first.source.value if hasattr(first.source, "value") else str(first.source)
    date_str = first.price_date.isoformat() if first.price_date else None
    return round(best_cost, 2), summary or None, source_str, date_str


def _to_market_item_response(item: MarketListItem) -> MarketListItemResponse:
    return MarketListItemResponse(
        market_item_id=item.market_item_id,
        plan_id=item.plan_id,
        recipe_id=item.plan.recipe_id,
        recipe_name=item.plan.recipe.name,
        ingredient_id=item.ingredient_id,
        ingredient_name=item.ingredient.name,
        needed_quantity=float(item.needed_quantity) if item.needed_quantity is not None else None,
        needed_unit=item.needed_unit,
        package_summary=item.package_summary,
        price_source=item.price_source,
        price_date=item.price_date,
        estimated_cost=float(item.estimated_cost) if item.estimated_cost is not None else None,
        is_checked=item.is_checked,
    )


def _to_plan_response(plan: UserRecipePlan) -> UserRecipePlanResponse:
    return UserRecipePlanResponse(
        plan_id=plan.plan_id,
        recipe_id=plan.recipe_id,
        recipe_name=plan.recipe.name,
        image_url=plan.recipe.video.thumbnail_url if plan.recipe.video else None,
        status=plan.status,
        desired_servings=plan.desired_servings,
        selected_substitutions={str(k): int(v) for k, v in (plan.selected_substitutions or {}).items()},
        estimated_cost=float(plan.estimated_cost) if plan.estimated_cost is not None else None,
        created_at=plan.created_at,
        completed_at=plan.completed_at,
        market_items=[_to_market_item_response(m) for m in plan.market_items],
    )


def _load_plan_with_details(db: Session, plan_id: int) -> UserRecipePlan:
    return (
        db.query(UserRecipePlan)
        .filter(UserRecipePlan.plan_id == plan_id)
        .options(
            joinedload(UserRecipePlan.recipe).joinedload(Recipe.video),
            joinedload(UserRecipePlan.market_items).joinedload(MarketListItem.ingredient),
        )
        .first()
    )


def create_or_update_plan(
    db: Session,
    current_user: User,
    body: UserRecipePlanCreateRequest,
) -> UserRecipePlanResponse:
    recipe = get_recipe_with_details(db, body.recipe_id)
    ensure_recipe_safe_for_user(recipe, current_user.preferences)

    if body.status == PlanStatus.SAVED:
        existing = (
            db.query(UserRecipePlan)
            .filter(
                UserRecipePlan.user_id == current_user.user_id,
                UserRecipePlan.recipe_id == body.recipe_id,
                UserRecipePlan.status == PlanStatus.SAVED,
            )
            .first()
        )
        if existing:
            return _to_plan_response(_load_plan_with_details(db, existing.plan_id))

    servings = body.desired_servings or recipe.servings
    scale_factor = servings / recipe.servings
    subs_str_map = {str(k): v for k, v in body.selected_substitutions.items()}

    plan = UserRecipePlan(
        user_id=current_user.user_id,
        recipe_id=recipe.recipe_id,
        status=body.status,
        desired_servings=servings,
        selected_substitutions=subs_str_map,
        completed_at=datetime.now(timezone.utc) if body.status == PlanStatus.COMPLETED else None,
    )
    db.add(plan)
    db.flush()

    if body.status == PlanStatus.IN_PROGRESS:
        available_ids = set(body.available_ingredient_ids)
        total_cost: float | None = 0.0
        for ri in recipe.recipe_ingredients:
            if not ri.is_core_ingredient:
                continue
            if ri.ingredient_id in available_ids or ri.recipe_ingredient_id in body.selected_substitutions:
                continue

            scaled_qty = round(float(ri.quantity) * scale_factor, 2) if ri.quantity is not None else None
            cost, pkg_summary, src, price_dt = _build_package_breakdown(
                ri.ingredient.prices, scaled_qty, ri.unit
            )
            if cost is None:
                total_cost = None
            elif total_cost is not None:
                total_cost += cost

            db.add(
                MarketListItem(
                    plan_id=plan.plan_id,
                    user_id=current_user.user_id,
                    ingredient_id=ri.ingredient_id,
                    needed_quantity=scaled_qty,
                    needed_unit=ri.unit.value if ri.unit else None,
                    package_summary=pkg_summary,
                    price_source=src,
                    price_date=price_dt,
                    estimated_cost=cost,
                    is_checked=False,
                )
            )
        plan.estimated_cost = round(total_cost, 2) if total_cost is not None else None

    db.commit()
    return _to_plan_response(_load_plan_with_details(db, plan.plan_id))


def list_plans(
    db: Session,
    current_user: User,
    status: PlanStatus | None = None,
) -> list[UserRecipePlanResponse]:
    query = (
        db.query(UserRecipePlan)
        .filter(UserRecipePlan.user_id == current_user.user_id)
        .options(
            joinedload(UserRecipePlan.recipe).joinedload(Recipe.video),
            joinedload(UserRecipePlan.market_items).joinedload(MarketListItem.ingredient),
        )
    )
    if status is not None:
        query = query.filter(UserRecipePlan.status == status)
    plans = query.order_by(UserRecipePlan.created_at.desc()).all()
    return [_to_plan_response(p) for p in plans]


def complete_plan(db: Session, current_user: User, plan_id: int) -> UserRecipePlanResponse:
    plan = (
        db.query(UserRecipePlan)
        .filter(UserRecipePlan.plan_id == plan_id, UserRecipePlan.user_id == current_user.user_id)
        .first()
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Recipe plan not found")

    plan.status = PlanStatus.COMPLETED
    plan.completed_at = datetime.now(timezone.utc)
    db.commit()
    return _to_plan_response(_load_plan_with_details(db, plan.plan_id))


def delete_plan(db: Session, current_user: User, plan_id: int) -> None:
    plan = (
        db.query(UserRecipePlan)
        .filter(UserRecipePlan.plan_id == plan_id, UserRecipePlan.user_id == current_user.user_id)
        .first()
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Recipe plan not found")
    db.delete(plan)
    db.commit()


def list_market_items(db: Session, current_user: User) -> list[MarketListItemResponse]:
    items = (
        db.query(MarketListItem)
        .join(MarketListItem.plan)
        .filter(
            MarketListItem.user_id == current_user.user_id,
            UserRecipePlan.status == PlanStatus.IN_PROGRESS,
        )
        .options(
            joinedload(MarketListItem.plan).joinedload(UserRecipePlan.recipe),
            joinedload(MarketListItem.ingredient),
        )
        .order_by(MarketListItem.plan_id.desc(), MarketListItem.market_item_id.asc())
        .all()
    )
    return [_to_market_item_response(i) for i in items]


def toggle_market_item(
    db: Session,
    current_user: User,
    item_id: int,
    is_checked: bool,
) -> MarketListItemResponse:
    item = (
        db.query(MarketListItem)
        .filter(MarketListItem.market_item_id == item_id, MarketListItem.user_id == current_user.user_id)
        .options(
            joinedload(MarketListItem.plan).joinedload(UserRecipePlan.recipe),
            joinedload(MarketListItem.ingredient),
        )
        .first()
    )
    if not item:
        raise HTTPException(status_code=404, detail="Market list item not found")
    item.is_checked = is_checked
    db.commit()
    db.refresh(item)
    return _to_market_item_response(item)