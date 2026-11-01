SakaLuto Data Methodology
Companion to the Project Spec v3. It defines how the controlled dataset is built and how its derived values are computed. Items marked DECISION are proposals that need your confirmation. Numeric thresholds are starting values and must be checked against a cited reference before the defense.
1. Dataset Construction Order
1. List the YOLO class labels. The recipe set is built around them, because users can only scan what the model can detect.
2. Use the controlled dish list in the Spec (C5), and check that each dish has detectable core ingredients in that class list.
3. Select one cooking video per dish (section 2).
4. Extract the recipe data from the video (section 3).
5. Mark each ingredient core or non-core (section 4) and define substitutes (section 5).
6. Derive allergens and dietary patterns (section 6).
7. Compute nutrition (section 7).
8. Collect prices for core ingredients (section 8).
9. Run the seed validation (section 10).
2. Video Selection
Each recipe is based on one cooking video, and that same video is shown in the app. Videos are chosen by documented criteria, not by popularity alone.
Criteria (all must hold):
• The video shows the dish by that name, cooked from scratch.
• The ingredient list with quantities is available, in the description or on screen. Videos without quantities are rejected.
• The steps are clear and complete from raw ingredients to finished dish, and the servings are stated or can be reasonably established.
• The core ingredients are common in local markets and mostly in the YOLO class list.
• The video can be embedded. Test the embed in the app before accepting, since some uploaders disable it.
• The video is on YouTube, public, and not age restricted, and its length is reasonable for a home cook.
• The channel is established and consistent, with a clear presenter and regular uploads.
Same channel: not required. One primary channel (or at most two or three) gives consistent measurements, style, and quality, and is easier to explain, so prefer it when it covers your dishes. Allow an exception when a dish is not covered or another video is clearly better, and record the reason.
Selection log. Keep one row per recipe in a spreadsheet, and be ready to show it to the panel:
• Dish name, video URL, channel name, video title, upload date, and access date
• Servings in the video and where the quantities came from (description or on screen)
• Whether the embed was tested
• Why this video was selected, and at least two alternatives that were compared
If a panelist asks why a video was chosen, the answer is the logged criteria and the compared alternatives.
Attribution and use.
• The app embeds the video through the official player and shows the channel name and video title under it, with a link to the original.
• Videos are never downloaded or re-hosted.
• Ingredient lists are recorded as data. Cooking steps are rewritten in your own words, not copied from transcripts or descriptions.
• Links can break. Re-check every link before the defense. If a video becomes unavailable, the app hides the player and shows the title and channel.
• This is not legal advice. Check your school's rules on third-party content.
3. Extracting Recipe Data From the Video
• Ingredients and quantities come from the video or its description, for the servings the video states. If it states none, estimate and record it in the log.
• Units. Convert priced core ingredients to g, kg, ml, l, or piece and keep the original wording in the note (for example 3 tbsp). Document every conversion assumption, such as 1 tbsp of soy sauce being about 15 ml.
• Canonical ingredients. Map each ingredient to a catalog ingredient. Add a new one if none exists. A distinct variant gets its own row.
• Instructions are rewritten as short numbered steps in your own words, keeping the video's order and key times.
• Difficulty uses the controlled values: EASY for few steps and common techniques, MEDIUM for several steps or a technique that needs attention, HARD for long preparation or advanced techniques.
• Cook time is the total time stated in the video or description, otherwise an estimate recorded in the log.
• Meal type and category use the controlled values in the spec.
4. Core and Non-Core Marking
The flag belongs to the recipe row, and the same ingredient can be core in one recipe and non-core in another.
• Core: the dish is not recognizable without it. This includes the main protein or vegetable, the sauce, souring, or flavor agents that define the dish (for adobo, soy sauce and vinegar), and aromatics when they are part of the dish's identity.
• Non-core: the dish is still complete and keeps its name without it. This includes items the video calls optional, garnishes and serving sides (for example calamansi or a dip served on the side), interchangeable vegetables the dish does not depend on (for example okra or eggplant in sinigang), and basic seasonings.
Seasonings and basics (decided): salt, black pepper, cooking oil, and water are non-core unless they define the dish. They are never assumed to be available, and they still appear in the Missing list on the detail page. They stay in every recipe's ingredient list, water included, with quantities where the video gives them. The alternative is to mark them core, which lowers completeness for every user who did not add them manually.
Test for each ingredient: would the dish still be recognizable, with the same name, without it? If yes, it is non-core. Aim for about 3 to 6 core ingredients per dish. An accompaniment that defines the dish is core, for example the bagoong in Kare-Kare, Pinakbet, and Pork Binagoongan. Non-core ingredients are still recorded, because they count in nutrition, allergens, and the recipe detail screen. They are only left out of completeness and cost. Every recipe needs at least one core ingredient. If a recipe has an unusually large number of core ingredients, review the marking.
5. Substitutes
A substitute is allowed only when all of these are true:
• It is a standard alternative in Filipino cooking for that ingredient's role.
• It produces the same dish, not a different one.
• It is widely available and exists in the ingredient catalog.
Rules:
• Dish-defining ingredients have no substitutes. Any other ingredient, core or non-core, may have substitutes whenever the recipe's data lists them.
• Keep to 0 to 2 substitutes per ingredient.
• Each substitute stores its own quantity and unit, converted to g, kg, ml, l, or piece like any recipe ingredient (for example 8 pieces of calamansi to replace 80 ml of vinegar), and a short note.
• Each substitute is justified in the log, citing the video or a cooking reference.
• Substitutes are included in the allergen and dietary derivation (section 6).
6. Allergen and Dietary Derivation
Allergens and diet flags are recorded once per ingredient in ingredients.csv and stored in the Ingredients table (allergy and diet_flag). The word none means the ingredient was checked and has none, and a blank cell means it was not classified yet, which stops the seed script. Recipe arrays are generated by the seed script from the ingredients and their substitutes, never typed by hand.
Diet flags (the facts to tag, separated by | when there are several): MEAT (any meat or poultry, including pork), PORK (pork and pork products such as lard), FISH (fish and fish sauce), SHELLFISH (shrimp, crab, bagoong alamang, oyster sauce), EGG, DAIRY, HONEY, and ALCOHOL (wine, beer, cooking wine). The seed script turns the flags into patterns: vegetarian means no MEAT, FISH, or SHELLFISH; vegan means vegetarian and no EGG, DAIRY, or HONEY; Halal-friendly means no PORK or ALCOHOL. Teammates tag only the facts and never decide the patterns.
Allergen rule: a recipe's allergens are the union of the allergens of every ingredient (core and non-core) and every active substitute.
Apply these consistently:
• Fish, fish sauce, bagoong isda: Fish.
• Shrimp, alamang, bagoong alamang, oyster sauce, crab: Shellfish. Document whether squid and other mollusks are included.
• Soy sauce, tofu, tokwa: Soy. Soy sauce usually also contains wheat. Decided: soy sauce is tagged Soy and Wheat in every recipe, because standard soy sauce is brewed with wheat. Wheat-allergic users therefore do not see recipes that use soy sauce.
• Milk and tree nuts are not supported allergens in the MVP, because no recipe in the dataset contains them.
• Egg: Egg. Peanuts: Peanut.
• Coconut: it is not tagged as an allergen. The FDA removed coconut from its tree nut list in January 2025, and tree nuts are not a supported allergen category in the MVP.
Dietary pattern rule: a recipe lists a pattern only if every ingredient and every substitute satisfies it.
• Vegetarian: no meat, poultry, fish, or shellfish, and no fish sauce, shrimp paste, oyster sauce, or other animal-derived seasonings.
• Vegan: vegetarian, plus no egg, milk products, or honey.
• Halal-friendly: no pork or pork-derived ingredients and no alcohol. The app can only say a recipe is compatible by its listed ingredients. It does not certify halal, so the chip and the setting read Halal-friendly.
The app shows a notice that allergen and diet information is based on the recipe's listed ingredients and typical products, that brands vary, and that users must check labels. It is not medical advice.
7. Nutrition
Source: DOST-FNRI Philippine Food Composition Table (FCT), citing specific edition and access date.
Per-serving calculation methodology:
1. Food Matching & Selection: Every canonical ingredient is mapped to its corresponding DOST-FNRI food code and food description in the data collection worksheet. When branded or specialized items (e.g., commercial oyster sauce) are unlisted in FCT, the closest culinary equivalent is used and documented in the source notes.
2. Raw vs. Cooked Form: Because recipe ingredient lists specify ingredients in their raw preparation state (e.g., raw pork belly, fresh vegetables), calculations systematically use raw FCT nutrient entries. Cooked FCT entries are utilized only when an ingredient is inherently pre-cooked (e.g., canned coconut milk).
3. Edible Portion (% EP): Gross ingredient quantities for whole or unpeeled produce (e.g., garlic, onion, eggplant) are converted to net edible portion using FCT edible portion percentages: Net Edible Weight = Gross Weight x (% EP / 100).
4. Household Measurement Conversions: Qualitative household measures are standardized using documented conversion factors:
   • 1 tbsp = 15 ml (≈ 15 g for aqueous liquids; density adjustments recorded when applicable)
   • 1 tsp = 5 ml
   • 1 cup = 240 ml
   • 1 clove garlic ≈ 5 g edible portion
   • 1 medium onion ≈ 100 g edible portion
   • 1 medium calamansi ≈ 10 g gross weight (≈ 5 ml juice)
