SakaLuto — Implementation Checkpoints
1. Purpose

SakaLuto development is divided into implementation checkpoints.

These checkpoints are different from the long-term product phases described in the Product Vision.

Product phases define what features belong to the long-term SakaLuto roadmap.
Implementation checkpoints define the order in which the application is built and verified.

The goal is to ensure that the application reaches a working, testable state continuously rather than having all features implemented at the end.

2. Phase 1 — Core Application

Status: IMMEDIATE PRIORITY

Phase 1 is the complete core SakaLuto experience required for the Capstone 1 defense.

No Phase 2 or Phase 3 feature should receive significant implementation effort until the Phase 1 core is functional and verified.

The Phase 1 core is:

Image
  ↓
Ingredient Detection
  ↓
Validation
  ↓
User Editing
  ↓
Confirmation
  ↓
Recipe Matching
  ↓
Recipe Ranking
  ↓
Recipe Selection
  ↓
Missing Ingredients
  ↓
Buy / Substitute
  ↓
Serving Adjustment
  ↓
Cost Calculation
  ↓
Final Recipe

## Phase 1 Technical Rules

### Ingredient Availability and Canonical Identity

Phase 1 uses a presence-only availability model. A user-confirmed canonical ingredient ID means that ingredient is available; Phase 1 does not collect, infer, or validate pantry quantities. Confirmed ingredient IDs are de-duplicated for matching and cost calculations.

`Ingredients` stores canonical ingredient identity only. Each ingredient has a stable ID, canonical name, display name, and active/inactive state. It does not store a direct price.

YOLO labels and manual-entry aliases must resolve through a label-mapping record to a canonical ingredient ID. A mapping records its source label, canonical ingredient ID, source type (for example, `yolo` or `manual_alias`), and active state. Unknown detections may be shown for review, but must be mapped to a canonical ingredient or removed before confirmation. Phase 1 correction means selecting a canonical catalog ingredient; it does not support free-text ingredients outside that catalog.

### Recipe, Recipe Ingredient, and Substitution Data

Each recipe stores a stable ID, name, `base_servings`, cooking instructions, meal type, difficulty, cook time in minutes, and active state. Every curated recipe must have at least one required ingredient.

Each `Recipe_Ingredient` connects a recipe to a canonical ingredient and stores the quantity for that recipe's `base_servings`, recipe unit, required/optional status, identity-critical status, and an optional display note for qualitative quantities such as "to taste." Recipe quantity and purchasable package quantity are separate concepts.

Optional ingredients do not reduce completeness, do not appear in the default required missing-ingredient list, and do not contribute to required missing-ingredient cost. They may be displayed separately as optional enhancements.

Substitutions are recipe-specific. A substitution belongs to a particular `Recipe_Ingredient` and stores the allowed substitute canonical ingredient, an optional quantity multiplier (default `1`), and active state. Identity-critical recipe ingredients cannot be substituted.

In Phase 1, a user-selected substitute must already be in the confirmed ingredient list. It replaces the missing original ingredient in the final ingredient list and removes the original from the required purchase list. Phase 1 does not automatically recommend or purchase substitutions, and it does not rewrite cooking instructions after a substitution.

### Curated Package Pricing and Cost Calculation

Phase 1 uses curated Philippine reference prices, not real-time retailer prices. All displayed prices are estimates.

Each `Ingredient_Price_Option` belongs to one canonical ingredient. It stores a package quantity, measurement unit, optional package label (such as bottle, can, sachet, or pack), PHP reference price, price source, last-updated date, and active state. An ingredient can have multiple price options.

A package label describes how an item is sold. Package quantity and measurement unit define how much usable ingredient it contains. For example, a 150 g bottle can satisfy a recipe requiring grams. A record represented only as "1 bottle" cannot satisfy a recipe quantity in grams unless it also supplies a compatible net quantity.

Phase 1 supports these measurement dimensions:

- Mass: `g`, `kg`
- Volume: `ml`, `l`
- Count: `piece`

