"""SakaLuto Seed Script (Schema v3 & Tier 1 Seed Data).

This script:
1. Validates all CSV files in docs/sample_data according to Data Methodology Section 10.
2. Derives recipe allergens and dietary patterns from ingredient tags and substitutes.
3. Loads data in strict dependency order:
   - Ingredients
   - IngredientDetectionLabels
   - Recipes
   - RecipeIngredients
   - Substitutes
   - RecipeNutrition
   - RecipeVideos
   - IngredientPrices
4. Prints a coverage report for priced and unpriced core ingredients and source counts.
"""

from __future__ import annotations

import csv
import difflib
from datetime import date
from decimal import Decimal
from pathlib import Path
from typing import Any

from sqlalchemy import delete
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.orm import Session

from app.db.session import SessionLocal
from app.models.enums import (
    AllergenType,
    DietFlag,
    DietaryPattern,
    Difficulty,
    IngredientCategory,
    MealType,
    PriceSource,
    RecipeCategory,
    Unit,
)
from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.models.ingredient_prices import IngredientPrice
from app.models.ingredients import Ingredient
from app.models.recipe_ingredients import RecipeIngredient
from app.models.recipe_nutrition import RecipeNutrition
from app.models.recipe_videos import RecipeVideo
from app.models.recipes import Recipe
from app.models.substitutes import Substitute

DEFAULT_SAMPLE_DATA_DIR = Path(__file__).resolve().parents[3] / "docs" / "sample_data"

VALID_ALLERGENS = {e.value for e in AllergenType}
VALID_DIET_FLAGS = {e.value for e in DietFlag}
VALID_INGREDIENT_CATEGORIES = {e.value for e in IngredientCategory}
VALID_UNITS = {e.value for e in Unit}
VALID_PRICE_SOURCES = {e.value for e in PriceSource}
VALID_MEAL_TYPES = {e.value for e in MealType}
VALID_CATEGORIES = {e.value for e in RecipeCategory}
VALID_DIFFICULTIES = {e.value for e in Difficulty}


def parse_pipe(val: str | None) -> list[str]:
    """Parse pipe-separated string into a list of trimmed strings. Empty or 'none' returns []."""
    if not val:
        return []
    val = val.strip()
    if val.lower() in ("", "none"):
        return []
    return [item.strip() for item in val.split("|") if item.strip()]


def key(name: str) -> str:
    """Normalize names for case-insensitive lookup and duplicate detection."""
    return name.strip().casefold()


