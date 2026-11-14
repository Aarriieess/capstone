SakaLuto / SangkApp Project Spec: Implementation Checkpoints
Version 4.0 (v4 Extensions over Verified v3.2 Baseline), November 13, 2026. Authoritative specification reflecting the implemented v3.2 architecture and approved v4 post-pre-oral-defense extensions (tracked in V4_FEATURE_PLAN.md).
0. What Changed From v3.2 (Approved v4 Extensions)
Expanded supported allergens to the Big 9 (Codex Alimentarius / PH FDA: added MILK, TREE_NUTS, SESAME) and dietary patterns (added PESCATARIAN, PORK_FREE).
Added dynamic onboarding options (GET /preferences/options) and personal ingredient/category avoidance (IngredientCategory + avoided_ingredient_ids / avoided_categories).
Added visibly provable allergen safety: ingredient allergen_source_note (commercial label evidence), is_allergen_verified uncertainty flag, Safety Shield exclusion summary on match results, per-ingredient allergen attribution on recipe detail, and hard-filter enforcement on GET /recipes/{id} and POST /recipes/{id}/adapt.
Added RA 10173 compliance: AES-256-GCM field-level encryption at rest for User_Preferences, explicit privacy_consent_at, and DELETE /auth/me account erasure.
Refined nutrition_goal into non-medical lifestyle/fitness framing mapped onto existing nutrition scoring.
Added scoped offline-first support via SQLite (Drift) for account-isolated caching, Saved Pantry Staples, Market List (with cheapest_cover package breakdown), and Saved / In-Progress / Completed Recipe Plans (4-tab navigation: Home, Recipes Catalog, Market List, Profile).
Expanded target dataset from 22 to 50 curated Filipino dishes, plus an empirical AI comparison benchmark.
(Previous v3.2 baseline changes:)
Added saved user preferences: allergies, dietary patterns, and one optional nutrition goal.
Added foods-to-avoid hard filtering. An allergy or dietary conflict removes a recipe before any ranking.
Replaced purely lexicographic ranking with a weighted personalized score (ingredient completeness, optional nutrition, optional budget). The old tie-breakers remain as the final tie-breaking order.
Added recipe-level nutrition (estimated, per serving, DOST-FNRI) and derived nutrition tags.
Added recommendation explanations. A match percentage is not shown to the user.
Added one cooking video per recipe, embedded in the recipe detail screen.
Simplified the ingredient flags: one flag (core or non-core) replaces is_required and is_core_ingredient.
Price sources are now DA Bantay Presyo (San Jose del Monte Public Market first, then other Region 3 data) and SM City SJDM, in that priority order.
Checkpoints C5 to C11 replace the previous C5 to C9. C0 to C4 are unchanged.
1. Purpose
SakaLuto development is divided into implementation checkpoints.
Product phases define what features belong to the long-term SakaLuto roadmap.
Implementation checkpoints define the order in which the application is built and verified.
The goal is to reach a working, testable state continuously rather than having all features implemented at the end.
Core question: Given the ingredients I have, which Filipino recipes are suitable for me?
2. Phase 1: Core Application
Status: IMMEDIATE PRIORITY
Phase 1 is the complete core SakaLuto experience required for the Capstone defense. No Phase 2 or Phase 3 feature receives significant effort until the Phase 1 core is functional and verified.
Registration / Login
        |
Preferences (foods to avoid, optional nutrition goal; can be skipped)
        |
Home: scan a photo   OR   enter ingredients by hand
   |                              |
 Image                            |
   |                              |
Ingredient Detection              |
   |                              |
 Validation                       |
   +--------------+---------------+
                  |
     Review and User Editing
  (change, remove, add, quick-add chips)
                  |
           Confirmation
                  |
  Foods-to-Avoid Hard Filter
                  |
        Recipe Matching
                  |
    Personalized Ranking
                  |
 Recommendation Cards (filter chips, budget)
                  |
 Recipe Preview (servings, buy or substitute, macros, cost)
                  |
 Let's cook (confirmation) -> Cooking Screen (steps, video)
                  |
        Start over -> Home
