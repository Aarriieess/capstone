# SakaLuto sample data (MOCK)

These files show the exact CSV format the seed script imports. Use them to develop the seed script and as a model when filling in the real data.

**Everything here is mock data.** The prices, nutrition values, and video links are made up. Do not reuse them as real data. The video IDs (MOCKVIDEO01 and so on) are fake and will not play.

## Files

| File | Table | Columns |
|---|---|---|
| ingredients.csv | Ingredients | name, allergy, diet_flag |
| detection_labels.csv | Ingredient_Detection_Labels | label, ingredient |
| recipes.csv | Recipes | name, description, servings, instructions, meal_type, category, difficulty, cook_time_minutes |
| recipe_ingredients.csv | Recipe_Ingredients | recipe, ingredient, is_core_ingredient, quantity, unit, note |
| substitutes.csv | Substitutes | recipe, ingredient, substitute, quantity, unit, note |
| recipe_nutrition.csv | Recipe_Nutrition | recipe, calories, protein_g, carbohydrates_g, fat_g, fiber_g, sugar_g, sodium_mg, source, source_note |
| recipe_videos.csv | Recipe_Videos | recipe, video_url, thumbnail_url, channel_name, video_title, accessed_on |
| ingredient_prices.csv | Ingredient_Prices | ingredient, source, amount, unit, price, price_date, source_note |

Import in this order: ingredients, detection_labels, recipes, recipe_ingredients, substitutes, recipe_nutrition, recipe_videos, ingredient_prices.

## Rules

- Foreign keys are written as **names**, not IDs. The seed script looks up the IDs.
- Several values in one cell are separated by a pipe: `LUNCH|DINNER`, `SOY|WHEAT`, and the steps in `instructions`.
- `none` in `allergy` or `diet_flag` means checked and empty. A blank cell means not classified and must stop the import.
- Enum values are UPPERCASE. Dates are `YYYY-MM-DD`. Booleans are `true` or `false`.
- Not in the files, because the script fills them in: IDs, timestamps, `is_active`, `is_estimate`, `youtube_video_id` (read from `video_url`), and the recipe `allergy` and `dietary_pattern` lists (derived from the ingredient tags and substitutes).

## What the sample covers

8 Tier 1 dishes, 31 ingredients (17 detectable, 14 manual-add), and 17 detection labels.

Derived recipe tags (the checker computes these):

| Recipe | allergy | dietary_pattern | Why it is interesting |
|---|---|---|---|
| Adobong Manok | SOY, WHEAT | HALAL | Soy sauce is tagged Soy and Wheat |
| Adobong Baboy | SOY, WHEAT | none | Pork removes Halal-friendly |
| Adobong Kangkong | SOY, WHEAT | VEGETARIAN, VEGAN, HALAL | Meatless |
| Sinigang na Hipon | FISH, SHELLFISH | HALAL | Fish sauce is non-core but still counts |
| Daing na Bangus | FISH | HALAL | |
| Beef Kare-Kare | PEANUT, SHELLFISH | HALAL | Bagoong is a core ingredient |
| Tortang Talong | EGG | VEGETARIAN, HALAL | Egg means not vegan |
| Pancit Bihon | SOY, WHEAT | none | The pork substitute for chicken removes Halal-friendly |

Built-in test cases:

- **Substitution:** calamansi replaces vinegar in four recipes. Fish sauce can be replaced by salt in Sinigang. Pork can replace chicken in Pancit Bihon, which changes the derived dietary pattern even if the user never picks it. Each substitute has its own quantity and unit (for example 8 pieces of calamansi for 80 ml of vinegar), so it can be priced in a different unit than the original.
- **Core versus non-core:** every recipe has non-core items (bay leaf, oil, water, salt, and so on). Water, salt, pepper, and oil are listed as ordinary non-core ingredients.
- **Price source priority:** chicken has a SJDM market price and an SM price (the market wins). Pork has no SJDM price, so the Region 3 price is used. Beef has only an SM price.
- **Package selection:** soy sauce, vinegar, and peanut butter each have two package sizes. Bihon has 227 g and 454 g packs, and one 454 g pack is cheaper than two 227 g packs.
- **Unit mismatch:** eggplant has a per-kg DA price and a per-piece SM price, so a recipe in pieces falls through to the SM price.
- **Cost unavailable:** Bagoong Alamang is priced per jar but used in grams, so Beef Kare-Kare cost is unavailable (never shown as zero).
- **Detection:** non-detectable ingredients (soy sauce, vinegar, noodles, bagoong) have no detection label, so they appear in the quick-add chips.

## Reference checker

`sample_data_check.py` validates the files, derives the recipe tags, and calculates costs. It is a reference for the real seed script, not the script itself. Run it from this folder:

```
python sample_data_check.py
```

## Substitute quantities

A substitute has its own `quantity` and `unit`, for the recipe's base servings, like any recipe ingredient. The total cost with a chosen substitute uses the substitute's price and quantity. For example, Adobong Manok costs 418 PHP with vinegar and 416 PHP with calamansi in its place. The missing-cost calculation is not affected, because a substituted ingredient is not missing.