5. Missing Nutrient Data: Unreported or blank values in FCT are handled systematically:
   • For animal meats, poultry, and pure oils: fiber and sugar blanks are recorded as 0.0 g.
   • For plant foods and seasonings: missing values are flagged in the collection worksheet and conservatively imputed as 0.0 or derived from standard proximate nutrient guidelines.
6. Cooking Yield & Retention: Phase 1 calculates static per-serving nutrition by summing raw ingredient contributions and dividing by base servings. Cooking changes (such as moisture evaporation loss, vitamin heat degradation, and frying oil absorption) are deliberately excluded from Phase 1 scope to maintain a transparent, deterministic baseline.
7. Rounding Methodology: Per-serving nutrient estimates stored in Recipe_Nutrition follow standard food composition rounding conventions:
   • Energy: rounded to the nearest integer (kcal)
   • Protein, Fat, Carbohydrate, Fiber, Sugar: rounded to 1 decimal place (g)
   • Sodium: rounded to the nearest integer (mg)
   • is_estimate is permanently true, accompanied by the source and source_note listing key assumptions.
Tags and scores. Tags are derived, not stored. Starting thresholds per serving:
• High Protein: protein provides at least 20 percent of the dish's energy (4 kcal per gram of protein). The score reaches 1 at 35 percent, so dishes with more protein still rank higher
• High Fiber: fiber at least 5 g
• Low Sodium: sodium at most 600 mg
• Low Fat: fat at most 10 g
• Low Sugar: sugar at most 5 g
• Low Carb: total carbohydrates (fiber included) at most 20 g
• Low Calorie: at most 400 kcal
• Balanced: protein 10 to 35 percent, carbohydrates 45 to 65 percent, and fat 20 to 35 percent of calories (acceptable macronutrient distribution ranges, applied to the dish alone and without rice, since the whole-day Philippine ranges do not fit a single dish), using 4 kcal per gram of protein and carbohydrates and 9 kcal per gram of fat
These are team-defined values, because no standard defines tags for a cooked dish. The Codex nutrient content claim limits are per 100 g of packaged food, so they cannot be applied to a serving. The values are anchored to references: protein 20 percent of energy follows the common high protein claim rule, sodium follows the WHO limit of 2,000 mg per day (which the Philippine FDA labeling circular adopts) at about 30 percent per serving, and fiber follows the WHO 25 g per day recommendation at about 20 percent per serving. Verify the Philippine macronutrient ranges in the PDRI 2015 table before the defense. Also check them against your dataset: each tag should apply to some recipes but not all. Filipino main dishes are often high in sodium, so if almost no recipe meets Low Sodium, tune the threshold and document why.
Nutrition score (0 to 1) uses the same thresholds:
High goals (protein, fiber):  score = min(1, value / threshold)
Low goals (others):           score = 1 if value <= threshold
                              else max(0, 1 - (value - threshold) / threshold)
