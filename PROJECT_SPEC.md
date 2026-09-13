# SakaLuto — Implementation Checkpoints

## 1. Purpose

SakaLuto development is divided into implementation checkpoints.

These checkpoints are different from the long-term product phases described in the Product Vision.

- **Product phases** define what features belong to the long-term SakaLuto roadmap.
- **Implementation checkpoints** define the order in which the application is built and verified.

The goal is to ensure that the application reaches a working, testable state continuously rather than having all features implemented at the end.

---

## 2. Phase 1 — Core Application

**Status: IMMEDIATE PRIORITY**

Phase 1 is the complete core SakaLuto experience required for the Capstone 1 defense. No Phase 2 or Phase 3 feature should receive significant implementation effort until the Phase 1 core is functional and verified.

The Phase 1 core is:

```
Registration / Login
        ↓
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
```

Every step from Image onward requires an authenticated user session (see Checkpoint C2).

---

## 3. Phase 1 Technical Rules

### 3.1 Authentication and Authorization

Phase 1 uses full, production-grade authentication — not a demo or single-user bypass. This is a deliberate learning goal: implementing real JWT access/refresh flow and password security correctly, not just wiring up a login screen.

`Users` stores account identity: `user_id` (UUID), `email`, `password_hash`, `is_active`, `created_at`. Raw passwords are never stored. Passwords are hashed with a strong, salted algorithm (bcrypt or argon2) before being persisted, and hashing must never be reversible or logged.

Session model:

- **Access tokens** are short-lived JWTs (on the order of 15–30 minutes) sent with every request to a protected endpoint. They are validated on the backend for signature, expiry, and subject (`user_id`) on every call — never trusted from the client without verification.
- **Refresh tokens** are longer-lived (on the order of 7–30 days) and are used only to obtain a new access token without forcing the user to log in again.
- **Refresh rotation:** every successful refresh issues a brand-new refresh token and invalidates the one that was just used. A refresh token must be usable exactly once. Reuse of an already-rotated refresh token is a signal of possible theft and should revoke the entire token family for that user.
- **Revocation:** refresh tokens must be tracked server-side (e.g. hashed and stored, or via a denylist) so that logout, password change, or suspected compromise can actually invalidate a session — a stateless JWT alone cannot be revoked before it expires.
- **Rate limiting:** login and refresh endpoints must be rate-limited per account/IP to reduce brute-force risk.
- **Password rules:** minimum strength validation on registration (length at minimum; complexity rules optional).

All Phase 1 endpoints other than registration, login, refresh, and the health check require a valid access token. A request with a missing, malformed, or expired access token must be rejected with a 401 before any business logic runs.

### 3.2 Ingredient Availability and Canonical Identity

Phase 1 uses a presence-only availability model. A user-confirmed canonical ingredient ID means that ingredient is available; Phase 1 does not collect, infer, or validate pantry quantities. Confirmed ingredient IDs are de-duplicated for matching and cost calculations.

`Ingredients` stores canonical ingredient identity only. Each ingredient has a stable ID, canonical name, and active/inactive state. It does not store a direct price.

YOLO labels resolve directly through `Ingredient_Aliases` to a canonical ingredient ID. There is no manual entry of aliases; all `alias_text` records correspond strictly to the labels or classes from the trained YOLO model. Ingredients are not combined under shared aliases: distinct variants (for example, red bell pepper and green bell pepper) each maintain their own separate `Ingredient` and corresponding `Ingredient_Aliases` record. Unknown detections may be shown for review, but must be mapped to a canonical ingredient or removed before confirmation. Phase 1 correction means selecting a canonical catalog ingredient; it does not support free-text ingredients outside that catalog.

### 3.3 Recipe, Recipe Ingredient, and Substitution Data

Each recipe (`Recipes`) stores a stable ID, name, `servings` (base serving count), cooking instructions, meal type, difficulty, cook time in minutes, and active state. Every curated recipe must have at least one required ingredient.

