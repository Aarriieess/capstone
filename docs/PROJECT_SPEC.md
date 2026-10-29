SakaLuto Project Spec: Implementation Checkpoints
Version 3, October 7, 2026. Based on the original PROJECT_SPEC.md, extended with user preferences, personalized recommendation, and cooking videos.
0. What Changed From the Previous Spec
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
Phase 1 uses full, production-grade authentication, not a demo or single-user bypass. This is a deliberate learning goal.
Users stores user_id (UUID), email, password_hash, display_name, is_active, created_at. Raw passwords are never stored. Passwords are hashed with a strong, salted algorithm (bcrypt or argon2), and hashes are never logged.
Access tokens are short-lived JWTs (about 15 to 30 minutes), validated on every protected request for signature, expiry, and subject.
Refresh tokens are longer-lived (about 7 to 30 days) and used only to obtain a new access token.
Rotation: every successful refresh issues a new refresh token and invalidates the one just used. Reuse of an already-rotated token revokes the user's whole token family.
Revocation: refresh tokens are tracked server-side (hashed, in a Refresh_Tokens table) so logout, password change, or suspected compromise can invalidate a session.
Rate limiting applies to login and refresh endpoints.
Password rules: minimum length validation on registration.
All endpoints other than registration, login, refresh, and the health check require a valid access token. A missing, malformed, or expired token is rejected with 401 before any business logic runs.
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
3.6 User Preferences and Foods to Avoid
Saved preferences are stored in User_Preferences (one row per user, created at registration; every field is optional and can be NULL, so the user can skip preferences entirely):
allergy: a list of allergens. Supported: Fish, Shellfish, Peanut, Egg, Soy, Wheat.
dietary_pattern: a list of patterns. Supported: Vegetarian, Vegan, Halal-friendly (stored as HALAL).
nutrition_goal: one optional goal. Supported: Balanced, High Protein, Low Sodium, Low Fat, Low Sugar, Low Carb, High Fiber, Low Calorie.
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
Budget score. Used only when the user supplies a budget for the request. It compares the budget with the missing core-ingredient cost at the recipe's base servings:
budget_score = 1.0 if cost <= budget
             = max(0, 1 - (cost - budget) / budget) otherwise
