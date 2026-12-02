"""Shared pieces for the recipes added in Accessicook 1.1.

Each new recipe is written by hand as a small Python record in tools/recipe_data/.
This module turns a record into the book's plain-text page format, fills in the
standard sections (equipment, before you start, safety, leftovers, sources), and
returns the structured metadata (cuisine, method, course, timers) the app uses.
"""
import re

# Folder, category id, display name. Desserts is new in 1.1.
COURSES = {
    "breakfast": "01-Breakfast",
    "lunch": "02-Lunch",
    "supper": "03-Supper",
    "baked-goods": "04-Baked-Goods",
    "midnight-snacks": "05-Midnight-Snacks",
    "misc": "06-Misc",
    "desserts": "07-Desserts",
}

METHODS = [
    "Air Fryer", "Toaster Oven", "Oven", "Slow Cooker", "Stovetop",
    "Microwave", "No-Cook", "Blender", "Waffle Iron",
]

CUISINES = [
    "American", "Arabic and Middle Eastern", "Caribbean", "Chinese", "French",
    "Greek", "Indian", "Irish", "Italian", "Japanese", "Korean", "Mexican",
    "Spanish", "Thai", "Vietnamese", "West African",
]

STAGE_KINDS = {"cook", "flip", "stir", "rest", "chill", "soak", "rise"}

# Minimum internal temperatures, USDA FSIS chart.
SAFE_TEMP = {
    "chicken": 165, "turkey": 165, "ground-beef": 160, "ground-pork": 160,
    "ground-lamb": 160, "ground-turkey": 165, "ground-chicken": 165,
    "beef": 145, "pork": 145, "lamb": 145, "fish": 145, "egg": 160,
    "sausage": 160,
}

BASE_EQUIPMENT = [
    "Measuring cups and spoons with tactile markings",
    "A liquid measuring cup and a liquid level indicator when you are measuring liquids",
    "A tactile or talking timer, or the Accessicook timers",
]

METHOD_EQUIPMENT = {
    "Air Fryer": ["An air fryer, with its basket or tray", "Long tongs or a silicone-tipped spatula",
                  "Oven mitts", "A heat-safe landing space for the hot basket"],
    "Toaster Oven": ["A toaster oven with its small tray", "Oven mitts that cover your wrists",
                     "A heat-safe landing space for the hot tray"],
    "Oven": ["The baking dish or rimmed baking sheet named in the ingredients", "Long oven mitts",
             "A reserved landing space for hot pans"],
    "Slow Cooker": ["A 5- to 7-quart slow cooker (Crockpot) with a lid",
                    "A long-handled spoon or ladle", "Oven mitts for the hot lid and crock"],
    "Stovetop": ["The pot, saucepan, or skillet named in the steps",
                 "A heat-safe spatula or wooden spoon", "Pot holders or oven mitts"],
    "Microwave": ["A microwave-safe bowl, mug, or plate", "Oven mitts or a folded towel for the hot dish"],
    "No-Cook": ["Mixing bowls", "A sturdy spoon or whisk"],
    "Blender": ["A blender with a tight lid", "A spatula"],
    "Waffle Iron": ["A waffle iron", "A heat-safe fork or tongs"],
}

KNIFE_EQUIPMENT = ["A stable cutting board with a damp towel underneath", "A sharp chef's knife",
                   "A cut-resistant glove for the hand that holds the food"]

BEFORE_YOU_START = (
    "Read the whole recipe once before you turn on the heat. Set out the equipment and ingredients. "
    "Clear a landing space for hot pans. If you will be cutting, put a damp towel under the cutting board. "
    "If you are cooking with a helper, decide who will handle knives, the stove, and the thermometer before you start. "
    "In the Accessicook app, Start timers loads this recipe's timers in order."
)

SOURCES = [
    "This page is an original, generic home recipe written for Accessicook. It was not copied from any one cookbook. "
    "Amounts and methods follow common home-cooking practice for this style of dish.",
    "Safe Minimum Internal Temperature Chart, USDA Food Safety and Inspection Service:",
    "https://www.fsis.usda.gov/food-safety/safe-food-handling-and-preparation/food-safety-basics/safe-temperature-chart/",
    "Slow Cookers and Food Safety, USDA Food Safety and Inspection Service:",
    "https://www.fsis.usda.gov/food-safety/safe-food-handling-and-preparation/food-safety-basics/slow-cookers-and-food-safety",
    "Leftovers and Food Safety, USDA Food Safety and Inspection Service:",
    "https://www.fsis.usda.gov/food-safety/safe-food-handling-and-preparation/food-safety-basics/leftovers-and-food-safety",
]

