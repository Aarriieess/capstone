"""Reference checker for the SakaLuto sample CSV files.

It is NOT the real seed script. It shows, in plain Python, how the seed script
should (1) validate the files, (2) derive recipe allergens and dietary patterns,
and (3) calculate estimated cost. Run:  python sample_data_check.py
"""
import csv, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ALLERGENS = {"FISH", "SHELLFISH", "PEANUT", "EGG", "SOY", "WHEAT", "MILK", "TREE_NUTS", "SESAME"}
DIET_FLAGS = {"MEAT", "PORK", "FISH", "SHELLFISH", "EGG", "DAIRY", "HONEY", "ALCOHOL"}
UNITS = {"G", "KG", "ML", "L", "PIECE"}
SOURCES = ["DA_SJDM_PUBLIC_MARKET", "DA_REGION_3", "SM_CITY_SJDM"]   # priority order
MEALS = {"BREAKFAST", "LUNCH", "DINNER", "MERIENDA"}
CATEGORIES = {"CHICKEN", "PORK", "BEEF", "SEAFOOD", "VEGETABLE", "NOODLES"}
DIFFICULTY = {"EASY", "MEDIUM", "HARD"}

errors = []
def err(file, row, msg):
    errors.append(f"{file} row {row}: {msg}")

def load(name):
    with open(os.path.join(HERE, name), newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))

def key(s):
    return s.strip().casefold()

def pipe(s):
    s = s.strip()
    return [] if s.lower() in ("", "none") else [p.strip() for p in s.split("|")]

# ---- load ----
ingredients = load("ingredients.csv")
labels = load("detection_labels.csv")
recipes = load("recipes.csv")
rec_ing = load("recipe_ingredients.csv")
subs = load("substitutes.csv")
nutrition = load("recipe_nutrition.csv")
videos = load("recipe_videos.csv")
prices = load("ingredient_prices.csv")

ing = {}
for i, r in enumerate(ingredients, start=2):
    if key(r["name"]) in ing: err("ingredients.csv", i, f"duplicate name {r['name']}")
    if not r["allergy"].strip() or not r["diet_flag"].strip():
        err("ingredients.csv", i, f"{r['name']} is not classified (use none when empty)")
    for a in pipe(r["allergy"]):
        if a not in ALLERGENS: err("ingredients.csv", i, f"unknown allergen {a}")
    for d in pipe(r["diet_flag"]):
        if d not in DIET_FLAGS: err("ingredients.csv", i, f"unknown diet flag {d}")
    ing[key(r["name"])] = r

def need_ing(file, i, name):
    if key(name) not in ing:
        err(file, i, f"unknown ingredient '{name}'")
        return None
    return ing[key(name)]

rec = {}
for i, r in enumerate(recipes, start=2):
    if key(r["name"]) in rec: err("recipes.csv", i, f"duplicate recipe {r['name']}")
    if int(r["servings"]) <= 0: err("recipes.csv", i, "servings must be above 0")
    for m in pipe(r["meal_type"]):
        if m not in MEALS: err("recipes.csv", i, f"unknown meal type {m}")
    if r["category"] not in CATEGORIES: err("recipes.csv", i, f"unknown category {r['category']}")
    if r["difficulty"] not in DIFFICULTY: err("recipes.csv", i, f"unknown difficulty {r['difficulty']}")
    rec[key(r["name"])] = r

for i, r in enumerate(labels, start=2):
    need_ing("detection_labels.csv", i, r["ingredient"])
if len({r["label"] for r in labels}) != len(labels):
    err("detection_labels.csv", 0, "duplicate label")

