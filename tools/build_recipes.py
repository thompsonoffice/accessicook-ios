#!/usr/bin/env python3
"""Write the Accessicook 1.1 recipes and the recipe metadata file.

1. Each module in tools/recipe_data/ lists hand-written recipes (see tools/recipe_lib.py).
   They are checked, then written as plain-text pages into content/Accessicook/<course folder>/,
   numbered after the book's existing pages.
2. The book's original 327 recipes get the same metadata: a cuisine, a cooking method, courses,
   and timers. Their timers are read from the times already stated in their steps
   (timingSource "derived from steps"), and the cuisine and method come from the table below.
3. Everything is saved to content/metadata/recipe-meta.json, which tools/export_cookbook.py
   merges into the app's JSON.

Usage: python3 tools/build_recipes.py
"""
import importlib.util
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import recipe_lib as lib  # noqa: E402
import export_cookbook as book  # noqa: E402

DATA = ROOT / "tools" / "recipe_data"
SRC = ROOT / "content" / "Accessicook"
META = ROOT / "content" / "metadata" / "recipe-meta.json"
GENERATED_LIST = ROOT / "content" / "metadata" / "generated-files.txt"

ORIGINAL_COUNTS = {"breakfast": 40, "lunch": 55, "supper": 73, "baked-goods": 58,
                   "midnight-snacks": 36, "misc": 65, "desserts": 0}

# ---------- the original 327 recipes ----------

EXISTING_CUISINE = {
    "Italian": ["lunch/caprese-salad", "lunch/caprese-sandwich", "lunch/minestrone", "lunch/pasta-salad",
                "supper/spaghetti-with-meat-sauce", "supper/pasta-primer", "supper/fettuccine-alfredo",
                "supper/baked-ziti", "supper/chicken-parmesan", "supper/eggplant-parmesan", "supper/lasagna",
                "supper/meatballs-in-tomato-sauce", "supper/mushroom-risotto", "supper/pasta-primavera",
                "supper/pasta-with-pesto", "supper/sausage-and-peppers", "supper/spaghetti-and-meatballs",
                "supper/sheet-pan-pizza", "baked-goods/focaccia", "misc/bruschetta", "misc/caprese-skewers",
                "misc/marinara-sauce", "misc/pizza-sauce", "misc/polenta", "misc/garlic-bread",
                "lunch/caesar-salad", "lunch/chicken-caesar-salad", "lunch/chicken-caesar-wrap",
                "breakfast/frittata", "midnight-snacks/english-muffin-pizzas", "midnight-snacks/leftover-pizza-reheat",
                "midnight-snacks/mozzarella-sticks"],
    "Mexican": ["breakfast/breakfast-burritos", "breakfast/breakfast-quesadilla", "breakfast/breakfast-tacos",
                "lunch/bean-and-cheese-burritos", "lunch/chicken-tortilla-soup", "lunch/quesadillas",
                "lunch/taco-salad", "lunch/taco-soup", "supper/beef-burritos", "supper/beef-enchiladas",
                "supper/black-bean-tacos", "supper/chicken-fajitas", "supper/fish-tacos", "supper/pork-carnitas",
                "supper/taco-skillet", "supper/tacos", "supper/vegetable-enchiladas",
                "midnight-snacks/cheese-quesadilla", "midnight-snacks/chips-and-salsa", "midnight-snacks/nachos",
                "midnight-snacks/microwave-nachos", "midnight-snacks/queso-and-chips", "midnight-snacks/frozen-burrito-reheat",
                "misc/guacamole", "misc/queso", "misc/refried-beans", "misc/salsa", "misc/seven-layer-dip",
                "misc/limeade", "midnight-snacks/chili-cheese-fries"],
    "Arabic and Middle Eastern": ["breakfast/shakshuka", "lunch/falafel-pita", "lunch/hummus-veggie-wrap",
                                  "midnight-snacks/hummus-and-pita", "misc/hummus", "misc/couscous"],
    "Greek": ["lunch/greek-salad", "misc/tzatziki", "supper/lamb-chops"],
    "Japanese": ["lunch/miso-soup", "supper/teriyaki-chicken"],
    "Chinese": ["supper/beef-and-broccoli", "supper/beef-stir-fry", "supper/chicken-stir-fry",
                "supper/pork-stir-fry", "supper/shrimp-stir-fry", "supper/tofu-stir-fry",
                "supper/vegetable-stir-fry", "midnight-snacks/leftover-fried-rice"],
    "Indian": ["supper/chickpea-curry"],
    "French": ["breakfast/crepes", "lunch/french-dip"],
    "Irish": ["baked-goods/irish-soda-bread", "supper/corned-beef-and-cabbage", "supper/cottage-pie", "supper/lamb-stew"],
}