Balanced:                     score = (macro shares within range) / 3
8. Price Collection
Source order (enum price_source): DA_SJDM_PUBLIC_MARKET, then DA_REGION_3, then SM_CITY_SJDM.
Procedure for each priced ingredient (the core ingredients of the seeded recipes):
1. Check DA Bantay Presyo for the San Jose del Monte Public Market. If listed, record it.
2. If it shows N/A, check the other Region 3 data. If several markets are listed, record the median of the listed markets (decided: the median, because it is robust to outliers).
3. If neither lists it, record the SM City SJDM online price for each available package size.
Each row records the ingredient, source, amount, unit, price in PHP, price_date (the date shown by the source, never a date you changed), and an optional source_note.
• DA prices are usually per kg, so record amount 1 and unit kg.
• A per-piece price (for example one onion) is allowed only as an estimate with a source_note explaining how it was derived.
Schedule (decided): Round 1 once the Tier 1 core ingredients are final (target about October 22), Round 2 for Tier 2 and a refresh of Tier 1 (about November 3 to 5), and a quick check of the main prices in the week before the defense. After the defense, monthly collection is enough for packaged goods. The app always shows the price_date.
Import. Prices are entered in a CSV with the columns above and loaded with an upsert on (ingredient, source, amount, unit). Discontinued items are set inactive.
Coverage report after each collection: how many priced core ingredients came from each source, and which ingredients have no price (their recipes show cost as unavailable).
The cost rules themselves are in Spec section 3.4.
9. Eligibility Threshold
The spec returns all safe recipes in ranked order. If a minimum completeness is added, choose it using the mock dataset: look at the completeness distribution for typical ingredient lists and pick the lowest value that hides clearly irrelevant recipes. Document the value and the reason here. Current value: none, all safe recipes are shown.
10. Seed Validation
The seed script fails if any check fails:
• Every recipe has servings above 0, at least one core ingredient, a nutrition row, and a video row.
• Every Recipe_Ingredients unit is G, KG, ML, L, PIECE, or null with a note.
• Every substitute differs from its original ingredient, is not already an ingredient of the same recipe, and no substitute rows exist for ingredients marked dish-defining in the dataset sheet. A substitute's quantity and unit are given together.
• Every ingredient used in a recipe or as a substitute has allergy and diet_flag filled in (the word none when it has none). Recipe allergen and dietary arrays are derived from those ingredient tags, including substitutes.
• Every label is unique and matches a YOLO class label, and every YOLO class has a label row.
• Every active price has amount and price above 0, a valid source, and a price_date.
• Every core ingredient has an active price in a supported unit, or appears in the coverage report as unpriced.
• Every video has a valid YouTube URL and video ID, channel name, title, and access date.
11. Mock Dataset
The mock scenarios are in TESTING.md.