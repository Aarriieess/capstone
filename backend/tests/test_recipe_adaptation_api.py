from decimal import Decimal
from unittest.mock import MagicMock
from uuid import uuid4

import pytest
from app.models.enums import AllergenType, Unit
from app.services.recipe_adaptation_service import _calculate_costs, _collect_allergens


def get_auth_headers(client) -> dict[str, str]:
    """Helper to register and login a test user, returning the Bearer token header."""
    unique_email = f"user_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    client.post(
        "/auth/register",
        json={"email": unique_email, "password": password, "display_name": "Test User"},
    )
    from conftest import verify_test_user
    verify_test_user(unique_email)
    login_res = client.post("/auth/login", json={"email": unique_email, "password": password})
    token = login_res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


# ==============================================================================
# Authentication & Error Handling Edge Cases
# ==============================================================================

def test_get_recipe_details_unauthenticated_fails(client):
    """Calling GET /recipes/{id} without access token returns 401."""
    res = client.get("/recipes/1")
    assert res.status_code == 401


def test_adapt_recipe_unauthenticated_fails(client):
    """Calling POST /recipes/{id}/adapt without access token returns 401."""
    res = client.post("/recipes/1/adapt", json={"ingredient_ids": [3]})
    assert res.status_code == 401


def test_get_recipe_details_404_not_found(client):
    """Requesting non-existent recipe ID returns 404 Not Found."""
    headers = get_auth_headers(client)
    res = client.get("/recipes/99999", headers=headers)
    assert res.status_code == 404
    assert res.json()["detail"] == "Recipe not found"


def test_adapt_recipe_404_not_found(client):
    """Adapting non-existent recipe ID returns 404 Not Found."""
    headers = get_auth_headers(client)
    res = client.post("/recipes/99999/adapt", json={"ingredient_ids": [3]}, headers=headers)
    assert res.status_code == 404
    assert res.json()["detail"] == "Recipe not found"


def test_recipe_details_and_adapt_reject_invalid_servings_and_unknown_ingredients(client):
    """Invalid desired_servings (<=0 or >50) returns 422; unknown ingredient_ids returns 400."""
    headers = get_auth_headers(client)

    assert client.get("/recipes/1?desired_servings=0", headers=headers).status_code == 422
    assert client.get("/recipes/1?desired_servings=51", headers=headers).status_code == 422
    assert client.post("/recipes/1/adapt", json={"ingredient_ids": [3], "desired_servings": 0}, headers=headers).status_code == 422
    assert client.post("/recipes/1/adapt", json={"ingredient_ids": [3], "desired_servings": 100}, headers=headers).status_code == 422

    bad_get = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=888888", headers=headers)
    assert bad_get.status_code == 400
    assert "888888" in bad_get.json()["detail"]

    bad_adapt = client.post("/recipes/1/adapt", json={"ingredient_ids": [3, 888888]}, headers=headers)
    assert bad_adapt.status_code == 400
    assert "888888" in bad_adapt.json()["detail"]


# ==============================================================================
# GET /recipes/{id} - Preview Endpoint
# ==============================================================================

def test_get_recipe_details_preview_defaults(client):
    """Preview mode returns ingredient categories, costs, and None for instructions and video."""
    headers = get_auth_headers(client)

    # Recipe 1 is Adobong Manok (4 servings)
    # Core: Chicken (3), Garlic (9), Soy Sauce (20), Vinegar (21)
    # User provides Chicken (3) and Garlic (9)
    res = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=9", headers=headers)
    assert res.status_code == 200
    data = res.json()

    assert data["recipe_id"] == 1
    assert data["name"] == "Adobong Manok"
    assert data["base_servings"] == 4
    assert data["desired_servings"] == 4

    # Preview mode: instructions and video must be None
    assert data["instructions"] is None
    assert data["video"] is None

    # Available ingredients (Chicken & Garlic)
    avail_names = [item["name"] for item in data["available_ingredients"]]
    assert "Chicken" in avail_names
    assert "Garlic" in avail_names
    for item in data["available_ingredients"]:
        assert item["status"] == "AVAILABLE"
        assert item["is_core_ingredient"] is True

    # Missing core ingredients (Soy Sauce & Vinegar)
    missing_core_names = [item["name"] for item in data["missing_core_ingredients"]]
    assert "Soy Sauce" in missing_core_names
    assert "Vinegar" in missing_core_names
    for item in data["missing_core_ingredients"]:
        assert item["status"] == "MISSING"
        assert item["is_core_ingredient"] is True

    # Missing optional ingredients (Onion, Cooking Oil, etc.)
    missing_opt_names = [item["name"] for item in data["missing_optional_ingredients"]]
    assert "Onion" in missing_opt_names
    for item in data["missing_optional_ingredients"]:
        assert item["is_core_ingredient"] is False

    # Check allergens inherited from ingredients (Soy Sauce has SOY and WHEAT)
    assert "SOY" in data["allergens"]
    assert "WHEAT" in data["allergens"]

    # Costs: missing_cost > 0 for missing core, total_dish_cost > missing_cost
    assert data["missing_cost"] is not None
    assert data["total_dish_cost"] is not None
    assert data["missing_cost"] > 0
    assert data["total_dish_cost"] > data["missing_cost"]