Each `Recipe_Ingredients` row connects a recipe to a canonical ingredient and stores the quantity for that recipe's base `servings`, unit, `is_required`, `is_core_ingredient`, and an optional `note` for qualitative quantities such as "to taste." Recipe quantity and purchasable package quantity are separate concepts.

Optional ingredients (`is_required = false`) do not reduce completeness, do not appear in the default required missing-ingredient list, and do not contribute to required missing-ingredient cost. They may be displayed separately as optional enhancements.

Substitutions (`Substitutes`) are recipe-specific: a row belongs to a particular `Recipe_Ingredients` record (via `recipe_ingredient_id`, not a bare ingredient pair) and stores the allowed `substitute_ingredient_id`, an `amount_ratio` (default `1.0`), and active state. Ingredients where `is_core_ingredient = true` cannot be substituted — a missing core ingredient means a different recipe, not a substitution.

In Phase 1, a user-selected substitute must already be in the confirmed ingredient list. It replaces the missing original ingredient in the final ingredient list and removes the original from the required purchase list. Phase 1 does not automatically recommend or purchase substitutions, and it does not rewrite cooking instructions after a substitution.

### 3.4 Curated Package Pricing and Cost Calculation

Phase 1 uses curated Philippine reference prices, not real-time retailer prices. All displayed prices are estimates.

Each row in `Ingredient_Prices` belongs to one canonical ingredient and stores `amount`, `unit`, `package_type` (bottle / can / sachet / pack / NULL for loose market items), `price` (PHP), `source` (`DA` or `SM`), `updated_at`, and `is_active`. An ingredient can have multiple active price options (e.g. soy sauce in 200ml and 1L bottles).

`package_type` describes how an item is sold; `amount` + `unit` define how much usable ingredient it contains. A record represented only as "1 bottle" cannot satisfy a recipe quantity in grams unless it also supplies a compatible net quantity.

Phase 1 supports these measurement dimensions:

- **Mass:** `g`, `kg`
- **Volume:** `ml`, `l`
- **Count:** `piece`

Package types are descriptive only; they do not independently establish a conversion between measurement dimensions.

Phase 1 has two calculated cost values. Neither is stored as a static field on `Recipes`.

- **Total estimated purchase cost** — the estimated cost of purchasing required package quantities for all required recipe ingredients at the selected `desired_servings`, regardless of what the user currently has. A selected valid substitute is used in place of its original recipe ingredient for this calculation. Shown on recipe-result and recipe-detail screens; recalculated when servings or substitutions change.
- **Missing required-ingredient cost** — the estimated cost of purchasing only required ingredients that are not currently available. This remains the primary value for recipe ranking and budget filtering.

For each required ingredient included in either calculated cost, cost calculation must:

1. Use the scaled recipe quantity for the user's desired serving count.
2. Retrieve active PHP price options for that ingredient.
3. Convert compatible units to a common unit within the same dimension.
4. Select the lowest-cost combination of available package options whose compatible total quantity satisfies or exceeds the scaled recipe requirement.
5. Return selected package options, package counts, total estimated cost, and excess purchased quantity.

Package-cost optimization applies only to the current recipe adaptation — Phase 1 does not optimize purchases across multiple recipes, shopping lists, or grocery baskets.

If no active compatible price option exists, the applicable calculated cost is **unavailable**, never zero, and must be shown clearly. Optional ingredients are excluded from both calculated cost values.

### 3.5 Serving Adjustment

`servings` on `Recipes` is persistent data. Recipe-ingredient quantities are stored for that base serving count and must never be modified by serving adjustment.

`desired_servings` is runtime request/adaptation state. When a user selects it, FastAPI computes:

```text
scaling_factor = desired_servings / servings
scaled_quantity = recipe_quantity x scaling_factor
```

The scaling factor must propagate consistently to numeric ingredient quantities, missing-ingredient purchase requirements, estimated missing-ingredient cost, and total estimated purchase cost. The package-pricing calculation must use the scaled recipe quantity. When nutrition/macros are introduced in a later phase, they must use the same scaling factor.

Phase 1 accepts positive integer desired serving counts. Numeric quantities are stored and calculated as decimals; qualitative quantities such as "to taste" are unchanged. The UI may round for display only. Invalid, zero, negative, or unreasonably large serving counts must be rejected.

