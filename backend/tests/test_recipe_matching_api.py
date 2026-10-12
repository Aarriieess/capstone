from uuid import uuid4
import pytest


def get_auth_headers(client) -> dict[str, str]:
    """Helper to register and login a test user, returning the Bearer token header."""
    unique_email = f"user_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"

    client.post(
        "/auth/register",
        json={"email": unique_email, "password": password, "display_name": "Test User"},
    )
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


@pytest.mark.skip(reason="Pending C5 seed dataset and C7 recipe matching engine rewrite")
def test_match_recipes_partial_and_missing_detection(client):
    """Providing Chicken (5) and Garlic (8) should match Chicken Adobo and detect missing ingredients."""
    headers = get_auth_headers(client)
    # 5 = Chicken, 8 = Garlic
    response = client.post("/recipes/match", json={"ingredient_ids": [5, 8]}, headers=headers)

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
    assert adobo["match_percentage"] > 0
    assert adobo["match_percentage"] <= 100.0


@pytest.mark.skip(reason="Pending C5 seed dataset and C7 recipe matching engine rewrite")
def test_optional_ingredient_does_not_penalize_completeness(client):
    """Optional ingredients should not reduce recipe completeness percentage."""
    headers = get_auth_headers(client)
    # 18 = Pig Leg, 41 = Dried Bay Leaves (both required for Crispy Pata)
    # 48 = Star Anise (optional for Crispy Pata)

    res_without_optional = client.post(
        "/recipes/match",
        json={"ingredient_ids": [18, 41]},
        headers=headers,
    )
    assert res_without_optional.status_code == 200
    pata_without = next(
        (r for r in res_without_optional.json()["recipes"] if "Crispy Pata" in r["name"]),
        None,
    )
    assert pata_without is not None

    res_with_optional = client.post(
        "/recipes/match",
        json={"ingredient_ids": [18, 41, 48]},
        headers=headers,
    )
    assert res_with_optional.status_code == 200
    pata_with = next(
        (r for r in res_with_optional.json()["recipes"] if "Crispy Pata" in r["name"]),
        None,
    )
    assert pata_with is not None

    # Completeness must not decrease when optional ingredients are not supplied
    assert pata_without["match_percentage"] == pata_with["match_percentage"]

    # But optional ingredient should be listed in matched_ingredients when provided
    matched_names_with = [i["name"] for i in pata_with["matched_ingredients"]]
    assert "Star Anise" in matched_names_with
