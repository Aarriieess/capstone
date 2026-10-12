"""Unit tests for C5 seed data validation (Data Methodology Section 10)."""

import csv
import shutil
from pathlib import Path

import pytest

from app.db.seed import DEFAULT_SAMPLE_DATA_DIR, validate_datasets


@pytest.fixture
def base_sample_dir(tmp_path: Path) -> Path:
    """Create a temporary copy of valid sample CSV files for mutation testing."""
    for csv_file in DEFAULT_SAMPLE_DATA_DIR.glob("*.csv"):
        shutil.copy(csv_file, tmp_path / csv_file.name)
    return tmp_path


def modify_csv(file_path: Path, mutate_fn):
    """Read CSV, mutate rows with mutate_fn, and rewrite."""
    with open(file_path, "r", encoding="utf-8", newline="") as f:
        reader = list(csv.DictReader(f))
        fieldnames = reader[0].keys() if reader else []

    mutated = mutate_fn(reader)

    with open(file_path, "w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(mutated)


def test_valid_tier1_dataset_passes():
    """Official Tier 1 sample dataset must pass all validation checks cleanly."""
    datasets = validate_datasets(DEFAULT_SAMPLE_DATA_DIR)
    assert len(datasets["recipes"]) > 0
    assert len(datasets["ingredients"]) > 0


def test_unknown_allergen_fails(base_sample_dir: Path):
    """An ingredient with an unknown allergen must trigger validation failure."""
    def mutate(rows):
        rows[0]["allergy"] = "CHOCOLATE"
        return rows

    modify_csv(base_sample_dir / "ingredients.csv", mutate)

    with pytest.raises(ValueError, match="unknown allergen 'CHOCOLATE'"):
        validate_datasets(base_sample_dir)


def test_unclassified_ingredient_fails(base_sample_dir: Path):
    """An ingredient with empty allergy or diet_flag must fail with actionable message."""
    def mutate(rows):
        rows[0]["allergy"] = ""
        return rows

    modify_csv(base_sample_dir / "ingredients.csv", mutate)

    with pytest.raises(ValueError, match="is not classified"):
        validate_datasets(base_sample_dir)


def test_unknown_diet_flag_fails(base_sample_dir: Path):
    """An unknown diet flag must fail."""
    def mutate(rows):
        rows[0]["diet_flag"] = "UNKNOWN_FLAG"
        return rows

    modify_csv(base_sample_dir / "ingredients.csv", mutate)

    with pytest.raises(ValueError, match="unknown diet flag 'UNKNOWN_FLAG'"):
        validate_datasets(base_sample_dir)


def test_zero_or_negative_servings_fails(base_sample_dir: Path):
    """A recipe with servings <= 0 must fail."""
    def mutate(rows):
        rows[0]["servings"] = "0"
        return rows

    modify_csv(base_sample_dir / "recipes.csv", mutate)

    with pytest.raises(ValueError, match="servings must be greater than 0"):
        validate_datasets(base_sample_dir)


def test_unknown_meal_type_fails(base_sample_dir: Path):
    """A recipe with an unknown meal type must fail."""
    def mutate(rows):
        rows[0]["meal_type"] = "MIDNIGHT_SNACK"
        return rows

    modify_csv(base_sample_dir / "recipes.csv", mutate)

    with pytest.raises(ValueError, match="unknown meal_type 'MIDNIGHT_SNACK'"):
        validate_datasets(base_sample_dir)


def test_unknown_category_fails(base_sample_dir: Path):
    """A recipe with an unknown category must fail."""
    def mutate(rows):
        rows[0]["category"] = "FAST_FOOD"
        return rows

    modify_csv(base_sample_dir / "recipes.csv", mutate)

    with pytest.raises(ValueError, match="unknown category 'FAST_FOOD'"):
        validate_datasets(base_sample_dir)


def test_duplicate_detection_label_fails(base_sample_dir: Path):
    """Duplicate detection label rows must fail."""
    def mutate(rows):
        rows.append({"label": rows[0]["label"], "ingredient": rows[0]["ingredient"]})
        return rows

    modify_csv(base_sample_dir / "detection_labels.csv", mutate)

    with pytest.raises(ValueError, match="duplicate detection label"):
        validate_datasets(base_sample_dir)


def test_unknown_ingredient_in_recipe_ingredients_fails(base_sample_dir: Path):
    """Using an unregistered ingredient in a recipe must fail with suggestion."""
    def mutate(rows):
        rows[0]["ingredient"] = "Chiken"
        return rows

    modify_csv(base_sample_dir / "recipe_ingredients.csv", mutate)

    with pytest.raises(ValueError, match="unknown ingredient 'Chiken'"):
        validate_datasets(base_sample_dir)


def test_quantity_without_unit_fails(base_sample_dir: Path):
    """Quantity and unit must always be provided together."""
    def mutate(rows):
        rows[0]["quantity"] = "100"
        rows[0]["unit"] = ""
        return rows

    modify_csv(base_sample_dir / "recipe_ingredients.csv", mutate)

    with pytest.raises(ValueError, match="quantity and unit must be provided together"):
        validate_datasets(base_sample_dir)


def test_recipe_with_no_core_ingredient_fails(base_sample_dir: Path):
    """Every recipe must have at least one core ingredient."""
    def mutate(rows):
        target_recipe = rows[0]["recipe"]
        for r in rows:
            if r["recipe"] == target_recipe:
                r["is_core_ingredient"] = "false"
        return rows

    modify_csv(base_sample_dir / "recipe_ingredients.csv", mutate)

    with pytest.raises(ValueError, match="has no core ingredient"):
        validate_datasets(base_sample_dir)


def test_substitute_equals_original_fails(base_sample_dir: Path):
    """A substitute cannot be identical to the original ingredient."""
    def mutate(rows):
        rows[0]["substitute"] = rows[0]["ingredient"]
        return rows

    modify_csv(base_sample_dir / "substitutes.csv", mutate)

    with pytest.raises(ValueError, match="substitute '.*' cannot equal original ingredient"):
        validate_datasets(base_sample_dir)


def test_substitute_already_ingredient_of_recipe_fails(base_sample_dir: Path):
    """A substitute cannot already be another ingredient in the same recipe."""
    def mutate(rows):
        # In Adobong Manok, Garlic is already an ingredient
        rows[0]["recipe"] = "Adobong Manok"
        rows[0]["ingredient"] = "Chicken"
        rows[0]["substitute"] = "Garlic"
        return rows

    modify_csv(base_sample_dir / "substitutes.csv", mutate)

    with pytest.raises(ValueError, match="is already an ingredient of"):
        validate_datasets(base_sample_dir)


def test_invalid_youtube_video_url_fails(base_sample_dir: Path):
    """Recipe videos must be valid YouTube watch URLs with an 11-char ID."""
    def mutate(rows):
        rows[0]["video_url"] = "https://vimeo.com/12345"
        return rows

    modify_csv(base_sample_dir / "recipe_videos.csv", mutate)

    with pytest.raises(ValueError, match="invalid YouTube URL"):
        validate_datasets(base_sample_dir)


def test_missing_nutrition_row_fails(base_sample_dir: Path):
    """Every recipe must have an associated nutrition row."""
    def mutate(rows):
        return rows[1:]  # remove first recipe's nutrition

    modify_csv(base_sample_dir / "recipe_nutrition.csv", mutate)

    with pytest.raises(ValueError, match="has no nutrition row"):
        validate_datasets(base_sample_dir)


def test_negative_or_zero_price_fails(base_sample_dir: Path):
    """Prices must be strictly positive."""
    def mutate(rows):
        rows[0]["price"] = "0"
        return rows

    modify_csv(base_sample_dir / "ingredient_prices.csv", mutate)

    with pytest.raises(ValueError, match="price must be greater than 0"):
        validate_datasets(base_sample_dir)
