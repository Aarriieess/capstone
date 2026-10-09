# SakaLuto: V1 to V3 Gap Analysis & Checkpoint C5 Roadmap

**Author:** Senior Software Engineer / Coding Mentor  
**Date:** October 9, 2026  
**Status:** Approved Investigation Baseline  
**Reference Documents:**  
- [`AGENTS.md`](file:///d:/CODING/PROJECTS/capstone/AGENTS.md)  
- [`docs/PROJECT_SPEC.md`](file:///d:/CODING/PROJECTS/capstone/docs/PROJECT_SPEC.md) (Spec v3)  
- [`docs/DATABASE_SCHEMA.md`](file:///d:/CODING/PROJECTS/capstone/docs/DATABASE_SCHEMA.md) (Schema v3)  
- [`docs/DATA_METHODOLOGY.md`](file:///d:/CODING/PROJECTS/capstone/docs/DATA_METHODOLOGY.md)  
- [`docs/C5_TASKS.md`](file:///d:/CODING/PROJECTS/capstone/docs/C5_TASKS.md)  
- [`docs/sample_data/`](file:///d:/CODING/PROJECTS/capstone/docs/sample_data)  

---

## 1. Executive Summary

The SakaLuto codebase was previously developed through early versions of Checkpoints **C0 to C4** under an initial schema and architecture (V1). The project is now transitioning to **Schema v3 and Checkpoint C5 (Schema v3 and Seed Data)**.

This document provides a detailed audit of:
1. **What already exists and matches the v3 spec** for checkpoints C0 to C4.
2. **What differs from the v3 specification**, itemized by exact file.
3. **What Checkpoint C5 requires**, structured in the exact sequence of Developer Tasks (D1–D8).
4. **Technical risks and migration hazards**, including data loss, type conversions, and API breaking changes.

> [!IMPORTANT]
> In accordance with [`AGENTS.md`](file:///d:/CODING/PROJECTS/capstone/AGENTS.md), this document is purely an analytical assessment. **No production or test code has been altered.**

---

## 2. What Already Exists for C0–C4 and Matches the Spec

The existing foundation provides substantial working infrastructure across both the FastAPI backend and the Flutter mobile client.

### Checkpoint C0: Project Foundation
* **FastAPI Backend Setup:** [`backend/app/main.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/main.py) initializes FastAPI with lifecycle handling and SlowAPI rate limiting middleware.
* **Database & ORM:** PostgreSQL connection engine and session factory are cleanly configured via SQLAlchemy 2.0 in [`backend/app/db/session.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/db/session.py) and [`backend/app/db/base.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/db/base.py).
* **Migration Framework:** Alembic is operational via [`backend/alembic.ini`](file:///d:/CODING/PROJECTS/capstone/backend/alembic.ini) and [`backend/migrations/env.py`](file:///d:/CODING/PROJECTS/capstone/backend/migrations/env.py), with a valid revision chain.
* **Environment Configuration:** Handled via `python-dotenv` in [`backend/app/core/config.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/core/config.py) (`DATABASE_URL`, `JWT_SECRET_KEY`, token expiration settings).
* **Health Check Endpoint:** `GET /health` in [`backend/app/main.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/main.py) tests real database connectivity (`SELECT 1`) and returns `{"status": "ok", "database": "connected"}` or `503 Service Unavailable`.
* **Flutter Scaffold:** Cross-platform Flutter project configured in [`frontend/pubspec.yaml`](file:///d:/CODING/PROJECTS/capstone/frontend/pubspec.yaml) and [`frontend/lib/main.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/main.dart), with theme setup and root navigation.

### Checkpoint C1: Core Database Baseline
* **Relational Schema Baseline:** Existing tables (`users`, `ingredients`, `ingredient_aliases`, `recipes`, `recipe_ingredients`, `substitutes`, `ingredient_prices`, `refresh_tokens`) were created and migrated through Alembic revisions up to `a9a52bd3a7bd`.
* **SQLAlchemy 2.0 Typed Mappings:** Models in [`backend/app/models/`](file:///d:/CODING/PROJECTS/capstone/backend/app/models) utilize modern `Mapped[...]` and `mapped_column(...)` syntax.

### Checkpoint C2: Authentication and Authorization
* **Password Hashing:** Implemented with `bcrypt` with salt generation and timing-attack safe verification in [`backend/app/core/security.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/core/security.py) (`hash_password`, `verify_password`).
* **JWT Access Tokens:** Short-lived tokens (15 minutes) signed with HS256 containing `sub`, `type: "access"`, `iat`, `exp`, and `jti` in [`backend/app/core/security.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/core/security.py).
* **Token Verification Dependency:** [`backend/app/dependencies.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/dependencies.py) provides `get_current_user`, validating Bearer token signature, expiration, token type, user existence, and active account state (`is_active`).
* **Refresh Token Rotation & Reuse Detection:** [`backend/app/services/auth_service.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/services/auth_service.py) issues rotating tokens, stores SHA-256 token hashes (`hash_token`), revokes used tokens, and upon detecting reuse of an already revoked token, revokes all tokens within that session family.
* **Rate Limiting:** SlowAPI limiter active on `POST /auth/login` (5/min) and `POST /auth/refresh` (10/min) in [`backend/app/routers/auth.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/auth.py).
* **Frontend Secure Storage:** [`frontend/lib/services/token_storage.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/services/token_storage.dart) securely stores access and refresh tokens using `flutter_secure_storage` instead of plain `SharedPreferences`.
* **Frontend Auth Flows:** [`frontend/lib/services/auth_service.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/services/auth_service.dart), [`login_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/login_screen.dart), and [`register_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/register_screen.dart) handle user registration, credential login, token persistence, and logout.

### Checkpoint C3: Ingredient Detection
* **Stateless Inference:** Image upload does not persist photos or detection records to the database.
* **Payload Validation:** [`backend/app/routers/detection.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/detection.py) enforces content type checks (`JPEG`, `PNG`, `WebP`), file size limits (<= 10MB), and image integrity using Pillow's `img.verify()`.
* **YOLOv8 Engine Integration:** [`backend/app/services/detection_service.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/services/detection_service.py) loads weights from [`backend/app/ml/best.pt`](file:///d:/CODING/PROJECTS/capstone/backend/app/ml/best.pt), executes inference with a confidence threshold (0.25), and maps class labels to canonical ingredient IDs.
* **Detection Schemas:** Returns bounding box coordinates (`box`), class label (`label`), confidence score (`confidence`), and resolved ingredient ID/name in [`backend/app/schemas/detection.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/schemas/detection.py).
* **Frontend Camera & Picker:** [`frontend/lib/screens/detection_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/detection_screen.dart) and [`frontend/lib/services/detection_service.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/services/detection_service.dart) allow picking/capturing images, sending multipart HTTP requests with Bearer tokens, and parsing detection responses.

### Checkpoint C4: Ingredient Confirmation
* **Review & Edit Screen:** [`frontend/lib/screens/confirmation_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/confirmation_screen.dart) presents detected ingredients, merges duplicate detections with encounter counts, allows item removal, and provides edit/replace functionality.
* **Catalog Ingredient Search:** [`backend/app/routers/ingredients.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/ingredients.py) exposes `GET /ingredients?q=` to search active canonical ingredients; [`confirmation_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/confirmation_screen.dart) uses this to search and manually add or replace items.
* **Explicit Confirmation:** The user must explicitly press "Confirm Ingredients", yielding a finalized list of canonical ingredient IDs independent of raw model outputs.

---

## 3. What Differs from the v3 Specification (by File)

The v3 specification introduces user preferences, strict foods-to-avoid hard filtering, recipe-level nutrition, YouTube cooking videos, revised ENUM types, and core/non-core ingredient semantics. The current V1 implementation deviates significantly from these requirements:

### 3.1 Backend Models (`backend/app/models/`)

#### [`backend/app/models/users.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/users.py)
* **Missing Column:** `display_name: Mapped[str] = mapped_column(String, nullable=False)` is missing. Spec line 17 requires `display_name VARCHAR NOT NULL`.
* **Missing Relationship:** Lacks 1-to-1 relationship to `User_Preferences` (`user.preferences`).
* **Out-of-Scope Relationship:** Contains `favorites: Mapped[list["Favorite"]]`. Per Spec Section 7, Favorites is a Phase 2 product extension, not part of Phase 1 or Schema v3.

#### [`backend/app/models/refresh_tokens.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/refresh_tokens.py)
* **Column Naming & Type Mismatch:**
  - Uses `token_family: Mapped[UUID]` instead of `family_id: Mapped[UUID]`.
  - Uses `is_revoked: Mapped[bool]` instead of `revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)`.
  - Uses `created_at` instead of `issued_at: Mapped[datetime]`.
* **Missing Column & Self-Referencing FK:** Lacks `replaced_by_token_id: Mapped[UUID | None] = mapped_column(SQLUUID(as_uuid=True), ForeignKey("refresh_tokens.token_id"), nullable=True)`.
* **Missing Indexes:** Spec lines 33 require explicit indexes on `user_id` and `family_id`.

#### [`backend/app/models/ingredients.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/ingredients.py)
* **Missing Constraint:** `name` is not explicitly declared unique in the model mapping (`unique=True`).
* **Missing Array Columns:**
  - `allergy: Mapped[list[str] | None]` (`allergen_type[] NULL` where NULL = unclassified, empty = none).
  - `diet_flag: Mapped[list[str] | None]` (`diet_flag[] NULL` where NULL = unclassified, empty = none).
* **Relationship Cardinality:** Currently defines a 1-to-1 relationship `alias: Mapped["IngredientAlias"]`. In v3, multiple detection labels can map to one canonical ingredient (`Ingredients 1-* Ingredient_Detection_Labels`).

#### [`backend/app/models/ingredient_aliases.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/ingredient_aliases.py)
* **Table & Class Rename Required:** The table must be renamed from `ingredient_aliases` to `ingredient_detection_labels` and the model to `IngredientDetectionLabel`.
* **Column Name Discrepancies:**
  - Primary key `ingredient_alias_id` must be `detection_label_id`.
  - Column `alias_text` must be renamed to `label` (`VARCHAR UNIQUE NOT NULL`), representing exact lowercase YOLO class names.

#### [`backend/app/models/recipes.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/recipes.py)
* **Missing Constraint:** `name` is not marked unique in model definition.
* **Missing Column:** `description: Mapped[str | None] = mapped_column(Text, nullable=True)` is missing.
* **Column Type Mismatch (`instructions`):** V1 uses `Text` (plain string). Schema v3 requires `JSONB NOT NULL` (array of string steps).
* **Column Type Mismatch (`meal_type`):** V1 uses a single scalar enum `meal_type_enum` containing `"Dessert"`. Schema v3 requires a PostgreSQL array column `meal_type[] NOT NULL` of ENUM `meal_type` (`BREAKFAST, LUNCH, DINNER, MERIENDA`), with `"Dessert"` removed.
* **Missing Column (`category`):** Schema v3 requires `category: Mapped[str] = mapped_column(Enum("CHICKEN", "PORK", "BEEF", "SEAFOOD", "VEGETABLE", "NOODLES", name="recipe_category"), nullable=False)`.
* **Enum Value Mismatch (`difficulty`):** V1 uses `"Beginner", "Intermediate", "Advanced"`. Schema v3 mandates `EASY, MEDIUM, HARD`.
* **Missing Derived Array Columns:**
  - `dietary_pattern: Mapped[list[str]] = mapped_column(ARRAY(Enum(...)), nullable=False, server_default='{}')`.
  - `allergy: Mapped[list[str]] = mapped_column(ARRAY(Enum(...)), nullable=False, server_default='{}')`.
* **Missing Relationships:** Lacks 1-to-1 relationships to `Recipe_Nutrition` and `Recipe_Videos`.
* **Out-of-Scope Relationship:** References `favorites` (Phase 2).

#### [`backend/app/models/recipe_ingredients.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/recipe_ingredients.py)
* **Obsolete Column:** Still contains `is_required: Mapped[bool]`. Per Schema v3 and Spec Section 0, `is_required` is removed and replaced solely by `is_core_ingredient: Mapped[bool]`.
* **Column Type Mismatch (`unit`):** V1 uses `String`. Schema v3 restricts `unit` to the 5-element ENUM `unit` (`G, KG, ML, L, PIECE` or NULL).
* **Missing Constraint:** Missing `UniqueConstraint("recipe_id", "ingredient_id")`.
* **Column Type (`note`):** Uses `String` instead of `Text NULL`.

#### [`backend/app/models/substitutes.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/substitutes.py)
* **Obsolete Column:** Contains `amount_ratio: Mapped[Decimal]`. In Schema v3, `amount_ratio` is completely replaced by `quantity NUMERIC(10,2) NULL`, `unit unit NULL`, and `note TEXT NULL`.
* **Missing Constraint:** Missing `UniqueConstraint("recipe_ingredient_id", "substitute_ingredient_id")`.
* **Missing Cascade:** Foreign key `recipe_ingredient_id` lacks `ondelete="CASCADE"`.

#### [`backend/app/models/ingredient_prices.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/ingredient_prices.py)
* **Enum Value Mismatch (`source`):** V1 uses `Enum("DA", "SM")`. Schema v3 defines `price_source` ENUM as `DA_SJDM_PUBLIC_MARKET, DA_REGION_3, SM_CITY_SJDM`.
* **Column Type Mismatch (`unit`):** V1 uses `String`. Schema v3 requires ENUM `unit` (`G, KG, ML, L, PIECE`).
* **Obsolete Columns:** Contains `package_type: String | None` and `updated_at: DateTime`. Neither exists in Schema v3.
* **Missing Columns:**
  - `price_date: Mapped[date] = mapped_column(Date, nullable=False)`.
  - `source_note: Mapped[str | None] = mapped_column(Text, nullable=True)`.
* **Missing Constraint:** Missing `UniqueConstraint("ingredient_id", "source", "amount", "unit")`.

#### Entirely Missing Models (Must Be Created)
* **`User_Preferences` ([`backend/app/models/user_preferences.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/user_preferences.py)):**  
  `user_id` (PK, FK -> Users), `dietary_pattern[] NULL`, `allergy[] NULL`, `nutrition_goal NULL`.
* **`Recipe_Nutrition` ([`backend/app/models/recipe_nutrition.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/recipe_nutrition.py)):**  
  `recipe_id` (PK, FK -> Recipes), `calories`, `protein_g`, `carbohydrates_g`, `fat_g`, `fiber_g`, `sugar_g`, `sodium_mg`, `is_estimate`, `source`, `source_note`.
* **`Recipe_Videos` ([`backend/app/models/recipe_videos.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/models/recipe_videos.py)):**  
  `recipe_video_id` (PK), `recipe_id` (FK -> Recipes, UNIQUE), `youtube_video_id (VARCHAR(11))`, `video_url`, `thumbnail_url`, `channel_name`, `video_title`, `accessed_on (DATE)`.

---

### 3.2 Backend Routers, Services & Schemas

#### [`backend/app/main.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/main.py)
* **Detection Route Prefix:** Router included with `prefix="/detection"`, resulting in `/detection/detect` rather than the spec-defined root endpoint `POST /detect`.
* **Missing Preference & Profile Endpoints:** Lacks top-level endpoints `GET /me`, `GET /me/preferences`, `PUT /me/preferences`.
* **Legacy Recipes Router:** Directly includes `/recipes` router pointing to legacy `/match` endpoint.

#### [`backend/app/routers/auth.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/auth.py) & [`schemas/auth.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/schemas/auth.py)
* **Missing `display_name`:** `UserRegisterRequest` does not accept `display_name`, and `UserResponse` does not include `display_name`.
* **Route Nesting:** Defines `GET /me` under `/auth/me` rather than top-level `GET /me`.

#### [`backend/app/services/auth_service.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/services/auth_service.py)
* **Registration Registration Side-Effect:** Does not instantiate an empty `User_Preferences` row upon user creation (required by Schema v3 line 36).
* **Refresh Token Rotation Schema Fields:** Operates on deprecated fields `token_family`, `is_revoked`, and lacks `replaced_by_token_id` linking.

#### [`backend/app/routers/detection.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/detection.py) & [`services/detection_service.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/services/detection_service.py)
* Queries `IngredientAlias` (`alias_text`) instead of `IngredientDetectionLabel` (`label`).
* Path is currently nested under `/detection/detect` instead of `POST /detect`.

#### [`backend/app/routers/ingredients.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/ingredients.py)
* **Missing Endpoint:** Missing `GET /ingredients/quick-add?include_detectable=` specified in Spec Section 3.9 (line 163) and C4 (line 186).

#### [`backend/app/routers/recipes.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/routers/recipes.py) & [`services/recipe_matching_service.py`](file:///d:/CODING/PROJECTS/capstone/backend/app/services/recipe_matching_service.py)
* **Spec Rule Violation:** Calculates and outputs `match_percentage = round((matched_required / total_required) * 100, 1)`. Spec Rule 9 and Section 3.7 explicitly prohibit showing or computing match percentages.
* **Obsolete Matching Model:** Relies on `is_required` instead of `is_core_ingredient`. Completeness must be `(available + substituted core) / total core`.
* **Missing Core Logic:** Does not evaluate substitutes, does not perform safety hard filtering (`NOT recipe.allergy && user.allergy` and `recipe.dietary_pattern @> user.dietary_pattern`), does not compute nutrition or budget scores, and lacks deterministic tie-breaking.
* **Missing Spec Endpoints:** Missing `POST /recommendations`, `GET /recipes/{id}`, and `POST /recipes/{id}/adapt`.

---

### 3.3 Frontend (`frontend/lib/`)

#### [`frontend/lib/services/detection_service.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/services/detection_service.dart)
* Posts to `${ApiConfig.baseUrl}/detection/detect` instead of `${ApiConfig.baseUrl}/detect`.

#### [`frontend/lib/services/auth_service.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/services/auth_service.dart) & [`register_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/register_screen.dart)
* Registration form only accepts and transmits `email` and `password`, omitting `display_name`.

#### [`frontend/lib/screens/confirmation_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/confirmation_screen.dart)
* Missing the two-tier quick-add chips specified in C4 (top ~10 non-detectable core ingredients + row of basics: salt, pepper, cooking oil).
* Does not support the dual entry path from Home (photo scan vs manual entry with quick-add chips).
* Passes confirmed IDs to legacy `RecipeMatchScreen` calling `/recipes/match`.

#### [`frontend/lib/screens/recipe_match_screen.dart`](file:///d:/CODING/PROJECTS/capstone/frontend/lib/screens/recipe_match_screen.dart)
* Displays match percentage badges (`XX% Match`) in green/orange/amber, contrary to Spec Rule 9.
* Lacks recommendation explanation cards, core completeness counters (`X/Y core`), dietary badges, and base serving cost estimates.

---

## 4. What C5 Needs Changed (in Order of the C5 Task List)

Checkpoint C5 covers **Schema v3 and Seed Data**. Work must strictly follow the sequential developer task list in [`docs/C5_TASKS.md`](file:///d:/CODING/PROJECTS/capstone/docs/C5_TASKS.md) (Tasks D1 to D8):

```mermaid
flowchart TD
    D1["D1: CSV Templates"] --> D2["D2: Schema v3 Migration"]
    D2 --> D3["D3: SQLAlchemy 2.0 Models"]
    D3 --> D4["D4: Data Seed Script"]
    D4 --> D5["D5: Safety Derivation Script"]
    D5 --> D6["D6: Seed Validation Suite"]
    D6 --> D7["D7: Query Checks"]
    D7 --> D8["D8: Tier 1 Load (15 Dishes)"]
```

### D1. CSV Templates
Generate clean, header-verified CSV templates matching the export specification so teammates' data entry aligns with the seed loader:
1. `ingredients.csv`: `name,allergy,diet_flag` (where empty values are forbidden; use `none` when unclassified).
2. `detection_labels.csv`: `ingredient,label` (exact lowercase YOLO class names).
3. `recipes.csv`: `name,description,servings,instructions,meal_type,category,difficulty,cook_time_minutes`.
4. `recipe_ingredients.csv`: `recipe,ingredient,is_core_ingredient,quantity,unit,note`.
5. `substitutes.csv`: `recipe,ingredient,substitute,quantity,unit,note`.
6. `recipe_nutrition.csv`: `recipe,calories,protein_g,carbohydrates_g,fat_g,fiber_g,sugar_g,sodium_mg,is_estimate,source,source_note`.
7. `recipe_videos.csv`: `recipe,youtube_video_id,video_url,thumbnail_url,channel_name,video_title,accessed_on`.
8. `ingredient_prices.csv`: `ingredient,source,amount,unit,price,price_date,source_note`.

### D2. Alembic Migration (Single Schema v3 Migration)
Create a single new Alembic migration that upgrades the schema from `a9a52bd3a7bd` to Schema v3:
1. **Define PostgreSQL ENUMs:**
   * `allergen_type`: `FISH`, `SHELLFISH`, `PEANUT`, `EGG`, `SOY`, `WHEAT`
   * `dietary_pattern`: `VEGETARIAN`, `VEGAN`, `HALAL`
   * `nutrition_goal`: `BALANCED`, `HIGH_PROTEIN`, `LOW_SODIUM`, `LOW_FAT`, `LOW_SUGAR`, `LOW_CARB`, `HIGH_FIBER`, `LOW_CALORIE`
   * `meal_type`: `BREAKFAST`, `LUNCH`, `DINNER`, `MERIENDA`
   * `recipe_category`: `CHICKEN`, `PORK`, `BEEF`, `SEAFOOD`, `VEGETABLE`, `NOODLES`
   * `difficulty`: `EASY`, `MEDIUM`, `HARD`
   * `unit`: `G`, `KG`, `ML`, `L`, `PIECE`
   * `price_source`: `DA_SJDM_PUBLIC_MARKET`, `DA_REGION_3`, `SM_CITY_SJDM`
   * `diet_flag`: `MEAT`, `PORK`, `FISH`, `SHELLFISH`, `EGG`, `DAIRY`, `HONEY`, `ALCOHOL`
   * *Critical rule:* Create ENUMs once, and use `create_type=False` on all PostgreSQL array columns (`allergy`, `dietary_pattern`, `meal_type`, `diet_flag`) to prevent "type already exists" errors.
2. **Rename Table & Columns:**
   * Rename table `ingredient_aliases` -> `ingredient_detection_labels`.
   * Rename columns: `ingredient_alias_id` -> `detection_label_id`, `alias_text` -> `label`. Enforce `UNIQUE (label)`.
3. **Create New Tables:**
   * `user_preferences`: `user_id` (PK, FK -> users ON DELETE CASCADE), `dietary_pattern[] NULL`, `allergy[] NULL`, `nutrition_goal NULL`.
   * `recipe_nutrition`: `recipe_id` (PK, FK -> recipes ON DELETE CASCADE), macros, `is_estimate`, `source`, `source_note`.
   * `recipe_videos`: `recipe_video_id` (PK), `recipe_id` (FK -> recipes, UNIQUE, ON DELETE CASCADE), YouTube metadata, `accessed_on`.
4. **Alter Existing Tables:**
   * `users`: add `display_name VARCHAR NOT NULL` (backfill if rows exist).
   * `refresh_tokens`: rename `token_family` -> `family_id`, drop `is_revoked`, add `revoked_at TIMESTAMPTZ NULL`, rename `created_at` -> `issued_at`, add `replaced_by_token_id UUID NULL FK -> refresh_tokens`, add indexes on `(user_id)` and `(family_id)`.
   * `ingredients`: add `allergy allergen_type[] NULL`, `diet_flag diet_flag[] NULL`, add `UNIQUE (name)`.
   * `recipes`: add `description TEXT NULL`, convert `instructions` to JSONB, convert `meal_type` to `meal_type[]`, add `category recipe_category NOT NULL`, alter `difficulty` to new enum, add `dietary_pattern dietary_pattern[] NOT NULL default '{}'`, add `allergy allergen_type[] NOT NULL default '{}'`, add `UNIQUE (name)`.
   * `recipe_ingredients`: drop `is_required`, alter `unit` to `unit` enum, add `UNIQUE (recipe_id, ingredient_id)`.
   * `substitutes`: drop `amount_ratio`, add `quantity NUMERIC(10,2) NULL`, `unit unit NULL`, `note TEXT NULL`, add `ON DELETE CASCADE` to `recipe_ingredient_id`, add `UNIQUE (recipe_ingredient_id, substitute_ingredient_id)`.
   * `ingredient_prices`: drop `package_type` and `updated_at`, add `price_date DATE NOT NULL`, `source_note TEXT NULL`, alter `source` to `price_source` enum, alter `unit` to `unit` enum, add `UNIQUE (ingredient_id, source, amount, unit)`.

### D3. SQLAlchemy 2.0 Models
1. Create `backend/app/models/user_preferences.py`, `backend/app/models/recipe_nutrition.py`, `backend/app/models/recipe_videos.py`.
2. Rename `ingredient_aliases.py` to `ingredient_detection_labels.py` and update imports.
3. Update all existing models in `backend/app/models/` to reflect v3 types, constraints, and relationships.
4. Update `backend/app/models/__init__.py` to export the 11 official Schema v3 models.

### D4. Seed Loader (`seed.py`)
Implement the loader script reading CSVs and inserting data using name-to-ID lookups in strict dependency order:
1. `Ingredients`
2. `Ingredient_Detection_Labels`
3. `Recipes`
4. `Recipe_Ingredients`
5. `Substitutes`
6. `Recipe_Nutrition`
7. `Recipe_Videos`
8. `Ingredient_Prices` (upsert on unique compound key)

The loader must provide actionable error reporting: file name, row number, invalid value, and closest matched candidate on typos.

### D5. Derivation Script
Automate derivation of `Recipes.allergy` and `Recipes.dietary_pattern` as defined in Spec Section 3.3 and Data Methodology Section 6:
* **Allergen Derivation:** Union of all allergens from every base ingredient (core and non-core) and every substitute ingredient.
* **Dietary Pattern Derivation:** A recipe qualifies for a pattern if and only if every ingredient and every substitute satisfies the pattern:
  - `VEGETARIAN`: No ingredients with `MEAT`, `FISH`, or `SHELLFISH`.
  - `VEGAN`: `VEGETARIAN` + no `EGG`, `DAIRY`, or `HONEY`.
  - `HALAL`: No `PORK` or `ALCOHOL`.
* Both derived arrays are persisted on `Recipes` and are `NOT NULL default '{}'`.

### D6. Seed Validation Script
Implement the automated sanity checks from Data Methodology Section 10:
* Every recipe has `servings > 0`, at least 1 core ingredient, an associated nutrition record, and a video record.
* Units belong to `{G, KG, ML, L, PIECE}`; quantity and unit are always present together.
* Every substitute differs from original, is not already an ingredient of the same recipe, and dish-defining ingredients have zero substitutes.
* Every ingredient in a recipe or substitute has classified `allergy` and `diet_flag` (the word `none` when empty; blank stops the script).
* Labels match the YOLO class list, and every YOLO class has a label row.
* Active prices have `amount > 0`, `price > 0`, valid source, and `price_date`.
* Video URLs are valid YouTube watch links with an 11-character video ID, channel name, and access date.

### D7. Query Checks
Execute and verify SQL queries against real loaded data:
1. Recipe retrieval with eager-loaded ingredients, substitutes, nutrition, video, and prices.
2. PostgreSQL array filtering:
   - Allergen filter: `NOT (recipe.allergy && :user_allergies)`
   - Dietary filter: `recipe.dietary_pattern @> :user_dietary_patterns`
3. Completeness calculation: `(available + substituted core) / total core`.
4. Lowest-cost package combination query respecting source priority: `DA_SJDM_PUBLIC_MARKET > DA_REGION_3 > SM_CITY_SJDM`.

### D8. Tier 1 Load
Load the 15 Tier 1 dishes (Adobong Manok, Tinolang Manok, Chicken Afritada, Adobong Baboy, Sinigang na Baboy, Menudong Baboy, Beef Kare-Kare, Beef Caldereta, Sinigang na Hipon, Paksiw na Isda, Daing na Bangus, Adobong Kangkong, Pinakbet, Tortang Talong, Pancit Bihon). Verify zero validation errors.

---

## 5. Risks and Data Loss Considerations

Before applying migrations or executing seed scripts, several critical risks must be planned for:

### 5.1 Existing Database Data Loss
1. **Mock Data Incompatibility:** The current database contains legacy V1 rows for recipes, ingredients, prices, and substitutes.
   * `substitutes.amount_ratio` has no direct mathematical equivalent to `(quantity, unit)` without recipe serving context. Existing substitute records cannot be preserved as-is.
   * `recipes.instructions` stores plain text blocks. Casting directly to `JSONB` without parsing would corrupt or fail the migration.
   * `recipes.meal_type` contains `"Dessert"`, which does not exist in v3.
   * `ingredient_prices.source` contains `"DA"` and `"SM"`, which do not match v3 enum literals (`DA_SJDM_PUBLIC_MARKET`, `DA_REGION_3`, `SM_CITY_SJDM`).
2. **Recommendation for V1 Data:** Since V1 data was temporary mock data, the safest and cleanest approach for C5 is to:
   * Keep existing user authentication records intact (or backfill `display_name`).
   * Cleanly truncate/re-seed recipe and catalog tables (`recipes`, `recipe_ingredients`, `substitutes`, `ingredient_prices`, `ingredients`, `ingredient_detection_labels`) using the official C5 seed dataset.
   * *Explicit confirmation must be obtained before truncating any tables.*

### 5.2 User Table Schema Mutation (`users.display_name`)
* Adding `display_name VARCHAR NOT NULL` to `users` will fail if there are existing user rows in the database.
* **Mitigation:** The migration must supply a default or backfill existing records (e.g., `split_part(email, '@', 1)`) before setting the column to `NOT NULL`.

### 5.3 PostgreSQL ENUM and Array Gotchas in Alembic
* PostgreSQL handles ENUM types globally per database. Calling `.create()` on an ENUM that already exists causes migration failure.
* Declaring `ARRAY(Enum(...))` in SQLAlchemy without `create_type=False` attempts to create the ENUM twice.
* **Mitigation:** Always use `sa.Enum(..., name="...", create_type=False)` on array columns in both models and migrations.

### 5.4 Test Suite Breakages
* [`test_recipe_matching_api.py`](file:///d:/CODING/PROJECTS/capstone/backend/tests/test_recipe_matching_api.py) currently relies on hardcoded primary keys (`ingredient_ids: [5, 8]` for Chicken and Garlic) and asserts `match_percentage`.
* Once C5 seed data is loaded and C6–C8 are implemented, tests that assert `match_percentage` or hardcoded integer IDs will fail unless updated to match v3 response schemas and dynamic fixture setup.

### 5.5 Mobile App API Desynchronization
* Renaming `/detection/detect` to `/detect` or altering `POST /auth/register` (requiring `display_name`) will temporarily cause API errors in the Flutter client if the backend changes before the frontend is updated.
* **Mitigation:** Coordinate API endpoint updates or support backward-compatible aliases until the Flutter screens are transitioned.
