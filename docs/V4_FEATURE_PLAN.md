# SakaLuto / SangkApp — Approved Feature & Implementation Plan (v4)

> **Purpose:** Single source of truth for all post–pre-oral-defense features, architectural decisions, schema updates, and build order. Preserves the verified v3.2 core engine (`backend/` + `frontend/`) while closing every panelist gap.

---

## 1. Navigation & Core User Flow (4-Tab Architecture)

Bottom Navigation Bar:
1. **Home** — Quick actions (*Scan Ingredients*, *Enter Manually*), **My Pantry Staples** summary, and active **In-Progress Recipe** card (if the user is currently buying missing ingredients).
2. **Recipes (Catalog)** — Browse all 50 recipes, **always hard-filtered** by the user's safety preferences, with optional filter chips (meal type, category, nutrition tags) and *"Best for Me"* sort (using saved pantry + lifestyle goal).
3. **Market List** *(Grocery List)* — Missing ingredients added via *"Buy all missing ingredients"*, grouped by recipe (and/or merged by ingredient), showing SJDM reference package prices, total estimated cost, and check-off boxes. Works **offline**.
4. **Profile** — Preferences & Safety Settings (Allergies, Dietary Patterns, Avoided Categories/Ingredients, Lifestyle Goal), **My Pantry Staples**, **Cooking History**, and **Privacy / Delete Account (RA 10173)**.

---

## 2. Phase A: Core Safety, Privacy & Foundation (Priority 1–6)

### A1. Expanded Allergy & Dietary Catalog + 50 Recipes
* **Allergens (Big 9 — Codex Alimentarius / PH FDA RA 10611):**
  * Existing 6: `FISH`, `SHELLFISH`, `PEANUT`, `EGG`, `SOY`, `WHEAT`
  * Add 3: `MILK`, `TREE_NUTS`, `SESAME`
* **Dietary Patterns (Rule-Based Exclusions):**
  * Existing 3: `VEGETARIAN`, `VEGAN`, `HALAL`
  * Add 2: `PESCATARIAN`, `PORK_FREE`
  * *Unlisted diets (e.g., Keto, Paleo, Mediterranean):* Handled honestly via **Category/Ingredient Avoidance** + **Lifestyle/Nutrition Goal (`LOW_CARB`)** rather than unverified diet labels.
* **Dynamic Onboarding Options (`GET /preferences/options`):**
  * FastAPI serves active allergens (with label, description, common hidden sources), dietary patterns (with explanations), ingredient categories, and lifestyle goals.
  * Flutter removes hardcoded `static const` option lists in `preferences_screen.dart`.
* **Dataset Target:** Expand from 8 starter dishes to **50 curated Filipino recipes**, ensuring multiple safe options exist for every dietary pattern.

### A2. Personal Foods / Ingredients to Avoid (Individual or Category)
* Add `category: IngredientCategory` to `Ingredients` (`POULTRY`, `PORK`, `BEEF`, `FISH`, `SHELLFISH`, `VEGETABLE`, `FRUIT`, `DAIRY_EGG`, `LEGUME_NUT_SEED`, `NOODLES_GRAIN`, `CONDIMENT_SAUCE`, `SPICE_HERB`, `OIL_FAT`, `OTHER`).
* Users can select **whole categories** (e.g., *All Pork*, *All Noodles/Grains*) and/or **specific canonical ingredients** (e.g., *Tomato*, *Bagoong Alamang*) via `GET /ingredients?q=`.
* **Hard Filter:** Any recipe containing an avoided ingredient (or belonging to an avoided category) in its base ingredients is excluded before ranking. Unsafe substitutes are hidden rather than blocking a safe base dish.

### A3. Visibly Provable Allergen & Diet Safety + Reliable Sources
* **Data Sources (for manuscript & seed validation):**
  1. Codex Alimentarius / Philippine FDA (Big 9 allergen definitions).
  2. Commercial product labels at SM City SJDM / local groceries for composite ingredients (e.g., Soy Sauce, Oyster Sauce, Bagoong, Liver Spread, Peanut Butter, Pancit Canton), stored in `Ingredients.allergen_source_note`.
  3. Registered Nutritionist-Dietitian (RND) sign-off on `ingredients.csv`.
* **Uncertainty Handling:** Add `Ingredients.is_allergen_verified` (bool) and derive `Recipes.is_allergen_verified`. Recipes with unverified ingredients are excluded when the user has active allergies.
* **Runtime Proof in UI & API:**
  * `POST /recipes/match` returns `excluded_safety_count` and `excluded_safety_reasons` (e.g., *"3 recipes hidden: Beef Kare-Kare (Shellfish — Bagoong Alamang)"*) shown as an expandable **"Safety Shield Active"** banner on `RecipeMatchScreen`.
  * `GET /recipes/{id}` and `POST /recipes/{id}/adapt` enforce the user's hard safety filter (defense in depth) and return `allergen_sources: dict[str, list[str]]` (e.g., *"Wheat — from Soy Sauce"*) + `allergen_source_note`.