by_recipe = {}
for i, r in enumerate(rec_ing, start=2):
    if key(r["recipe"]) not in rec: err("recipe_ingredients.csv", i, f"unknown recipe {r['recipe']}")
    need_ing("recipe_ingredients.csv", i, r["ingredient"])
    if r["unit"] and r["unit"] not in UNITS: err("recipe_ingredients.csv", i, f"bad unit {r['unit']}")
    if bool(r["quantity"]) != bool(r["unit"]): err("recipe_ingredients.csv", i, "quantity and unit go together")
    if r["is_core_ingredient"] not in ("true", "false"): err("recipe_ingredients.csv", i, "is_core_ingredient must be true or false")
    pair = (key(r["recipe"]), key(r["ingredient"]))
    if pair in by_recipe: err("recipe_ingredients.csv", i, f"duplicate {pair}")
    by_recipe[pair] = r

for name in rec:
    core = [r for (rn, _), r in by_recipe.items() if rn == name and r["is_core_ingredient"] == "true"]
    if not core: err("recipes.csv", 0, f"{name} has no core ingredient")
    if name not in {key(v["recipe"]) for v in nutrition}: err("recipe_nutrition.csv", 0, f"{name} has no nutrition")
    if name not in {key(v["recipe"]) for v in videos}: err("recipe_videos.csv", 0, f"{name} has no video")

sub_by_recipe = {}
for i, r in enumerate(subs, start=2):
    pair = (key(r["recipe"]), key(r["ingredient"]))
    if pair not in by_recipe: err("substitutes.csv", i, f"{r['ingredient']} is not an ingredient of {r['recipe']}")
    need_ing("substitutes.csv", i, r["substitute"])
    if bool(r["quantity"]) != bool(r["unit"]): err("substitutes.csv", i, "quantity and unit go together")
    if r["unit"] and r["unit"] not in UNITS: err("substitutes.csv", i, f"bad unit {r['unit']}")
    if key(r["substitute"]) == key(r["ingredient"]): err("substitutes.csv", i, "substitute equals the original")
    if (key(r["recipe"]), key(r["substitute"])) in by_recipe:
        err("substitutes.csv", i, f"{r['substitute']} is already an ingredient of {r['recipe']}")
    sub_by_recipe.setdefault(key(r["recipe"]), []).append(r)

for i, v in enumerate(videos, start=2):
    if "watch?v=" not in v["video_url"] or len(v["video_url"].split("watch?v=")[1]) != 11:
        err("recipe_videos.csv", i, "video_url must be a YouTube watch URL with an 11-character ID")

for i, p in enumerate(prices, start=2):
    need_ing("ingredient_prices.csv", i, p["ingredient"])
    if p["source"] not in SOURCES: err("ingredient_prices.csv", i, f"unknown source {p['source']}")
    if p["unit"] not in UNITS: err("ingredient_prices.csv", i, f"bad unit {p['unit']}")
    if float(p["amount"]) <= 0 or float(p["price"]) <= 0: err("ingredient_prices.csv", i, "amount and price must be above 0")

if errors:
    print("VALIDATION FAILED")
    for e in errors: print("  ", e)
    sys.exit(1)
print("Validation passed.\n")

# ---- derive allergens and dietary patterns (including substitutes) ----
def derive(rname):
    names = [r["ingredient"] for (rn, _), r in by_recipe.items() if rn == rname]
    names += [s["substitute"] for s in sub_by_recipe.get(rname, [])]
    allergy, flags = set(), set()
    for n in names:
        allergy |= set(pipe(ing[key(n)]["allergy"]))
        flags |= set(pipe(ing[key(n)]["diet_flag"]))
    patterns = []
    if not flags & {"MEAT", "FISH", "SHELLFISH"}: patterns.append("VEGETARIAN")
    if "VEGETARIAN" in patterns and not flags & {"EGG", "DAIRY", "HONEY"}: patterns.append("VEGAN")
    if not flags & {"PORK", "ALCOHOL"}: patterns.append("HALAL")
    return sorted(allergy), patterns

print("Derived recipe tags (allergy | dietary_pattern):")
for r in recipes:
    a, p = derive(key(r["name"]))
    print(f"  {r['name']:<20} {','.join(a) or '-':<20} {','.join(p) or '-'}")