Every step from Preferences onward requires an authenticated user session (see C2). The user can start from a photo or from a typed list of ingredients, and both paths meet at the same review and Confirm step. After Confirm, the recommendations are shown, a card opens a recipe preview sheet where the user adjusts servings and chooses to buy or substitute, and Let's cook opens the cooking screen with the steps and the video. After Let's cook there is no way back to the recommendations (see C10).
3. Phase 1 Technical Rules
3.1 Authentication and Authorization
Phase 1 implements a production-oriented authentication architecture suitable for the capstone system, rather than a demo bypass or third-party OAuth dependency.
Users stores user_id (UUID), email, password_hash, display_name, is_active, created_at. Raw passwords are never stored. Passwords are hashed using bcrypt with salt, and password hashes are never logged.
Access tokens are short-lived JWTs (15 minutes), cryptographically signed (HS256) and validated on every protected request for signature integrity, expiration, and subject identity.
Refresh tokens are longer-lived (7 days) and strictly dedicated to renewing access tokens via POST /auth/refresh.
Token Rotation: Every successful refresh operation issues a brand new refresh token and marks the previous refresh token as revoked. Attempted reuse of an already-rotated token triggers reuse detection, immediately invalidating the user's active session.
Server-Side Revocation: Refresh tokens are tracked server-side (stored as SHA-256 hashes in Refresh_Tokens) so that explicit logout (POST /auth/logout) or security revocation invalidates the token.
Rate Limiting: Strict rate limiting is applied to /auth/login and /auth/refresh endpoints to prevent brute-force attacks.
Password validation: Passwords require a minimum length of 8 characters.
Scope Boundaries & Exclusions: For the Phase 1 capstone scope, email verification loops, self-service password reset via SMTP, account lockout enumeration mitigations, and automated DB backup orchestration are excluded. All protected endpoints strictly reject missing, malformed, or expired tokens with HTTP 401.
3.2 Ingredient Availability and Canonical Identity
Phase 1 uses a presence-only availability model. A user-confirmed canonical ingredient ID means that ingredient is available. Phase 1 does not collect or infer pantry quantities. Confirmed ingredient IDs are de-duplicated for matching and cost calculations.
Ingredients stores canonical identity only: stable ID, canonical name, active state. It does not store a price or nutrition.
YOLO labels resolve through Ingredient_Detection_Labels to a canonical ingredient ID. Every label is a class name of the trained YOLO model, and several labels may map to one ingredient. Distinct variants (for example red and green bell pepper, or Chicken and Chicken Wings) each keep their own Ingredient row.
Unknown detections may be shown for review, but must be mapped to a canonical ingredient or removed before confirmation. Correction means selecting a canonical catalog ingredient (GET /ingredients?q=). Free-text ingredients outside the catalog are not supported.
Manual ingredient entry. A user can build the ingredient list without a photo. The Home screen offers two ways to start, and the manual path opens the same review screen with an empty list, a search box over the whole catalog, and quick-add chips. There is no detection call, and manually added items have no confidence. Only canonical catalog ingredients can be added. Confirm needs at least one ingredient, and the confirmed ID list is sent to the recommendation request exactly as on the photo path. Both paths therefore reach the recommendation engine only through the confirmed list.
3.3 Recipe, Recipe Ingredient, and Substitution Data
Each recipe (Recipes) stores a stable ID, name, description, servings (base serving count), cooking instructions, meal types (a recipe can have more than one), recipe category (Chicken, Pork, Beef, Seafood, Vegetable, Noodles), difficulty, cook time in minutes, the allergens it contains, the dietary patterns it satisfies, and active state. Every curated recipe has at least one core ingredient.
Each Recipe_Ingredients row connects a recipe to a canonical ingredient and stores the quantity for the recipe's base servings, the unit, is_core_ingredient, and an optional note for wording such as to taste or 3 tbsp.
Core ingredients complete the dish: without them it is not that dish. They count toward completeness and cost. The flag belongs to the recipe row, so an ingredient can be core in one recipe and non-core in another.
Non-core ingredients are optional: the dish is still complete without them. They never reduce completeness and never contribute to cost. They still count in nutrition, allergens, and the recipe detail screen.
No ingredient is assumed to be available. Salt, pepper, oil, and water are ordinary ingredients. They stay in the ingredient list and are marked core or non-core by the rules in DATA_METHODOLOGY.md.
Substitutions (Substitutes) are recipe-specific. A row belongs to one Recipe_Ingredients record and stores substitute_ingredient_id, amount_ratio (default 1.0), an optional note, and active state.
Dish-defining ingredients (for example the chicken in Chicken Adobo) have no substitute rows. A missing dish-defining ingredient means a different recipe, not a substitution. Any other ingredient of the recipe, core or non-core, can have substitutes whenever the recipe's data lists them.
Substitution is one level only. A substitute has no substitutes.
A substitute counts only if it is already in the user's confirmed ingredient list. Phase 1 does not recommend buying a substitute.
When a substitute is available, the original ingredient is treated as covered: it counts for completeness, leaves the missing list, and leaves the purchase list. The user may instead choose to buy the original ingredient.
Cooking instructions are not rewritten after a substitution.
Safety derivation: a recipe's allergens are the union of the allergens of all its ingredients and all of their substitutes. A recipe lists a dietary pattern only if its base ingredients and every substitute satisfy that pattern. This may exclude a recipe because of a substitute the user never selected, which is intentional.
3.4 Curated Package Pricing and Cost Calculation
Phase 1 uses manually collected Philippine reference prices, not real-time retailer prices. All displayed prices are estimates and show their price date.
Each Ingredient_Prices row belongs to one canonical ingredient and stores amount, unit, price (PHP), source, price_date (the date shown by the source), is_active, and an optional source_note. An ingredient can have several active package options (for example soy sauce in 200 ml and 1 L). amount and unit define how much usable ingredient a package contains.
Source priority (enum price_source):
DA Bantay Presyo, San Jose del Monte Public Market (DA_SJDM_PUBLIC_MARKET)
DA Bantay Presyo, other Region 3 data (DA_REGION_3), using the aggregation rule in DATA_METHODOLOGY.md
SM City SJDM online prices (SM_CITY_SJDM)
For each ingredient, cost calculation uses the first source in this order that has an active price option in a unit compatible with the recipe quantity.
Supported measurement dimensions: mass (g, kg), volume (ml, l), and count (piece). Recipe quantities of priced core ingredients are stored in these units, with original wording such as 3 tbsp kept in note. A core ingredient whose unit cannot be costed makes the cost unavailable.
Phase 1 has two calculated cost values. Neither is stored on Recipes.
Total estimated cost: the estimated cost of purchasing the required package quantities for all core ingredients at the selected desired_servings, regardless of what the user has. A substitute the user selected is used in place of its original ingredient (with amount_ratio applied). Shown on the cards (at base servings) and on the recipe preview (at the chosen servings).
Missing core-ingredient cost: the estimated cost of purchasing only the core ingredients that are not available or covered by a substitute. This is the value used for the budget score. The total cost never replaces it for those purposes.
For each core ingredient included in a cost, the calculation:
Uses the scaled recipe quantity for the desired serving count.
Retrieves active price options from the first compatible source.
Converts compatible units to a common unit within the same dimension.
Selects the lowest-cost combination of package options whose total quantity meets or exceeds the requirement.
Returns the selected packages, package counts, total cost, and excess purchased quantity.
Package optimization applies only to the current recipe adaptation, not across recipes, shopping lists, or baskets.
If no compatible active price exists, the cost is unavailable, never zero, and is clearly shown. A recipe with an unavailable missing cost must not appear cheaper than a recipe with a known cost. Non-core ingredients are excluded from both costs.
3.5 Serving Adjustment
servings on Recipes is persistent data. Recipe-ingredient quantities are stored for that base count and are never modified by serving adjustment.
desired_servings is runtime request state. FastAPI computes:
scaling_factor = desired_servings / servings
scaled_quantity = recipe_quantity x scaling_factor
The factor applies consistently to ingredient quantities, missing requirements, both cost values, and package selection. Nutrition is stored per serving, so it does not change with servings.
Phase 1 accepts positive integer serving counts. Quantities are calculated as decimals, qualitative quantities are unchanged, and the UI may round for display only. Invalid, zero, negative, or unreasonably large counts are rejected.
3.6 User Preferences, Foods to Avoid, and RA 10173 Privacy
Saved preferences are stored in User_Preferences (one row per user, created at registration; every field is optional and can be NULL, so the user can skip preferences entirely). Because allergy and dietary data are sensitive personal health information under RA 10173 (Data Privacy Act), v4 encrypts preference fields at rest using AES-256-GCM, records privacy_consent_at, and provides DELETE /auth/me for account erasure:
allergy: a list of allergens (Big 9). Supported: Fish, Shellfish, Peanut, Egg, Soy, Wheat, Milk, Tree Nuts, Sesame.
dietary_pattern: a list of rule-based exclusion patterns. Supported: Vegetarian, Vegan, Halal-friendly (HALAL), Pescatarian, Pork-Free.
avoided_categories & avoided_ingredient_ids (v4): users may exclude whole IngredientCategory groups or specific canonical ingredients to handle uncommon allergies, dislikes, or custom diets (e.g., Keto, Paleo) honestly.
nutrition_goal: one optional lifestyle-framed ranking goal (non-medical). Supported: Balanced, High Protein (Build Muscle), Low Sodium, Low Fat, Low Sugar, Low Carb, High Fiber, Low Calorie (Weight Management).
Onboarding options are served dynamically via GET /preferences/options rather than hardcoded in Flutter.
The budget and result filters are request-time inputs. They are never saved to the profile.
Foods to avoid are hard filters, not ranking factors. Before any ranking, a recipe is removed if it contains any of the user's allergens, or if it does not satisfy every one of the user's dietary patterns. An incompatible recipe must never merely lose score. Safety comes before ranking.
Nutrition goals are different: they are optional ranking preferences and never exclude a recipe. The application does not present nutrition output as medical advice. Medical condition-based recommendations, calorie targets, and multiple simultaneous goals are not part of Phase 1.
Dietary chip explanations (shown when the user taps a chip, and on the preferences screen when a pattern is selected):
Vegetarian: no meat, poultry, fish, or shellfish in the listed ingredients or their substitutes.
Vegan: no animal products (meat, fish, egg, dairy, honey) in the listed ingredients or their substitutes.
Halal-friendly: no pork or alcohol in the listed ingredients or their substitutes. This is based on the ingredients only. It is not a halal certification, and meat and other products must be sourced and certified as halal.
Every explanation ends with: check product labels, because brands vary.
3.7 Matching, Personalized Ranking, and Filtering
Matching. For each core ingredient of a recipe, the status is Available (the ingredient is in the confirmed list), Substituted (not available, but an allowed substitute is), or Missing. Non-core ingredients receive the same statuses for display but are not counted.
completeness = (available + substituted core ingredients) / total core ingredients
Nutrition score. Used only when the user has a nutrition goal. It rates how well a recipe's per-serving nutrition fits the goal on a 0 to 1 scale. Thresholds and scoring are defined in DATA_METHODOLOGY.md. Nutrition tags (High Protein, Low Sodium, Low Fat, Low Sugar, Low Carb, High Fiber, Low Calorie) are derived from the same thresholds and are not stored.
Budget score. Used only when the user supplies an explicit positive budget for the request.
- Budget input validation: The budget must be a positive numeric value in PHP (budget > 0). An empty or omitted budget means no budget factor is applied. Zero, negative, or non-numeric values are rejected (HTTP 422).
- Base servings cost basis: Recommendation ranking compares the user's budget against the missing core-ingredient cost calculated at the recipe's base servings. This provides a stable, uniform comparison across all recipes before serving adjustments. (In contrast, the Recipe Preview Sheet calculates costs dynamically using the user's chosen desired servings).
- Scoring formula:
  budget_score = 1.0 if missing_core_cost <= budget (a known missing core cost of 0.0 receives 1.0)
               = max(0.0, 1.0 - (missing_core_cost - budget) / budget) if missing_core_cost > budget
- Cost unavailability safeguard: If a recipe's missing core ingredients cannot be priced (cost is unavailable/None), budget_score is set to 0.0, ensuring an unpriced recipe is never falsely treated as free or cheap. Recipes exceeding the budget are never hidden; their budget score decays gracefully.
- Omitted budget: If no budget is provided in the request (budget is None), budget scoring is disabled entirely, and the final score is computed without a budget factor.
Final score. Unused factors must not receive an artificial score.
No goal, no budget:  score = completeness
Goal only:           score = 0.70 x completeness + 0.30 x nutrition
Budget only:         score = 0.75 x completeness + 0.25 x budget
Goal and budget:     score = 0.60 x completeness + 0.25 x nutrition + 0.15 x budget
The weights are heuristic MVP weights, validated through controlled testing and adjustable if testing shows a better weighting. Completeness stays the strongest factor.
Tie-breaking. Phase 1 returns safe recipes in deterministic ranked order, including recipes with low completeness. When scores are equal, the order is:
Fewer substitutions used
Lower known missing core-ingredient cost
Fewer missing ingredients overall
Easier difficulty
Shorter cook time
Ascending recipe_id
If testing shows a minimum completeness threshold improves results, it is documented in DATA_METHODOLOGY.md and validated against the mock dataset.
Result filters are temporary and apply to the current results only: meal type (Breakfast, Lunch, Dinner, Merienda), recipe category (Chicken, Pork, Beef, Seafood, Vegetable, Noodles), and nutrition tags (the seven tags), all shown as chips. Chips within meal type or category match any selected value, nutrition tags must all match, and different groups combine with and. The budget is not a chip: it is an optional amount in PHP typed into a text field. It affects only the ranking (dishes over budget stay in the list but rank lower) and never hides a dish. Filters never change saved preferences or the ranking. In the implementation the filters are applied in the Flutter app to the list already returned by POST /recipes/match, so the server does not receive them.
Explanation. Each recommendation explains why it appears, generated from the same data the engine used, for example core ingredients available out of total, substitutions used, how it matches the nutrition goal, and the estimated missing cost against the budget. If there is no goal or budget, it shows the ingredient fit and that no conflict exists with the user's foods-to-avoid settings. The internal score is not shown to the user.
3.8 Nutrition and Cooking Videos
Nutrition (Recipe_Nutrition) is stored per recipe, per serving, and marked as an estimate. It contains calories, protein, carbohydrates (total carbohydrate, fiber included), fat, fiber, sugar, and sodium, with the source (DOST-FNRI Food Composition Table, iFNRI online, with the access date) and an optional source note. The team computes dish totals in worksheets from per-ingredient values and stores only the final per-serving values. Ingredient-level nutrition is not stored in the database because recipe quantities use units that cannot be converted to exact weights. Nutrition describes the original recipe and does not change with serving adjustment or substitution.
Each recipe has at most one cooking video (Recipe_Videos): YouTube URL, YouTube video ID, channel name, video title, access date, and a thumbnail (filled from the video ID when the CSV cell is blank). The recipe's ingredients, quantities, and steps are based on this video, and the channel is credited under the player. The cooking screen embeds the video tutorial directly within the screen UI, allowing the user to watch the steps without leaving the application. Because current seed data (docs/sample_data) uses placeholder/dummy video URLs, the player component handles invalid/dummy links and offline states gracefully by displaying an informative preview thumbnail card. Real curated YouTube video IDs and channel credits will be populated during the full dataset expansion. Video playback requires an internet connection.
3.9 API Responsibilities, Two-Tier Ingredient Model, and Connectivity
Architecture of Responsibilities:
- FastAPI is authoritative for token issuance and validation, canonical ingredient validation, foods-to-avoid safety filtering, recipe matching, core completeness computation, personalized ranking, recommendation explanations, substitution validation, serving scaling, package optimization, and both cost calculations. Neither cost value is persisted as a fixed recipe attribute.
- Flutter is responsible for authentication UI, secure token storage (flutter_secure_storage), attaching Bearer tokens to outbound requests, silent token refresh interception, image selection and transmission, presentation-level result filtering (meal type, category, and nutrition tags), user review/editing of ingredient lists, and application state transitions. Flutter never evaluates food safety rules or computes cost optimization locally.

Two-Tier Ingredient Model (Confirmed vs. Adapted):
The architecture strictly decouples the user's global pantry session from per-recipe adaptations:
1. Confirmed Ingredient IDs (widget.confirmedIngredientIds): Established during initial photo detection review or manual quick-add on the Confirm Ingredients screen. These represent the user's reported available items and remain immutable during the recommendation browsing session. Reopening another recipe or dismissing a preview sheet always initializes the adaptation from this original confirmed list, ensuring no state leakage across recipes.
2. Recipe Adaptation Ingredient IDs (ingredient_ids passed to GET /recipes/{id} and POST /recipes/{id}/adapt): Established inside the Recipe Preview Sheet when the user toggles individual ingredient checkboxes ("Check off what you already have"). These adjustments apply strictly to that specific recipe adaptation. They do not alter the parent recommendation rankings or modify widget.confirmedIngredientIds.

Phase 1 is online-first. Offline caching and local matching are Phase 2.
Endpoints & Parameter Contracts:
POST /auth/register, /auth/login, /auth/refresh, /auth/logout (JSON body)
GET  /health
GET  /auth/me
GET  /me/preferences
PUT  /me/preferences (JSON body: allergy: list[str], dietary_pattern: list[str], nutrition_goal: str | None)
GET  /ingredients?q= (Query parameter: q: str | None)
GET  /ingredients/quick-add?include_detectable= (Query parameter: include_detectable: bool)
POST /detection/detect (multipart/form-data: file)
POST /recipes/match (JSON body: ingredient_ids: list[int], budget: float | None; safety filters and nutrition goal extracted from authenticated user)
GET  /recipes/{recipe_id} (Query parameters: ingredient_ids: list[int] via repeated ?ingredient_ids=..., desired_servings: int | None)
POST /recipes/{recipe_id}/adapt (JSON body: ingredient_ids: list[int], desired_servings: int | None, substitutions: dict[str, int], final: bool)
Detection is stateless: POST /detection/detect performs YOLOv8 inference and returns raw detection labels with confidences, saving no data to the server. The confirmed list is held by the client application. The backend validates every submitted ingredient ID and rejects inactive or unrecognized IDs with HTTP 400.
3.10 Testing Strategy
Unit tests cover: password hashing, token issuance and validation, refresh rotation and reuse detection, revocation, label normalization, duplicate handling, the foods-to-avoid hard filter (including allergens and dietary patterns introduced by substitutes), core versus non-core completeness, substitution, nutrition score, budget score, dynamic weights, tie-breaking, serving scaling, unit compatibility, price source priority, package selection, and cost calculation.
API integration tests use a test database with controlled seed data and cover protected endpoints rejecting missing, expired, and invalid tokens. Flutter tests cover confirmation, input validation, preference screens, loading, empty, error, and network states, token refresh, and video fallback.
Mocks are allowed for isolated tests but must not replace real verification for C2 or C11. The mock scenarios are kept in TESTING.md.
3.11 YOLOv8 Dependency
C0 to C2 may proceed while model training is ongoing. C3 requires a real runnable YOLOv8 artifact, its class-label list, label-to-canonical-ID mappings, inference configuration, and a confidence threshold with low-confidence handling.
Current artifact: backend/app/ml/best-2.pt, a 15-class YOLOv8 model (beef, cabbage, calamansi, carrot, chicken, egg, eggplant, fish, garlic, ladyfinger, onion, pork, shrimp, tomato, water_spinach). Every class is mapped to a canonical ingredient in docs/sample_data/detection_labels.csv. Machine learning is used only for this detection step. Recipe ranking is rule-based (see Section 3.12).
3.12 Terminology and Claims
These statements define how the system is described in the manuscript, the defense, and the user interface. They must match the implementation:
1. Rule-Based Personalized Ranking (Not Machine Learning): Machine learning in SakaLuto is strictly confined to YOLOv8 computer vision for ingredient detection. Recipe recommendation is an ingredient-aware, rule-based personalized ranking algorithm using deterministic weighted scoring and safety filtering. It is not a trained predictive or collaborative-filtering model.
2. Estimated Purchasing Costs (Not Real-Time Market Prices): Cost figures produced by the system represent estimated ingredient purchasing costs derived from date-stamped reference price tables (DA Bantay Presyo and local supermarket monitoring in San Jose del Monte, Bulacan), not live web scraping or dynamic market feeds.
3. Static Per-Serving Baseline Nutrition (Not Dynamic Nutrient Synthesis): Nutritional values are stored per serving as estimates for the baseline recipe formulation (derived from DOST-FNRI Food Composition Tables). While serving scaling dynamically updates required ingredient weights, per-serving macronutrient and calorie estimates describe the original recipe and are not recalculated after substitutions.
4. Presence-Only Availability Model (Not Inventory Management): The system detects and tracks the binary presence of canonical ingredients, not measured household weights or volumes. Users visually verify required quantities in the preview sheet and uncheck items they lack in sufficient quantity.
5. Safety Filtering as Hard Pre-Filter Constraint: Allergens and dietary patterns are boolean safety constraints. Conflicting recipes are eliminated at the database query level and never receive a lower ranking score.
6. Ingredient-List-Based Dietary Classification (Not Religious or Third-Party Certification): Dietary flags (Vegetarian, Vegan, Halal-friendly) are derived strictly from recipe ingredient and substitute classifications. They do not constitute formal commercial certifications, and product-level manufacturing cross-contamination must always be verified by consumers on commercial packaging.
7. Per-Recipe Package Optimization (Not Global Shopping Optimization): Package cost minimization selects the lowest-cost package combination for an individual recipe adaptation, without aggregating shared ingredients across multiple recipes or shopping baskets.
Ranking weights are initial heuristic parameters. Validation plan: (1) compare the top 3 and top 5 results of the proposed weights (completeness 0.60, nutrition 0.25, budget 0.15, and the other dynamic combinations in Section 3.7) against a completeness-only baseline and an equal-weight baseline on fixed scenarios (complete or partial ingredient sets, with and without a budget, with and without a nutrition goal); (2) check that safety filtering is unaffected by the weights; (3) have target users or cooking and nutrition evaluators rate the top results for the same scenarios (for example Precision at 3 and a 5-point relevance rating); (4) change the weights only if the evaluation shows a better result, and record the final values in DATA_METHODOLOGY.md.
4. Implementation Checkpoints
C0 to C4 are unchanged from the previous spec. C5 to C11 are new.
C0: Project Foundation
FastAPI, PostgreSQL, SQLAlchemy, migrations, environment configuration (including JWT secrets, never committed), and a health endpoint. Flutter project with Android and iOS targets and basic navigation. Done when Flutter launches, FastAPI starts, and the database connects.
C1: Core Database
Users, Ingredients, Ingredient_Detection_Labels, Recipes, Recipe_Ingredients, Substitutes, and Ingredient_Prices with models, migrations, and seed data. Done when a recipe can be retrieved with its ingredients, substitutions, and price options.
C2: Authentication and Authorization
Registration, login, access-token validation as a reusable dependency, refresh with rotation, server-side refresh tracking, reuse detection, logout, and rate limiting. Flutter login and registration, secure token storage, automatic token attachment, silent refresh, and logout. Done when a user can register, log in, call protected endpoints, silently refresh, and log out, with passwords always hashed and refresh tokens always rotated and revocable.
C3: Ingredient Detection
Authenticated image upload, image validation, YOLOv8 loading and inference, detection response with confidence, and label-to-ingredient resolution through the detection labels table. Invalid images and inference failures are handled gracefully. Done when a real image returns real detections in Flutter.
C4: Ingredient Confirmation
Detection display (each detected row shows its confidence as a percentage, with a Check this marker below 50 percent), removal, correction from the catalog, manual addition, duplicate merging, and an explicit Confirm step. Detections start accepted, and unresolved detections block Confirm until mapped or removed. Manual addition has a search box over the whole catalog and quick-add chips: a row of the most used non-detectable ingredients (about 10, ranked by how many recipes use them as core, plus any non-scannable main ingredient such as noodles, with a See all link to the full list of non-scannable ingredients) and a row of basics (salt, pepper, cooking oil). Chips never preselect anything. The search box reaches every catalog ingredient, so any condiment missing from the chips is added there. The Home screen offers two ways to start: scan or upload a photo, or enter ingredients by hand. The manual path opens the same review screen with an empty list, the search box, and quick-add chips that also include common detectable ingredients. Both paths end at the same Confirm step. On the manual path there is no detection call, manually added items show no confidence percentage, and Confirm needs at least one ingredient. Done when the app produces a validated list of canonical ingredient IDs independent of raw model output.
C5: Schema v3 and Seed Data
Migrate to the v3 schema: User_Preferences, Refresh_Tokens, the single core flag on Recipe_Ingredients, recipe category, allergen and dietary arrays on Recipes, Recipe_Nutrition, Recipe_Videos, and the updated Ingredient_Prices (source enum, price_date). Seed the 22-dish recipe set below (built in two tiers), about 25 to 35 detectable ingredients, substitutes, nutrition values, video links, and the first price collection from the controlled sources. Seed validation checks that every recipe has a core ingredient, that substitutes differ from the original and have no dish-defining originals, and that allergen and dietary arrays follow the safety derivation.
Implementation note: the current seed (docs/sample_data) holds 8 starter dishes (Adobong Manok, Adobong Baboy, Adobong Kangkong, Sinigang na Hipon, Daing na Bangus, Beef Kare-Kare, Tortang Talong, Pancit Bihon) with mock reference data. The remaining dishes of the 22-dish target set are pending, and prices and nutrition must be replaced by the collected values described in DATA_METHODOLOGY.md before the defense.
Recipe set (22 dishes). It is built in two tiers, so the app works as soon as Tier 1 is seeded. Tier 2 is added as time allows, with no code changes.
Tier 1 (15): Adobong Manok, Tinolang Manok, Chicken Afritada, Adobong Baboy, Sinigang na Baboy, Menudong Baboy, Beef Kare-Kare, Beef Caldereta, Sinigang na Hipon, Paksiw na Isda, Daing na Bangus, Adobong Kangkong, Pinakbet, Tortang Talong, Pancit Bihon.
Tier 2 (7): Pork Giniling, Beef Mechado, Sarciadong Isda, Chop Suey, Ginisang Sayote, Ginisang Monggo, Pancit Canton.
By category: Chicken 3, Pork 4, Beef 3, Seafood 4, Vegetable 6, Noodles 2.
Dishes whose main ingredient cannot be scanned (Ginisang Monggo, Pancit Bihon, Pancit Canton) need at least two other detectable core ingredients. Choose meatless videos for at least Adobong Kangkong and Tortang Talong, so the vegetarian filter returns results.
C6: Preferences and Hard Filter
GET and PUT /me/preferences, the preferences screens in Flutter (changes are saved with a Save button), and the foods-to-avoid hard filter. Done when a user with an allergy or dietary pattern never receives a conflicting recipe, including conflicts introduced by substitutes.
C7: Recipe Matching
Core versus non-core handling, substitution status, missing ingredient detection, and completeness. Done when a confirmed ingredient list produces correct statuses, missing lists, and completeness for known recipes.
C8: Personalized Recommendation
Nutrition score and tags, budget score, dynamic weights, deterministic tie-breaking, explanations, result filters (chips for meal type, category, and nutrition tags), a budget text field, and the recommendation list UI. Each card shows the core completeness as a count (for example 4/7 core ingredients) without listing the missing ingredients, plus dietary chips for the patterns the recipe satisfies (Vegan replaces Vegetarian when both apply; tapping a chip shows a short explanation of why it applies) and a few nutrition tags. Missing and optional ingredients appear on the recipe preview. The card's estimated cost is for the recipe's base servings and says so. Done when the same input always produces the same ranking, unused factors never affect the score, and the controlled scenarios in TESTING.md pass.
C9: Recipe Preview and Adaptation
Available and missing ingredient lists (missing core ingredients first, then an Optional group for missing non-core ones, and an Optional tag beside every non-core ingredient), substitution display, nutrition with tags, dietary chips (tap for the explanation) and a standing note that they are based on the listed ingredients, estimated cost with price dates, buy or substitute selection for each missing ingredient (recipe-specific substitutes only, buy by default), serving adjustment with scaled quantities, both cost values recalculated whenever servings or choices change, allergens (including those in possible substitutes, with the check-product-labels note), and a Let's cook button. The preview opens as a sheet over the recommendation list that covers about 70 to 80 percent of the screen. It does not show the cooking steps or the video. Done when the preview sheet shows all required information accurately for the user's confirmed ingredients.
Implementation note: the sheet shows the dish name, description, and one metadata line (meal types, difficulty, cook time), then Still to Buy, Total Dish Cost, and Matched (core ingredients), a compact servings stepper, and a single INGREDIENTS checklist. Ingredients in the confirmed list start checked and are shown in green with Have it. Unchecked core ingredients show their own estimated cost, and unchecked non-core ingredients show Optional. When the user checks or unchecks an ingredient, Still to Buy and Matched update immediately in the app from the per-ingredient estimated_cost returned by the server, and the checked IDs are sent to the adapt endpoint so the server stays authoritative. An ingredient with recipe-specific substitutes in the user's list shows an Alternative line with Buy and Use Instead choices.
C10: Cooking Screen
The cooking screen opens from the Recipe Preview Sheet's "Let's Cook" button after an adaptation confirmation dialog summarizing servings, items to buy, and active substitutions.
- Screen Design: Formatted as a clean, static digital cookbook guide. Displays RECIPE OVERVIEW (servings, cook time, difficulty), IN-APP EMBEDDED VIDEO (interactive video player with channel attribution and title, with placeholder fallback for dummy sample URLs or offline state), INGREDIENTS (a static bulleted list displaying ingredient names and quantities, with substituted items clearly shown as "Substitute (replaces Original)"; no interactive checkboxes or pantry badges), and numbered COOKING STEPS (zero-padded "01", "02" cards).
- Unified Navigation & Exit Flow: The cooking session is client-side only; no active cooking session state is stored on the server.
  1. The navigation stack is replaced upon entering (pushReplacement), preventing standard back-navigation to the recommendation matches list.
  2. The Android hardware/system back button is intercepted via PopScope(canPop: false), triggering an exit confirmation dialog ("Start Over?").
  3. The top app bar provides a "Start Over" action button, and the bottom of the screen provides a full-width "Finish Cooking & Return Home" button. Both trigger the same exit dialog and execute Navigator.popUntil((route) => route.isFirst), safely returning the user to the Home screen and clearing transient session state.
Done when a user can start cooking from the preview and see the steps and the embedded video (or placeholder card for dummy links) for the recipe they adapted.
C11: End-to-End Core Flow
The complete flow works with the real Flutter app, FastAPI backend, PostgreSQL database, and YOLOv8 model, from a freshly registered account, without hard-coded mock data. Done when a real user completes the whole Phase 1 journey.
5. Phase 1 Stabilization
After C11, no major Phase 2 feature starts until the core has been reviewed.
Functional testing: valid and invalid images, empty and incorrect detections, manual and duplicate ingredients, recipes with non-core ingredients, recipes with nothing missing or many missing, missing price data, invalid and extreme serving counts, unsupported substitutions, allergy and dietary users, nutrition goal users, budget and filter combinations.
Backend testing: API validation, database relationships, business logic, ranking, cost, serving calculations, error handling.
Frontend testing: loading, error, empty, and network states, navigation, input, unexpected responses, video fallback.
Security review: hashing algorithm and cost factor, JWT key strength and storage, token expiry, refresh rotation and reuse detection, revocation, rate limiting, file upload validation, request validation, secrets, database credentials, API exposure, error-message leakage.
6. Phase 1 Definition of Done
Phase 1 is complete only when all of the following hold:
Flutter, FastAPI, and PostgreSQL run together and the v3 schema is implemented.
Users register and log in, passwords are always hashed, protected endpoints reject bad tokens, refresh tokens rotate and are revocable, and login and refresh are rate-limited.
Users can save allergies, dietary patterns, and an optional nutrition goal.
YOLOv8 detection works with real images, and users can review, edit, add, and confirm ingredients. Users can also start without a photo by entering ingredients by hand, and both paths use the same review and Confirm step.
Recipes that conflict with foods-to-avoid settings are never recommended.
Matching works against the real database, with correct core completeness and substitution handling.
Ranking uses the applicable dynamic formula, is deterministic and tested, and unused factors do not affect the score.
Recommendations are explained, and the internal score is not shown.
The meal type, category, and nutrition chips work, the budget text field changes the ranking, and none of them change saved preferences.
The recipe preview shows available and missing ingredients, nutrition and tags, estimated cost, and allergens, and the cooking screen displays the recipe video in an embedded player (with thumbnail and placeholder fallback for offline or dummy links).
Buy or substitute decisions, recipe-specific substitution rules, serving scaling, and both cost values work and update correctly.
The cooking screen shows the steps and the video for the adapted recipe, and the user cannot return to the recommendations except by starting over.
Core backend logic and critical frontend behavior have automated tests, and end-to-end testing has been done from a fresh account.
No known critical blocker remains in the core user journey.
7. Phase 2: Product Extensions
Phase 2 begins only after Phase 1 stabilization and reuses the Phase 1 domain model, matching engine, and auth system. Planned features: Ingredient Catalog and Explore, a saved list of ingredients the user usually has, dedicated price tab with history, Shopping List, Favorites, Cooking History, offline caching, multiple nutrition goals and macro targets, and ML feedback with retraining and model versioning.
8. Phase 3: Long-Term Features
Phase 3 begins only after Phase 2 is stable. Planned features: pantry and inventory tracker, weekly meal planner, guided cooking mode, leftover-to-new-dish suggestions, unit converter, grocery cost optimizer, and dish-photo-to-budget-adjusted-recipe generation. Medical condition-based recommendations are not planned. Phase 3 does not influence Phase 1 beyond reasonable architectural compatibility.
9. Checkpoint Rules
Each checkpoint follows this workflow: understand, inspect the existing implementation, plan, implement, test, review, then mark complete. A checkpoint is complete only when its acceptance criteria are implemented and verified.
Codex must not:
Skip checkpoints without justification.
Implement multiple unrelated checkpoints simultaneously.
Start Phase 2 work while Phase 1 has unresolved critical issues.
Mark a checkpoint complete without verification.
Replace real functionality with mocks to satisfy a checkpoint.
Introduce future features unnecessarily.
Codex should:
Keep each checkpoint focused and run the relevant tests.
Report what was completed, what was not, and any blockers.
Explain important technical decisions.
Preserve the existing architecture unless a change is justified.
10. Supporting Documents
DATA_METHODOLOGY.md: nutrition tag thresholds and goal scoring, core and non-core marking rules, allergen and dietary derivation, the Region 3 aggregation rule, and the price collection schedule.
TESTING.md: planned mock dataset scenarios (core versus non-core, substitution, allergens introduced by substitutes). Not written yet. Until it exists, the scenarios are covered by the automated tests in backend/tests.
DATABASE_SCHEMA.md: table, column, and ENUM definitions.
Data Gathering Guide: how the team collects images, recipes, nutrition, and prices.
UI/UX Brief: the screens, flow, and wording for the design team.
11. Current Development Target
Current target: Phase 1, Core Application
Next checkpoint: C11, End-to-End Core Flow, followed by Phase 1 Stabilization (Section 5)
C0 to C10 are implemented (Section 12). Do not begin Phase 2 or Phase 3 until Phase 1 has passed its Definition of Done.
12. Implementation Status (Target vs. Implemented vs. Verified)
Last updated October 31, 2026. This status matrix distinguishes target specifications, current codebase implementation, and automated/manual verification.

| Checkpoint / Feature | Target Specification | Current Implementation | Verification Status |
| :--- | :--- | :--- | :--- |
| **C0: Foundation** | FastAPI + PostgreSQL + Flutter | FastAPI 0.115, SQLAlchemy 2.0, PostgreSQL, Flutter 3.x | Verified (Automated startup tests) |
| **C1: Database Schema** | v3 relational schema & enums | 8 core tables with alembic migrations & PostgreSQL enums | Verified (Migration & query tests) |
| **C2: Authentication** | Production-oriented JWT + Refresh rotation | JWT (15 min) + hashed refresh (7 days) + reuse detection + rate limiting | Verified (10 API integration tests) |
| **C3: Detection** | YOLOv8 inference with confidence scores | Fine-tuned 15-class model (`best-2.pt`) | Verified (Pytest unit & inference tests) |
| **C4: Confirmation** | Review, quick-add, manual entry, edit | Interactive UI with categorized chips, + modal, Check this marker | Verified (Flutter widget & flow tests) |
| **C5: Seed Data** | 22 Filipino dishes & real pricing | 8 starter dishes in `sample_data` (Mock reference pricing & FNRI) | Verified (Seed validation tests passing) |
| **C6: Safety Filtering** | Foods-to-avoid hard boolean filter | Database query-level filtering (`~overlap` for allergens, `contains` for diets) | Verified (Pytest allergy & diet tests) |
| **C7: Matching** | Core completeness & substitution | Presence matching, core completeness ratio, recipe-specific substitutes | Verified (Pytest matching service tests) |
| **C8: Recommendation** | Dynamic weighted ranking & explanations | Dynamic formulas (60/25/15, 70/30, 75/25, 100), 6-level tie-breaking | Verified (Pytest ranking & Flutter tests) |
| **C9: Preview & Adapt** | Serving scaling, real-time checklist | Real-time `Still to Buy` & `Matched` recalculation, square stepper, buy/sub | Verified (Flutter widget & adapt tests) |
| **C10: Cooking Screen** | Static cookbook guide + embedded video | Numbered steps (`01`, `02`), embedded video player (with placeholder fallback for dummy links), PopScope exit dialog | Verified (Flutter widget tests passing) |
| **C11: Core Flow** | Fresh account real-device verification | Code complete end-to-end | Pending manual fresh-account device run |

Automated Verification Benchmark:
- Backend: `pytest` — 98 unit and integration tests passing.
- Frontend: `flutter test` — 12 widget and flow tests passing.
- Static Analysis: `flutter analyze` — 0 issues found.

Known Scope Boundaries & Work Ahead of Defense (v4 Target):
1. Target Dishes: Expand from the 8 starter dishes to the full 50-dish curated catalog.
2. Empirical Price, Nutrition & Allergen Sourcing: Replace mock reference data with surveyed SJDM market prices, validated FNRI FCT tables, commercial product label notes (allergen_source_note), and RND sign-off.
3. Weight & AI Comparison Evaluation: Execute empirical ablation tests (Section 3.12) plus a 10-15 scenario comparison benchmark against general LLMs (allergen safety, determinism, SJDM price accuracy).
4. Curated Video Dataset: Replace placeholder/dummy video URLs in seed data with verified YouTube video IDs and channel attributions.
5. v4 Feature Implementation: Complete Steps 1-7 tracked in docs/V4_FEATURE_PLAN.md (RA 10173 encryption, Big 9 + avoidance filtering, Safety Shield UI, Drift offline Market List, Recipe Catalog, Pantry Staples, User_Recipe_Plans lifecycle).