### A4. RA 10173 Health Data Encryption & Privacy Controls
* **At-Rest Field Encryption:** Encrypt `allergy`, `dietary_pattern`, `nutrition_goal`, `avoided_ingredient_ids`, and `avoided_categories` in `UserPreferences` using **AES-256-GCM** via a SQLAlchemy `TypeDecorator` (`EncryptedJSON`) and `PREFERENCES_ENCRYPTION_KEY` in `.env`.
  * *Why this works cleanly:* `UserPreferences` is always loaded in Python for `current_user` before querying `Recipes`, so `Recipes.allergy` remains an unencrypted PostgreSQL array for fast SQL filtering.
* **Consent & Erasure:**
  * Store `privacy_consent_at` (`TIMESTAMPTZ`) on `UserPreferences` with an explicit RA 10173 consent prompt on first preference save.
  * Add `DELETE /auth/me` to permanently delete the user account and all associated data.

### A5. Offline Mode (Scoped `SQLite` with `Drift`)
* Keep FastAPI authoritative for safety filtering, matching, and `cheapest_cover` cost optimization (no duplicated matching/pricing logic in Dart).
* Add `drift` + `sqlite3_flutter_libs` in Flutter for **account-isolated (`user_id`-keyed)** local storage of:
  1. Cached user preferences & canonical ingredient catalog.
  2. **My Pantry Staples** (synced with backend).
  3. **Market List items** (for offline palengke/supermarket shopping).
  4. **Saved / In-Progress Recipes & Cooking Steps** (for offline kitchen viewing).
* Wipe user-scoped local cache on logout or `DELETE /auth/me`.

### A6. Refined `nutrition_goal` (Lifestyle & Fitness Framing)
* Keep `nutrition_goal` distinct from `nutrition_tags`:
  * `dietary_pattern` = Hard Exclusion (never violated).
  * `nutrition_tags` = Temporary UI Filter on results.
  * `nutrition_goal` = Soft Ranking Direction (sorts safe dishes without hiding them).
* Map existing `nutrition_service.py` scoring to **Lifestyle / Fitness Goals** (non-medical):
  * `HIGH_PROTEIN` → *Build Muscle / High Protein*
  * `LOW_CALORIE` (+ fiber/fat) → *Weight Management / Calorie-Light*
  * `LOW_SODIUM` (+ low fat) → *Heart-Conscious / Less Salt & Oil*
  * `LOW_CARB` (+ low sugar) → *Low-Carb / Sugar-Conscious*
  * `BALANCED` → *Balanced Everyday Meals*

### A7. Critical Reliability Fixes (Pre-existing Gaps)
* **Flutter Concurrent 401 Refresh Lock:** Share a single in-flight `Future<bool>?` in `AuthService.refreshToken()` so parallel 401s don't trigger token-reuse revocation.
* **Email Normalization:** Lowercase & strip emails on register/login in `auth_service.py`.
* **Rate Limiting:** Add rate limits to `POST /detection/detect` and `POST /auth/register`.
* **Zero-Core-Match Guard:** Require `matched_core >= 1` in `calculate_recipe_match` so matching only *Water* or *Salt* doesn't return every recipe.
* **Nutrition Unavailable Guard:** Return `null` (not `0.0`) when `RecipeNutrition` is missing.

---

## 3. Phase B: Post-Core Features (Second Wave)

### B1. Refined Home Screen
* Displays **My Pantry Staples** count/quick edit, active **In-Progress Recipe** card (with progress like *"3/5 items bought"*), and the two main entry points (*Scan Ingredients*, *Enter Manually*).

### B2. Recipe Catalog (Browse Screen)
* `GET /recipes/catalog` (with query params for search, meal type, category, nutrition tags, and optional `sort=best_for_me`).
* **Always** applies the user's hard safety filter (allergies, dietary patterns, avoided categories/ingredients).
* If `sort=best_for_me` is selected, ranks using the user's **Saved Pantry Staples** + **Lifestyle Goal** via the existing `recipe_matching_service.py` engine.

### B3. Market List (Grocery List)
* Triggered from Recipe Preview Sheet via **"Buy all missing ingredients"**.
* Exposes the exact package breakdown already computed by `pricing_service.py` (`cheapest_cover`: package size, count, source name like *DA SJDM Public Market*, price date, and excess quantity).
* Groups items by **In-Progress Recipe** (showing *for which recipe* each ingredient is needed) with a toggle to view **Merged by Ingredient**.
* Users check off items as they shop (persisted offline in Drift + synced when online).

