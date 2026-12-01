import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/recipe.dart';
import 'package:picnic/screens/recipes_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/recipe_card.dart';

import 'fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });
  testWidgets('results show AI recipes without the existing recipes section', (
    WidgetTester tester,
  ) async {
    final Recipe generated = Recipe(
      id: 'generated-1',
      title: 'AI Spinach Frittata',
      imageUrl: '',
      shortDescription: 'A fresh AI recipe.',
      cookTimeMinutes: 20,
      difficulty: 'easy',
      servings: 2,
      calories: 380,
      proteinG: 24,
      fatG: 18,
      ingredientsUsed: const <String>['eggs', 'spinach'],
      ingredientsMissing: const <String>[],
      steps: const <String>['Cook it.'],
    );
    final Recipe existing = Recipe(
      id: 'existing-1',
      title: 'Existing Omelette',
      imageUrl: '',
      shortDescription: 'Already in the library.',
      cookTimeMinutes: 10,
      difficulty: 'easy',
      servings: 1,
      calories: 300,
      proteinG: 20,
      fatG: 14,
      ingredientsUsed: const <String>['eggs'],
      ingredientsMissing: const <String>[],
      steps: const <String>['Fold it.'],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: RecipesScreen(
          result: RecipeResult(
            canMakeNow: <Recipe>[generated],
            needToBuy: const <Recipe>[],
            existingRecipes: <Recipe>[existing],
            sources: const <RecipeSource>[
              RecipeSource(title: 'Kitchen', url: 'https://example.com'),
              RecipeSource(title: 'Cooking', url: 'https://example.org'),
            ],
            aiGenerated: true,
            webSearchUsed: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Spinach Frittata'), findsOneWidget);
    expect(find.text('Existing recipes'), findsNothing);
    expect(find.text('Existing Omelette'), findsNothing);
    expect(
      find.text('Fresh from Picnic AI · researched 2 web sources'),
      findsOneWidget,
    );
    expect(find.text('Ready to make'), findsOneWidget);
    expect(find.text('Missing a few ingredients'), findsOneWidget);
  });

  testWidgets('long recipe titles wrap instead of being truncated', (
    WidgetTester tester,
  ) async {
    const String longTitle =
        'Slow-Roasted Tomato and Ricotta Galette with Charred Spring Onions';
    final Recipe recipe = Recipe(
      id: 'long-title-1',
      title: longTitle,
      imageUrl: '',
      shortDescription: 'A long name that used to be cut off.',
      cookTimeMinutes: 45,
      difficulty: 'medium',
      servings: 4,
      calories: 520,
      proteinG: 18,
      fatG: 26,
      ingredientsUsed: const <String>['tomatoes'],
      ingredientsMissing: const <String>[],
      steps: const <String>['Bake it.'],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: RecipesScreen(
          result: RecipeResult(
            canMakeNow: <Recipe>[recipe],
            needToBuy: const <Recipe>[],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Text title = tester.widget<Text>(find.text(longTitle));
    expect(title.maxLines, isNull);
    expect(title.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.getSize(find.text(longTitle)).height, greaterThan(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI warning is shown without an existing recipes section', (
    WidgetTester tester,
  ) async {
    final Recipe existing = Recipe(
      id: 'existing-2',
      title: 'Existing Soup',
      imageUrl: '',
      shortDescription: 'Already in the library.',
      cookTimeMinutes: 20,
      difficulty: 'easy',
      servings: 2,
      calories: 220,
      proteinG: 6,
      fatG: 8,
      ingredientsUsed: const <String>['tomatoes'],
      ingredientsMissing: const <String>[],
      steps: const <String>['Simmer.'],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: RecipesScreen(
          result: RecipeResult(
            canMakeNow: const <Recipe>[],
            needToBuy: const <Recipe>[],
            existingRecipes: <Recipe>[existing],
            warning: 'Picnic AI is taking a break. Here are recipes that already exist.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Picnic AI is taking a break. Here are recipes that already exist.',
      ),
      findsOneWidget,
    );
    expect(find.text('Existing recipes'), findsNothing);
    expect(find.text('Existing Soup'), findsNothing);
  });

  testWidgets(
    'dragging left past the end of a strip generates another recipe',
    (WidgetTester tester) async {
      final FakeApi api = FakeApi();
      api.suggestDelay = const Duration(seconds: 2);
      final List<Recipe> ready = <Recipe>[
        for (int i = 0; i < 3; i++)
          Recipe(
            id: 'ready-$i',
            title: 'Ready Recipe $i',
            imageUrl: '',
            shortDescription: 'A ready recipe.',
            cookTimeMinutes: 15,
            difficulty: 'easy',
            servings: 2,
            calories: 300,
            proteinG: 18,
            fatG: 10,
            ingredientsUsed: const <String>['eggs'],
            ingredientsMissing: const <String>[],
            steps: const <String>['Cook.'],
          ),
      ];
      await tester.pumpWidget(
        testApp(
          RecipesScreen(
            result: RecipeResult(
              canMakeNow: ready,
              needToBuy: const <Recipe>[],
              aiGenerated: true,
            ),
            pantry: const <String>['eggs'],
          ),
          api: api,
        ),
      );
      await tester.pumpAndSettle();

      final Finder strip = find.byKey(const Key('recipe-strip-ready'));
      expect(strip, findsOneWidget);

      // A short pull only reaches the end of the list and springs back.
      await tester.dragFrom(
        tester.getTopLeft(strip) + const Offset(120, 40),
        const Offset(-120, 0),
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(api.suggestMoreCalls, 0);

      // Pulling well past the trigger arms the action and generates on release.
      await tester.dragFrom(
        tester.getTopLeft(strip) + const Offset(120, 40),
        const Offset(-320, 0),
      );
      await tester.pump(const Duration(milliseconds: 800));

      expect(api.suggestMoreCalls, 1);
      final Finder generatingCard = find.byKey(
        const Key('recipe-generating-card'),
      );
      expect(generatingCard, findsOneWidget);
      // The video fills a card the same size as its neighbours instead of
      // making the row taller.
      expect(
        tester.getSize(generatingCard).height,
        closeTo(tester.getSize(find.byType(RecipeCard).first).height, 0.5),
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('Extra Ready Recipe'), findsOneWidget);
      expect(find.byKey(const Key('recipe-generating-card')), findsNothing);
    },
  );

  testWidgets('a failed extra recipe becomes a retry card in the same strip', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    api.suggestDelay = const Duration(milliseconds: 100);
    api.suggestMoreFailures = 1;
    final List<Recipe> ready = <Recipe>[
      for (int i = 0; i < 3; i++)
        Recipe(
          id: 'ready-$i',
          title: 'Ready Recipe $i',
          imageUrl: '',
          shortDescription: 'A ready recipe.',
          cookTimeMinutes: 15,
          difficulty: 'easy',
          servings: 2,
          calories: 300,
          proteinG: 18,
          fatG: 10,
          ingredientsUsed: const <String>['eggs'],
          ingredientsMissing: const <String>[],
          steps: const <String>['Cook.'],
        ),
    ];
    await tester.pumpWidget(
      testApp(
        RecipesScreen(
          result: RecipeResult(
            canMakeNow: ready,
            needToBuy: const <Recipe>[],
            aiGenerated: true,
          ),
          pantry: const <String>['eggs'],
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();

    final Finder strip = find.byKey(const Key('recipe-strip-ready'));
    await tester.dragFrom(
      tester.getTopLeft(strip) + const Offset(120, 40),
      const Offset(-320, 0),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(api.suggestMoreCalls, 1);
    expect(find.text('Couldn\u2019t write that one'), findsOneWidget);
    expect(
      find.text('Picnic AI could not write another recipe right now.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recipe-generating-card-retry')),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const Key('recipe-generating-card-retry')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('recipe-generating-card-retry')));
    await tester.pump();
    expect(api.suggestMoreCalls, 2);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Extra Ready Recipe'), findsOneWidget);
    expect(find.text('Couldn\u2019t write that one'), findsNothing);
    expect(find.byKey(const Key('recipe-generating-card')), findsNothing);
  });

  testWidgets(
    'an empty section offers a tap-to-write card instead of a dead end',
    (WidgetTester tester) async {
      final FakeApi api = FakeApi();
      api.suggestDelay = const Duration(milliseconds: 50);
      final Recipe ready = Recipe(
        id: 'ready-1',
        title: 'Ready Recipe',
        imageUrl: '',
        shortDescription: 'A ready recipe.',
        cookTimeMinutes: 15,
        difficulty: 'easy',
        servings: 2,
        calories: 300,
        proteinG: 18,
        fatG: 10,
        ingredientsUsed: const <String>['eggs'],
        ingredientsMissing: const <String>[],
        steps: const <String>['Cook.'],
      );
      await tester.pumpWidget(
        testApp(
          RecipesScreen(
            result: RecipeResult(
              canMakeNow: <Recipe>[ready],
              needToBuy: const <Recipe>[],
              aiGenerated: true,
            ),
            pantry: const <String>['eggs'],
          ),
          api: api,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No missing-ingredient ideas yet'), findsOneWidget);
      await tester.ensureVisible(find.text('No missing-ingredient ideas yet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No missing-ingredient ideas yet'));
      await tester.pumpAndSettle();

      expect(api.suggestMoreCalls, 1);
      expect(find.text('Extra Missing Recipe'), findsOneWidget);
    },
  );

  test('suggestion JSON keeps existing recipes and research metadata', () {
    final RecipeResult result = RecipeResult.fromSuggestionJson(
      <String, dynamic>{
        'generatedReadyToMake': <dynamic>[
          <String, dynamic>{
            'id': 'ai-1',
            'title': 'AI Dish',
            'description': 'Generated',
            'difficulty': 'easy',
            'serving': 2,
            'estimatedTimeMinutes': 15,
            'kcal': 300,
            'proteinGrams': 20,
            'fatGrams': 10,
            'ingredients': <dynamic>[
              <String, dynamic>{'id': 'i1', 'name': 'eggs'},
            ],
            'steps': <dynamic>[
              <String, dynamic>{
                'id': 's1',
                'sequence': 1,
                'instruction': 'Cook.',
              },
            ],
            'ingredientsUsed': <dynamic>['eggs'],
            'ingredientsMissing': <dynamic>[],
          },
        ],
        'generatedNeedToBuy': <dynamic>[],
        'existingRecipes': <dynamic>[
          <String, dynamic>{
            'id': 'existing-1',
            'title': 'Existing Dish',
            'description': 'Already here',
            'difficulty': 'easy',
            'serving': 1,
            'estimatedTimeMinutes': 10,
            'kcal': 200,
            'proteinGrams': 10,
            'fatGrams': 5,
            'ingredients': <dynamic>[],
            'steps': <dynamic>[],
          },
        ],
        'sources': <dynamic>[
          <String, dynamic>{'title': 'Source', 'url': 'https://example.com'},
        ],
        'aiGenerated': true,
        'webSearchUsed': true,
      },
    );

    expect(result.canMakeNow.single.title, 'AI Dish');
    expect(result.existingRecipes.single.title, 'Existing Dish');
    expect(result.sources.single.url, 'https://example.com');
    expect(result.aiGenerated, isTrue);
    expect(result.webSearchUsed, isTrue);
  });
}
