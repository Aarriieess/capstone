from uuid import uuid4

from conftest import verify_test_user


def get_auth_headers(client) -> dict[str, str]:
    email = f"plan_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    client.post(
        "/auth/register",
        json={"email": email, "password": password, "display_name": "Plan User"},
    )
    verify_test_user(email)
    login_res = client.post("/auth/login", json={"email": email, "password": password})
    token = login_res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_recipe_catalog_search_filter_and_safety_shield(client):
    """GET /recipes/catalog applies hard safety filters, search by name/ingredient, and meal/category filters."""
    headers = get_auth_headers(client)

    # All 50 recipes returned when no preferences are set
    res_all = client.get("/recipes/catalog", headers=headers)
    assert res_all.status_code == 200
    data_all = res_all.json()
    assert data_all["total"] == 50
    assert data_all["excluded_safety_count"] == 0

    # Search by ingredient ("bagoong")
    res_search = client.get("/recipes/catalog?q=bagoong", headers=headers)
    assert res_search.status_code == 200
    names = [r["name"] for r in res_search.json()["recipes"]]
    assert "Beef Kare-Kare" in names

    # Apply SHELLFISH allergy + PORK_FREE diet -> unsafe dishes hidden with Safety Shield reasons
    client.put(
        "/me/preferences",
        json={"allergy": ["SHELLFISH"], "dietary_pattern": ["PORK_FREE"]},
        headers=headers,
    )
    res_safe = client.get("/recipes/catalog?sort=quickest", headers=headers)
    assert res_safe.status_code == 200
    safe_data = res_safe.json()
    assert safe_data["excluded_safety_count"] > 0
    assert safe_data["total"] + safe_data["excluded_safety_count"] == 50
    safe_names = [r["name"] for r in safe_data["recipes"]]
    assert "Beef Kare-Kare" not in safe_names
    assert "Adobong Baboy" not in safe_names


def test_plans_saved_in_progress_market_list_and_completed_flow(client):
    """Full lifecycle: SAVED favorite -> IN_PROGRESS shopping list -> check item -> COMPLETED history."""
    headers = get_auth_headers(client)

    # 1. Save favorite (Adobong Manok, recipe_id=1) — idempotent on repeat
    save1 = client.post("/me/plans", json={"recipe_id": 1, "status": "SAVED"}, headers=headers)
    assert save1.status_code == 201
    plan_saved = save1.json()
    assert plan_saved["status"] == "SAVED"

    save2 = client.post("/me/plans", json={"recipe_id": 1, "status": "SAVED"}, headers=headers)
    assert save2.status_code == 201
    assert save2.json()["plan_id"] == plan_saved["plan_id"]

    # 2. Delete favorite
    del_res = client.delete(f"/me/plans/{plan_saved['plan_id']}", headers=headers)
    assert del_res.status_code == 204

    # 3. Create IN_PROGRESS plan ("Buy all missing ingredients") with Chicken(3) and Garlic(9) already available
    prog_res = client.post(
        "/me/plans",
        json={
            "recipe_id": 1,
            "status": "IN_PROGRESS",
            "desired_servings": 4,
            "available_ingredient_ids": [3, 9],
        },
        headers=headers,
    )
    assert prog_res.status_code == 201
    plan_prog = prog_res.json()
    assert plan_prog["status"] == "IN_PROGRESS"
    # Missing core ingredients for Adobong Manok: Soy Sauce + Vinegar
    assert len(plan_prog["market_items"]) == 2
    assert plan_prog["estimated_cost"] == 43.0

    # 4. List market items and toggle one checked
    market_res = client.get("/me/market-list", headers=headers)
    assert market_res.status_code == 200
    items = market_res.json()
    assert len(items) == 2

    first_id = items[0]["market_item_id"]
    toggle_res = client.patch(
        f"/me/market-list/{first_id}",
        json={"is_checked": True},
        headers=headers,
    )
    assert toggle_res.status_code == 200
    assert toggle_res.json()["is_checked"] is True

    # 5. Complete plan -> moves to COMPLETED and clears active market list
    comp_res = client.post(f"/me/plans/{plan_prog['plan_id']}/complete", headers=headers)
    assert comp_res.status_code == 200
    assert comp_res.json()["status"] == "COMPLETED"
    assert comp_res.json()["completed_at"] is not None

    market_after = client.get("/me/market-list", headers=headers)
    assert market_after.status_code == 200
    assert market_after.json() == []

