from uuid import uuid4
import pytest

from app.db.session import SessionLocal
from app.models.ingredients import Ingredient


@pytest.fixture(autouse=True)
def ensure_sample_ingredients():
    """Ensure at least sample ingredients exist for API testing on fresh database."""
    db = SessionLocal()
    try:
        if db.query(Ingredient).count() == 0:
            db.add_all([
                Ingredient(name="Garlic", is_active=True),
                Ingredient(name="Chicken", is_active=True),
            ])
            db.commit()
    finally:
        db.close()


def get_auth_headers(client) -> dict[str, str]:
    """Helper to register and login a test user, returning the Bearer token header."""
    unique_email = f"user_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    # Register & login
    client.post(
        "/auth/register",
        json={"email": unique_email, "password": password, "display_name": "Test User"},
    )
    from conftest import verify_test_user
    verify_test_user(unique_email)
    login_res = client.post("/auth/login", json={"email": unique_email, "password": password})
    access_token = login_res.json()["access_token"]

    return {"Authorization": f"Bearer {access_token}"}


def test_get_ingredients_unauthenticated_fails(client):
    """Accessing /ingredients without an auth token must return 401 Unauthorized."""
    response = client.get("/ingredients")
    assert response.status_code == 401


def test_get_ingredients_list_success(client):
    """Accessing /ingredients with a valid token returns a list of ingredients."""
    headers = get_auth_headers(client)
    response = client.get("/ingredients", headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert isinstance(data, list)
    assert len(data) > 0

    first_item = data[0]
    assert "ingredient_id" in first_item
    assert "name" in first_item
    assert isinstance(first_item["ingredient_id"], int)
    assert isinstance(first_item["name"], str)


def test_get_ingredients_search_success(client):
    """Searching /ingredients?q=gar returns only items matching 'gar'."""
    headers = get_auth_headers(client)
    response = client.get("/ingredients?q=gar", headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert isinstance(data, list)
    assert len(data) > 0

    # Verify all returned items match the search query (case-insensitive)
    for item in data:
        assert "gar" in item["name"].lower()


def test_get_ingredients_search_no_results(client):
    """Searching for a non-existent ingredient returns an empty list."""
    headers = get_auth_headers(client)
    response = client.get("/ingredients?q=nonexistentxyz999", headers=headers)

    assert response.status_code == 200
    data = response.json()
    assert isinstance(data, list)
    assert len(data) == 0


def test_get_quick_add_unauthenticated_fails(client):
    """Accessing /ingredients/quick-add without token returns 401."""
    res = client.get("/ingredients/quick-add")
    assert res.status_code == 401


def test_get_quick_add_success(client):
    """GET /ingredients/quick-add returns basics and non-detectable core ingredients."""
    headers = get_auth_headers(client)
    res = client.get("/ingredients/quick-add", headers=headers)

    assert res.status_code == 200
    data = res.json()
    assert "basics" in data
    assert "non_detectable" in data
    assert "detectable" in data

    # Basics must contain Salt, Black Pepper, Cooking Oil
    basic_names = [b["name"] for b in data["basics"]]
    assert "Salt" in basic_names
    assert "Black Pepper" in basic_names
    assert "Cooking Oil" in basic_names

    # By default, detectable list is empty when include_detectable is False
    assert len(data["detectable"]) == 0

    # Non-detectable list contains core items like Soy Sauce / Vinegar
    non_det_names = [item["name"] for item in data["non_detectable"]]
    assert len(non_det_names) > 0


def test_get_quick_add_include_detectable(client):
    """GET /ingredients/quick-add?include_detectable=true populates detectable items."""
    headers = get_auth_headers(client)
    res = client.get("/ingredients/quick-add?include_detectable=true", headers=headers)

    assert res.status_code == 200
    data = res.json()
    assert len(data["detectable"]) > 0


def test_recommendations_endpoint_alias(client):
    """POST /recommendations behaves as the canonical endpoint from spec §3.9."""
    headers = get_auth_headers(client)
    res = client.post("/recommendations", json={"ingredient_ids": [3, 9]}, headers=headers)

    assert res.status_code == 200
    data = res.json()
    assert "recipes" in data
    assert "total_matches" in data