### 3.6 Matching, Ranking, and Filtering

Completeness is calculated from required ingredients only:

```text
available required ingredients / total required ingredients x 100
```

Phase 1 returns curated recipes in deterministic ranked order, including recipes with low or zero completeness. Ranking priority:

1. Higher match percentage.
2. Lower known required missing-ingredient cost.
3. Lower required missing-ingredient count.
4. Easier difficulty.
5. Shorter cook time.
6. Ascending `recipe_id` as the stable final tie-breaker.

Recipes with unavailable required pricing must be handled deterministically and must not appear cheaper than recipes with known cost. The budget filter uses estimated cost of required missing ingredients for the selected `desired_servings`; recipes with unavailable required pricing do not satisfy a numeric budget filter.

Total estimated purchase cost must not replace missing required-ingredient cost in ranking or budget filtering. Recommendation prioritizes current ingredient fit and the additional purchasing required from the user.

Meal types and difficulty use controlled Phase 1 values.

### 3.7 API Responsibilities and Connectivity

FastAPI is authoritative for: token issuance and validation, canonical ingredient validation and normalization, matching, completeness calculation, ranking, filtering, substitution validation, serving scaling, package selection, and calculated cost values. API responses return total estimated purchase cost and missing required-ingredient cost as calculated domain values; neither is persisted as a static recipe price.

Flutter is responsible for: registration/login UI, secure token storage (not plain shared preferences), attaching the access token to every protected request, transparently refreshing an expired access token, logout, image selection/upload, presentation, user edits, submission of confirmed canonical IDs and adaptation choices, and loading/empty/error/network states. Flutter must not independently reproduce core business rules or attempt to validate tokens itself.

Phase 1 is online-first. Authentication, detection, recipe retrieval, matching, ranking, filtering, substitution validation, and cost calculation all require the backend API. Flutter must provide loading, retry, and network-error states. Offline caching, offline matching, and local storage of core data remain Phase 2 features.

### 3.8 Testing Strategy

Phase 1 must include unit tests for: password hashing/verification, access-token issuance and validation, refresh-token rotation and reuse detection, revocation on logout, label normalization, duplicate handling, matching, completeness, ranking, substitution validation, serving scaling, unit compatibility, package selection, and cost calculation.

API integration tests must use a test database and controlled seed data, and must cover protected endpoints rejecting missing/expired/invalid tokens. Flutter tests must cover critical confirmation, input validation, loading, empty, error, and network-failure states, plus login/logout/token-refresh flows.

Mocks or stubs are allowed for isolated unit, UI, and API-boundary tests, but must not replace real functionality verification for C2 (Authentication) or C9 (End-to-End Core Flow).

### 3.9 YOLOv8 Dependency

C0–C2 may proceed while model training is ongoing. C3 requires a real runnable YOLOv8 model artifact, its class-label list, mappings from model labels to canonical ingredient IDs, inference runtime/model-loading configuration, and a confidence threshold with low-confidence handling. C3 cannot be complete until the real Flutter-to-FastAPI-to-YOLOv8-to-Flutter flow works.

---

## 4. Core Implementation Checkpoints

### Checkpoint C0 — Project Foundation

**Goal:** Establish a clean, runnable development environment.

**Backend**
- FastAPI project initialized.
- Application starts successfully.
- PostgreSQL connection configured.
- SQLAlchemy configured.
- Database migration strategy established.
- Environment configuration established (including JWT secret/signing key config — never committed to source control).
- Basic health endpoint available.

**Frontend**
- Flutter project initialized.
- Android and iOS targets configured.
- Application launches successfully.
- Basic navigation structure established.

**Verification:** The project must be runnable locally before proceeding.

**Completion condition:**
```
Flutter app launches + FastAPI starts + PostgreSQL connection succeeds
```

YOLOv8 integration is not required for C0.

---

### Checkpoint C1 — Core Database

**Goal:** Create the database foundation required by the recipe system and user accounts.

