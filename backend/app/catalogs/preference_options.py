"""Static metadata catalogs for dynamic user preference onboarding."""

from app.models.enums import AllergenType, DietaryPattern, IngredientCategory, NutritionGoal
from app.schemas.preferences import PreferenceOptionItem

ALLERGEN_OPTIONS = [
    PreferenceOptionItem(value=AllergenType.FISH, label="Fish", description="Includes finfish and fish-based sauces (e.g., bangus, patis)."),
    PreferenceOptionItem(value=AllergenType.SHELLFISH, label="Shellfish", description="Includes shrimp, crab, and shrimp paste (bagoong alamang)."),
    PreferenceOptionItem(value=AllergenType.PEANUT, label="Peanut", description="Includes peanuts and peanut butter (e.g., Kare-Kare sauce)."),
    PreferenceOptionItem(value=AllergenType.EGG, label="Egg", description="Includes whole eggs and egg-based coatings or noodles."),
    PreferenceOptionItem(value=AllergenType.SOY, label="Soy", description="Includes tofu, tokwa, soy sauce, and tausi."),
    PreferenceOptionItem(value=AllergenType.WHEAT, label="Wheat", description="Includes wheat noodles, flour, breading, and brewed soy sauce."),
    PreferenceOptionItem(value=AllergenType.MILK, label="Milk", description="Includes dairy milk, butter, and cheese."),
    PreferenceOptionItem(value=AllergenType.TREE_NUTS, label="Tree Nuts", description="Includes cashew nuts and other tree nuts (excludes coconut)."),
    PreferenceOptionItem(value=AllergenType.SESAME, label="Sesame", description="Includes sesame oil and sesame seeds."),
]

DIETARY_PATTERN_OPTIONS = [
    PreferenceOptionItem(
        value=DietaryPattern.VEGETARIAN,
        label="Vegetarian",
        description="No meat, poultry, fish, or shellfish in the listed ingredients or their substitutes. Check product labels, because brands vary.",
    ),
    PreferenceOptionItem(
        value=DietaryPattern.VEGAN,
        label="Vegan",
        description="No animal products (meat, fish, egg, dairy, honey) in the listed ingredients or their substitutes. Check product labels, because brands vary.",
    ),
    PreferenceOptionItem(
        value=DietaryPattern.HALAL,
        label="Halal-friendly",
        description="No pork or alcohol in the listed ingredients or their substitutes. This is based on the ingredients only. It is not a halal certification, and meat and other products must be sourced and certified as halal. Check product labels, because brands vary.",
    ),
    PreferenceOptionItem(
        value=DietaryPattern.PESCATARIAN,
        label="Pescatarian",
        description="No meat or poultry (pork, beef, chicken); fish and shellfish are allowed. Check product labels, because brands vary.",
    ),
    PreferenceOptionItem(
        value=DietaryPattern.PORK_FREE,
        label="Pork-Free",
        description="No pork or pork-derived ingredients. Check product labels, because brands vary.",
    ),
]

INGREDIENT_CATEGORY_OPTIONS = [
    PreferenceOptionItem(value=IngredientCategory.POULTRY, label="Poultry"),
    PreferenceOptionItem(value=IngredientCategory.PORK, label="Pork"),
    PreferenceOptionItem(value=IngredientCategory.BEEF, label="Beef"),
    PreferenceOptionItem(value=IngredientCategory.FISH, label="Fish"),
    PreferenceOptionItem(value=IngredientCategory.SHELLFISH, label="Shellfish"),
    PreferenceOptionItem(value=IngredientCategory.VEGETABLE, label="Vegetables"),
    PreferenceOptionItem(value=IngredientCategory.FRUIT, label="Fruits & Citrus"),
    PreferenceOptionItem(value=IngredientCategory.DAIRY_EGG, label="Dairy & Eggs"),
    PreferenceOptionItem(value=IngredientCategory.LEGUME_NUT_SEED, label="Legumes, Nuts & Seeds"),
    PreferenceOptionItem(value=IngredientCategory.NOODLES_GRAIN, label="Noodles & Grains"),
    PreferenceOptionItem(value=IngredientCategory.CONDIMENT_SAUCE, label="Condiments & Sauces"),
    PreferenceOptionItem(value=IngredientCategory.SPICE_HERB, label="Spices & Aromatics"),
    PreferenceOptionItem(value=IngredientCategory.OIL_FAT, label="Oils & Fats"),
    PreferenceOptionItem(value=IngredientCategory.OTHER, label="Other"),
]

NUTRITION_GOAL_OPTIONS = [
    PreferenceOptionItem(value=NutritionGoal.BALANCED, label="Balanced Everyday Meals", description="Prioritizes dishes with balanced protein, carbs, and fats."),
    PreferenceOptionItem(value=NutritionGoal.HIGH_PROTEIN, label="Build Muscle (High Protein)", description="Prioritizes protein-rich dishes for active and fitness goals."),
    PreferenceOptionItem(value=NutritionGoal.LOW_CALORIE, label="Weight Management (Low Calorie)", description="Prioritizes lighter dishes with 400 kcal or less per serving."),
    PreferenceOptionItem(value=NutritionGoal.LOW_CARB, label="Low-Carb Living", description="Prioritizes dishes lower in total carbohydrates."),
    PreferenceOptionItem(value=NutritionGoal.LOW_SODIUM, label="Heart-Conscious (Low Sodium)", description="Prioritizes dishes lower in sodium."),
    PreferenceOptionItem(value=NutritionGoal.LOW_FAT, label="Light & Lean (Low Fat)", description="Prioritizes dishes lower in fat."),
    PreferenceOptionItem(value=NutritionGoal.LOW_SUGAR, label="Sugar-Conscious (Low Sugar)", description="Prioritizes dishes lower in sugar."),
    PreferenceOptionItem(value=NutritionGoal.HIGH_FIBER, label="Gut-Friendly (High Fiber)", description="Prioritizes vegetable- and fiber-rich dishes."),
]