LEFTOVERS_STANDARD = (
    "Refrigerate perishable leftovers within 2 hours of cooking, or within 1 hour if the room is hotter than 90 degrees F. "
    "Use shallow containers so the food cools faster. Eat refrigerated leftovers within 3 to 4 days. "
    "Reheat leftovers to 165 degrees F. Bring leftover soups, sauces, and gravies back to a boil."
)

PROTEIN_SAFETY = {
    "chicken": "Use a separate board for raw poultry and wash your hands, the board, and the knife after touching it. "
               "Do not rinse raw chicken. Cook all poultry to 165 degrees F, measured in the thickest part.",
    "turkey": "Use a separate board for raw poultry and wash your hands after touching it. Cook turkey to 165 degrees F.",
    "ground-turkey": "Ground turkey must reach 165 degrees F. Wash your hands after touching it.",
    "ground-chicken": "Ground chicken must reach 165 degrees F. Wash your hands after touching it.",
    "ground-beef": "Ground meat must reach 160 degrees F all the way through. Wash your hands after shaping or touching raw meat.",
    "ground-pork": "Ground pork must reach 160 degrees F all the way through. Wash your hands after touching raw meat.",
    "ground-lamb": "Ground lamb must reach 160 degrees F all the way through. Wash your hands after touching raw meat.",
    "sausage": "Raw sausage must reach 160 degrees F, or 165 degrees F if it is poultry sausage. Fully cooked sausage only needs to be steaming hot.",
    "beef": "Steaks, roasts, and chunks of beef must reach at least 145 degrees F, then rest 3 minutes. Stewed and braised beef is cooked far past that until tender.",
    "pork": "Whole cuts of pork must reach at least 145 degrees F, then rest 3 minutes. Braised pork is cooked far past that until tender.",
    "lamb": "Lamb chops and chunks must reach at least 145 degrees F, then rest 3 minutes. Stewed lamb is cooked far past that until tender.",
    "fish": "Fish must reach 145 degrees F, or flake easily with a fork. Keep raw fish cold until you cook it.",
    "shrimp": "Shrimp is done when it turns firm, curls into a loose C shape, and reaches 145 degrees F. A tight O shape means it is overcooked.",
    "egg": "Cook egg dishes until the eggs are firm, or 160 degrees F for egg mixtures. Do not taste raw batter that contains eggs.",
    "tofu": "This dish has no raw meat. Still keep tofu and other perishable ingredients cold until you cook them.",
    "veg": "This dish has no raw meat. Still keep perishable ingredients cold.",
    "dairy": "Keep dairy cold until you use it, and refrigerate the finished dish.",
    "sweet": "Sugar syrups, melted chocolate, and hot pans can burn. Let hot desserts cool before you taste them. Do not taste raw batter or dough that contains raw eggs or raw flour.",
}

METHOD_SAFETY = {
    "Air Fryer": "Set the air fryer on a heat-safe counter with space around its vent. Pull the basket out by the handle and set it on a heat-safe surface. Do not crowd the basket, and do not spray aerosol oil onto a hot basket.",
    "Toaster Oven": "A toaster oven's outside gets hot. Keep towels and paper away from it, use mitts for the tray, and unplug it when you are done.",
    "Oven": "Set racks while the oven is cold. Use long mitts, and say \"hot pan\" out loud when you move one.",
    "Slow Cooker": "Use thawed meat, not frozen, so the food heats through the unsafe zone quickly. Keep the lid on while it cooks. Lift the lid away from you, because the steam is very hot.",
    "Stovetop": "Turn pot handles inward, away from the edge. Turn off the burner before you move a full pot.",
    "Microwave": "Microwaved food heats unevenly. Stir partway through and let it stand before you taste. Use microwave-safe dishes only, and no metal.",
    "No-Cook": "",
    "Blender": "Keep the lid on and your hand on top while it runs. Unplug it before you reach inside.",
    "Waffle Iron": "The plates and the steam from the hinge are very hot. Open the lid by its handle only.",
}

DIFFICULTIES = {"Beginner", "Beginner to intermediate", "Intermediate"}

_slug_re = re.compile(r"[^a-z0-9]+")


def slug(text):
    return _slug_re.sub("-", text.lower().replace("'", "")).strip("-")


def phrase(seconds):
    """Spoken length, such as '1 hour and 30 minutes'."""
    hours, rest = divmod(seconds, 3600)
    minutes, secs = divmod(rest, 60)
    parts = []
    if hours:
        parts.append(f"{hours} hour" + ("s" if hours != 1 else ""))
    if minutes:
        parts.append(f"{minutes} minute" + ("s" if minutes != 1 else ""))
    if secs or not parts:
        parts.append(f"{secs} second" + ("s" if secs != 1 else ""))
    return " and ".join(parts)


