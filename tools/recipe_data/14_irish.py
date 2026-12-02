from recipe_lib import R

RECIPES = [
R("Colcannon", course="misc", cuisine="Irish", method="Stovetop", serves="6", total="About 35 minutes", diff="Beginner", protein="veg",
  intro="Creamy Irish mashed potatoes with buttery cabbage and green onions.",
  ing=["2 1/2 pounds russet potatoes, peeled and cut into chunks", "4 tablespoons butter, divided", "3 cups thinly sliced green cabbage", "4 green onions, sliced", "3/4 cup (three quarters of a cup) warm milk", "1 1/2 teaspoons salt"],
  steps=["Cover the potatoes with cold salted water in a pot. Bring to a boil and cook 15 minutes, until a fork slides in easily. Drain.", "Melt 2 tablespoons butter in a skillet over medium heat. Add the cabbage and cook 6 minutes, stirring, until soft. Add the green onions for 1 minute.", "Mash the potatoes with the milk, the rest of the butter, and the salt.", "Fold in the cabbage."],
  stages=[("Boil the potatoes", 15, "cook"), ("Soften the cabbage", 6, "stir"), ("Add the green onions", 1, "stir")],
  feel="Drain potatoes by setting a colander in the sink and pouring slowly away from you.",
  done="Smooth potatoes with soft cabbage throughout.",
  look="Creamy white mash with green flecks.",
  tip="Make a well in each serving and add a pat of butter, the Irish way."),
]
