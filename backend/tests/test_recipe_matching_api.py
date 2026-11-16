from uuid import uuid4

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


def test_match_recipes_unauthenticated_fails(client):
    """Calling /recipes/match without an access token must return 401 Unauthorized."""
    response = client.post("/recipes/match", json={"ingredient_ids": [5, 8]})
    assert response.status_code == 401


def test_match_recipes_empty_ingredients(client):
    """Calling /recipes/match with empty ingredient_ids returns 200 with 0 matches."""
    headers = get_auth_headers(client)
    response = client.post("/recipes/match", json={"ingredient_ids": []}, headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert data["total_matches"] == 0
    assert data["recipes"] == []


def test_match_recipes_unknown_ingredient_id_rejected(client):
    """Spec §3.9: Server validates every ingredient ID and rejects unknown or inactive ones."""
    headers = get_auth_headers(client)
    response = client.post("/recipes/match", json={"ingredient_ids": [3, 999999]}, headers=headers)
    assert response.status_code == 400
    assert "999999" in response.json()["detail"]


def test_match_recipes_negative_budget_rejected(client):
    """Negative budget must be rejected with 422 Unprocessable Entity."""
    headers = get_auth_headers(client)
    response = client.post("/recipes/match", json={"ingredient_ids": [3], "budget": -50.0}, headers=headers)
    assert response.status_code == 422


def test_match_recipes_zero_budget_rejected(client):
    """Spec §3.7: Zero budget must be rejected with 422 Unprocessable Entity (budget must be gt=0)."""
    headers = get_auth_headers(client)
    # Test float zero
    res_float = client.post("/recipes/match", json={"ingredient_ids": [3], "budget": 0.0}, headers=headers)
    assert res_float.status_code == 422

    # Test int zero
    res_int = client.post("/recipes/match", json={"ingredient_ids": [3], "budget": 0}, headers=headers)
    assert res_int.status_code == 422


def test_match_recipes_non_numeric_budget_rejected(client):
    """Non-numeric string budget must be rejected with 422 Unprocessable Entity."""
    headers = get_auth_headers(client)
    response = client.post("/recipes/match", json={"ingredient_ids": [3], "budget": "invalid_string"}, headers=headers)
    assert response.status_code == 422


def test_match_recipes_positive_budget_accepted(client):
    """Spec §3.7: Positive budget is accepted and budget_score is computed for candidates."""
    headers = get_auth_headers(client)
    response = client.post("/recipes/match", json={"ingredient_ids": [3, 9], "budget": 250.0}, headers=headers)
    assert response.status_code == 200
    data = response.json()
    assert data["total_matches"] > 0
    # Every returned recipe should include a calculated budget_score (float between 0.0 and 1.0)
    for recipe in data["recipes"]:
        assert recipe["budget_score"] is not None
        assert 0.0 <= recipe["budget_score"] <= 1.0


def test_match_recipes_partial_and_missing_detection(client):
    """Providing Chicken (5) and Garlic (8) should match Chicken Adobo and detect missing ingredients."""
    headers = get_auth_headers(client)
    # 3 = Chicken Breast (from User Profile)
    # 9 = Garlic (from User Profile)
    response = client.post("/recipes/match", json={"ingredient_ids": [3, 9]}, headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert data["total_matches"] > 0

    # Find Chicken Adobo in results
    adobo = next((r for r in data["recipes"] if "Adobo" in r["name"]), None)
    assert adobo is not None, "Chicken Adobo should be among matched recipes"

    # Verify matched ingredients contain Chicken & Garlic
    matched_names = [item["name"].lower() for item in adobo["matched_ingredients"]]
    assert any("chicken" in name for name in matched_names)
    assert any("garlic" in name for name in matched_names)

    # Verify missing ingredients contain Soy Sauce & Vinegar
    missing_names = [item["name"].lower() for item in adobo["missing_ingredients"]]
    assert any("soy sauce" in name for name in missing_names)
    assert any("vinegar" in name for name in missing_names)

    # Verify match_percentage is calculated as (matched_required / total_required * 100)
    assert adobo["completeness"] == 0.50
    assert adobo["total_core_count"] == 4
    assert adobo["matched_core_count"] == 2

    assert all(item["status"] == "AVAILABLE" for item in adobo["matched_ingredients"])
    assert all(item["status"] == "MISSING" for item in adobo["missing_ingredients"])


def test_optional_ingredient_does_not_penalize_completeness(client):
    """Optional ingredients should not reduce recipe completeness percentage."""
    headers = get_auth_headers(client)
    # 3 = Chicken, 9 = Garlic, 20 = Soy Sauce, 21 = Vinegar (all 4 are core for Adobong Manok)
    # 10 = Onion (optional / non-core for Adobong Manok)

    res_without_optional = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9, 20, 21]},
        headers=headers,
    )
    assert res_without_optional.status_code == 200
    adobo_without = next(
        (r for r in res_without_optional.json()["recipes"] if "Adobo" in r["name"]),
        None,
    )
    assert adobo_without is not None

    res_with_optional = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9, 20, 21, 10]},
        headers=headers,
    )
    assert res_with_optional.status_code == 200
    adobo_with = next(
        (r for r in res_with_optional.json()["recipes"] if "Adobo" in r["name"]),
        None,
    )
    assert adobo_with is not None

    # Completeness must not decrease when optional ingredients are not supplied
    assert adobo_without["completeness"] == adobo_with["completeness"] == 1.0

    # But optional ingredient should be listed in matched_ingredients when provided
    matched_names_with = [i["name"] for i in adobo_with["matched_ingredients"]]
    assert "Onion" in matched_names_with

    onion_item = next(i for i in adobo_with["matched_ingredients"] if i["name"] == "Onion")
    assert onion_item["is_core_ingredient"] is False
    assert onion_item["status"] == "AVAILABLE"

