from pathlib import Path
import pytest

from scripts.calculate_recipe_nutrition import (
    IngredientMacro,
    calculate_all_recipes,
    convert_to_grams,
)


def test_convert_to_grams_all_units():
    macro = IngredientMacro(
        ingredient="Soy Sauce",
        per_100g={"calories": 53.0},
        grams_per_piece=15.0,
        ml_to_g=1.18,
        edible_yield=1.0,
    )
    assert convert_to_grams(250, "G", macro, "test") == 250.0
    assert convert_to_grams(1.5, "KG", macro, "test") == 1500.0
    assert convert_to_grams(100, "ML", macro, "test") == pytest.approx(118.0)
    assert convert_to_grams(1, "L", macro, "test") == pytest.approx(1180.0)
    assert convert_to_grams(2, "PIECE", macro, "test") == 30.0


def test_convert_to_grams_missing_piece_weight_raises():
    macro = IngredientMacro(
        ingredient="Kangkong",
        per_100g={"calories": 19.0},
        grams_per_piece=None,
        ml_to_g=1.0,
        edible_yield=1.0,
    )
    with pytest.raises(ValueError, match="grams_per_piece is empty"):
        convert_to_grams(1, "PIECE", macro, "test_ctx")


def test_calculate_all_recipes_on_sample_data():
    sample_dir = Path(__file__).resolve().parents[2] / "docs" / "sample_data"
    rows = calculate_all_recipes(sample_dir)
    assert len(rows) == 50
    adobo = next(r for r in rows if r["recipe"] == "Adobong Manok")
    assert float(adobo["calories"]) > 0
    assert float(adobo["protein_g"]) > 0