EXISTING_METHOD = {
    "Stovetop": ["breakfast/cream-of-wheat", "breakfast/cinnamon-toast", "midnight-snacks/popcorn",
                 "midnight-snacks/chocolate-dipped-pretzels", "midnight-snacks/hummus-and-pita",
                 "midnight-snacks/toast-with-peanut-butter-and-banana", "lunch/hot-dogs",
                 "lunch/bean-and-cheese-burritos", "breakfast/breakfast-burritos", "misc/boneless-wings",
                 "supper/beef-tips-and-mashed-potatoes", "supper/spaghetti-and-meatballs",
                 "baked-goods/chocolate-cream-pie", "baked-goods/no-bake-peanut-butter-cookies",
                 "baked-goods/rice-cereal-treats", "misc/shrimp-cocktail", "misc/potato-salad", "supper/pork-carnitas"],
    "Oven": ["baked-goods/pie-crust", "supper/pot-roast", "supper/pork-tenderloin", "breakfast/dutch-baby",
             "breakfast/frittata", "misc/baked-beans", "misc/bread-stuffing", "misc/stuffed-mushrooms",
             "baked-goods/cornbread", "baked-goods/brownies", "midnight-snacks/chili-cheese-fries",
             "midnight-snacks/mozzarella-sticks", "lunch/fish-sandwich", "lunch/chicken-nuggets"],
    "Toaster Oven": ["midnight-snacks/english-muffin-pizzas", "midnight-snacks/garlic-cheese-toast",
                     "midnight-snacks/smores", "midnight-snacks/leftover-pizza-reheat"],
    "Microwave": ["midnight-snacks/frozen-burrito-reheat",
                  "midnight-snacks/microwave-baked-potato", "midnight-snacks/microwave-nachos",
                  "midnight-snacks/mug-brownie", "midnight-snacks/mug-cake"],
    "No-Cook": ["breakfast/overnight-oats", "baked-goods/no-bake-cheesecake", "baked-goods/strawberry-shortcake"],
    "Blender": ["breakfast/fruit-smoothie", "breakfast/smoothie-bowl", "midnight-snacks/milkshake", "misc/hummus"],
    "Waffle Iron": ["breakfast/waffles"],
}

DESSERT_EXTRAS = [
    "baked-goods/apple-crisp", "baked-goods/apple-pie", "baked-goods/baked-cheesecake", "baked-goods/berry-crumble",
    "baked-goods/blondies", "baked-goods/bread-pudding", "baked-goods/brownies", "baked-goods/carrot-cake",
    "baked-goods/chocolate-cake", "baked-goods/chocolate-chip-cookie-bars", "baked-goods/chocolate-chip-cookies",
    "baked-goods/chocolate-cream-pie", "baked-goods/chocolate-cupcakes", "baked-goods/coconut-macaroons",
    "baked-goods/gingerbread", "baked-goods/key-lime-pie", "baked-goods/lemon-bars", "baked-goods/molasses-cookies",
    "baked-goods/no-bake-cheesecake", "baked-goods/no-bake-peanut-butter-cookies", "baked-goods/oatmeal-raisin-cookies",
    "baked-goods/peach-cobbler", "baked-goods/peanut-butter-cookies", "baked-goods/pecan-pie", "baked-goods/pound-cake",
    "baked-goods/pumpkin-pie", "baked-goods/rice-cereal-treats", "baked-goods/shortbread-cookies",
    "baked-goods/snickerdoodles", "baked-goods/strawberry-shortcake", "baked-goods/sugar-cookies",
    "baked-goods/thumbprint-cookies", "baked-goods/vanilla-cupcakes", "baked-goods/yellow-cake",
    "baked-goods/oatmeal-bars", "midnight-snacks/ice-cream-sundae", "midnight-snacks/mug-brownie",
    "midnight-snacks/mug-cake", "midnight-snacks/milkshake", "midnight-snacks/root-beer-float",
    "midnight-snacks/chocolate-dipped-pretzels", "midnight-snacks/smores",
]