**Implement tables:**
- `Users`
- `Ingredients`
- `Recipes`
- `Recipe_Ingredients`
- `Substitutes`
- `Ingredient_Prices`
- `Ingredient_Aliases`

**Implement:**
- SQLAlchemy models.
- Relationships.
- Database migrations.
- Initial seed data.

**Verification — confirm that:**
- User accounts can be stored and retrieved, with `password_hash` never storing a raw password.
- Ingredients can be stored and retrieved.
- Recipes can be stored and retrieved.
- Recipe ingredients correctly connect recipes to ingredients.
- Optional ingredients are represented correctly.
- Recipe-specific substitutions are represented correctly.
- Recipe ingredients retain base-serving quantities, units, `is_required`, and `is_core_ingredient`.
- An ingredient can have multiple curated PHP package-price options with `source` and `updated_at`.
- YOLO labels resolve to canonical ingredient IDs via `Ingredient_Aliases`.

**Completion condition:** A recipe can be retrieved together with its ingredients, applicable substitutions, and ingredient package-price options.

Initial seed data must include representative recipes, canonical ingredients, recipe ingredients, substitutions, aliases, and package-price options. Cost-algorithm implementation and exhaustive cost tests are completed in C6 and C7.

---

### Checkpoint C2 — Authentication & Authorization

**Goal:** Implement secure, production-grade user registration, login, and session management.

**Implement:**
- Registration endpoint (email + password; password hashed with bcrypt/argon2 before storage; basic password-strength validation).
- Login endpoint (verifies password against the stored hash; issues an access token + refresh token pair).
- Access-token validation as a reusable dependency/middleware that protects all non-public endpoints.
- Refresh endpoint (exchanges a valid, unused refresh token for a new access + refresh token pair; rotates the refresh token; invalidates the one just used).
- Server-side refresh-token tracking (hashed storage or denylist) so tokens can actually be revoked.
- Reuse detection: presenting an already-rotated refresh token revokes the token family for that user.
- Logout endpoint (revokes the current refresh token).
- Rate limiting on login and refresh endpoints.
- Flutter: registration/login screens, secure token storage, automatic access-token attachment on requests, automatic silent refresh on expiry, logout flow that clears stored tokens.

**Verification:**
- Registering a user results in a hashed password in the database, never the raw value.
- Login returns a valid access token and refresh token.
- A protected endpoint rejects requests with a missing, malformed, or expired access token.
- The refresh endpoint issues a new token pair and the previously used refresh token can no longer be used.
- Logout revokes the refresh token such that it can no longer be refreshed.
- Repeated failed login attempts trigger rate limiting.

**Completion condition:** A user can register, log in, access protected endpoints with a valid access token, silently refresh their session, and log out — with passwords always hashed and refresh tokens always rotated and revocable.

---

### Checkpoint C3 — Ingredient Detection

**Goal:** Connect the Flutter application to the real YOLOv8 detection system, behind authentication.

**Implement:**
- Image upload from Flutter (authenticated request).
- FastAPI image-upload endpoint (protected by access-token validation).
- Image validation.
- YOLOv8 model loading.
- YOLOv8 inference.
- Detection response.
- Detection confidence.
- Ingredient normalization where possible.

**Verification:** A real image must be able to travel through:

```
Flutter → FastAPI → YOLOv8 → FastAPI response → Flutter
```

The system must handle invalid images and inference failures gracefully, and reject the request if the caller is not authenticated.

**Completion condition:** The user can provide an image and receive real ingredient detections in the Flutter application.

---

### Checkpoint C4 — Ingredient Confirmation

**Goal:** Ensure model predictions do not automatically become trusted user input.

**Implement:**
- Detection result display.
- Ingredient removal.
- Ingredient correction where supported.
- Manual ingredient addition.
- Final ingredient confirmation.

The confirmed ingredient list must use canonical ingredient IDs.

**Verification:** The user must be able to intentionally transform:

```
YOLOv8 Predictions → User Review → Corrected Ingredient List
```

**Completion condition:** The application can produce a validated, user-confirmed ingredient list independent of the raw model output.

---

