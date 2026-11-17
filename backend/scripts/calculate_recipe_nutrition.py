"""Calculate per-serving recipe nutrition from ingredient_nutrition.csv.

Usage:
    python scripts/calculate_recipe_nutrition.py
    python scripts/calculate_recipe_nutrition.py --data-dir ../docs/sample_data --write
"""

from __future__ import annotations

import argparse
import csv
from dataclasses import dataclass
from pathlib import Path

NUTRIENT_FIELDS = (
    "calories",
    "protein_g",
    "carbohydrates_g",
    "fat_g",
    "fiber_g",
    "sugar_g",
    "sodium_mg",
)


@dataclass(frozen=True)
class IngredientMacro:
    ingredient: str
    per_100g: dict[str, float]
    grams_per_piece: float | None
    ml_to_g: float
    edible_yield: float


def load_ingredient_macros(path: Path) -> dict[str, IngredientMacro]:
    macros: dict[str, IngredientMacro] = {}
    with path.open(newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row_num, row in enumerate(reader, start=2):
            name = (row["ingredient"] or "").strip()
            if not name:
                raise ValueError(f"{path}:{row_num}: missing ingredient name")
            per_100g = {field: float(row[field]) for field in NUTRIENT_FIELDS}
            g_piece_raw = (row.get("grams_per_piece") or "").strip()
            ml_to_g_raw = (row.get("ml_to_g") or "").strip()
            yield_raw = (row.get("edible_yield") or "").strip()
            macros[name] = IngredientMacro(
                ingredient=name,
                per_100g=per_100g,
                grams_per_piece=float(g_piece_raw) if g_piece_raw else None,
                ml_to_g=float(ml_to_g_raw) if ml_to_g_raw else 1.0,
                edible_yield=float(yield_raw) if yield_raw else 1.0,
            )
    return macros


def convert_to_grams(quantity: float, unit: str, macro: IngredientMacro, context: str) -> float:
    unit_norm = unit.strip().upper()
    if unit_norm == "G":
        return quantity
    if unit_norm == "KG":
        return quantity * 1000.0
    if unit_norm == "ML":
        return quantity * macro.ml_to_g
    if unit_norm == "L":
        return quantity * 1000.0 * macro.ml_to_g
    if unit_norm == "PIECE":
        if macro.grams_per_piece is None:
            raise ValueError(
                f"{context}: '{macro.ingredient}' uses unit PIECE but grams_per_piece is empty in ingredient_nutrition.csv"
            )
        return quantity * macro.grams_per_piece
    raise ValueError(f"{context}: unsupported unit '{unit}'")


def calculate_all_recipes(data_dir: Path) -> list[dict[str, str]]:
    macros = load_ingredient_macros(data_dir / "ingredient_nutrition.csv")

    servings_by_recipe: dict[str, int] = {}
    recipe_order: list[str] = []
    with (data_dir / "recipes.csv").open(newline="", encoding="utf-8") as f:
        for row_num, row in enumerate(csv.DictReader(f), start=2):
            name = (row["name"] or "").strip()
            servings = int(row["servings"])
            if servings <= 0:
                raise ValueError(f"recipes.csv:{row_num}: servings must be > 0 for '{name}'")
            servings_by_recipe[name] = servings
            recipe_order.append(name)

    totals: dict[str, dict[str, float]] = {
        name: {field: 0.0 for field in NUTRIENT_FIELDS} for name in recipe_order
    }

    with (data_dir / "recipe_ingredients.csv").open(newline="", encoding="utf-8") as f:
        for row_num, row in enumerate(csv.DictReader(f), start=2):
            recipe_name = (row["recipe"] or "").strip()
            ing_name = (row["ingredient"] or "").strip()
            qty_raw = (row.get("quantity") or "").strip()
            unit_raw = (row.get("unit") or "").strip()

            if recipe_name not in totals:
                raise ValueError(f"recipe_ingredients.csv:{row_num}: unknown recipe '{recipe_name}'")
            if ing_name not in macros:
                raise ValueError(
                    f"recipe_ingredients.csv:{row_num}: '{ing_name}' missing from ingredient_nutrition.csv"
                )
            if not qty_raw or not unit_raw:
                # "to taste" ingredients without quantity/unit contribute 0
                continue

            macro = macros[ing_name]
            grams = convert_to_grams(
                float(qty_raw),
                unit_raw,
                macro,
                context=f"recipe_ingredients.csv:{row_num} ({recipe_name})",
            )
            edible_grams = grams * macro.edible_yield
            factor = edible_grams / 100.0
            for field in NUTRIENT_FIELDS:
                totals[recipe_name][field] += macro.per_100g[field] * factor

    results: list[dict[str, str]] = []
    for recipe_name in recipe_order:
        servings = servings_by_recipe[recipe_name]
        row_out: dict[str, str] = {"recipe": recipe_name}
        for field in NUTRIENT_FIELDS:
            per_serving = totals[recipe_name][field] / servings
            row_out[field] = f"{round(per_serving, 1):.1f}" if field in ("calories", "sodium_mg") else f"{round(per_serving, 2):.2f}"
        row_out["source"] = "Calculated from ingredient_nutrition.csv (USDA FDC / PH labels)"
        row_out["source_note"] = f"Summed edible ingredient macros divided by {servings} servings"
        results.append(row_out)

    return results


def write_recipe_nutrition_csv(path: Path, rows: list[dict[str, str]]) -> None:
    fieldnames = ["recipe", *NUTRIENT_FIELDS, "source", "source_note"]
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    default_dir = Path(__file__).resolve().parents[2] / "docs" / "sample_data"
    parser = argparse.ArgumentParser(description="Calculate per-serving recipe nutrition from ingredient macros.")
    parser.add_argument("--data-dir", type=Path, default=default_dir, help="Directory containing recipe/ingredient CSVs")
    parser.add_argument("--write", action="store_true", help="Write calculated values to recipe_nutrition.csv")
    args = parser.parse_args()

    rows = calculate_all_recipes(args.data_dir)
    for r in rows:
        print(
            f"{r['recipe']:<18} | {r['calories']:>6} kcal | "
            f"P {r['protein_g']:>5}g | C {r['carbohydrates_g']:>5}g | F {r['fat_g']:>5}g | "
            f"Na {r['sodium_mg']:>6}mg"
        )

    if args.write:
        out_path = args.data_dir / "recipe_nutrition.csv"
        write_recipe_nutrition_csv(out_path, rows)
        print(f"\nWrote {len(rows)} rows to {out_path}")


if __name__ == "__main__":
    main()

