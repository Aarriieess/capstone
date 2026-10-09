SakaLuto C5 Task List: Schema v3 and Seed Data
This list turns checkpoint C5 into tasks for the developer and the three teammates collecting data. C5 is finished when the v3 schema is migrated and the Tier 1 recipe set (15 dishes) loads cleanly through the seed script with all validation checks passing. Tier 2 (7 dishes) is added afterward without code changes. Related documents: Project Spec v3 (C5), Database Schema v3, Data Methodology, and the Data Gathering Guide.
1. Definition of Done for C5
• The Alembic migration builds the full v3 schema on an empty database, and downgrade works.
• The detection service reads the renamed detection labels table.
• The seed script loads the Tier 1 set: ingredients, detection labels, recipes, recipe ingredients, substitutes, nutrition, videos, and prices.
• Every validation check in Data Methodology section 10 passes, or the script reports exactly which row failed and why.
• A coverage report lists which core ingredients have no price.
• The hard filter query and the completeness calculation run against the seeded data.
2. Order of Work and Dependencies
Class list frozen -> ingredient name list per dish (teammates)
        |                          |
        v                          v
Migration + models        Ingredient catalog + detection labels
        |                          |
        +------------+-------------+
                     v
        Seed script and validation
                     ^
   Recipe sheets, nutrition, prices, videos (teammates)