def test_substitute_ingredient_counts_towards_completeness(client):
    headers = get_auth_headers(client)

    response = client.post("/recipes/match", json={"ingredient_ids": [3, 9, 20, 22]}, headers=headers)
    assert response.status_code == 200

    data = response.json()
    adobo = next((r for r in data["recipes"] if "Adobo" in r["name"]), None)
    assert adobo is not None

    assert adobo["completeness"] == 1.0
    assert adobo["matched_core_count"] == 4

    vinegar = next(i for i in adobo["matched_ingredients"] if i["name"] == "Vinegar")
    assert vinegar["status"] == "SUBSTITUTED"
    assert vinegar["substitute_ingredient"] is not None
    assert vinegar["substitute_ingredient"]["substitute_ingredient_id"] == 22
    assert vinegar["substitute_ingredient"]["substitute_name"] == "Calamansi"
    assert "1 substituted" in adobo["explanation"]


def test_match_recipes_with_budget(client):
    """Providing a budget calculates budget_score, missing_core_cost, and uses 75/25 weighting."""
    headers = get_auth_headers(client)
    # 3 = Chicken, 9 = Garlic (missing Soy Sauce 20, Vinegar 21)
    response = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9], "budget": 200.0},
        headers=headers,
    )
    assert response.status_code == 200
    data = response.json()
    adobo = next((r for r in data["recipes"] if "Adobo" in r["name"]), None)
    assert adobo is not None

    assert adobo["missing_core_cost"] is not None
    assert adobo["budget_score"] is not None
    assert adobo["budget_score"] > 0.0

    # Budget-only formula: 0.75 * completeness + 0.25 * budget_score
    expected_score = round(0.75 * adobo["completeness"] + 0.25 * adobo["budget_score"], 4)
    assert adobo["score"] == expected_score
    assert "budget" in adobo["explanation"].lower() or "₱" in adobo["explanation"]


def test_match_recipes_with_nutrition_goal(client):
    """User with a nutrition goal receives nutrition_score, tags, and 70/30 weighting."""
    headers = get_auth_headers(client)

    # Set user preference to HIGH_PROTEIN
    client.put("/me/preferences", json={"nutrition_goal": "HIGH_PROTEIN"}, headers=headers)

    response = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9, 20, 21]},
        headers=headers,
    )
    assert response.status_code == 200
    data = response.json()
    adobo = next((r for r in data["recipes"] if "Adobo" in r["name"]), None)
    assert adobo is not None

    assert adobo["nutrition_score"] is not None
    assert isinstance(adobo["nutrition_tags"], list)
    assert "High Protein" in adobo["nutrition_tags"]

    # Goal-only formula: 0.70 * completeness + 0.30 * nutrition_score
    expected_score = round(0.70 * adobo["completeness"] + 0.30 * adobo["nutrition_score"], 4)
    assert adobo["score"] == expected_score
    assert "High Protein" in adobo["explanation"]


