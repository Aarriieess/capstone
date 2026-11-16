"""Tests for User Preferences API and Foods-to-Avoid Hard Filtering (Checkpoint C6)."""

from uuid import uuid4
from sqlalchemy import text
from app.db import session as db_session
from app.models.ingredients import Ingredient
from app.models.recipes import Recipe


def get_auth_headers(client) -> dict[str, str]:
    """Helper to register and login a fresh test user, returning authorization headers."""
    unique_email = f"user_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    client.post(
        "/auth/register",
        json={"email": unique_email, "password": password, "display_name": "Pref Test User"},
    )
    from conftest import verify_test_user
    verify_test_user(unique_email)
    login_res = client.post("/auth/login", json={"email": unique_email, "password": password})
    access_token = login_res.json()["access_token"]

    return {"Authorization": f"Bearer {access_token}"}


def test_get_preferences_unauthenticated_fails(client):
    """GET /me/preferences without an access token must return 401 Unauthorized."""
    response = client.get("/me/preferences")
    assert response.status_code == 401


def test_put_preferences_unauthenticated_fails(client):
    """PUT /me/preferences without an access token must return 401 Unauthorized."""
    response = client.put("/me/preferences", json={"nutrition_goal": "BALANCED"})
    assert response.status_code == 401


def test_get_preferences_default_success(client):
    """Freshly registered user receives their default UserPreferences (null values)."""
    headers = get_auth_headers(client)
    response = client.get("/me/preferences", headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert "user_id" in data
    assert data["allergy"] is None
    assert data["dietary_pattern"] is None
    assert data["nutrition_goal"] is None


def test_update_preferences_success(client):
    """Updating preferences persists allergy, dietary_pattern, and nutrition_goal."""
    headers = get_auth_headers(client)

    payload = {
        "allergy": ["PEANUT", "SHELLFISH"],
        "dietary_pattern": ["HALAL"],
        "nutrition_goal": "HIGH_PROTEIN",
    }
    put_res = client.put("/me/preferences", json=payload, headers=headers)
    assert put_res.status_code == 200
    data = put_res.json()
    assert set(data["allergy"]) == {"PEANUT", "SHELLFISH"}
    assert data["dietary_pattern"] == ["HALAL"]
    assert data["nutrition_goal"] == "HIGH_PROTEIN"

    # Verify persistence via GET
    get_res = client.get("/me/preferences", headers=headers)
    assert get_res.status_code == 200
    get_data = get_res.json()
    assert set(get_data["allergy"]) == {"PEANUT", "SHELLFISH"}
    assert get_data["dietary_pattern"] == ["HALAL"]
    assert get_data["nutrition_goal"] == "HIGH_PROTEIN"


def test_update_preferences_partial_and_clear(client):
    """User can partially update fields or clear an existing nutrition goal to null."""
    headers = get_auth_headers(client)

    # Initial setup
    client.put(
        "/me/preferences",
        json={"allergy": ["EGG"], "nutrition_goal": "LOW_SODIUM"},
        headers=headers,
    )

    # Clear nutrition_goal to null
    put_res = client.put("/me/preferences", json={"nutrition_goal": None}, headers=headers)
    assert put_res.status_code == 200
    assert put_res.json()["nutrition_goal"] is None
    # Allergy remains intact
    assert put_res.json()["allergy"] == ["EGG"]


def test_update_preferences_empty_lists_normalized_to_null_and_missing_body_returns_422(client):
    """DATABASE_SCHEMA.md: An empty selection is saved as NULL; missing body returns 422."""
    headers = get_auth_headers(client)

    # Set non-empty lists first
    client.put(
        "/me/preferences",
        json={"allergy": ["EGG"], "dietary_pattern": ["HALAL"]},
        headers=headers,
    )

    # Sending empty lists [] must persist as None (NULL)
    res_empty = client.put(
        "/me/preferences",
        json={"allergy": [], "dietary_pattern": []},
        headers=headers,
    )
    assert res_empty.status_code == 200
    assert res_empty.json()["allergy"] is None
    assert res_empty.json()["dietary_pattern"] is None

    # Sending no JSON body at all must return 422 instead of 500 AttributeError
    res_no_body = client.put("/me/preferences", headers=headers)
    assert res_no_body.status_code == 422


def test_hard_filter_excludes_allergen_conflict(client):
    """A user allergic to PEANUT must never receive Beef Kare-Kare in /recipes/match."""
    headers = get_auth_headers(client)

    # Set PEANUT allergy
    client.put("/me/preferences", json={"allergy": ["PEANUT"]}, headers=headers)

    db = db_session.SessionLocal()
    try:
        # Provide all ingredients for Beef Kare-Kare
        kare_kare = db.query(Recipe).filter(Recipe.name == "Beef Kare-Kare").first()
        assert kare_kare is not None
        ingredient_ids = [ri.ingredient_id for ri in kare_kare.recipe_ingredients]
    finally:
        db.close()

    response = client.post("/recipes/match", json={"ingredient_ids": ingredient_ids}, headers=headers)
    assert response.status_code == 200
    matched_names = [r["name"] for r in response.json()["recipes"]]

    # Hard filter check: Beef Kare-Kare MUST be excluded
    assert "Beef Kare-Kare" not in matched_names


def test_hard_filter_requires_dietary_pattern(client):
    """A VEGETARIAN user must only receive vegetarian recipes from /recipes/match."""
    headers = get_auth_headers(client)

    # Set VEGETARIAN pattern
    client.put("/me/preferences", json={"dietary_pattern": ["VEGETARIAN"]}, headers=headers)

    db = db_session.SessionLocal()
    try:
        # Provide ingredients that cover Adobong Manok (Chicken, Garlic, Soy Sauce, Vinegar)
        # and Adobong Kangkong (Kangkong, Garlic, Soy Sauce, Vinegar)
        ings = db.query(Ingredient).filter(
            Ingredient.name.in_(["Chicken", "Garlic", "Soy Sauce", "Vinegar", "Kangkong", "Onion"])
        ).all()
        ingredient_ids = [i.ingredient_id for i in ings]
    finally:
        db.close()

    response = client.post("/recipes/match", json={"ingredient_ids": ingredient_ids}, headers=headers)
    assert response.status_code == 200
    matched_names = [r["name"] for r in response.json()["recipes"]]

    # Meat dishes MUST be excluded
    assert "Adobong Manok" not in matched_names
    # Vegetarian dishes CAN be matched
    assert "Adobong Kangkong" in matched_names


def test_get_preferences_options_returns_catalog(client):
    """GET /preferences/options returns the structured catalog lists for allergens, diets, categories, and goals."""
    headers = get_auth_headers(client)
    res = client.get("/preferences/options", headers=headers)
    assert res.status_code == 200
    data = res.json()

    for key in ("allergens", "dietary_patterns", "ingredient_categories", "nutrition_goals"):
        assert key in data
        assert isinstance(data[key], list)
        assert len(data[key]) > 0
        assert "value" in data[key][0]
        assert "label" in data[key][0]


def test_put_preferences_avoidance_consent_and_encryption(client):
    """PUT /me/preferences persists avoidance fields, sets privacy_consent_at, and encrypts sensitive columns in DB."""
    headers = get_auth_headers(client)
    payload = {
        "allergy": ["MILK"],
        "dietary_pattern": ["PESCATARIAN"],
        "nutrition_goal": "BALANCED",
        "avoided_ingredient_ids": [3, 3],
        "avoided_categories": ["PORK"],
        "privacy_consent": True,
    }
    put_res = client.put("/me/preferences", json=payload, headers=headers)
    assert put_res.status_code == 200
    body = put_res.json()
    assert body["allergy"] == ["MILK"]
    assert body["dietary_pattern"] == ["PESCATARIAN"]
    assert body["nutrition_goal"] == "BALANCED"
    assert body["avoided_ingredient_ids"] == [3]
    assert body["avoided_categories"] == ["PORK"]
    assert body["privacy_consent_at"] is not None

    get_res = client.get("/me/preferences", headers=headers)
    assert get_res.status_code == 200
    assert get_res.json()["allergy"] == ["MILK"]

    # Raw DB columns must hold ciphertext, not plaintext enum strings
    db = db_session.SessionLocal()
    try:
        row = db.execute(
            text(
                "SELECT dietary_pattern, allergy, nutrition_goal "
                "FROM user_preferences WHERE user_id = :uid"
            ),
            {"uid": body["user_id"]},
        ).fetchone()
        assert row is not None
        raw_diet, raw_allergy, raw_goal = row
        assert "PESCATARIAN" not in str(raw_diet)
        assert "MILK" not in str(raw_allergy)
        assert "BALANCED" not in str(raw_goal)
    finally:
        db.close()


def test_put_preferences_rejects_unknown_avoided_ingredient_id(client):
    """PUT /me/preferences returns 400 when avoided_ingredient_ids contains an unknown ID."""
    headers = get_auth_headers(client)
    res = client.put(
        "/me/preferences",
        json={"avoided_ingredient_ids": [999999]},
        headers=headers,
    )
    assert res.status_code == 400