Package labels such as `bottle`, `can`, `pack`, and `sachet` are descriptive; they do not independently establish a conversion between measurement dimensions.

Phase 1 has two calculated cost values. Neither is stored as a static field on `Recipes`.

**Total estimated purchase cost** is the estimated cost of purchasing required package quantities for all required recipe ingredients at the selected `desired_servings`, regardless of what the user currently has available. A selected valid substitute is used in place of its original recipe ingredient for this calculation. It is returned for recipe-result and recipe-detail display and is recalculated when servings or substitutions change.

**Missing required-ingredient cost** is the estimated cost of purchasing only required ingredients that are not currently available to the user. It remains the primary cost value for recipe ranking and budget filtering.

For each required ingredient included in either calculated cost, cost calculation must:

1. Use the scaled recipe quantity for the user's desired serving count.
2. Retrieve active PHP price options for that ingredient.
3. Convert compatible units to a common unit within the same dimension.
4. Select the lowest-cost combination of available package options whose compatible total quantity satisfies or exceeds the scaled recipe requirement.
5. Return selected package options, package counts, total estimated cost, and excess purchased quantity.

Package-cost optimization applies only to the current recipe adaptation. Phase 1 does not optimize purchases across multiple recipes, shopping lists, or grocery baskets.

If no active compatible price option exists, the applicable calculated cost is `unavailable`, never zero. The item and its unavailable estimate must be shown clearly. Optional ingredients are excluded from both calculated cost values.

### Serving Adjustment

`base_servings` is persistent recipe data. Recipe-ingredient quantities are stored for that base serving count and must never be modified by serving adjustment.

`desired_servings` is runtime request/adaptation state. When a user selects it, FastAPI creates adapted quantities using:

```text
scaling_factor = desired_servings / base_servings
scaled_quantity = recipe_quantity x scaling_factor
```

The scaling factor must propagate consistently to numeric ingredient quantities, missing-ingredient purchase requirements, estimated missing-ingredient cost, and total estimated purchase cost. The package-pricing calculation must use the scaled recipe quantity. When nutrition/macros are introduced in a later phase, they must use the same scaling factor.

Phase 1 accepts positive integer desired serving counts. Numeric quantities are stored and calculated as decimals; qualitative quantities such as "to taste" are unchanged. The UI may round for display only. Invalid, zero, negative, or unreasonably large serving counts must be rejected.

### Matching, Ranking, and Filtering

Completeness is calculated from required ingredients only:

```text
available required ingredients / total required ingredients x 100
```

Phase 1 returns curated recipes in deterministic ranked order, including recipes with low or zero completeness. Ranking priority is:

1. Higher match percentage.
2. Lower known required missing-ingredient cost.
3. Lower required missing-ingredient count.
4. Easier difficulty.
5. Shorter cook time.
6. Ascending recipe ID as the stable final tie-breaker.

Recipes with unavailable required pricing must be handled deterministically and must not appear cheaper than recipes with known cost. The budget filter uses estimated cost of required missing ingredients for the selected desired serving count. Recipes with unavailable required pricing do not satisfy a numeric budget filter.

Total estimated purchase cost must not replace missing required-ingredient cost in ranking or budget filtering. Recommendation prioritizes current ingredient fit and the additional purchasing required from the user.

Meal types and difficulty use controlled Phase 1 values.

### API Responsibilities and Connectivity

FastAPI is authoritative for canonical ingredient validation and normalization, matching, completeness calculation, ranking, filtering, substitution validation, serving scaling, package selection, and calculated cost values. API responses return total estimated purchase cost and missing required-ingredient cost as calculated domain values; neither is persisted as a static recipe price. Flutter is responsible for image selection/upload, presentation, user edits, submission of confirmed canonical IDs and adaptation choices, and loading/empty/error/network states. Flutter must not independently reproduce core business rules.

Phase 1 is online-first. Detection, recipe retrieval, matching, ranking, filtering, substitution validation, and cost calculation require the backend API. Flutter must provide loading, retry, and network-error states. Offline caching, offline matching, and local storage of core data remain Phase 2 features.