### Checkpoint C5 — Recipe Matching

**Goal:** Match the confirmed ingredients against the curated recipe database.

**Implement:**
- Required ingredient matching.
- Optional ingredient handling.
- Missing ingredient detection.
- Completeness calculation.
- Recipe match API.
- Recipe result UI.

Initial completeness calculation:

```text
available required ingredients / total required ingredients x 100
```

Optional ingredients do not reduce completeness.

**Verification:** Given a known ingredient list and known recipes, the system must produce predictable matching results.

**Completion condition:** A confirmed ingredient list produces a correct set of matched recipes and missing ingredients.

---

### Checkpoint C6 — Recipe Ranking and Filtering

**Goal:** Turn recipe matching into useful, ordered results.

**Ranking priority:**

1. Match percentage — higher is better.
2. Missing cost — lower is better.
3. Missing count — lower is better.
4. Difficulty — easier is better.
5. Cook time — shorter is better.

**Implement:**
- Deterministic ranking.
- Meal-type filter.
- Budget filter.
- Recipe result presentation.

The budget filter uses estimated required missing-ingredient purchase cost for the selected `desired_servings`. Recipe result and recipe-detail presentation include calculated total estimated purchase cost and missing required-ingredient cost, each clearly labeled as an estimate.

**Verification:** Create automated tests covering, at minimum:
- One recipe has a higher match percentage.
- Two recipes have the same match percentage but different missing costs.
- Missing counts break ties.
- Difficulty breaks remaining ties.
- Cook time breaks final ties.

**Completion condition:** The same input produces a predictable ranking according to the defined rules.

---

### Checkpoint C7 — Recipe Adaptation

**Goal:** Allow the user to turn a matched recipe into a practical recipe they can actually prepare.

**Implement:**
- Missing ingredient display.
- Buy-or-substitute selection.
- Recipe-specific substitute retrieval.
- Substitute validation.
- Core-identity ingredient restrictions.
- Serving-size adjustment.
- Ingredient quantity scaling.
- Missing-ingredient cost calculation.

`servings` and recipe-ingredient quantities remain stored recipe data. `desired_servings` is runtime adaptation state. Adaptation must calculate scaled quantities, package requirements, and calculated cost values without modifying the stored recipe. Serving or substitution changes must recalculate both total estimated purchase cost and missing required-ingredient cost.

**Verification:** Test buying a missing ingredient and using a supported substitute, and verify the final recipe reflects the user's decision. Also test serving changes such as 4 → 2 and 4 → 8 servings, verifying each adapted quantity, missing-ingredient purchase requirement, total estimated purchase cost, and missing required-ingredient cost uses the corresponding scaled recipe quantity.

**Completion condition:** A user can adapt a matched recipe based on their available ingredients and desired serving count.

---

### Checkpoint C8 — Final Adapted Recipe

**Goal:** Present the complete result to the user.

The final recipe screen must show:
- Recipe name.
- Final ingredient list.
- Quantities.
- User-selected substitutions.
- Remaining ingredients to purchase.
- Estimated missing-ingredient cost.
- Total estimated purchase cost.
- Adjusted desired serving count.
- Cooking instructions.

The screen should clearly distinguish between ingredients already available, ingredients that must be purchased, and ingredients replaced through substitution.

**Completion condition:** The user can reach a complete, understandable recipe that reflects all previous decisions.

---

### Checkpoint C9 — End-to-End Core Flow

**Goal:** Connect every Phase 1 component into one complete user journey.

The complete flow must work:

```
Register / Login
        ↓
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
```

**Verification:** Perform an end-to-end test using the real Flutter application, FastAPI backend, PostgreSQL database, and YOLOv8 model, starting from a fresh registered account. The core flow must not depend on hard-coded mock data.

**Completion condition:** A real user can register, log in, and complete the entire Phase 1 journey successfully.

---

## 5. Phase 1 Stabilization

After Checkpoint C9, Phase 1 enters a stabilization period. No major Phase 2 feature should be started until the core has been reviewed.

