from datetime import date
from decimal import Decimal
from app.models.enums import PriceSource, Unit
from app.models.ingredients import Ingredient
from app.models.ingredient_prices import IngredientPrice
from app.models.recipe_ingredients import RecipeIngredient
from app.models.substitutes import Substitute
from app.services.pricing_service import (
    to_base_unit,
    cheapest_cover,
    get_compatible_prices_for_ingredients,
    calculate_ingredient_cost,
    calculate_missing_core_cost,
    calculate_budget_score,
)


def test_to_base_unit():
    assert to_base_unit(500, Unit.G) == (500.0, "GRAMS")
    assert to_base_unit(1.5, Unit.KG) == (1500.0, "GRAMS")
    assert to_base_unit(250, Unit.ML) == (250.0, "MILLILITERS")
    assert to_base_unit(1, Unit.L) == (1000.0, "MILLILITERS")
    assert to_base_unit(3, Unit.PIECE) == (3.0, "PIECE")
    assert to_base_unit(10, None) == (10.0, "UNKNOWN")


def test_cheapest_cover_package_optimizer():
    # Scenario: Need 300ml. Option 1: 200ml @ 25 PHP. Option 2: 1000ml @ 85 PHP.
    packages = [(200.0, 25.0), (1000.0, 85.0)]
    cost, used, excess = cheapest_cover(300.0, packages)

    assert cost == 50.0  # Two 200ml packs (50 PHP) is cheaper than one 1000ml pack (85 PHP)
    assert len(used) == 2
    assert excess == 100.0  # Bought 400ml, needed 300ml -> 100ml excess


def test_cheapest_cover_fractional_need_rounds_up_to_whole_package():
    """Fractional quantities (e.g. 0.5 PIECE when scaling 4->2 servings) must require 1 package, never 0."""
    packages = [(1.0, 12.0)]
    cost, used, excess = cheapest_cover(0.5, packages)

    assert cost == 12.0
    assert len(used) == 1
    assert excess == 0.5


def test_get_compatible_prices_priority_and_dimension():
    # Chicken: has DA_SJDM (1 KG @ 195) and SM_CITY (1 KG @ 230)
    da_price = IngredientPrice(
        ingredient_id=1,
        source=PriceSource.DA_SJDM_PUBLIC_MARKET,
        amount=Decimal("1.0"),
        unit=Unit.KG,
        price=Decimal("195.0"),
        price_date=date(2026, 10, 6),
        is_active=True,
    )
    sm_price = IngredientPrice(
        ingredient_id=1,
        source=PriceSource.SM_CITY_SJDM,
        amount=Decimal("1.0"),
        unit=Unit.KG,
        price=Decimal("230.0"),
        price_date=date(2026, 10, 5),
        is_active=True,
    )

    # 1. Highest priority source wins
    chosen = get_compatible_prices_for_ingredients([da_price, sm_price], "GRAMS")
    assert len(chosen) == 1
    assert chosen[0].source == PriceSource.DA_SJDM_PUBLIC_MARKET

    # 2. Incompatible dimension falls through to next priority source
    # Eggplant: DA is per KG, but recipe needs PIECE. SM has PIECE.
    eggplant_da = IngredientPrice(
        ingredient_id=2,
        source=PriceSource.DA_SJDM_PUBLIC_MARKET,
        amount=Decimal("1.0"),
        unit=Unit.KG,
        price=Decimal("120.0"),
        price_date=date(2026, 10, 6),
        is_active=True,
    )
    eggplant_sm = IngredientPrice(
        ingredient_id=2,
        source=PriceSource.SM_CITY_SJDM,
        amount=Decimal("1.0"),
        unit=Unit.PIECE,
        price=Decimal("18.0"),
        price_date=date(2026, 10, 5),
        is_active=True,
    )

    chosen_eggplant = get_compatible_prices_for_ingredients([eggplant_da, eggplant_sm], "PIECE")
    assert len(chosen_eggplant) == 1
    assert chosen_eggplant[0].source == PriceSource.SM_CITY_SJDM
    assert chosen_eggplant[0].unit == Unit.PIECE


def test_calculate_ingredient_cost():
    soy_price_200 = IngredientPrice(
        ingredient_id=3,
        source=PriceSource.SM_CITY_SJDM,
        amount=Decimal("200.0"),
        unit=Unit.ML,
        price=Decimal("25.0"),
        price_date=date(2026, 10, 5),
        is_active=True,
    )
    soy_price_1000 = IngredientPrice(
        ingredient_id=3,
        source=PriceSource.SM_CITY_SJDM,
        amount=Decimal("1000.0"),
        unit=Unit.ML,
        price=Decimal("85.0"),
        price_date=date(2026, 10, 5),
        is_active=True,
    )

    # 300 ML needed -> 2 x 200ml = 50.0 PHP
    cost = calculate_ingredient_cost([soy_price_200, soy_price_1000], 300.0, Unit.ML)
    assert cost == 50.0

    # Incompatible unit returns None
    incompatible_cost = calculate_ingredient_cost([soy_price_200], 2.0, Unit.PIECE)
    assert incompatible_cost is None

    # Zero needed returns 0.0
    zero_cost = calculate_ingredient_cost([soy_price_200], 0.0, Unit.ML)
    assert zero_cost == 0.0