The developer cannot finish the catalog until teammates send the list of ingredients for each dish. Ask for that first, as a plain list, before the full recipe sheets are done.
3. Developer Tasks
D1. Migration and models
• Create the ENUM types once: allergen_type (FISH, SHELLFISH, PEANUT, EGG, SOY, WHEAT), dietary_pattern, nutrition_goal, meal_type (BREAKFAST, LUNCH, DINNER, MERIENDA), recipe_category (CHICKEN, PORK, BEEF, SEAFOOD, VEGETABLE, NOODLES), difficulty, unit (G, KG, ML, L, PIECE), price_source, diet_flag (MEAT, PORK, FISH, SHELLFISH, EGG, DAIRY, HONEY, ALCOHOL).
• Add or change the tables: User_Preferences, Refresh_Tokens, Ingredient_Detection_Labels (renamed from Ingredient_Aliases), Ingredients (nullable allergy and diet_flag arrays), Recipes (unique name, category, meal_type array, allergen and dietary arrays), Recipe_Ingredients (is_core_ingredient), Substitutes (own quantity and unit, is_active), Recipe_Nutrition, Recipe_Videos (YouTube only), and Ingredient_Prices (source enum, price_date).
• Use create_type=False on the array columns, and make the Recipes array columns NOT NULL with an empty default. The User_Preferences columns are nullable, because the user can skip them.
• Update the SQLAlchemy models and test upgrade, downgrade, and upgrade again.
D2. Detection service update
• Change the lookup from alias_text to the label column of the renamed table.
• Add the improvements noted earlier: convert the image to RGB and fix the EXIF rotation, load all labels in one query, and merge duplicate detections by ingredient.
• Return the confidence for each row, because the review screen shows it.
D3. Ingredient catalog and detection labels
• Build the catalog from the ingredient name lists the teammates send, and the detection labels from the frozen class list (about 22 classes, one label per class, lowercase with underscores).
• Include salt, pepper, cooking oil, and water as ordinary ingredients. Every ingredient needs its allergy and diet_flag tags, with the word none when it has none.
D4. Seed script
• Import the CSV files in this order: ingredients, detection labels, recipes, recipe ingredients, substitutes, recipe nutrition, recipe videos, ingredient prices.
• Derive each recipe's allergen and dietary arrays from the allergy and diet_flag tags on its ingredients and substitutes, never from hand-typed values. Stop with a clear error if any ingredient used is not classified yet. The sample_data folder shows the CSV format and a reference checker.
• Run every check in Data Methodology section 10, and stop with a clear error message that names the file, row, and problem.
• Print the coverage report: priced and unpriced core ingredients, and prices by source.
D5. Queries to prove the data works
• The hard filter query with the allergen overlap and the dietary contains operators.
• The completeness query for core ingredients, including substitutes.
• The quick-add query: non-scannable ingredients ranked by core usage.
D6. Tests
• Unit tests for the validation checks, using a small bad dataset that should fail each check once.
• A test that the migration builds on an empty database.
4. Teammate Tasks
Dish owners and the full method are in the Data Gathering Guide. The dishes are split as follows (T1 is Tier 1, T2 is Tier 2):
• Member A (chicken and pork): Adobong Manok (T1), Tinolang Manok (T1), Chicken Afritada (T1), Adobong Baboy (T1), Sinigang na Baboy (T1), Menudong Baboy (T1), Pork Giniling (T2).
• Member B (beef and seafood): Beef Kare-Kare (T1), Beef Caldereta (T1), Sinigang na Hipon (T1), Paksiw na Isda (T1), Daing na Bangus (T1), Beef Mechado (T2), Sarciadong Isda (T2).
• Member C (vegetable and noodles): Adobong Kangkong (T1), Pinakbet (T1), Tortang Talong (T1), Pancit Bihon (T1), Chop Suey (T2), Ginisang Sayote (T2), Ginisang Monggo (T2), Pancit Canton (T2).
T0. Setup (first 2 days)
• Create the shared folder, the sheet templates from the guide (video log, recipe ingredients, substitutes, recipe header, nutrition, prices, ingredient matrix), and the labeling project.
• Confirm the class list and the dish owners.
T1. Ingredient name list per dish (first, quick)
• For each Tier 1 dish, find the chosen video and list its ingredients by name. Send the lists to the developer so the catalog can be built.
T2. Recipe sheets (per dish)
• Fill the video log (at least two candidates compared), the recipe ingredients (core flag and units; tag each new ingredient once in the ingredients sheet with its allergens and diet flags), substitutes, and the recipe header.
• Rewrite the steps in your own words.
T3. Nutrition
• Member C builds the ingredient reference sheet from the iFNRI table once, with the coverage check on the first 10 ingredients. Each owner then fills the dish worksheet using formulas.
T4. Prices
• Member A collects the DA prices and Member B collects SM City SJDM prices for the core ingredients of Tier 1 dishes (Round 1). Member C reviews the sheet for missing items.
T5. Images and labeling (in parallel, per the guide)
• Member A: protein classes. Member B: garlic, onion, ginger, tomato, potato, carrot, bell pepper, cabbage. Member C: eggplant, string beans, okra, kangkong, long green chili, radish, sayote.
T6. Handoff
• Export the sheets as CSV files in the format of the guide (section 11, CSV Format), using the sample_data files as the model, and send them to the developer.
• Fix any row the seed script rejects.
5. Timeline (draft, adjust as needed)
Oct 9-10   T0 setup, class list frozen, D1 started
Oct 11-12  T1 ingredient name lists for Tier 1, D3 catalog
Oct 13-17  T2 recipe sheets for Tier 1, D1 and D2 done, photos round 1
Oct 18-22  T3 nutrition, T4 prices Round 1, D4 seed script, photos round 2
Oct 23-26  T6 handoff of Tier 1, seed loads, fix rejected rows, labeling done
Oct 27-31  C5 closed. Tier 2 dishes. Training and confusion matrix review
Prices Round 1 follows the methodology schedule (target about October 22). The photo and labeling work does not block C5, but the label list does, so the class list must be frozen first.
6. Risks to Watch
• Catalog drift: two members naming the same ingredient differently (spring onion and green onion). Use the catalog name only, and keep a shared name list.
• Missing quantities in videos: reject the video early rather than guessing.
• Unit conversions: document each assumption in the notes column the first time, and reuse it.
• Allergens from sauces: soy sauce is Soy and Wheat, and bagoong, oyster sauce, and fish sauce need an explicit allergen tag in the working sheet.
• Tier creep: do not start Tier 2 until Tier 1 loads cleanly.