**Functional Testing** — verify: valid ingredient images, invalid images, empty detection results, incorrect detections, manually added ingredients, duplicate ingredients, recipes with optional ingredients, recipes with no missing ingredients, recipes with many missing ingredients, missing price data, invalid serving counts, very small serving counts, large serving counts, unsupported substitutions, budget filtering, meal-type filtering.

**Backend Testing** — verify: API validation, database relationships, business logic, ranking, cost calculations, serving calculations, error handling.

**Frontend Testing** — verify: loading states, error states, empty states, navigation, user input, API failures, network failures, unexpected backend responses.

**Security Review** — review: password hashing algorithm and cost factor, JWT signing key strength and storage, access-token expiry length, refresh-token rotation and reuse-detection correctness, refresh-token revocation on logout, login/refresh rate limiting, file upload validation, request validation, environment secrets, database credentials, API exposure, error-message leakage.

---

## 6. Phase 1 Definition of Done

Phase 1 is complete only when:

- Flutter application runs successfully.
- FastAPI backend runs successfully.
- PostgreSQL database is connected.
- Core database schema is implemented, including `Users`.
- Users can register and log in; passwords are always hashed, never stored raw.
- Protected endpoints reject missing, malformed, or expired access tokens.
- Refresh tokens rotate on use and are revocable on logout.
- Login and refresh endpoints are rate-limited.
- YOLOv8 detection works with real images.
- Detection results can be reviewed and edited.
- Users can manually add ingredients.
- Users can confirm the final ingredient list.
- Recipe matching works against the real database.
- Recipe completeness is calculated correctly.
- Recipe ranking is deterministic and tested.
- Meal-type filtering works.
- Budget filtering works.
- Missing ingredients are identified correctly.
- Buy/substitute decisions work.
- Recipe-specific substitutions are enforced.
- Serving scaling works.
- Missing-ingredient cost updates correctly.
- Total estimated purchase cost updates correctly.
- Final adapted recipe is displayed.
- Core backend business logic has automated tests, including authentication.
- Critical frontend behavior has tests.
- End-to-end testing has been performed, starting from a fresh account.
- No known critical blocker remains in the core user journey.

Only after these conditions are satisfied should Phase 2 development begin.

---

## 7. Phase 2 — Product Extensions

Phase 2 begins only after Phase 1 stabilization. Planned features: Ingredient Catalog / Explore, Nutrition / macros, full recipe price breakdown, Shopping List, Favorites, Cooking History, offline caching of core data. These features should reuse the Phase 1 domain model, matching engine, and auth system wherever possible.

---

## 8. Phase 3 — Long-Term Features

Phase 3 begins only after the Phase 2 foundation is stable. Planned features: pantry/inventory tracker, weekly meal planner, guided cooking mode, leftover-to-new-dish suggestions, unit converter, grocery cost optimizer, dish-photo-to-budget-adjusted-recipe generation. Phase 3 features should not influence Phase 1 implementation beyond reasonable architectural compatibility.

---

## 9. Checkpoint Rules

Each checkpoint must follow this workflow:

```
Understand → Inspect existing implementation → Plan → Implement → Test → Review → Mark checkpoint complete
```

A checkpoint is not complete merely because the code has been written. It is complete when its acceptance criteria have been implemented and verified.

**Codex must not:**
- Skip checkpoints without justification.
- Implement multiple unrelated checkpoints simultaneously.
- Start Phase 2 work while Phase 1 has unresolved critical issues.
- Mark a checkpoint complete without verification.
- Replace real functionality with mocks simply to satisfy a checkpoint.
- Introduce future features unnecessarily.

**Codex should:**
- Keep each checkpoint focused.
- Run the relevant tests after implementation.
- Report what was completed.
- Report what was not completed.
- Identify blockers.
- Explain important technical decisions.
- Preserve the existing architecture unless a change is justified.

---

## 10. Current Development Target

**Current target:** Phase 1 — Core Application
**First checkpoint:** C0 — Project Foundation

The immediate objective is to establish the project foundation and then progress through C1 → C9 sequentially. Do not begin Phase 2 or Phase 3 implementation until Phase 1 has passed its Definition of Done.