A recipe with unavailable cost receives a budget score of 0, so it is never treated as cheap. Recipes above the budget are not removed.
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
Result filters are temporary and apply to the current results only: meal type (Breakfast, Lunch, Dinner, Merienda), recipe category (Chicken, Pork, Beef, Seafood, Vegetable, Noodles), and nutrition tags (the seven tags), all shown as chips. Chips within meal type or category match any selected value, nutrition tags must all match, and different groups combine with and. The budget is not a chip: it is an optional amount in PHP typed into a text field. It affects only the ranking (dishes over budget stay in the list but rank lower) and never hides a dish. Filters never change saved preferences or the ranking.
Explanation. Each recommendation explains why it appears, generated from the same data the engine used, for example core ingredients available out of total, substitutions used, how it matches the nutrition goal, and the estimated missing cost against the budget. If there is no goal or budget, it shows the ingredient fit and that no conflict exists with the user's foods-to-avoid settings. The internal score is not shown to the user.
3.8 Nutrition and Cooking Videos
Nutrition (Recipe_Nutrition) is stored per recipe, per serving, and marked as an estimate. It contains calories, protein, carbohydrates (total carbohydrate, fiber included), fat, fiber, sugar, and sodium, with the source (DOST-FNRI Food Composition Table, iFNRI online, with the access date) and an optional source note. The team computes dish totals in worksheets from per-ingredient values and stores only the final per-serving values. Ingredient-level nutrition is not stored in the database because recipe quantities use units that cannot be converted to exact weights. Nutrition describes the original recipe and does not change with serving adjustment or substitution.
Each recipe has at most one cooking video (Recipe_Videos): YouTube URL, YouTube video ID, channel name, video title, access date, and a thumbnail (filled from the video ID when the CSV cell is blank). The recipe's ingredients, quantities, and steps are based on this video, and the channel is credited under the player. The cooking screen embeds the YouTube video in an in-app player using the YouTube embed form of the URL. If embedding is unavailable or disabled by the uploader, the screen shows the thumbnail and opens the link externally. Delivery order: C10 ships the thumbnail with an Open in YouTube button, which is also the fallback. The embedded player is added after C11 passes, loads only when the user taps the thumbnail, and is not required for the Phase 1 Definition of Done. Video playback requires an internet connection.
3.9 API Responsibilities and Connectivity
FastAPI is authoritative for token issuance and validation, canonical ingredient validation, the hard filter, matching, completeness, ranking, filtering, explanation, substitution validation, serving scaling, package selection, and both cost values. Neither cost is persisted as a recipe price.
Flutter is responsible for the login and registration UI, secure token storage (not plain shared preferences), attaching the access token, silent token refresh, logout, image selection and upload, presentation, user edits, submission of confirmed canonical IDs and adaptation choices, and loading, empty, error, and network states. Flutter does not reproduce core business rules.
Phase 1 is online-first. Offline caching and matching are Phase 2.
Endpoints:
POST /auth/register, /auth/login, /auth/refresh, /auth/logout
GET  /health
GET  /me
GET  /me/preferences
PUT  /me/preferences
GET  /ingredients?q=
GET  /ingredients/quick-add?include_detectable=
POST /detect
POST /recommendations      (ingredient_ids, optional budget, optional filters)
GET  /recipes/{id}         (ingredient_ids, desired_servings)
POST /recipes/{id}/adapt   (ingredient_ids, desired_servings, buy or substitute choices, final)
Detection is stateless: POST /detect returns detections and stores nothing. The confirmed list is held by the app and sent as ingredient IDs. The server validates every ID and rejects unknown or inactive ones. Recipe and recommendation responses include, for each ingredient, its status (available, substituted, or missing) and its core flag, so the app can group and tag ingredients without reproducing business rules. The adapt endpoint is called whenever the user changes the servings or a buy or substitute choice in the preview, and it returns scaled quantities, statuses, and both costs. When final is set (Let's cook), it also returns the cooking steps and the video for the cooking screen.
3.10 Testing Strategy
Unit tests cover: password hashing, token issuance and validation, refresh rotation and reuse detection, revocation, label normalization, duplicate handling, the foods-to-avoid hard filter (including allergens and dietary patterns introduced by substitutes), core versus non-core completeness, substitution, nutrition score, budget score, dynamic weights, tie-breaking, serving scaling, unit compatibility, price source priority, package selection, and cost calculation.
API integration tests use a test database with controlled seed data and cover protected endpoints rejecting missing, expired, and invalid tokens. Flutter tests cover confirmation, input validation, preference screens, loading, empty, error, and network states, token refresh, and video fallback.
Mocks are allowed for isolated tests but must not replace real verification for C2 or C11. The mock scenarios are kept in TESTING.md.
3.11 YOLOv8 Dependency
C0 to C2 may proceed while model training is ongoing. C3 requires a real runnable YOLOv8 artifact, its class-label list, label-to-canonical-ID mappings, inference configuration, and a confidence threshold with low-confidence handling. C3 is complete only when the real Flutter, FastAPI, YOLOv8, Flutter flow works.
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
Migrate to the v3 schema: User_Preferences, Refresh_Tokens, the single core flag on Recipe_Ingredients, recipe category, allergen and dietary arrays on Recipes, Recipe_Nutrition, Recipe_Videos, and the updated Ingredient_Prices (source enum, price_date). Seed the 22-dish recipe set below (built in two tiers), about 25 to 35 detectable ingredients, substitutes, nutrition values, video links, and the first price collection from the controlled sources. Seed validation checks that every recipe has a core ingredient, that substitutes differ from the original and have no dish-defining originals, and that allergen and dietary arrays follow the safety derivation. Done when the seed loads cleanly and the validation passes.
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
Available and missing ingredient lists (missing core ingredients first, then an Optional group for missing non-core ones, and an Optional tag beside every non-core ingredient), substitution display, nutrition with tags, dietary chips (tap for the explanation) and a standing note that they are based on the listed ingredients, estimated cost with price dates, buy or substitute selection for each missing ingredient (recipe-specific substitutes only, buy by default), serving adjustment with scaled quantities, both cost values recalculated whenever servings or choices change, allergens (including those in possible substitutes, with the check-product-labels note), and a Let's cook button. The preview opens as a sheet over the recommendation list that covers about 70 to 80 percent of the screen. It does not show the cooking steps or the video. Done when the preview sheet shows all required information accurately for the user's confirmed ingredients, and the user can choose to buy or substitute and change the serving count, with quantities and costs updating correctly (test 4 to 2 and 4 to 8 servings).
C10: Cooking Screen
The cooking screen opens from Let's cook, after a confirmation dialog that summarizes the choices (recipe, servings, items to buy, substitutions) and warns that the user cannot return to the recommendations. It shows the recipe name, the final ingredient list with the quantities, substitutions, and servings chosen in the preview (distinguishing ingredients already available, to be purchased, and replaced), the cooking steps, and the embedded cooking video with its fallback. No further adjustments are made on this screen. The navigation stack is replaced, so the back action does not return to the recommendation list. The only way out is Start over, which returns to Home to scan a new photo or enter ingredients again. Nothing is saved on the server, so if the app is closed the user starts over. Done when a user can start cooking from the preview and see the steps and the video for the recipe they adapted.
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
The recipe preview shows available and missing ingredients, nutrition and tags, estimated cost, and allergens, and the cooking screen shows the video thumbnail with a working Open in YouTube button (the embedded player is a stretch goal after C11).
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
TESTING.md: mock dataset scenarios, including core versus non-core, substitution, and allergens introduced by substitutes. To be written before C8.
Database schema document: table and column definitions.
Data Gathering Guide: how the team collects images, recipes, nutrition, and prices.
UI/UX Brief: the screens, flow, and wording for the design team.
11. Current Development Target
Current target: Phase 1, Core Application
Next checkpoint: C5, Schema v3 and Seed Data
Progress through C5 to C11 sequentially. Do not begin Phase 2 or Phase 3 until Phase 1 has passed its Definition of Done.


