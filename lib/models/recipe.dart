class Recipe {
  const Recipe({
    required this.title,
    required this.shortDescription,
    required this.cookTimeMinutes,
    required this.difficulty,
    required this.servings,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.ingredientsUsed,
    required this.ingredientsMissing,
    required this.steps,
  });
  final String title, shortDescription, difficulty;
  final int cookTimeMinutes, servings, calories, proteinG, fatG;
  final List<String> ingredientsUsed, ingredientsMissing, steps;
}

class RecipeResult {
  const RecipeResult({required this.canMakeNow, required this.needToBuy});
  final List<Recipe> canMakeNow, needToBuy;
}
