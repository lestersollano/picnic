class Recipe {
  const Recipe({
    this.id = '',
    this.imageUrl,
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
    this.isMine = false,
    this.likedByMe = false,
  });
  final String id;
  final String? imageUrl;
  final String title, shortDescription, difficulty;
  final int cookTimeMinutes, servings, calories, proteinG, fatG;
  final List<String> ingredientsUsed, ingredientsMissing, steps;

  /// True when the signed-in user owns this recipe.
  final bool isMine;

  /// True when the signed-in user liked a post that shares this recipe.
  final bool likedByMe;

  /// Builds the UI model from the API recipe shape. Suggestions provide
  /// ingredientsUsed/ingredientsMissing; a plain library recipe treats every
  /// ingredient as available and none as missing.
  factory Recipe.fromJson(
    Map<String, dynamic> json, {
    List<String>? usedOverride,
    List<String>? missingOverride,
  }) {
    final List<dynamic> rawIngredients =
        json['ingredients'] as List<dynamic>? ?? <dynamic>[];
    final List<String> ingredients = rawIngredients
        .map((dynamic e) => (e as Map<String, dynamic>)['name'] as String)
        .toList(growable: false);
    final List<dynamic> rawSteps =
        json['steps'] as List<dynamic>? ?? <dynamic>[];
    final List<String> steps =
        (rawSteps.toList()..sort((dynamic a, dynamic b) {
              final int left =
                  (a as Map<String, dynamic>)['sequence'] as int? ?? 0;
              final int right =
                  (b as Map<String, dynamic>)['sequence'] as int? ?? 0;
              return left.compareTo(right);
            }))
            .map(
              (dynamic e) =>
                  (e as Map<String, dynamic>)['instruction'] as String? ?? '',
            )
            .toList(growable: false);

    return Recipe(
      id: json['id'] as String? ?? '',
      imageUrl: (json['imageUrl'] as String?)?.trim().isEmpty ?? true
          ? null
          : json['imageUrl'] as String,
      title: json['title'] as String? ?? 'Untitled recipe',
      shortDescription: json['description'] as String? ?? '',
      cookTimeMinutes: json['estimatedTimeMinutes'] as int? ?? 0,
      difficulty: json['difficulty'] as String? ?? 'easy',
      servings: json['serving'] as int? ?? 1,
      calories: json['kcal'] as int? ?? 0,
      proteinG: json['proteinGrams'] as int? ?? 0,
      fatG: json['fatGrams'] as int? ?? 0,
      ingredientsUsed: usedOverride ?? ingredients,
      ingredientsMissing: missingOverride ?? const <String>[],
      steps: steps,
      isMine: json['isMine'] as bool? ?? false,
      likedByMe: json['likedByMe'] as bool? ?? false,
    );
  }
}

class RecipeSource {
  const RecipeSource({required this.title, required this.url});
  final String title, url;

  factory RecipeSource.fromJson(Map<String, dynamic> json) {
    return RecipeSource(
      title: json['title'] as String? ?? '',
      url: json['url'] as String? ?? '',
    );
  }
}

class RecipeResult {
  const RecipeResult({
    required this.canMakeNow,
    required this.needToBuy,
    this.existingRecipes = const <Recipe>[],
    this.sources = const <RecipeSource>[],
    this.aiGenerated = false,
    this.webSearchUsed = false,
    this.warning,
  });
  final List<Recipe> canMakeNow, needToBuy, existingRecipes;
  final List<RecipeSource> sources;
  final bool aiGenerated, webSearchUsed;
  final String? warning;

  factory RecipeResult.fromSuggestionJson(Map<String, dynamic> json) {
    List<Recipe> parse(String key) {
      final List<dynamic> raw = json[key] as List<dynamic>? ?? <dynamic>[];
      return raw
          .map(
            (dynamic e) => Recipe.fromJson(
              e as Map<String, dynamic>,
              usedOverride: _stringList(e['ingredientsUsed']),
              missingOverride: _stringList(e['ingredientsMissing']),
            ),
          )
          .toList(growable: false);
    }

    List<Recipe> parseExisting(String key) {
      final List<dynamic> raw = json[key] as List<dynamic>? ?? <dynamic>[];
      return raw
          .map((dynamic e) => Recipe.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    }

    final List<dynamic> rawSources =
        json['sources'] as List<dynamic>? ?? <dynamic>[];
    final String? warning = (json['warning'] as String?)?.trim();

    return RecipeResult(
      canMakeNow: parse(
        json.containsKey('generatedReadyToMake')
            ? 'generatedReadyToMake'
            : 'readyToMake',
      ),
      needToBuy: parse(
        json.containsKey('generatedNeedToBuy')
            ? 'generatedNeedToBuy'
            : 'needToBuy',
      ),
      existingRecipes: parseExisting('existingRecipes'),
      sources: rawSources
          .map((dynamic e) => RecipeSource.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      aiGenerated: json['aiGenerated'] as bool? ?? false,
      webSearchUsed: json['webSearchUsed'] as bool? ?? false,
      warning: warning == null || warning.isEmpty ? null : warning,
    );
  }
}

List<String> _stringList(dynamic value) {
  if (value is! List<dynamic>) return const <String>[];
  return value.map((dynamic e) => e.toString()).toList(growable: false);
}