def test_match_recipes_with_goal_and_budget(client):
    """When both goal and budget are provided, composite score uses 60/25/15 weighting."""
    headers = get_auth_headers(client)

    client.put("/me/preferences", json={"nutrition_goal": "HIGH_PROTEIN"}, headers=headers)

    response = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9], "budget": 150.0},
        headers=headers,
    )
    assert response.status_code == 200
    data = response.json()
    adobo = next((r for r in data["recipes"] if "Adobo" in r["name"]), None)
    assert adobo is not None

    assert adobo["nutrition_score"] is not None
    assert adobo["budget_score"] is not None

    # Both formula: 0.60 * completeness + 0.25 * nutrition + 0.15 * budget
    expected_score = round(
        0.60 * adobo["completeness"]
        + 0.25 * adobo["nutrition_score"]
        + 0.15 * adobo["budget_score"],
        4,
    )
    assert adobo["score"] == expected_score


def test_deterministic_tie_breaking():
    """Verify all 6 tie-breaking rules when composite scores are equal."""
    from app.schemas.recipe_match import MatchedIngredientItem, RecipeMatchedItemResponse
    from app.services.recipe_matching_service import sort_key

    def make_recipe(
        recipe_id: int,
        score: float = 1.0,
        substitutions: int = 0,
        cost: float | None = 100.0,
        missing_count: int = 0,
        difficulty: str = "EASY",
        cook_time: int = 30,
    ) -> RecipeMatchedItemResponse:
        matched = []
        for _ in range(substitutions):
            matched.append(
                MatchedIngredientItem(
                    ingredient_id=1,
                    name="Sub",
                    status="SUBSTITUTED",
                    is_core_ingredient=True,
                )
            )
        missing = [
            MatchedIngredientItem(
                ingredient_id=i + 10,
                name="Missing",
                status="MISSING",
                is_core_ingredient=True,
            )
            for i in range(missing_count)
        ]
        return RecipeMatchedItemResponse(
            recipe_id=recipe_id,
            name=f"Recipe {recipe_id}",
            servings=4,
            cook_time_minutes=cook_time,
            meal_type="LUNCH",
            difficulty=difficulty,
            matched_ingredients=matched,
            missing_ingredients=missing,
            total_core_count=4,
            matched_core_count=4,
            completeness=1.0,
            score=score,
            missing_core_cost=cost,
        )

    # 1. Higher score wins
    r_high_score = make_recipe(1, score=0.9)
    r_low_score = make_recipe(2, score=0.7)
    assert sorted([r_low_score, r_high_score], key=sort_key) == [r_high_score, r_low_score]

    # 2. Tie in score -> fewer substitutions wins
    r_fewer_subs = make_recipe(1, substitutions=0)
    r_more_subs = make_recipe(2, substitutions=1)
    assert sorted([r_more_subs, r_fewer_subs], key=sort_key) == [r_fewer_subs, r_more_subs]

    # 3. Tie in subs -> lower known missing core cost wins (known cost comes before None)
    r_cheaper = make_recipe(1, cost=50.0)
    r_pricier = make_recipe(2, cost=100.0)
    r_unknown_cost = make_recipe(3, cost=None)
    assert sorted([r_unknown_cost, r_pricier, r_cheaper], key=sort_key) == [
        r_cheaper,
        r_pricier,
        r_unknown_cost,
    ]

    # 4. Tie in cost -> fewer missing ingredients wins
    r_fewer_missing = make_recipe(1, missing_count=1)
    r_more_missing = make_recipe(2, missing_count=3)
    assert sorted([r_more_missing, r_fewer_missing], key=sort_key) == [
        r_fewer_missing,
        r_more_missing,
    ]

    # 5. Tie in missing -> easier difficulty wins (EASY < MEDIUM < HARD)
    r_easy = make_recipe(1, difficulty="EASY")
    r_med = make_recipe(2, difficulty="MEDIUM")
    r_hard = make_recipe(3, difficulty="HARD")
    assert sorted([r_hard, r_easy, r_med], key=sort_key) == [r_easy, r_med, r_hard]

    # 6. Tie in difficulty -> shorter cook time wins
    r_fast = make_recipe(1, cook_time=15)
    r_slow = make_recipe(2, cook_time=45)
    assert sorted([r_slow, r_fast], key=sort_key) == [r_fast, r_slow]

    # 7. Tie in cook time -> lower recipe_id wins (deterministic tie-breaker)
    r_id_1 = make_recipe(1)
    r_id_5 = make_recipe(5)
    assert sorted([r_id_5, r_id_1], key=sort_key) == [r_id_1, r_id_5]