### Testing Strategy

Phase 1 must include unit tests for label normalization, duplicate handling, matching, completeness, ranking, substitution validation, serving scaling, unit compatibility, package selection, and cost calculation. API integration tests must use a test database and controlled seed data. Flutter tests must cover critical confirmation, input validation, loading, empty, error, and network-failure states.

Mocks or stubs are allowed for isolated unit, UI, and API-boundary tests, but must not replace real functionality verification for C2 or C8.

### YOLOv8 Dependency

C0 and C1 may proceed while model training is ongoing. C2 requires a real runnable YOLOv8 model artifact, its class-label list, mappings from model labels to canonical ingredient IDs, inference runtime/model-loading configuration, and a confidence threshold with low-confidence handling. C2 cannot be complete until the real Flutter-to-FastAPI-to-YOLOv8-to-Flutter flow works.

3. Core Implementation Checkpoints
Checkpoint C0 — Project Foundation
Goal

Establish a clean, runnable development environment.

Backend
FastAPI project initialized.
Application starts successfully.
PostgreSQL connection configured.
SQLAlchemy configured.
Database migration strategy established.
Environment configuration established.
Basic health endpoint available.
Frontend
Flutter project initialized.
Android and iOS targets configured.
Application launches successfully.
Basic navigation structure established.
Verification

The project must be runnable locally before proceeding.

Completion condition:

Flutter app launches
+
FastAPI starts
+
PostgreSQL connection succeeds

C0 additionally establishes environment-based configuration without committing secrets, Flutter API environment configuration, and basic navigation. YOLOv8 integration is not required for C0.

Checkpoint C1 — Core Database
Goal

Create the database foundation required by the recipe system.

Implement:

Ingredients
Recipes
Recipe_Ingredients
Substitutes
Ingredient_Price_Options
Ingredient_Label_Mappings

Implement:

SQLAlchemy models.
Relationships.
Database migrations.
Initial seed data.
Verification

Confirm that:

Ingredients can be stored and retrieved.
Recipes can be stored and retrieved.
Recipe ingredients correctly connect recipes to ingredients.
Optional ingredients are represented correctly.
Recipe-specific substitutions are represented correctly.
Recipe ingredients retain base-serving quantities, units, required/optional status, and identity-critical status.
An ingredient can have multiple curated PHP package-price options with price source and last-updated date.
YOLO/manual labels resolve to canonical ingredient IDs.

Completion condition:

A recipe can be retrieved together with its ingredients, applicable substitutions, and ingredient package-price options.

Initial seed data must include representative recipes, canonical ingredients, recipe ingredients, substitutions, label mappings, and package-price options. Cost-algorithm implementation and exhaustive cost tests are completed in C5 and C6.

Checkpoint C2 — Ingredient Detection
Goal

Connect the Flutter application to the real YOLOv8 detection system.

Implement:

Image upload from Flutter.
FastAPI image-upload endpoint.
Image validation.
YOLOv8 model loading.
YOLOv8 inference.
Detection response.
Detection confidence.
Ingredient normalization where possible.
Verification

A real image must be able to travel through:

Flutter
 ↓
FastAPI
 ↓
YOLOv8
 ↓
FastAPI response
 ↓
Flutter

The system must handle invalid images and inference failures gracefully.

Completion condition:

The user can provide an image and receive real ingredient detections in the Flutter application.

Checkpoint C3 — Ingredient Confirmation
Goal

Ensure model predictions do not automatically become trusted user input.

Implement:

Detection result display.
Ingredient removal.
Ingredient correction where supported.
Manual ingredient addition.
Final ingredient confirmation.

The confirmed ingredient list must use canonical ingredient IDs.

Verification

The user must be able to intentionally transform:

YOLOv8 Predictions
        ↓
User Review
        ↓
Corrected Ingredient List

Completion condition:

The application can produce a validated, user-confirmed ingredient list independent of the raw model output.

Checkpoint C4 — Recipe Matching
Goal

Match the confirmed ingredients against the curated recipe database.