DURATION = re.compile(r"(\d+)\s+to\s+(\d+)\s+(seconds?|minutes?|hours?)\b|(\d+)\s+(seconds?|minutes?|hours?)\b", re.I)
PREHEAT = re.compile(r"(toaster oven|air fryer|oven)\b[^.]{0,40}?\bto (\d{3}) degrees F", re.I)
PREHEAT_MINUTES = {"Oven": 15, "Toaster Oven": 8, "Air Fryer": 5}

VERBS = [
    ("bake", "Bake", "cook"), ("roast", "Roast", "cook"), ("broil", "Broil", "cook"),
    ("simmer", "Simmer", "cook"), ("boil", "Boil", "cook"), ("microwave", "Microwave", "cook"),
    ("air fry", "Air fry", "cook"), ("toast", "Toast", "cook"), ("cook", "Cook", "cook"),
    ("heat", "Heat", "cook"), ("warm", "Warm", "cook"), ("steam", "Steam", "cook"),
    ("braise", "Braise", "cook"), ("rest", "Rest", "rest"), ("cool", "Cool", "rest"),
    ("let", "Stand", "rest"), ("wait", "Stand", "rest"), ("chill", "Chill", "chill"),
    ("refrigerate", "Chill", "chill"), ("freeze", "Freeze", "chill"), ("cover and refrigerate", "Chill", "chill"),
    ("soak", "Soak", "soak"), ("stir", "Stir and cook", "stir"),
]


def stage_from_step(text):
    lower = text.lower()
    if lower.startswith("if ") or " before " in lower or "package" in lower and "according" in lower:
        return []
    match = DURATION.search(text)
    if not match:
        return []
    if match.group(1):
        count, unit = max(int(match.group(1)), int(match.group(2))), match.group(3)
    else:
        count, unit = int(match.group(4)), match.group(5)
    seconds = count * (3600 if unit[0].lower() == "h" else 60 if unit[0].lower() == "m" else 1)
    if seconds < 60:
        return []
    label, kind = "Cook", "cook"
    for word, name, k in VERBS:
        if lower.startswith(word):
            label, kind = name, k
            break
    else:
        if "rise" in lower:
            label, kind = "Rise", "rise"
        elif "refrigerate" in lower or "chill" in lower:
            label, kind = "Chill", "chill"
        elif re.search(r"\b(rest|cool)\b", lower):
            label, kind = "Rest", "rest"
        elif "simmer" in lower:
            label = "Simmer"
        elif "bake" in lower:
            label = "Bake"
        elif "roast" in lower:
            label = "Roast"
    if "rise" in lower and kind == "rest":
        label, kind = "Rise", "rise"
    if "per side" in lower and kind == "cook":
        return [
            {"label": f"{label}, first side", "seconds": seconds, "kind": "cook", "note": text},
            {"label": f"Flip, then {label.lower()} the second side", "seconds": seconds, "kind": "flip", "note": text},
        ]
    return [{"label": label, "seconds": seconds, "kind": kind, "note": text}]


def first_method_steps(entry):
    """The steps of the first cooking method, so a recipe with two methods gets one set of timers."""
    for section in entry["sections"]:
        if not section["isSteps"]:
            continue
        steps, started = [], False
        for block in section["blocks"]:
            if block["kind"] == "step":
                steps.append(block["text"])
                started = True
            elif started:
                return steps
        if steps:
            return steps
    return []


