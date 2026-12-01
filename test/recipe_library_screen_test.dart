import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/recipe.dart';
import 'package:picnic/screens/recipe_library_screen.dart';

import 'fakes.dart';

Recipe ownedRecipe() => const Recipe(
  id: 'recipe-mine',
  title: 'My Tomato Soup',
  imageUrl: '',
  shortDescription: 'Slow-roasted tomatoes blended with basil.',
  cookTimeMinutes: 35,
  difficulty: 'easy',
  servings: 2,
  calories: 210,
  proteinG: 6,
  fatG: 9,
  ingredientsUsed: <String>['tomatoes', 'basil'],
  ingredientsMissing: <String>[],
  steps: <String>['Roast the tomatoes.', 'Blend and serve.'],
  isMine: true,
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });

  Future<FakeApi> pumpLibrary(
    WidgetTester tester, {
    List<Recipe>? recipes,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeApi api = FakeApi();
    api.recipes = recipes ?? <Recipe>[ownedRecipe(), sampleRecipe2()];
    await tester.pumpWidget(testApp(const RecipeLibraryScreen(), api: api));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('owned recipes can be deleted after confirming', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await pumpLibrary(tester);

    expect(find.text('My Tomato Soup'), findsOneWidget);
    expect(find.byTooltip('Recipe options'), findsOneWidget);

    // Cancelling the dialog keeps the recipe.
    await tester.tap(find.byTooltip('Recipe options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete recipe'));
    await tester.pumpAndSettle();
    expect(find.text('Delete recipe?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.deleteRecipeCalls, 0);
    expect(find.text('My Tomato Soup'), findsOneWidget);

    // Confirming removes it locally and through the API.
    await tester.tap(find.byTooltip('Recipe options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(api.deleteRecipeCalls, 1);
    expect(find.text('My Tomato Soup'), findsNothing);
    expect(find.text('"My Tomato Soup" deleted.'), findsOneWidget);

    // Let the snack bar's auto-dismiss timer finish before the test ends.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('recipes owned by other people have no delete menu', (
    WidgetTester tester,
  ) async {
    await pumpLibrary(tester, recipes: <Recipe>[sampleRecipe2()]);

    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.byTooltip('Recipe options'), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
  });
}