def to_seconds(value):
    """Stage lengths are written as minutes (int or float) or strings like '4h' or '90s'."""
    if isinstance(value, str):
        if value.endswith("h"):
            return int(round(float(value[:-1]) * 3600))
        if value.endswith("s"):
            return int(value[:-1])
        if value.endswith("m"):
            return int(round(float(value[:-1]) * 60))
        raise ValueError(value)
    return int(round(value * 60))


def mention_forms(seconds):
    """Ways a step can state this length, used to check that steps and timers agree."""
    forms = set()
    if seconds % 3600 == 0:
        h = seconds // 3600
        forms.add(f"{h} hour")
    if seconds % 60 == 0:
        m = seconds // 60
        forms.add(f"{m} minute")
        if m % 60 == 30 and m > 60:
            forms.add(f"{m // 60} 1/2 hour")
            forms.add(f"{m // 60} and a half hour")
    else:
        forms.add(f"{seconds} second")
    return forms


class Recipe:
    def __init__(self, title, *, course, cuisine, method, serves, total, diff, protein, intro,
                 ing, steps, pre=None, stages=(), rest=None, feel, done, look, tip,
                 knife=True, equip=(), subtitle=None, leftovers=None, safety=None):
        self.title = title
        self.course = course
        self.cuisine = cuisine
        self.method = method
        self.serves = serves
        self.total = total
        self.diff = diff
        self.protein = protein
        self.intro = intro
        self.ing = list(ing)
        self.steps = list(steps)
        self.pre = pre
        self.stages = list(stages)
        self.rest = rest
        self.feel = feel
        self.done = done
        self.look = look
        self.tip = tip
        self.knife = knife
        self.equip = list(equip)
        self.subtitle = subtitle
        self.leftovers = leftovers
        self.safety = safety

    # ---- structured timers ----
    def timing(self):
        preheat = None
        if self.pre:
            appliance, temp, minutes = self.pre
            preheat = {"appliance": appliance, "temperatureF": temp, "seconds": to_seconds(minutes)}
        stages = []
        for stage in self.stages:
            label, length, kind = stage[0], stage[1], stage[2]
            note = stage[3] if len(stage) > 3 else ""
            stages.append({"label": label, "seconds": to_seconds(length), "kind": kind, "note": note})
        rest_seconds = 0
        if self.rest:
            rest_seconds = to_seconds(self.rest)
        return {"preheat": preheat, "stages": stages, "restSeconds": rest_seconds}

    def timer_summary(self):
        t = self.timing()
        parts = []
        if t["preheat"]:
            p = t["preheat"]
            parts.append(f"Preheat the {p['appliance'].lower()} to {p['temperatureF']} degrees F, about {phrase(p['seconds'])}.")
        for s in t["stages"]:
            parts.append(f"{s['label']}, {phrase(s['seconds'])}.")
        if t["restSeconds"]:
            parts.append(f"Rest, {phrase(t['restSeconds'])}.")
        if not parts:
            return "This recipe has no timed stages."
        return "Timers, in order: " + " ".join(parts)

    # ---- checks ----
    def validate(self):
        problems = []
        name = self.title
        if self.course not in COURSES:
            problems.append(f"{name}: unknown course {self.course}")
        if self.cuisine not in CUISINES:
            problems.append(f"{name}: unknown cuisine {self.cuisine}")
        if self.method not in METHODS:
            problems.append(f"{name}: unknown method {self.method}")
        if self.diff not in DIFFICULTIES:
            problems.append(f"{name}: unknown difficulty {self.diff}")
        if self.protein not in PROTEIN_SAFETY:
            problems.append(f"{name}: unknown protein {self.protein}")
        if len(self.ing) < 3 or len(self.steps) < 3:
            problems.append(f"{name}: too few ingredients or steps")
        text = " ".join(self.steps)
        lower = text.lower()
        if self.pre:
            appliance, temp, _ = self.pre
            if f"{temp} degrees F" not in text:
                problems.append(f"{name}: preheat {temp} degrees F not stated in the steps")
            if appliance not in ("Oven", "Air Fryer", "Toaster Oven", "Skillet", "Griddle", "Waffle Iron"):
                problems.append(f"{name}: odd preheat appliance {appliance}")
        elif self.method in ("Oven", "Toaster Oven", "Air Fryer"):
            problems.append(f"{name}: {self.method} recipe without a preheat stage")
        for stage in self.stages:
            if stage[2] not in STAGE_KINDS:
                problems.append(f"{name}: bad stage kind {stage[2]}")
            secs = to_seconds(stage[1])
            if not any(form in text for form in mention_forms(secs)):
                problems.append(f"{name}: stage {stage[0]} ({phrase(secs)}) is not stated in the steps")
        if self.rest:
            secs = to_seconds(self.rest)
            if not any(form in text for form in mention_forms(secs)):
                problems.append(f"{name}: rest ({phrase(secs)}) is not stated in the steps")
        if self.protein in SAFE_TEMP:
            need = f"{SAFE_TEMP[self.protein]} degrees F"
            if need not in text:
                problems.append(f"{name}: steps do not state the safe temperature {need}")
        if self.method == "Slow Cooker":
            if " low" not in lower and " high" not in lower:
                problems.append(f"{name}: slow cooker steps do not name LOW or HIGH")
            if not any(to_seconds(s[1]) >= 2 * 3600 for s in self.stages):
                problems.append(f"{name}: slow cooker recipe has no long cook stage")
        everything = " ".join([self.title, self.intro, text, self.tip, " ".join(self.ing)]).lower()
        for banned in ("deep fry", "deep-fry", "deep-fried", "deep fried"):
            if banned in everything:
                problems.append(f"{name}: mentions {banned}")
        for line in self.steps + self.ing + [self.intro, self.feel, self.done, self.look, self.tip]:
            if line and line == line.upper() and any(c.isalpha() for c in line):
                problems.append(f"{name}: an all-caps line would read as a heading: {line}")
            if "\n" in line:
                problems.append(f"{name}: a line break inside a field")
        return problems

    # ---- plain text page ----
    def equipment(self):
        items = list(BASE_EQUIPMENT)
        if self.knife:
            items += KNIFE_EQUIPMENT
        items += METHOD_EQUIPMENT[self.method]
        items += self.equip
        if self.protein in SAFE_TEMP or self.protein in ("shrimp",):
            items.append("A talking or instant-read food thermometer")
        seen = []
        for item in items:
            if item not in seen:
                seen.append(item)
        return seen

    def safety_text(self):
        parts = []
        if self.safety:
            parts.append(self.safety)
        parts.append(PROTEIN_SAFETY[self.protein])
        if METHOD_SAFETY[self.method]:
            parts.append(METHOD_SAFETY[self.method])
        if self.knife:
            parts.append("Cut slowly, curl the fingers of your guiding hand under, and wear the cut-resistant glove.")
        return " ".join(parts)

    def cuisine_sentence(self):
        method = {
            "No-Cook": "with no cooking",
            "Slow Cooker": "in a slow cooker (Crockpot)",
            "Blender": "in a blender",
        }.get(self.method, f"in the {self.method.lower()}" if self.method != "Stovetop" else "on the stovetop")
        return f"Cuisine: {self.cuisine}. Cooking method: made {method}."

    def render(self):
        bar = "=" * 60
        lines = [bar, "ACCESSICOOK", self.title]
        if self.subtitle:
            lines.append(self.subtitle)
        lines += [bar, ""]

        def section(heading, body):
            lines.append(heading)
            lines.extend(body)
            lines.append("")

        section("INTRODUCTION", [self.intro, "", self.cuisine_sentence()])
        section("SERVINGS", [self.serves])
        section("TOTAL TIME", [self.total])
        section("DIFFICULTY", [self.diff])
        section("EQUIPMENT", [f"- {item}" for item in self.equipment()])
        section("INGREDIENTS", [f"- {item}" for item in self.ing])
        section("TACTILE TIPS", [self.feel])
        section("BEFORE YOU START", [BEFORE_YOU_START, "", self.timer_summary()])
        steps = []
        for number, step in enumerate(self.steps, 1):
            steps += [f"{number}. {step}", ""]
        section("STEPS", steps[:-1])
        section("HOW TO TELL WHEN IT IS DONE",
                [f"Non-visual cues: {self.done}", "", f"Visual cues for a sighted helper: {self.look}"])
        section("FOR THE SIGHTED HELPER", [
            "Say what you see out loud, especially color and browning. Share any thermometer reading with your partner. "
            "Do not skip the temperature checks in the steps. Visual cues help, but they do not replace a thermometer "
            "for meat, poultry, egg dishes, or leftovers. " + self.look])
        section("SAFETY", [self.safety_text()])
        section("TIPS AND VARIATIONS", [self.tip])
        section("LEFTOVERS", [self.leftovers or LEFTOVERS_STANDARD])
        lines.append("SOURCES")
        lines.extend(SOURCES)
        return "\n".join(lines) + "\n"

    def meta(self):
        return {
            "cuisine": self.cuisine,
            "method": self.method,
            "courses": [self.course],
            "timing": self.timing(),
            "timingSource": "written",
        }


def R(title, **kwargs):
    return Recipe(title, **kwargs)
