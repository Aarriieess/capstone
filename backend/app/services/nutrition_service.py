from app.models.enums import NutritionGoal
from app.models.recipe_nutrition import RecipeNutrition

# Gram / milligram / calorie limits
HIGH_FIBER_THRESHOLD_G = 5.0
LOW_SODIUM_THRESHOLD_MG = 600.0
LOW_FAT_THRESHOLD_G = 10.0
LOW_SUGAR_THRESHOLD_G = 5.0
LOW_CARB_THRESHOLD_G = 20.0
LOW_CALORIE_THRESHOLD_KCAL = 400.0

# Calorie conversion factors (kcal per gram)
KCAL_PER_G_PROTEIN = 4.0
KCAL_PER_G_CARBS = 4.0
KCAL_PER_G_FAT = 9.0

# High Protein calorie ratio limits
HIGH_PROTEIN_MIN_RATIO = 0.20
HIGH_PROTEIN_MAX_RATIO = 0.35

# Balanced macronutrient acceptable ranges (% of total calories)
BALANCED_PROTEIN_RANGE = (0.10, 0.35)
BALANCED_CARBS_RANGE = (0.45, 0.65)
BALANCED_FAT_RANGE = (0.20, 0.35)


def _score_low(val: float, threshold: float) -> float:
    if val <= threshold:
        return 1.0
    return max(0.0, 1.0 - (val - threshold) / threshold)

def calculate_nutrition_score(nutrition: RecipeNutrition | None, goal: NutritionGoal | None) -> float:
    if not nutrition or not goal or float(nutrition.calories) <= 0.0:
        return 0.0
    
    if goal == NutritionGoal.LOW_SODIUM:
        return _score_low(val=float(nutrition.sodium_mg), threshold=LOW_SODIUM_THRESHOLD_MG)
    if goal == NutritionGoal.LOW_FAT:
        return _score_low(val=float(nutrition.fat_g), threshold=LOW_FAT_THRESHOLD_G)
    if goal == NutritionGoal.LOW_SUGAR:
        return _score_low(val=float(nutrition.sugar_g), threshold=LOW_SUGAR_THRESHOLD_G)
    if goal == NutritionGoal.LOW_CARB:
        return _score_low(val=float(nutrition.carbohydrates_g), threshold=LOW_CARB_THRESHOLD_G)
    if goal == NutritionGoal.LOW_CALORIE:
       return _score_low(val=float(nutrition.calories), threshold=LOW_CALORIE_THRESHOLD_KCAL)
    
    if goal == NutritionGoal.HIGH_PROTEIN:
        protein_cal = float(nutrition.protein_g) * KCAL_PER_G_PROTEIN
        protein_ratio = protein_cal / float(nutrition.calories)
        return min(1.0, protein_ratio / HIGH_PROTEIN_MAX_RATIO)
    
    if goal == NutritionGoal.HIGH_FIBER:
        return min(1.0, float(nutrition.fiber_g) / HIGH_FIBER_THRESHOLD_G)

    if goal == NutritionGoal.BALANCED:
        total_cal = float(nutrition.calories)
        p_ratio = (float(nutrition.protein_g) * KCAL_PER_G_PROTEIN) / total_cal
        c_ratio = (float(nutrition.carbohydrates_g) * KCAL_PER_G_CARBS) / total_cal
        f_ratio = (float(nutrition.fat_g) * KCAL_PER_G_FAT) / total_cal

        matches = sum([
            BALANCED_PROTEIN_RANGE[0] <= p_ratio <= BALANCED_PROTEIN_RANGE[1],
            BALANCED_CARBS_RANGE[0] <= c_ratio <= BALANCED_CARBS_RANGE[1],
            BALANCED_FAT_RANGE[0] <= f_ratio <= BALANCED_FAT_RANGE[1],
        ])
        return matches / 3.0

    return 0.0

def get_nutrition_tags(nutrition: RecipeNutrition | None) -> list[str]:
    tags: list[str] = []
    if not nutrition or float(nutrition.calories) <= 0.0:
        return []

    total_cal = float(nutrition.calories)
    p_ratio = (float(nutrition.protein_g) * KCAL_PER_G_PROTEIN) / total_cal
    c_ratio = (float(nutrition.carbohydrates_g) * KCAL_PER_G_CARBS) / total_cal
    f_ratio = (float(nutrition.fat_g) * KCAL_PER_G_FAT) / total_cal

    if p_ratio >= HIGH_PROTEIN_MIN_RATIO:
        tags.append("High Protein")

    if float(nutrition.fiber_g) >= HIGH_FIBER_THRESHOLD_G:
        tags.append("High Fiber")
    if float(nutrition.fat_g) <= LOW_FAT_THRESHOLD_G:
        tags.append("Low Fat")  
    if float(nutrition.carbohydrates_g) <= LOW_CARB_THRESHOLD_G:
        tags.append("Low Carb")
    if float(nutrition.sugar_g) <= LOW_SUGAR_THRESHOLD_G:
        tags.append("Low Sugar")
    if float(nutrition.sodium_mg) <= LOW_SODIUM_THRESHOLD_MG:
        tags.append("Low Sodium")

    if BALANCED_PROTEIN_RANGE[0] <= p_ratio <= BALANCED_PROTEIN_RANGE[1] and \
       BALANCED_CARBS_RANGE[0] <= c_ratio <= BALANCED_CARBS_RANGE[1] and \
       BALANCED_FAT_RANGE[0] <= f_ratio <= BALANCED_FAT_RANGE[1]:
        tags.append("Balanced")

    if float(nutrition.calories) <= LOW_CALORIE_THRESHOLD_KCAL:
        tags.append("Low Calorie")

    return tags