def test_preview_defaults_missing_ingredient_to_buy_even_when_substitute_in_pantry(client):
    """Spec C9: Preview defaults each missing ingredient to Buy (status=MISSING) while offering available substitutes."""
    headers = get_auth_headers(client)

    # User has Chicken(3), Garlic(9), Soy Sauce(20), and Calamansi(22, substitute for Vinegar 21)
    res = client.get(
        "/recipes/1?ingredient_ids=3&ingredient_ids=9&ingredient_ids=20&ingredient_ids=22",
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()

    # Vinegar must start in missing_core_ingredients with status="MISSING" (Buy by default)
    missing_vinegar = next(
        (i for i in data["missing_core_ingredients"] if i["name"] == "Vinegar"),
        None,
    )
    assert missing_vinegar is not None
    assert missing_vinegar["status"] == "MISSING"
    assert missing_vinegar["selected_substitute"] is None
    assert len(missing_vinegar["possible_substitutes"]) == 1
    assert missing_vinegar["possible_substitutes"][0]["substitute_ingredient_id"] == 22
    assert missing_vinegar["possible_substitutes"][0]["name"] == "Calamansi"


def test_possible_substitutes_excludes_items_not_in_user_pantry(client):
    """Spec Rule 4: Substitutes count only if the substitute is in the user's confirmed list."""
    headers = get_auth_headers(client)

    # User has Chicken(3) and Garlic(9), but NOT Calamansi(22)
    res = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=9", headers=headers)
    assert res.status_code == 200
    data = res.json()

    missing_vinegar = next(
        (i for i in data["missing_core_ingredients"] if i["name"] == "Vinegar"),
        None,
    )
    assert missing_vinegar is not None
    assert missing_vinegar["possible_substitutes"] == []


# ==============================================================================
# POST /recipes/{id}/adapt - Scaling & Substitution
# ==============================================================================

def test_adapt_recipe_servings_scaling(client):
    """Scaling servings from 4 to 2 halves ingredient quantities, but keeps nutrition per-serving."""
    headers = get_auth_headers(client)

    # 1. Base preview (4 servings)
    res_base = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=9", headers=headers)
    assert res_base.status_code == 200
    base_data = res_base.json()

    # 2. Scaled adapt (2 servings)
    res_scaled = client.post(
        "/recipes/1/adapt",
        json={"ingredient_ids": [3, 9], "desired_servings": 2, "final": False},
        headers=headers,
    )
    assert res_scaled.status_code == 200
    scaled_data = res_scaled.json()

    assert scaled_data["base_servings"] == 4
    assert scaled_data["desired_servings"] == 2

    # Verify ingredient quantities scaled by 0.5
    chicken_base = next(i for i in base_data["available_ingredients"] if i["name"] == "Chicken")
    chicken_scaled = next(i for i in scaled_data["available_ingredients"] if i["name"] == "Chicken")
    assert chicken_scaled["quantity"] == round(chicken_base["quantity"] * 0.5, 2)

    garlic_base = next(i for i in base_data["available_ingredients"] if i["name"] == "Garlic")
    garlic_scaled = next(i for i in scaled_data["available_ingredients"] if i["name"] == "Garlic")
    assert garlic_scaled["quantity"] == round(garlic_base["quantity"] * 0.5, 2)

    # CRITICAL EDGE CASE: Nutrition values are per-serving and MUST NOT scale
    assert scaled_data["calories"] == base_data["calories"]
    assert scaled_data["protein_g"] == base_data["protein_g"]
    assert scaled_data["fat_g"] == base_data["fat_g"]
    assert scaled_data["carbohydrates_g"] == base_data["carbohydrates_g"]


def test_adapt_recipe_servings_scaling_doubled(client):
    """Scaling servings from 4 to 8 doubles ingredient quantities."""
    headers = get_auth_headers(client)

    res = client.post(
        "/recipes/1/adapt",
        json={"ingredient_ids": [3], "desired_servings": 8, "final": False},
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()

    # Base Chicken is 1.00 KG -> 8 servings should be 2.00 KG
    chicken = next(i for i in data["available_ingredients"] if i["name"] == "Chicken")
    assert chicken["quantity"] == 2.00


def test_adapt_recipe_user_substitution(client):
    """User selects Calamansi (22) to substitute Vinegar (recipe_ingredient_id 4)."""
    headers = get_auth_headers(client)

    # User has Chicken(3), Garlic(9), Soy Sauce(20), and Calamansi(22)
    # RecipeIngredient 4 is Vinegar
    res = client.post(
        "/recipes/1/adapt",
        json={
            "ingredient_ids": [3, 9, 20, 22],
            "substitutions": {4: 22},
            "final": False,
        },
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()

    # Vinegar should be in available_ingredients with status SUBSTITUTED
    vinegar = next(i for i in data["available_ingredients"] if i["name"] == "Vinegar")
    assert vinegar["status"] == "SUBSTITUTED"
    assert vinegar["selected_substitute"] is not None
    assert vinegar["selected_substitute"]["substitute_ingredient_id"] == 22
    assert vinegar["selected_substitute"]["name"] == "Calamansi"
    assert vinegar["selected_substitute"]["quantity"] == 8.0  # Base substitute quantity

    # Because user has Chicken, Garlic, Soy Sauce, and Calamansi, NO core ingredients are missing
    assert len(data["missing_core_ingredients"]) == 0
    assert data["missing_cost"] == 0.0


def test_adapt_recipe_rejects_unavailable_or_unsupported_substitution(client):
    """Substituting with an ingredient not in user's pantry or not a valid substitute returns 400."""
    headers = get_auth_headers(client)

    # 1. Calamansi (22) is valid for Vinegar (ri=4), but user does NOT have 22 in ingredient_ids
    res_unavail = client.post(
        "/recipes/1/adapt",
        json={
            "ingredient_ids": [3, 9, 20],
            "substitutions": {4: 22},
            "final": False,
        },
        headers=headers,
    )
    assert res_unavail.status_code == 400

    # 2. Chicken (ri=1) is dish-defining and has no substitutes; trying to substitute it returns 400
    res_invalid = client.post(
        "/recipes/1/adapt",
        json={
            "ingredient_ids": [3, 4, 9, 20],
            "substitutions": {1: 4},
            "final": False,
        },
        headers=headers,
    )
    assert res_invalid.status_code == 400


def test_adapt_recipe_missing_only_non_core_cost_is_zero(client):
    """Missing non-core ingredients are displayed but excluded from missing_cost (must be 0.0)."""
    headers = get_auth_headers(client)

    # User provides all 4 core ingredients: Chicken(3), Garlic(9), Soy Sauce(20), Vinegar(21)
    res = client.get(
        "/recipes/1?ingredient_ids=3&ingredient_ids=9&ingredient_ids=20&ingredient_ids=21",
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()

    assert len(data["missing_core_ingredients"]) == 0
    assert len(data["missing_optional_ingredients"]) > 0  # Onion, Cooking Oil, etc.

    # Non-core exclusion rule: missing_cost must be 0.0
    assert data["missing_cost"] == 0.0


# ==============================================================================
# "Let's Cook" State (final = True)
# ==============================================================================

def test_adapt_recipe_final_lets_cook(client):
    """When final=True, instructions and video are populated."""
    headers = get_auth_headers(client)

    res = client.post(
        "/recipes/1/adapt",
        json={"ingredient_ids": [3, 9, 20, 21], "final": True},
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()

    assert data["instructions"] is not None
    assert isinstance(data["instructions"], list)
    assert len(data["instructions"]) > 0

    assert data["video"] is not None
    assert data["video"]["youtube_video_id"] is not None
    assert data["video"]["video_url"] is not None


# ==============================================================================
# Unit Edge Cases: Costing & Dynamic Allergen Inheritance
# ==============================================================================

def test_unpriced_core_ingredient_yields_none_cost():
    """If a core ingredient cannot be priced, total_dish_cost and missing_cost must be None."""
    from app.schemas.recipe_detail import AdaptedIngredientItem

    # Mock a recipe ingredient with no prices
    mock_ri = MagicMock()
    mock_ri.recipe_ingredient_id = 101
    mock_ri.is_core_ingredient = True
    mock_ri.quantity = Decimal("1.0")
    mock_ri.unit = Unit.KG
    mock_ri.ingredient.prices = []  # No price in DB!

    missing_item = AdaptedIngredientItem(
        recipe_ingredient_id=101,
        ingredient_id=50,
        name="Unpriced Core Item",
        quantity=1.0,
        unit="KG",
        is_core_ingredient=True,
        status="MISSING",
        selected_substitute=None,
        possible_substitutes=[],
    )

    # Missing core item with no price -> missing_cost and total_dish_cost should both be None
    missing_cost, total_dish_cost = _calculate_costs(
        recipe_ingredients=[mock_ri],
        missing_items=[missing_item],
        subs_map={},
        scale_factor=1.0,
    )

    assert missing_cost is None
    assert total_dish_cost is None


def test_dynamic_allergen_inheritance_from_substitute():
    """When a substitute ingredient introduces an allergen, it is added to recipe allergens."""
    from app.schemas.recipe_detail import AdaptedIngredientItem, SubstituteOption

    mock_recipe = MagicMock()
    mock_recipe.allergy = [AllergenType.SOY]

    # Create mock substitute ingredient with PEANUT allergen
    mock_sub = MagicMock()
    mock_sub.substitute_ingredient_id = 99
    mock_sub.substitute_ingredient.allergy = [AllergenType.PEANUT]

    mock_ri = MagicMock()
    mock_ri.recipe_ingredient_id = 101
    mock_ri.substitutes = [mock_sub]
    mock_recipe.recipe_ingredients = [mock_ri]

    sub_option = SubstituteOption(
        substitute_ingredient_id=99,
        name="Peanut Butter",
        quantity=2.0,
        unit="TBSP",
    )
    substituted_item = AdaptedIngredientItem(
        recipe_ingredient_id=101,
        ingredient_id=50,
        name="Tahini",
        quantity=2.0,
        unit="TBSP",
        is_core_ingredient=True,
        status="SUBSTITUTED",
        selected_substitute=sub_option,
        possible_substitutes=[],
    )

    allergens = _collect_allergens(recipe=mock_recipe, available_ingredients=[substituted_item])

    assert "SOY" in allergens
    assert "PEANUT" in allergens


def test_get_recipe_detail_returns_403_on_allergen_conflict(client):
    """GET /recipes/{id} must return 403 when the recipe conflicts with user's allergen preferences."""
    headers = get_auth_headers(client)
    client.put("/me/preferences", json={"allergy": ["SOY"]}, headers=headers)

    res = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=9", headers=headers)
    assert res.status_code == 403


def test_adapt_recipe_returns_403_on_avoided_ingredient_conflict(client):
    """POST /recipes/{id}/adapt must return 403 when the recipe contains a user-avoided ingredient."""
    headers = get_auth_headers(client)
    client.put("/me/preferences", json={"avoided_ingredient_ids": [3]}, headers=headers)

    res = client.post(
        "/recipes/1/adapt",
        json={"ingredient_ids": [3, 9], "final": False},
        headers=headers,
    )
    assert res.status_code == 403


def test_recipe_detail_includes_allergen_sources_and_verification(client):
    """GET /recipes/{id} returns allergen_sources attribution and is_allergen_verified."""
    headers = get_auth_headers(client)
    res = client.get("/recipes/1?ingredient_ids=3&ingredient_ids=9&ingredient_ids=20&ingredient_ids=21", headers=headers)
    assert res.status_code == 200
    data = res.json()

    assert data["is_allergen_verified"] is True
    assert "SOY" in data["allergens"]
    assert "WHEAT" in data["allergens"]
    assert "SOY" in data["allergen_sources"]
    assert "WHEAT" in data["allergen_sources"]
    assert any("Soy Sauce" in s for s in data["allergen_sources"]["SOY"])
    assert any("Soy Sauce" in s for s in data["allergen_sources"]["WHEAT"])


def test_collect_allergen_sources_includes_substitute():
    """Substituted ingredients introducing an allergen must also appear in allergen_sources."""
    from app.schemas.recipe_detail import AdaptedIngredientItem, SubstituteOption
    from app.services.recipe_adaptation_service import _collect_allergen_sources

    mock_ri = MagicMock()
    mock_ri.recipe_ingredient_id = 101
    mock_ri.ingredient.name = "Tahini"
    mock_ri.ingredient.allergen_source_note = None
    mock_ri.ingredient.allergy = []

    mock_sub = MagicMock()
    mock_sub.substitute_ingredient_id = 99
    mock_sub.substitute_ingredient.name = "Peanut Butter"
    mock_sub.substitute_ingredient.allergen_source_note = "Roasted peanuts"
    mock_sub.substitute_ingredient.allergy = [AllergenType.PEANUT]
    mock_ri.substitutes = [mock_sub]

    mock_recipe = MagicMock()
    mock_recipe.recipe_ingredients = [mock_ri]

    substituted_item = AdaptedIngredientItem(
        recipe_ingredient_id=101,
        ingredient_id=50,
        name="Tahini",
        quantity=2.0,
        unit="TBSP",
        is_core_ingredient=True,
        status="SUBSTITUTED",
        selected_substitute=SubstituteOption(
            substitute_ingredient_id=99,
            name="Peanut Butter",
            quantity=2.0,
            unit="TBSP",
        ),
        possible_substitutes=[],
    )

    sources = _collect_allergen_sources(mock_recipe, [substituted_item])
    assert sources == {"PEANUT": ["Peanut Butter (Roasted peanuts)"]}