def test_calculate_missing_core_cost():
    # Setup mock ingredient with prices
    chicken_ing = Ingredient(ingredient_id=1, name="Chicken")
    chicken_ing.prices = [
        IngredientPrice(
            ingredient_id=1,
            source=PriceSource.DA_SJDM_PUBLIC_MARKET,
            amount=Decimal("1.0"),
            unit=Unit.KG,
            price=Decimal("195.0"),
            price_date=date(2026, 10, 6),
            is_active=True,
        )
    ]

    garlic_ing = Ingredient(ingredient_id=2, name="Garlic")
    garlic_ing.prices = [
        IngredientPrice(
            ingredient_id=2,
            source=PriceSource.DA_SJDM_PUBLIC_MARKET,
            amount=Decimal("1.0"),
            unit=Unit.KG,
            price=Decimal("180.0"),
            price_date=date(2026, 10, 6),
            is_active=True,
        )
    ]

    vinegar_ing = Ingredient(ingredient_id=3, name="Vinegar")
    vinegar_ing.prices = [
        IngredientPrice(
            ingredient_id=3,
            source=PriceSource.SM_CITY_SJDM,
            amount=Decimal("200.0"),
            unit=Unit.ML,
            price=Decimal("18.0"),
            price_date=date(2026, 10, 5),
            is_active=True,
        )
    ]

    # Non-core ingredient (Salt)
    salt_ing = Ingredient(ingredient_id=4, name="Salt")
    salt_ing.prices = []

    ri_chicken = RecipeIngredient(
        recipe_id=1,
        ingredient_id=1,
        quantity=Decimal("500.0"),
        unit=Unit.G,
        is_core_ingredient=True,
    )
    ri_chicken.ingredient = chicken_ing
    ri_chicken.substitutes = []

    ri_garlic = RecipeIngredient(
        recipe_id=1,
        ingredient_id=2,
        quantity=Decimal("50.0"),
        unit=Unit.G,
        is_core_ingredient=True,
    )
    ri_garlic.ingredient = garlic_ing
    ri_garlic.substitutes = []

    ri_vinegar = RecipeIngredient(
        recipe_id=1,
        ingredient_id=3,
        quantity=Decimal("60.0"),
        unit=Unit.ML,
        is_core_ingredient=True,
    )
    ri_vinegar.ingredient = vinegar_ing
    # Calamansi (id=10) is a substitute for Vinegar
    ri_vinegar.substitutes = [
        Substitute(
            recipe_ingredient_id=3,
            substitute_ingredient_id=10,
            is_active=True,
        )
    ]

    ri_salt = RecipeIngredient(
        recipe_id=1,
        ingredient_id=4,
        quantity=Decimal("5.0"),
        unit=Unit.G,
        is_core_ingredient=False,  # Non-core!
    )
    ri_salt.ingredient = salt_ing
    ri_salt.substitutes = []

    recipe_ingredients = [ri_chicken, ri_garlic, ri_vinegar, ri_salt]

    # Scenario 1: User has Chicken (1) and Calamansi (10, substitute for Vinegar)
    # Only Garlic (2) is missing core -> 50g garlic costs 180.0 PHP (1 pack of 1kg)
    # Salt (non-core) is missing but must NOT be counted!
    cost = calculate_missing_core_cost(recipe_ingredients, user_available_ingredient_ids={1, 10})
    assert cost == 180.0

    # Scenario 2: User has all core ingredients {1, 2, 3}
    assert calculate_missing_core_cost(recipe_ingredients, user_available_ingredient_ids={1, 2, 3}) == 0.0

    # Scenario 3: Missing core ingredient has no price -> whole cost is None (unavailable)
    ri_garlic.ingredient.prices = []
    assert calculate_missing_core_cost(recipe_ingredients, user_available_ingredient_ids={1}) is None


def test_calculate_budget_score():
    # Within budget
    assert calculate_budget_score(missing_core_cost=100.0, budget=150.0) == 1.0
    assert calculate_budget_score(missing_core_cost=150.0, budget=150.0) == 1.0

    # Over budget by 50 on 100 budget -> decay: 1.0 - (150 - 100)/100 = 0.50
    assert calculate_budget_score(missing_core_cost=150.0, budget=100.0) == 0.50

    # Unavailable cost receives 0.0
    assert calculate_budget_score(missing_core_cost=None, budget=150.0) == 0.0

    # No budget provided receives 0.0
    assert calculate_budget_score(missing_core_cost=100.0, budget=None) == 0.0
    assert calculate_budget_score(missing_core_cost=100.0, budget=0.0) == 0.0