def test_avoided_ingredient_ids_filters_recipe_and_skips_avoided_substitute(client):
    """Avoided ingredients exclude recipes using them directly and prevent avoided substitutes from counting."""
    headers = get_auth_headers(client)

    # 1. Avoiding Chicken (3) excludes Adobong Manok
    client.put("/me/preferences", json={"avoided_ingredient_ids": [3]}, headers=headers)
    res_excluded = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9, 20, 21]},
        headers=headers,
    )
    assert res_excluded.status_code == 200
    assert "Adobong Manok" not in [r["name"] for r in res_excluded.json()["recipes"]]

    # 2. Avoiding Calamansi (22, substitute for Vinegar) does NOT exclude Adobong Manok,
    #    but Calamansi must not be used as a substitute for Vinegar.
    client.put("/me/preferences", json={"avoided_ingredient_ids": [22]}, headers=headers)
    res_no_sub = client.post(
        "/recipes/match",
        json={"ingredient_ids": [3, 9, 20, 22]},
        headers=headers,
    )
    assert res_no_sub.status_code == 200
    adobo = next((r for r in res_no_sub.json()["recipes"] if r["name"] == "Adobong Manok"), None)
    assert adobo is not None
    assert adobo["matched_core_count"] == 3
    assert any(i["name"] == "Vinegar" for i in adobo["missing_ingredients"])


def test_avoided_categories_filters_matching_recipes(client):
    """Recipes containing any ingredient in an avoided category must be excluded."""
    headers = get_auth_headers(client)
    client.put("/me/preferences", json={"avoided_categories": ["POULTRY"]}, headers=headers)

    from app.db import session as db_session
    from app.models.ingredients import Ingredient

    db = db_session.SessionLocal()
    try:
        ings = db.query(Ingredient).filter(
            Ingredient.name.in_(["Chicken", "Garlic", "Soy Sauce", "Vinegar", "Kangkong"])
        ).all()
        ingredient_ids = [i.ingredient_id for i in ings]
    finally:
        db.close()

    res = client.post("/recipes/match", json={"ingredient_ids": ingredient_ids}, headers=headers)
    assert res.status_code == 200
    matched_names = [r["name"] for r in res.json()["recipes"]]
    assert "Adobong Manok" not in matched_names
    assert "Adobong Kangkong" in matched_names


def test_unverified_recipe_excluded_from_match(client):
    """Recipes with is_allergen_verified=False must be excluded when user has allergy preferences."""
    from app.db import session as db_session
    from app.models.recipes import Recipe

    headers = get_auth_headers(client)
    # Set an allergen that Adobong Manok does not contain (MILK) so exclusion is solely due to unverified status
    client.put("/me/preferences", json={"allergy": ["MILK"]}, headers=headers)

    db = db_session.SessionLocal()
    try:
        adobo = db.query(Recipe).filter(Recipe.name == "Adobong Manok").first()
        assert adobo is not None
        adobo.is_allergen_verified = False
        db.commit()

        res = client.post(
            "/recipes/match",
            json={"ingredient_ids": [3, 9, 20, 21]},
            headers=headers,
        )
        assert res.status_code == 200
        assert "Adobong Manok" not in [r["name"] for r in res.json()["recipes"]]
    finally:
        adobo = db.query(Recipe).filter(Recipe.name == "Adobong Manok").first()
        if adobo is not None:
            adobo.is_allergen_verified = True
            db.commit()
        db.close()


def test_safety_shield_exclusion_counts_and_reasons(client):
    """POST /recipes/match returns excluded_safety_count and human-readable excluded_safety_reasons."""
    headers = get_auth_headers(client)

    # 1. No preferences -> 0 safety exclusions
    res_none = client.post("/recipes/match", json={"ingredient_ids": [3, 9, 20, 21]}, headers=headers)
    assert res_none.status_code == 200
    assert res_none.json()["excluded_safety_count"] == 0
    assert res_none.json()["excluded_safety_reasons"] == []

    # 2. Allergy + Dietary + Avoided ingredient exclusions
    client.put(
        "/me/preferences",
        json={"allergy": ["SHELLFISH"], "dietary_pattern": ["PORK_FREE"]},
        headers=headers,
    )
    res_filtered = client.post("/recipes/match", json={"ingredient_ids": [3, 9, 20, 21]}, headers=headers)
    assert res_filtered.status_code == 200
    data = res_filtered.json()

    assert data["excluded_safety_count"] > 0
    assert data["excluded_safety_count"] == len(data["excluded_safety_reasons"])
    reasons_joined = " | ".join(data["excluded_safety_reasons"])
    assert "SHELLFISH" in reasons_joined or "PORK_FREE" in reasons_joined