Implement:

Required ingredient matching.
Optional ingredient handling.
Missing ingredient detection.
Completeness calculation.
Recipe match API.
Recipe result UI.

Initial completeness calculation:

available required ingredients
-------------------------------- × 100
total required ingredients

Optional ingredients do not reduce completeness.

Verification

Given a known ingredient list and known recipes, the system must produce predictable matching results.

Completion condition:

A confirmed ingredient list produces a correct set of matched recipes and missing ingredients.

Checkpoint C5 — Recipe Ranking and Filtering
Goal

Turn recipe matching into useful, ordered results.

Ranking priority:

1. Match percentage       ↓ higher is better
2. Missing cost           ↓ lower is better
3. Missing count          ↓ lower is better
4. Difficulty             ↓ easier is better
5. Cook time              ↓ shorter is better

Implement:

Deterministic ranking.
Meal-type filter.
Budget filter.
Recipe result presentation.

The budget filter uses estimated required missing-ingredient purchase cost for the selected `desired_servings`.
Recipe result and recipe-detail presentation include calculated total estimated purchase cost and missing required-ingredient cost, each clearly labeled as an estimate.
Verification

Create automated tests covering ranking scenarios.

At minimum, verify cases where:

One recipe has a higher match percentage.
Two recipes have the same match percentage but different missing costs.
Missing counts break ties.
Difficulty breaks remaining ties.
Cook time breaks final ties.

Completion condition:

The same input produces a predictable ranking according to the defined rules.

Checkpoint C6 — Recipe Adaptation
Goal

Allow the user to turn a matched recipe into a practical recipe they can actually prepare.

Implement:

Missing ingredient display.
Buy-or-substitute selection.
Recipe-specific substitute retrieval.
Substitute validation.
Core-identity ingredient restrictions.
Serving-size adjustment.
Ingredient quantity scaling.
Missing-ingredient cost calculation.

`base_servings` and recipe-ingredient quantities remain stored recipe data. `desired_servings` is runtime adaptation state. Adaptation must calculate scaled quantities, package requirements, and calculated cost values without modifying the stored recipe.

Serving or substitution changes must recalculate both total estimated purchase cost and missing required-ingredient cost.
Verification

Test:

Buy missing ingredient

and:

Use supported substitute

and verify that the final recipe reflects the user's decision.

Also test serving changes such as:

4 servings → 2 servings
4 servings → 8 servings

Verify that each adapted quantity, missing-ingredient purchase requirement, total estimated purchase cost, and missing required-ingredient cost uses the corresponding scaled recipe quantity.
Completion condition

A user can adapt a matched recipe based on their available ingredients and desired serving count.

Checkpoint C7 — Final Adapted Recipe
Goal

Present the complete result to the user.

The final recipe screen must show:

Recipe name.
Final ingredient list.
Quantities.
User-selected substitutions.
Remaining ingredients to purchase.
Estimated missing-ingredient cost.
Total estimated purchase cost.
Adjusted desired serving count.
Cooking instructions.

The screen should clearly distinguish between:

Ingredients already available.
Ingredients that must be purchased.
Ingredients replaced through substitution.
Completion condition

The user can reach a complete, understandable recipe that reflects all previous decisions.

Checkpoint C8 — End-to-End Core Flow
Goal

Connect every Phase 1 component into one complete user journey.

The complete flow must work:

Home
 ↓
Scan / Upload
 ↓
YOLOv8 Detection
 ↓
Confirmation
 ↓
Edit / Add / Remove
 ↓
Recipe Matching
 ↓
Recipe Ranking
 ↓
Filters
 ↓
Recipe Detail
 ↓
Missing Ingredients
 ↓
Buy / Substitute
 ↓
Serving Adjustment
 ↓
Cost Calculation
 ↓
Final Adapted Recipe
Verification

Perform an end-to-end test using the real:

Flutter application.
FastAPI backend.
PostgreSQL database.
YOLOv8 model.

The core flow must not depend on hard-coded mock data.

Completion condition

A real user can complete the entire Phase 1 journey successfully.