# ---- cost ----
TO_BASE = {"G": ("MASS", 1), "KG": ("MASS", 1000), "ML": ("VOL", 1), "L": ("VOL", 1000), "PIECE": ("COUNT", 1)}

def cheapest_cover(need, packs):
    """Lowest-cost combination of packages (size, price) that covers `need`."""
    cap = int(need + max(s for s, _ in packs)) + 1
    INF = float("inf")
    best = [INF] * (cap + 1); choice = [None] * (cap + 1); best[0] = 0
    for c in range(1, cap + 1):
        for s, pr in packs:
            prev = max(0, c - int(s))
            if best[prev] + pr < best[c]:
                best[c] = best[prev] + pr; choice[c] = (s, pr, prev)
    target = min(range(int(need), cap + 1), key=lambda c: best[c])
    used, c = [], target
    while c > 0:
        s, pr, prev = choice[c]; used.append((s, pr)); c = prev
    return best[target], used, target - need

def ingredient_cost(name, qty, unit, factor=1.0):
    dim, mult = TO_BASE[unit]
    need = float(qty) * mult * factor
    for src in SOURCES:
        rows = [p for p in prices if key(p["ingredient"]) == key(name) and p["source"] == src
                and TO_BASE[p["unit"]][0] == dim]
        if rows:
            packs = [(float(p["amount"]) * TO_BASE[p["unit"]][1], float(p["price"])) for p in rows]
            cost, used, excess = cheapest_cover(need, packs)
            return cost, src, used, excess
    return None

def recipe_cost(rname, have=None, factor=1.0, swap=None):
    """Cost of core ingredients (all of them, or only those not in `have`).
    `swap` maps an original ingredient name to its substitutes row: the substitute's
    own quantity and unit are used, so a different unit (calamansi in pieces for
    vinegar in ml) can still be priced."""
    swap = {key(k): v for k, v in (swap or {}).items()}
    total, unavailable = 0.0, []
    for (rn, _), r in by_recipe.items():
        if rn != rname or r["is_core_ingredient"] != "true": continue
        if have is not None and key(r["ingredient"]) in have: continue
        name, qty, unit = r["ingredient"], r["quantity"], r["unit"]
        if key(name) in swap:
            sub = swap[key(name)]
            name, qty, unit = sub["substitute"], sub["quantity"], sub["unit"]
        res = ingredient_cost(name, qty, unit, factor) if qty else None
        if res is None: unavailable.append(name)
        else: total += res[0]
    return (None if unavailable else total), unavailable

print("\nTotal estimated cost of core ingredients (base servings):")
for r in recipes:
    cost, un = recipe_cost(key(r["name"]))
    print(f"  {r['name']:<20} " + (f"{cost:>7.0f} PHP" if cost is not None else f"unavailable ({', '.join(un)})"))

have = {key(x) for x in ["Chicken", "Garlic"]}
cost, un = recipe_cost("adobong manok", have)
print(f"\nAdobong Manok, user has chicken and garlic -> missing core cost: {cost} PHP (soy sauce 200 ml pack + vinegar 200 ml pack)")
print("Adobong Manok scaled to 8 servings (factor 2):", recipe_cost("adobong manok", None, 2.0)[0], "PHP")
print("Pancit Bihon bihon packs:", ingredient_cost("Bihon Noodles", 250, "G")[:2], "-> picks one 454 g pack")
print("Eggplant for 4 pieces:", ingredient_cost("Eggplant", 4, "PIECE")[:2], "-> DA is per kg (incompatible), falls to SM per piece")

sub_row = next(x for x in subs if key(x["recipe"]) == "adobong manok" and key(x["ingredient"]) == "vinegar")
with_sub = recipe_cost("adobong manok", None, 1.0, {"Vinegar": sub_row})
print("Adobong Manok total cost with calamansi replacing vinegar:", with_sub[0], "PHP (calamansi is priced per piece, so the substitute's own unit works)")
