import math
from app.models.enums import PriceSource, Unit
from app.models.ingredient_prices import IngredientPrice
from app.models.recipe_ingredients import RecipeIngredient

def to_base_unit(
    amount: float, 
    unit: Unit
) -> tuple[float, str]:

    if not unit:
        return (amount, "UNKNOWN")
    elif unit == Unit.G:
        return (amount, "GRAMS")
    elif unit == Unit.KG:
        return (amount * 1000.0, "GRAMS")
    elif unit == Unit.ML:
        return (amount, "MILLILITERS")
    elif unit == Unit.L:
        return (amount * 1000.0, "MILLILITERS")
    elif unit == Unit.PIECE:
        return (amount, "PIECE")
    else:
        return (amount, "UNKNOWN")

def get_compatible_prices_for_ingredients(
    prices: list[IngredientPrice],
    target_dimension: str
) -> list[IngredientPrice]:
    SOURCE_PRIORITY: list[PriceSource] = [
        PriceSource.DA_SJDM_PUBLIC_MARKET,
        PriceSource.DA_REGION_3, 
        PriceSource.SM_CITY_SJDM
    ]

    for source in SOURCE_PRIORITY:
        matches = [
            p for p in prices
            if p.is_active 
            and p.source == source 
            and to_base_unit(float(p.amount), p.unit)[1] == target_dimension
        ]
        if matches:
            return matches

    return []

def cheapest_cover(
    need: float,
    packs: list[tuple[float, float]],
) -> tuple[float, list[tuple[float, float]], float]:
    if need <= 0 or not packs:
        return (0.0, [], 0.0)

    need_units = math.ceil(need)
    max_pack = max(math.ceil(s) for s, _ in packs)
    cap = need_units + max_pack + 1
    INF = float("inf")
    
    best = [INF] * (cap + 1)
    choice = [None] * (cap + 1)
    best[0] = 0
    
    for cur in range(1, cap + 1):
        for size, price in packs:
            step = max(1, math.ceil(size))
            prev = max(0, cur - step)
            if best[prev] + price < best[cur]:
                best[cur] = best[prev] + price
                choice[cur] = (size, price, prev)
                
    target = min(range(need_units, cap + 1), key=lambda c: best[c])
    used, cur = [], target
    while cur > 0:
        size, price, prev = choice[cur]
        used.append((size, price))
        cur = prev
    total_purchased = sum(size for size, _ in used)
    excess = max(0.0, total_purchased - need)
    
    return best[target], used, excess

def calculate_ingredient_cost(
    prices: list[IngredientPrice],
    amount_needed: float,
    unit: Unit
) -> float | None:
    need_base, target_dim = to_base_unit(amount_needed, unit)

    if target_dim == "UNKNOWN" or amount_needed < 0:
        return None

    if amount_needed == 0:
        return 0.0

    compatible = get_compatible_prices_for_ingredients(prices, target_dim)

    if not compatible:
        return None

    packs = [
        (to_base_unit(float(p.amount), p.unit)[0], float(p.price))
        for p in compatible
    ]

    best_cost, _, _ = cheapest_cover(need_base, packs) 
    return round(best_cost, 2)

def calculate_missing_core_cost(
    recipe_ingredients: list[RecipeIngredient],
    user_available_ingredient_ids: set[int]
)-> float | None:
    total_missing_cost = 0.0

    for ri in recipe_ingredients:
        if not ri.is_core_ingredient:
            continue

        if ri.ingredient_id in user_available_ingredient_ids:
            continue

        has_substitute = any(
            sub.is_active and sub.substitute_ingredient_id in user_available_ingredient_ids
            for sub in ri.substitutes
        )
        if has_substitute:
            continue

        if ri.quantity is None or ri.unit is None:
            return None

        cost = calculate_ingredient_cost(
            prices=ri.ingredient.prices,
            amount_needed=float(ri.quantity),
            unit=ri.unit,
        )

        if cost is None:
            return None
    
        total_missing_cost += cost

    return round(total_missing_cost, 2)

def calculate_budget_score(
    missing_core_cost: float | None, 
    budget: float | None
) -> float:

    if budget is None or budget <= 0:
        return 0.0
    elif missing_core_cost is None:
        return 0.0
    elif missing_core_cost <= budget:
        return 1.0
    else: 
        return max(0.0, 1.0 - (missing_core_cost - budget) / budget)
