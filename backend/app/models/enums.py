from enum import StrEnum


class AllergenType(StrEnum):
    FISH = "FISH"
    SHELLFISH = "SHELLFISH"
    PEANUT = "PEANUT"
    EGG = "EGG"
    SOY = "SOY"
    WHEAT = "WHEAT"


class DietaryPattern(StrEnum):
    VEGETARIAN = "VEGETARIAN"
    VEGAN = "VEGAN"
    HALAL = "HALAL"


class NutritionGoal(StrEnum):
    BALANCED = "BALANCED"
    HIGH_PROTEIN = "HIGH_PROTEIN"
    LOW_SODIUM = "LOW_SODIUM"
    LOW_FAT = "LOW_FAT"
    LOW_SUGAR = "LOW_SUGAR"
    LOW_CARB = "LOW_CARB"
    HIGH_FIBER = "HIGH_FIBER"
    LOW_CALORIE = "LOW_CALORIE"


class MealType(StrEnum):
    BREAKFAST = "BREAKFAST"
    LUNCH = "LUNCH"
    DINNER = "DINNER"
    MERIENDA = "MERIENDA"


class RecipeCategory(StrEnum):
    CHICKEN = "CHICKEN"
    PORK = "PORK"
    BEEF = "BEEF"
    SEAFOOD = "SEAFOOD"
    VEGETABLE = "VEGETABLE"
    NOODLES = "NOODLES"


class Difficulty(StrEnum):
    EASY = "EASY"
    MEDIUM = "MEDIUM"
    HARD = "HARD"


class Unit(StrEnum):
    G = "G"
    KG = "KG"
    ML = "ML"
    L = "L"
    PIECE = "PIECE"


class PriceSource(StrEnum):
    DA_SJDM_PUBLIC_MARKET = "DA_SJDM_PUBLIC_MARKET"
    DA_REGION_3 = "DA_REGION_3"
    SM_CITY_SJDM = "SM_CITY_SJDM"


class DietFlag(StrEnum):
    MEAT = "MEAT"
    PORK = "PORK"
    FISH = "FISH"
    SHELLFISH = "SHELLFISH"
    EGG = "EGG"
    DAIRY = "DAIRY"
    HONEY = "HONEY"
    ALCOHOL = "ALCOHOL"