def derive_existing(entry):
    entry_id = entry["id"]
    steps = first_method_steps(entry)
    joined = " ".join(steps)
    method = None
    for name, ids in EXISTING_METHOD.items():
        if entry_id in ids:
            method = name
            break
    if method is None:
        if PREHEAT.search(joined) or re.search(r"\boven\b", joined, re.I) and re.search(r"\bbake\b|\broast\b", joined, re.I):
            method = "Oven"
        elif re.search(r"skillet|saucepan|burner|stove|\bpot\b|\bpan\b", joined, re.I):
            method = "Stovetop"
        elif re.search(r"microwave", joined, re.I):
            method = "Microwave"
        else:
            method = "No-Cook"
    cuisine = "American"
    for name, ids in EXISTING_CUISINE.items():
        if entry_id in ids:
            cuisine = name
            break
    preheat = None
    stages = []
    for text in steps:
        found = PREHEAT.search(text) if preheat is None else None
        if found and method in ("Oven", "Toaster Oven", "Air Fryer"):
            word = found.group(1).lower()
            appliance = "Toaster Oven" if word == "toaster oven" else "Air Fryer" if word == "air fryer" else "Oven"
            if method == "Toaster Oven":
                appliance = "Toaster Oven"
            preheat = {"appliance": appliance, "temperatureF": int(found.group(2)),
                       "seconds": PREHEAT_MINUTES[appliance] * 60}
            continue
        stages += stage_from_step(text)
    rest = 0
    if stages and stages[-1]["kind"] == "rest":
        rest = stages.pop()["seconds"]
    courses = [entry["categoryID"]]
    if entry_id in DESSERT_EXTRAS:
        courses.append("desserts")
    return {"cuisine": cuisine, "method": method, "courses": courses,
            "timing": {"preheat": preheat, "stages": stages, "restSeconds": rest},
            "timingSource": "derived from steps"}


def load_new():
    recipes = []
    for path in sorted(DATA.glob("*.py")):
        spec = importlib.util.spec_from_file_location(path.stem, path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        for recipe in module.RECIPES:
            recipe.source = path.name
            recipes.append(recipe)
    return recipes


def main():
    meta = {}
    folder_for = {cid: folder for folder, cid, *_ in book.CATEGORIES}
    folder_for["desserts"] = lib.COURSES["desserts"]

    # Remove pages this script wrote last time, so a renamed recipe does not leave a stale file.
    if GENERATED_LIST.exists():
        for rel in GENERATED_LIST.read_text().split():
            path = ROOT / rel
            if path.exists():
                path.unlink()

    existing_titles = {}
    for folder, cid, _, kind, _ in book.CATEGORIES:
        if kind != "recipe":
            continue
        for path in sorted((SRC / folder).glob("*.txt")):
            if path.name in book.SKIP:
                continue
            entry = book.parse_file(path, cid, "recipe")
            existing_titles[entry["title"].lower()] = entry["id"]
            meta[entry["id"]] = derive_existing(entry)
    original = sum(1 for _ in meta)
    if original != 327:
        sys.exit(f"expected the book's 327 original recipes, found {original}")

    recipes = load_new()
    problems = []
    seen = dict(existing_titles)
    for recipe in recipes:
        problems += recipe.validate()
        key = recipe.title.lower()
        if key in seen:
            problems.append(f"duplicate title {recipe.title} ({recipe.source}, {seen[key]})")
        seen[key] = recipe.source
    if problems:
        print("\n".join(problems))
        sys.exit(f"{len(problems)} problems in the new recipes")

    written = []
    next_number = dict(ORIGINAL_COUNTS)
    for recipe in recipes:
        folder = folder_for[recipe.course]
        directory = SRC / folder
        directory.mkdir(parents=True, exist_ok=True)
        next_number[recipe.course] += 1
        stem = f"{next_number[recipe.course]:02d}-{lib.slug(recipe.title)}"
        path = directory / f"{stem}.txt"
        path.write_text(recipe.render(), encoding="utf-8")
        written.append(str(path.relative_to(ROOT)))
        entry = book.parse_file(path, recipe.course, "recipe")
        meta[entry["id"]] = recipe.meta()

    GENERATED_LIST.parent.mkdir(parents=True, exist_ok=True)
    GENERATED_LIST.write_text("\n".join(written) + "\n")
    META.write_text(json.dumps(dict(sorted(meta.items())), indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    counts = {course: next_number[course] for course in next_number}
    print(f"wrote {len(recipes)} new recipes; {len(meta)} recipes have metadata; pages per course: {counts}")
    book.main()


if __name__ == "__main__":
    main()