def load_csv(path: Path) -> list[dict[str, str]]:
    """Load a CSV file as a list of string dictionaries."""
    if not path.is_file():
        raise FileNotFoundError(f"Required CSV file not found: {path}")
    with open(path, mode="r", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def closest_match(target: str, candidates: list[str]) -> str:
    """Find closest candidate name for helpful error messages on typos."""
    matches = difflib.get_close_matches(target, candidates, n=1, cutoff=0.5)
    return f" (did you mean '{matches[0]}' ?)" if matches else ""


# ---------------------------------------------------------------------------
# Validation (Data Methodology Section 10)
# ---------------------------------------------------------------------------

def validate_datasets(data_dir: Path) -> dict[str, list[dict[str, str]]]:
    """Validate all CSV files in data_dir before any database operations.

    Returns the loaded datasets if valid, or raises ValueError with all issues.
    """
    errors: list[str] = []

    def add_err(file_name: str, row_idx: int, message: str) -> None:
        errors.append(f"{file_name} line {row_idx}: {message}")

    datasets: dict[str, list[dict[str, str]]] = {
        "ingredients": load_csv(data_dir / "ingredients.csv"),
        "detection_labels": load_csv(data_dir / "detection_labels.csv"),
        "recipes": load_csv(data_dir / "recipes.csv"),
        "recipe_ingredients": load_csv(data_dir / "recipe_ingredients.csv"),
        "substitutes": load_csv(data_dir / "substitutes.csv"),
        "recipe_nutrition": load_csv(data_dir / "recipe_nutrition.csv"),
        "recipe_videos": load_csv(data_dir / "recipe_videos.csv"),
        "ingredient_prices": load_csv(data_dir / "ingredient_prices.csv"),
    }

    # 1. Ingredients
    ing_map: dict[str, dict[str, str]] = {}
    for i, r in enumerate(datasets["ingredients"], start=2):
        name = r.get("name", "").strip()
        if not name:
            add_err("ingredients.csv", i, "ingredient name cannot be empty")
            continue
        k = key(name)
        if k in ing_map:
            add_err("ingredients.csv", i, f"duplicate ingredient name '{name}'")
        allergy_raw = r.get("allergy", "").strip()
        diet_raw = r.get("diet_flag", "").strip()
        if not allergy_raw or not diet_raw:
            add_err("ingredients.csv", i, f"'{name}' is not classified (must specify 'none' if empty)")
        for a in parse_pipe(allergy_raw):
            if a not in VALID_ALLERGENS:
                add_err("ingredients.csv", i, f"unknown allergen '{a}' in '{name}'")
        for d in parse_pipe(diet_raw):
            if d not in VALID_DIET_FLAGS:
                add_err("ingredients.csv", i, f"unknown diet flag '{d}' in '{name}'")
        cat_raw = r.get("category", "").strip()
        if cat_raw and cat_raw not in VALID_INGREDIENT_CATEGORIES:
            add_err("ingredients.csv", i, f"unknown ingredient category '{cat_raw}' in '{name}'")
        verified_raw = r.get("is_allergen_verified", "").strip().lower()
        if verified_raw and verified_raw not in {"true", "false"}:
            add_err("ingredients.csv", i, f"is_allergen_verified must be 'true' or 'false' in '{name}'")
        ing_map[k] = r

    ing_names_list = [r["name"] for r in datasets["ingredients"]]

    def check_ing_exists(file_name: str, row_idx: int, field_name: str, val: str) -> bool:
        if key(val) not in ing_map:
            sug = closest_match(val, ing_names_list)
            add_err(file_name, row_idx, f"unknown ingredient '{val}' in {field_name}{sug}")
            return False
        return True

    # 2. Recipes
    recipe_map: dict[str, dict[str, str]] = {}
    for i, r in enumerate(datasets["recipes"], start=2):
        name = r.get("name", "").strip()
        if not name:
            add_err("recipes.csv", i, "recipe name cannot be empty")
            continue
        k = key(name)
        if k in recipe_map:
            add_err("recipes.csv", i, f"duplicate recipe '{name}'")
        try:
            servings = int(r.get("servings", "0"))
            if servings <= 0:
                add_err("recipes.csv", i, "servings must be greater than 0")
        except ValueError:
            add_err("recipes.csv", i, f"invalid servings '{r.get('servings')}'")

        try:
            cook_time = int(r.get("cook_time_minutes", "0"))
            if cook_time <= 0:
                add_err("recipes.csv", i, "cook_time_minutes must be greater than 0")
        except ValueError:
            add_err("recipes.csv", i, f"invalid cook_time_minutes '{r.get('cook_time_minutes')}'")

        meals = parse_pipe(r.get("meal_type"))
        if not meals:
            add_err("recipes.csv", i, "recipe must have at least one meal_type")
        for m in meals:
            if m not in VALID_MEAL_TYPES:
                add_err("recipes.csv", i, f"unknown meal_type '{m}'")

        cat = r.get("category", "").strip()
        if cat not in VALID_CATEGORIES:
            add_err("recipes.csv", i, f"unknown category '{cat}'")

        diff = r.get("difficulty", "").strip()
        if diff not in VALID_DIFFICULTIES:
            add_err("recipes.csv", i, f"unknown difficulty '{diff}'")

        instructions = parse_pipe(r.get("instructions"))
        if not instructions:
            add_err("recipes.csv", i, "recipe must have at least one instruction step")

        recipe_map[k] = r

    recipe_names_list = [r["name"] for r in datasets["recipes"]]

    def check_recipe_exists(file_name: str, row_idx: int, rname: str) -> bool:
        if key(rname) not in recipe_map:
            sug = closest_match(rname, recipe_names_list)
            add_err(file_name, row_idx, f"unknown recipe '{rname}'{sug}")
            return False
        return True

    # 3. Detection Labels
    seen_labels: set[str] = set()
    for i, r in enumerate(datasets["detection_labels"], start=2):
        lbl = r.get("label", "").strip()
        if not lbl:
            add_err("detection_labels.csv", i, "label cannot be empty")
        elif lbl in seen_labels:
            add_err("detection_labels.csv", i, f"duplicate detection label '{lbl}'")
        seen_labels.add(lbl)
        check_ing_exists("detection_labels.csv", i, "ingredient", r.get("ingredient", ""))

    # 4. Recipe Ingredients
    rec_ing_map: dict[tuple[str, str], dict[str, str]] = {}
    for i, r in enumerate(datasets["recipe_ingredients"], start=2):
        rname = r.get("recipe", "").strip()
        iname = r.get("ingredient", "").strip()
        check_recipe_exists("recipe_ingredients.csv", i, rname)
        check_ing_exists("recipe_ingredients.csv", i, "ingredient", iname)

        core_val = r.get("is_core_ingredient", "").strip().lower()
        if core_val not in ("true", "false"):
            add_err("recipe_ingredients.csv", i, "is_core_ingredient must be 'true' or 'false'")

        qty_str = r.get("quantity", "").strip()
        unit_str = r.get("unit", "").strip()
        if bool(qty_str) != bool(unit_str):
            add_err("recipe_ingredients.csv", i, "quantity and unit must be provided together or both empty")
        if unit_str and unit_str not in VALID_UNITS:
            add_err("recipe_ingredients.csv", i, f"bad unit '{unit_str}'")
        if qty_str:
            try:
                qty = float(qty_str)
                if qty <= 0:
                    add_err("recipe_ingredients.csv", i, "quantity must be greater than 0")
            except ValueError:
                add_err("recipe_ingredients.csv", i, f"invalid quantity '{qty_str}'")

        pair = (key(rname), key(iname))
        if pair in rec_ing_map:
            add_err("recipe_ingredients.csv", i, f"duplicate recipe ingredient pair '{rname}' + '{iname}'")
        rec_ing_map[pair] = r

    # Validate that every recipe has at least one core ingredient
    for rk, r in recipe_map.items():
        core_count = sum(
            1 for (rn, _), item in rec_ing_map.items()
            if rn == rk and item.get("is_core_ingredient", "").strip().lower() == "true"
        )
        if core_count == 0:
            add_err("recipe_ingredients.csv", 1, f"recipe '{r['name']}' has no core ingredient")

    # 5. Substitutes
    for i, r in enumerate(datasets["substitutes"], start=2):
        rname = r.get("recipe", "").strip()
        iname = r.get("ingredient", "").strip()
        sname = r.get("substitute", "").strip()
        rk = key(rname)
        ik = key(iname)
        sk = key(sname)

        if (rk, ik) not in rec_ing_map:
            add_err("substitutes.csv", i, f"'{iname}' is not an ingredient of '{rname}'")
        check_ing_exists("substitutes.csv", i, "substitute", sname)

        if ik == sk:
            add_err("substitutes.csv", i, f"substitute '{sname}' cannot equal original ingredient")
        if (rk, sk) in rec_ing_map:
            add_err("substitutes.csv", i, f"substitute '{sname}' is already an ingredient of '{rname}'")

        qty_str = r.get("quantity", "").strip()
        unit_str = r.get("unit", "").strip()
        if bool(qty_str) != bool(unit_str):
            add_err("substitutes.csv", i, "substitute quantity and unit must be provided together")
        if unit_str and unit_str not in VALID_UNITS:
            add_err("substitutes.csv", i, f"bad substitute unit '{unit_str}'")
        if qty_str:
            try:
                if float(qty_str) <= 0:
                    add_err("substitutes.csv", i, "substitute quantity must be greater than 0")
            except ValueError:
                add_err("substitutes.csv", i, f"invalid substitute quantity '{qty_str}'")

    # 6. Recipe Nutrition
    seen_nutrition_recipes: set[str] = set()
    for i, r in enumerate(datasets["recipe_nutrition"], start=2):
        rname = r.get("recipe", "").strip()
        check_recipe_exists("recipe_nutrition.csv", i, rname)
        rk = key(rname)
        if rk in seen_nutrition_recipes:
            add_err("recipe_nutrition.csv", i, f"duplicate nutrition row for recipe '{rname}'")
        seen_nutrition_recipes.add(rk)

        for nutrient in ("calories", "protein_g", "carbohydrates_g", "fat_g", "fiber_g", "sugar_g", "sodium_mg"):
            val_str = r.get(nutrient, "").strip()
            try:
                val = float(val_str)
                if val < 0:
                    add_err("recipe_nutrition.csv", i, f"{nutrient} cannot be negative")
            except ValueError:
                add_err("recipe_nutrition.csv", i, f"invalid numeric value for {nutrient}: '{val_str}'")

        if not r.get("source", "").strip():
            add_err("recipe_nutrition.csv", i, "nutrition source cannot be empty")

    for rk, r in recipe_map.items():
        if rk not in seen_nutrition_recipes:
            add_err("recipe_nutrition.csv", 1, f"recipe '{r['name']}' has no nutrition row")

    # 7. Recipe Videos
    seen_video_recipes: set[str] = set()
    for i, r in enumerate(datasets["recipe_videos"], start=2):
        rname = r.get("recipe", "").strip()
        check_recipe_exists("recipe_videos.csv", i, rname)
        rk = key(rname)
        if rk in seen_video_recipes:
            add_err("recipe_videos.csv", i, f"duplicate video row for recipe '{rname}'")
        seen_video_recipes.add(rk)

        url = r.get("video_url", "").strip()
        if "watch?v=" not in url or len(url.split("watch?v=")[1]) != 11:
            add_err("recipe_videos.csv", i, f"invalid YouTube URL '{url}' (must have 11-char watch?v= ID)")

        if not r.get("channel_name", "").strip():
            add_err("recipe_videos.csv", i, "channel_name cannot be empty")

        if not r.get("video_title", "").strip():
            add_err("recipe_videos.csv", i, "video_title cannot be empty")

        try:
            date.fromisoformat(r.get("accessed_on", "").strip())
        except ValueError:
            add_err("recipe_videos.csv", i, f"invalid accessed_on date '{r.get('accessed_on')}'")

    for rk, r in recipe_map.items():
        if rk not in seen_video_recipes:
            add_err("recipe_videos.csv", 1, f"recipe '{r['name']}' has no video row")

    # 8. Ingredient Prices
    seen_prices: set[tuple[str, str, str, str]] = set()
    for i, r in enumerate(datasets["ingredient_prices"], start=2):
        iname = r.get("ingredient", "").strip()
        check_ing_exists("ingredient_prices.csv", i, "ingredient", iname)

        src = r.get("source", "").strip()
        if src not in VALID_PRICE_SOURCES:
            add_err("ingredient_prices.csv", i, f"unknown price source '{src}'")

        u = r.get("unit", "").strip()
        if u not in VALID_UNITS:
            add_err("ingredient_prices.csv", i, f"bad unit '{u}'")

        try:
            amt = float(r.get("amount", "0"))
            if amt <= 0:
                add_err("ingredient_prices.csv", i, "amount must be greater than 0")
        except ValueError:
            add_err("ingredient_prices.csv", i, f"invalid amount '{r.get('amount')}'")

        try:
            pr = float(r.get("price", "0"))
            if pr <= 0:
                add_err("ingredient_prices.csv", i, "price must be greater than 0")
        except ValueError:
            add_err("ingredient_prices.csv", i, f"invalid price '{r.get('price')}'")

        try:
            date.fromisoformat(r.get("price_date", "").strip())
        except ValueError:
            add_err("ingredient_prices.csv", i, f"invalid price_date '{r.get('price_date')}'")

        pk = (key(iname), src, r.get("amount", "").strip(), u)
        if pk in seen_prices:
            add_err("ingredient_prices.csv", i, f"duplicate price row for {iname} ({src}, {r.get('amount')}{u})")
        seen_prices.add(pk)

    if errors:
        msg = f"Validation failed with {len(errors)} error(s):\n" + "\n".join(f"  - {e}" for e in errors)
        raise ValueError(msg)

    return datasets


# ---------------------------------------------------------------------------
# Allergen & Dietary Pattern Derivation
# ---------------------------------------------------------------------------

def derive_recipe_tags(
    recipe_name: str,
    recipe_ingredients: list[dict[str, str]],
    substitutes: list[dict[str, str]],
    ingredient_tags_map: dict[str, tuple[list[str], list[str], bool]],
) -> tuple[list[AllergenType], list[DietaryPattern], bool]:
    """Derive a recipe's allergen, dietary pattern arrays, and verification flag.

    Allergens: Union of all base ingredients and substitutes.
    Dietary Patterns:
      - VEGETARIAN: If no ingredient/substitute has MEAT, FISH, or SHELLFISH.
      - VEGAN: If VEGETARIAN and no EGG, DAIRY, or HONEY.
      - HALAL: If no PORK or ALCOHOL.
      - PESCATARIAN: If no ingredient/substitute has MEAT.
      - PORK_FREE: If no ingredient/substitute has PORK.
    """
    rk = key(recipe_name)
    used_ing_keys: set[str] = {
        key(ri["ingredient"]) for ri in recipe_ingredients if key(ri["recipe"]) == rk
    }
    for sub in substitutes:
        if key(sub["recipe"]) == rk:
            used_ing_keys.add(key(sub["substitute"]))

    all_allergens: set[str] = set()
    all_diet_flags: set[str] = set()
    all_verified = True

    for ik in used_ing_keys:
        allergies, flags, is_verified = ingredient_tags_map[ik]
        all_allergens.update(allergies)
        all_diet_flags.update(flags)
        if not is_verified:
            all_verified = False

    derived_patterns: list[DietaryPattern] = []
    if not (all_diet_flags & {"MEAT", "FISH", "SHELLFISH"}):
        derived_patterns.append(DietaryPattern.VEGETARIAN)
        if not (all_diet_flags & {"EGG", "DAIRY", "HONEY"}):
            derived_patterns.append(DietaryPattern.VEGAN)

    if not (all_diet_flags & {"PORK", "ALCOHOL"}):
        derived_patterns.append(DietaryPattern.HALAL)

    if not (all_diet_flags & {"MEAT"}):
        derived_patterns.append(DietaryPattern.PESCATARIAN)

    if not (all_diet_flags & {"PORK"}):
        derived_patterns.append(DietaryPattern.PORK_FREE)

    derived_allergens = [AllergenType(a) for a in sorted(all_allergens)]
    return derived_allergens, derived_patterns, all_verified


# ---------------------------------------------------------------------------
# Seeding
# ---------------------------------------------------------------------------

def seed_database(db: Session, data_dir: Path = DEFAULT_SAMPLE_DATA_DIR, clean: bool = True) -> dict[str, int]:
    """Validate datasets and seed tables in strict dependency order."""
    print(f"Loading and validating CSV files from: {data_dir}")
    datasets = validate_datasets(data_dir)
    print("CSV validation passed cleanly!")

    if clean:
        print("Cleaning existing catalog and recipe data (preserving user accounts)...")
        db.execute(delete(IngredientPrice))
        db.execute(delete(RecipeVideo))
        db.execute(delete(RecipeNutrition))
        db.execute(delete(Substitute))
        db.execute(delete(RecipeIngredient))
        db.execute(delete(Recipe))
        db.execute(delete(IngredientDetectionLabel))
        db.execute(delete(Ingredient))
        db.flush()

    counts: dict[str, int] = {}

    # 1. Ingredients
    print("Seeding Ingredients...")
    ing_name_to_id: dict[str, int] = {}
    ing_tags_map: dict[str, tuple[list[str], list[str], bool]] = {}

    for row in datasets["ingredients"]:
        name = row["name"].strip()
        allergies = parse_pipe(row.get("allergy"))
        flags = parse_pipe(row.get("diet_flag"))
        cat_raw = row.get("category", "").strip()
        category = IngredientCategory(cat_raw) if cat_raw else IngredientCategory.OTHER
        source_note = row.get("allergen_source_note", "").strip() or None
        verified_raw = row.get("is_allergen_verified", "").strip().lower()
        is_verified = verified_raw != "false"

        ing_tags_map[key(name)] = (allergies, flags, is_verified)

        ing_obj = Ingredient(
            name=name,
            is_active=True,
            category=category,
            allergy=[AllergenType(a) for a in allergies] if allergies else [],
            allergen_source_note=source_note,
            is_allergen_verified=is_verified,
            diet_flag=[DietFlag(d) for d in flags] if flags else [],
        )
        db.add(ing_obj)

    db.flush()
    counts["ingredients"] = len(datasets["ingredients"])

    # Build ingredient ID map
    for row in datasets["ingredients"]:
        name = row["name"].strip()
        ing_db = db.query(Ingredient).filter(Ingredient.name == name).first()
        if ing_db:
            ing_name_to_id[key(name)] = ing_db.ingredient_id

    # 2. Ingredient Detection Labels
    print("Seeding Ingredient Detection Labels...")
    for row in datasets["detection_labels"]:
        lbl = row["label"].strip()
        iname = row["ingredient"].strip()
        ing_id = ing_name_to_id[key(iname)]
        db.add(IngredientDetectionLabel(label=lbl, ingredient_id=ing_id))
    db.flush()
    counts["detection_labels"] = len(datasets["detection_labels"])

    # 3. Recipes (with derived allergens and dietary patterns)
    print("Seeding Recipes with dynamically derived safety tags...")
    rec_name_to_id: dict[str, int] = {}
    for row in datasets["recipes"]:
        rname = row["name"].strip()
        derived_allergens, derived_patterns, is_allergen_verified = derive_recipe_tags(
            recipe_name=rname,
            recipe_ingredients=datasets["recipe_ingredients"],
            substitutes=datasets["substitutes"],
            ingredient_tags_map=ing_tags_map,
        )

        rec_obj = Recipe(
            name=rname,
            description=row.get("description", "").strip() or None,
            servings=int(row["servings"]),
            instructions=parse_pipe(row["instructions"]),
            meal_type=[MealType(m) for m in parse_pipe(row["meal_type"])],
            category=RecipeCategory(row["category"].strip()),
            difficulty=Difficulty(row["difficulty"].strip()),
            cook_time_minutes=int(row["cook_time_minutes"]),
            dietary_pattern=derived_patterns,
            allergy=derived_allergens,
            is_allergen_verified=is_allergen_verified,
            is_active=True,
        )
        db.add(rec_obj)

    db.flush()
    counts["recipes"] = len(datasets["recipes"])

    # Build recipe ID map
    for row in datasets["recipes"]:
        rname = row["name"].strip()
        rec_db = db.query(Recipe).filter(Recipe.name == rname).first()
        if rec_db:
            rec_name_to_id[key(rname)] = rec_db.recipe_id

    # 4. Recipe Ingredients
    print("Seeding Recipe Ingredients...")
    rec_ing_key_to_id: dict[tuple[int, int], int] = {}
    for row in datasets["recipe_ingredients"]:
        r_id = rec_name_to_id[key(row["recipe"])]
        i_id = ing_name_to_id[key(row["ingredient"])]
        is_core = row["is_core_ingredient"].strip().lower() == "true"
        qty_str = row.get("quantity", "").strip()
        unit_str = row.get("unit", "").strip()
        note = row.get("note", "").strip() or None

        ri_obj = RecipeIngredient(
            recipe_id=r_id,
            ingredient_id=i_id,
            is_core_ingredient=is_core,
            quantity=Decimal(qty_str) if qty_str else None,
            unit=Unit(unit_str) if unit_str else None,
            note=note,
        )
        db.add(ri_obj)

    db.flush()
    counts["recipe_ingredients"] = len(datasets["recipe_ingredients"])

    # Build (recipe_id, ingredient_id) -> recipe_ingredient_id map
    for ri_db in db.query(RecipeIngredient).all():
        rec_ing_key_to_id[(ri_db.recipe_id, ri_db.ingredient_id)] = ri_db.recipe_ingredient_id

    # 5. Substitutes
    print("Seeding Substitutes...")
    for row in datasets["substitutes"]:
        r_id = rec_name_to_id[key(row["recipe"])]
        orig_i_id = ing_name_to_id[key(row["ingredient"])]
        sub_i_id = ing_name_to_id[key(row["substitute"])]
        ri_id = rec_ing_key_to_id[(r_id, orig_i_id)]

        qty_str = row.get("quantity", "").strip()
        unit_str = row.get("unit", "").strip()
        note = row.get("note", "").strip() or None

        sub_obj = Substitute(
            recipe_ingredient_id=ri_id,
            substitute_ingredient_id=sub_i_id,
            quantity=Decimal(qty_str) if qty_str else None,
            unit=Unit(unit_str) if unit_str else None,
            note=note,
            is_active=True,
        )
        db.add(sub_obj)

    db.flush()
    counts["substitutes"] = len(datasets["substitutes"])

    # 6. Recipe Nutrition
    print("Seeding Recipe Nutrition...")
    for row in datasets["recipe_nutrition"]:
        r_id = rec_name_to_id[key(row["recipe"])]
        nut_obj = RecipeNutrition(
            recipe_id=r_id,
            calories=Decimal(row["calories"].strip()),
            protein_g=Decimal(row["protein_g"].strip()),
            carbohydrates_g=Decimal(row["carbohydrates_g"].strip()),
            fat_g=Decimal(row["fat_g"].strip()),
            fiber_g=Decimal(row["fiber_g"].strip()),
            sugar_g=Decimal(row["sugar_g"].strip()),
            sodium_mg=Decimal(row["sodium_mg"].strip()),
            is_estimate=True,
            source=row["source"].strip(),
            source_note=row.get("source_note", "").strip() or None,
        )
        db.add(nut_obj)

    db.flush()
    counts["recipe_nutrition"] = len(datasets["recipe_nutrition"])

    # 7. Recipe Videos
    print("Seeding Recipe Videos...")
    for row in datasets["recipe_videos"]:
        r_id = rec_name_to_id[key(row["recipe"])]
        url = row["video_url"].strip()
        yt_id = url.split("watch?v=")[1]
        thumb = row.get("thumbnail_url", "").strip() or f"https://img.youtube.com/vi/{yt_id}/hqdefault.jpg"
        vid_obj = RecipeVideo(
            recipe_id=r_id,
            youtube_video_id=yt_id,
            video_url=url,
            thumbnail_url=thumb,
            channel_name=row["channel_name"].strip(),
            video_title=row["video_title"].strip(),
            accessed_on=date.fromisoformat(row["accessed_on"].strip()),
        )
        db.add(vid_obj)

    db.flush()
    counts["recipe_videos"] = len(datasets["recipe_videos"])

    # 8. Ingredient Prices
    print("Seeding Ingredient Prices...")
    for row in datasets["ingredient_prices"]:
        i_id = ing_name_to_id[key(row["ingredient"])]
        stmt = pg_insert(IngredientPrice).values(
            ingredient_id=i_id,
            source=PriceSource(row["source"].strip()),
            amount=Decimal(row["amount"].strip()),
            unit=Unit(row["unit"].strip()),
            price=Decimal(row["price"].strip()),
            price_date=date.fromisoformat(row["price_date"].strip()),
            is_active=True,
            source_note=row.get("source_note", "").strip() or None,
        )
        stmt = stmt.on_conflict_do_update(
            index_elements=["ingredient_id", "source", "amount", "unit"],
            set_={
                "price": stmt.excluded.price,
                "price_date": stmt.excluded.price_date,
                "is_active": stmt.excluded.is_active,
                "source_note": stmt.excluded.source_note,
            },
        )
        db.execute(stmt)

    db.commit()
    counts["ingredient_prices"] = len(datasets["ingredient_prices"])
    print("Database transaction committed successfully!")

    print_coverage_report(datasets)
    return counts


# ---------------------------------------------------------------------------
# Coverage Report
# ---------------------------------------------------------------------------

def print_coverage_report(datasets: dict[str, list[dict[str, str]]]) -> None:
    """Print the C5 coverage report: priced vs unpriced core ingredients, and prices by source."""
    core_ingredients = {
        key(ri["ingredient"]): ri["ingredient"]
        for ri in datasets["recipe_ingredients"]
        if ri.get("is_core_ingredient", "").strip().lower() == "true"
    }

    priced_ingredients = {
        key(p["ingredient"]) for p in datasets["ingredient_prices"]
    }

    unpriced_core = [
        name for k, name in core_ingredients.items() if k not in priced_ingredients
    ]
    priced_core = [
        name for k, name in core_ingredients.items() if k in priced_ingredients
    ]

    source_counts: dict[str, int] = {}
    for p in datasets["ingredient_prices"]:
        src = p["source"]
        source_counts[src] = source_counts.get(src, 0) + 1

    print("\n" + "=" * 60)
    print("SAKALUTO C5 COVERAGE REPORT")
    print("=" * 60)
    print(f"Total Unique Core Ingredients : {len(core_ingredients)}")
    print(f"Priced Core Ingredients       : {len(priced_core)}")
    print(f"Unpriced Core Ingredients     : {len(unpriced_core)}")
    if unpriced_core:
        print("  Unpriced items: " + ", ".join(unpriced_core))
    else:
        print("  All core ingredients have at least one active price!")

    print("\nPrices Collected by Source:")
    for src in sorted(source_counts.keys()):
        print(f"  - {src:<25}: {source_counts[src]} prices")
    print("=" * 60 + "\n")


if __name__ == "__main__":
    if SessionLocal is None:
        raise RuntimeError("Database session factory is not configured. Check DATABASE_URL.")
    with SessionLocal() as session:
        seed_database(session)