4. Phase 1 Stabilization

After Checkpoint C8, Phase 1 enters a stabilization period.

No major Phase 2 feature should be started until the core has been reviewed.

Stabilization Tasks
Functional Testing

Verify:

Valid ingredient images.
Invalid images.
Empty detection results.
Incorrect detections.
Manually added ingredients.
Duplicate ingredients.
Recipes with optional ingredients.
Recipes with no missing ingredients.
Recipes with many missing ingredients.
Missing price data.
Invalid serving counts.
Very small serving counts.
Large serving counts.
Unsupported substitutions.
Budget filtering.
Meal-type filtering.
Backend Testing

Verify:

API validation.
Database relationships.
Business logic.
Ranking.
Cost calculations.
Serving calculations.
Error handling.
Frontend Testing

Verify:

Loading states.
Error states.
Empty states.
Navigation.
User input.
API failures.
Network failures.
Unexpected backend responses.
Security Review

Review:

File upload validation.
Request validation.
Environment secrets.
Database credentials.
API exposure.
Error-message leakage.
5. Phase 1 Definition of Done

Phase 1 is complete only when:

Flutter application runs successfully.

FastAPI backend runs successfully.

PostgreSQL database is connected.

Core database schema is implemented.

YOLOv8 detection works with real images.

Detection results can be reviewed and edited.

Users can manually add ingredients.

Users can confirm the final ingredient list.

Recipe matching works against the real database.

Recipe completeness is calculated correctly.

Recipe ranking is deterministic and tested.

Meal-type filtering works.

Budget filtering works.

Missing ingredients are identified correctly.

Buy/substitute decisions work.

Recipe-specific substitutions are enforced.

Serving scaling works.

Missing-ingredient cost updates correctly.

Total estimated purchase cost updates correctly.

Final adapted recipe is displayed.

Core backend business logic has automated tests.

Critical frontend behavior has tests.

End-to-end testing has been performed.

No known critical blocker remains in the core user journey.

Only after these conditions are satisfied should Phase 2 development begin.

6. Phase 2 — Product Extensions

Phase 2 begins only after Phase 1 stabilization.

Planned features:

Ingredient Catalog / Explore.
Nutrition / macros.
Full recipe price breakdown.
Shopping List.
Favorites.
Cooking History.
Offline caching of core data.

These features should reuse the Phase 1 domain model and matching engine wherever possible.

7. Phase 3 — Long-Term Features

Phase 3 begins only after the Phase 2 foundation is stable.

Planned features:

Pantry/inventory tracker.
Weekly meal planner.
Guided cooking mode.
Leftover-to-new-dish suggestions.
Unit converter.
Grocery cost optimizer.
Dish-photo-to-budget-adjusted-recipe generation.

Phase 3 features should not influence Phase 1 implementation beyond reasonable architectural compatibility.

8. Checkpoint Rules

Each checkpoint must follow this workflow:

Understand
   ↓
Inspect existing implementation
   ↓
Plan
   ↓
Implement
   ↓
Test
   ↓
Review
   ↓
Mark checkpoint complete

A checkpoint is not complete merely because the code has been written.

It is complete when its acceptance criteria have been implemented and verified.

Codex must not:
Skip checkpoints without justification.
Implement multiple unrelated checkpoints simultaneously.
Start Phase 2 work while Phase 1 has unresolved critical issues.
Mark a checkpoint complete without verification.
Replace real functionality with mocks simply to satisfy a checkpoint.
Introduce future features unnecessarily.
Codex should:
Keep each checkpoint focused.
Run the relevant tests after implementation.
Report what was completed.
Report what was not completed.
Identify blockers.
Explain important technical decisions.
Preserve the existing architecture unless a change is justified.
9. Current Development Target

Current target: Phase 1 — Core Application

First checkpoint: C0 — Project Foundation

The immediate objective is to establish the project foundation and then progress through C1 → C8 sequentially.

Do not begin Phase 2 or Phase 3 implementation until Phase 1 has passed its Definition of Done.