### B4. User Profile Screen
* Central hub for:
  * Editing Allergies, Dietary Patterns, Avoided Categories/Ingredients, and Lifestyle Goal.
  * Managing **My Pantry Staples** (auto-included or 1-tap merged on Confirmation Screen).
  * Viewing **Cooking History** & estimated meal spend.
  * **Privacy & Data (RA 10173):** View consent status and *Delete Account & Data*.

### B5. Scalable Recipe Lifecycle: Saved → In-Progress → History
Use a single **`User_Recipe_Plans`** model/table (plus `Market_List_Items`) with a clean status lifecycle:
1. **`SAVED`**: User bookmarked a recipe from Catalog or Match results.
2. **`IN_PROGRESS`**: Created when user taps **"Buy all missing ingredients"** on Recipe Preview. Stores `recipe_id`, `desired_servings`, and `selected_substitutions`, and generates `Market_List_Items` for the missing ingredients.
   * Stays visible on **Home** and **Market List** until completed.
   * When all items are checked off (or user taps **"I Have Everything — Cook Now"**), opens the **Cooking Screen** directly with their exact `desired_servings` and `substitutions`—and optionally adds bought items to **My Pantry**.
3. **`COMPLETED` (History)**: Recorded when user taps **"Finish Cooking"** on `CookingScreen`, logging `completed_at` and `estimated_cost`.

---

## 4. Phase C: Defense Verification & Data
1. **Complete 50-dish dataset** with verified DOST-FNRI nutrition, DA Bantay Presyo SJDM / SM SJDM prices, commercial label notes, and real YouTube video IDs.
2. **YOLOv8 UX Polish:** Render bounding boxes (`box` coordinates already returned by backend) on the scanned photo in `ConfirmationScreen`, and require explicit confirmation for low-confidence (<65%) meat detections.
3. **AI Comparison Benchmark:** Run 10–15 fixed scenarios on SakaLuto/SangkApp vs. ChatGPT/Gemini (3 runs each), measuring allergen violations, determinism, and SJDM price accuracy.

---

## 5. Step-by-Step Build Order
1. **Step 1:** Database Schema & Encryption Foundation (`enums.py`, `EncryptedJSON` helper, `ingredients.py`, `user_preferences.py`, Alembic migration).
2. **Step 2:** Preferences Options API, Avoidance Filtering, Hard-Filter on Detail/Adapt, & `DELETE /auth/me`.
3. **Step 3:** Safety Shield Transparency & Allergen Attribution (`RecipeMatchResponse` & `RecipeDetailResponse` + Flutter UI).
4. **Step 4:** Reliability Fixes (Flutter refresh lock, email normalization, `matched_core >= 1`, rate limits, bounding boxes).
5. **Step 5:** Offline-First `Drift` Setup + Pantry Staples.
6. **Step 6:** Recipe Catalog, `User_Recipe_Plans` (`IN_PROGRESS` / `COMPLETED`), Market List, & Profile Screen.
7. **Step 7:** 50-Dish Verified Dataset + AI Comparison Benchmark.

---

## 6. Finalized 50-Dish Recipe Roster

### Chicken (8)
1. Adobong Manok *(existing)*
2. Tinolang Manok *(existing)*
3. Chicken Afritada *(existing)*
4. Chicken Inasal
5. Chicken Curry
6. Chicken Sopas
7. Arroz Caldo
8. Chicken Adobo sa Gata

### Pork (8)
9. Adobong Baboy *(existing)*
10. Sinigang na Baboy *(existing)*
11. Menudong Baboy *(existing)*
12. Pork Giniling *(existing)*
13. Pork Nilaga
14. Pork Binagoongan
15. Pork Humba
16. Tokwa't Baboy

### Beef (7)
17. Beef Kare-Kare *(existing)*
18. Beef Mechado *(existing)*
19. Beef Caldereta *(existing)*
20. Beef Nilaga
21. Beef Tapa
22. Bistek Tagalog
23. Beef Bulalo

### Seafood (9)
24. Sinigang na Hipon *(existing)*
25. Paksiw na Isda *(existing)*
26. Daing na Bangus *(existing)*
27. Sarciadong Isda *(existing)*
28. Sinigang na Bangus
29. Ginataang Isda
30. Halabos na Hipon
31. Inihaw na Bangus
32. Camaron Rebosado

### Vegetable (13)
33. Adobong Kangkong *(existing)*
34. Pinakbet *(existing)*
35. Chop Suey *(existing)*
36. Tortang Talong *(existing)*
37. Ginisang Sayote *(existing)*
38. Ginisang Monggo *(existing)*
39. Ensaladang Talong
40. Adobong Sitaw with Tofu
41. Tofu Sisig
42. Ginisang Ampalaya
43. Ginataang Kalabasa at Sitaw
44. Laing
45. Lumpiang Gulay

### Noodles (5)
46. Pancit Bihon *(existing)*
47. Pancit Canton *(existing)*
48. Pancit Palabok
49. Sotanghon Guisado
50. Chicken Lomi

