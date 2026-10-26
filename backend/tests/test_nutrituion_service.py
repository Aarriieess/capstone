from decimal import Decimal
from app.models.enums import NutritionGoal
from app.models.recipe_nutrition import RecipeNutrition
from app.services.nutrition_service import calculate_nutrition_score, get_nutrition_tags


def test_nutrition_guard_clauses():
    assert calculate_nutrition_score(None, NutritionGoal.HIGH_PROTEIN) == 0.0
    assert get_nutrition_tags(None) == []

    zero_cal_nutrition = RecipeNutrition(
        calories=Decimal("0.0"),
        protein_g=Decimal("10.0"),
        carbohydrates_g=Decimal("10.0"),
        fat_g=Decimal("10.0"),
        fiber_g=Decimal("0.0"),
        sugar_g=Decimal("0.0"),
        sodium_mg=Decimal("0.0"),
        source="TEST",
    )
    assert calculate_nutrition_score(zero_cal_nutrition, NutritionGoal.HIGH_PROTEIN) == 0.0
    assert get_nutrition_tags(zero_cal_nutrition) == []

def test_nutrition_scoring_and_tags():
    # 400 kcal, 35g protein (140 kcal = 35%), 20g carbs (80 kcal = 20%), 20g fat (180 kcal = 45%)
    # fiber: 6g, sugar: 3g, sodium: 500mg
    sample = RecipeNutrition(
        calories=Decimal("400.0"),
        protein_g=Decimal("35.0"),
        carbohydrates_g=Decimal("20.0"),
        fat_g=Decimal("20.0"),
        fiber_g=Decimal("6.0"),
        sugar_g=Decimal("3.0"),
        sodium_mg=Decimal("500.0"),
        source="TEST",
    )

    # High Goals
    assert calculate_nutrition_score(sample, NutritionGoal.HIGH_PROTEIN) == 1.0
    assert calculate_nutrition_score(sample, NutritionGoal.HIGH_FIBER) == 1.0

    # Low Goals within limits (should be 1.0)
    assert calculate_nutrition_score(sample, NutritionGoal.LOW_SODIUM) == 1.0
    assert calculate_nutrition_score(sample, NutritionGoal.LOW_SUGAR) == 1.0
    assert calculate_nutrition_score(sample, NutritionGoal.LOW_CARB) == 1.0
    assert calculate_nutrition_score(sample, NutritionGoal.LOW_CALORIE) == 1.0

    # Low Fat is over limit (20g > 10g): 1.0 - (20 - 10)/10 = 0.0
    assert calculate_nutrition_score(sample, NutritionGoal.LOW_FAT) == 0.0

    # Tags check
    tags = get_nutrition_tags(sample)
    assert "High Protein" in tags
    assert "High Fiber" in tags
    assert "Low Sodium" in tags
    assert "Low Sugar" in tags
    assert "Low Carb" in tags
    assert "Low Calorie" in tags
    assert "Low Fat" not in tags

def test_balanced_goal_and_decaying_scores():
    # Balanced dish: 400 kcal
    # Protein: 20g * 4 = 80 kcal (20% -> in [10%, 35%])
    # Carbs:   50g * 4 = 200 kcal (50% -> in [45%, 65%])
    # Fat:     13.33g * 9 ≈ 120 kcal (30% -> in [20%, 35%])
    balanced_recipe = RecipeNutrition(
        calories=Decimal("400.0"),
        protein_g=Decimal("20.0"),
        carbohydrates_g=Decimal("50.0"),
        fat_g=Decimal("13.33"),
        fiber_g=Decimal("2.0"),
        sugar_g=Decimal("2.0"),
        sodium_mg=Decimal("400.0"),
        source="TEST",
    )

    # All 3 macros match range
    assert calculate_nutrition_score(balanced_recipe, NutritionGoal.BALANCED) == 1.0
    assert "Balanced" in get_nutrition_tags(balanced_recipe)

    # Decaying score: 600 kcal is 200 over 400 -> score = 0.50
    over_cal_recipe = RecipeNutrition(
        calories=Decimal("600.0"),
        protein_g=Decimal("20.0"),
        carbohydrates_g=Decimal("50.0"),
        fat_g=Decimal("10.0"),
        fiber_g=Decimal("2.0"),
        sugar_g=Decimal("2.0"),
        sodium_mg=Decimal("900.0"),  # 300 over 600 -> score = 0.50
        source="TEST",
    )

    assert round(calculate_nutrition_score(over_cal_recipe, NutritionGoal.LOW_CALORIE), 2) == 0.50
    assert round(calculate_nutrition_score(over_cal_recipe, NutritionGoal.LOW_SODIUM), 2) == 0.50

