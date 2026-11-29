import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/screens/loading/recipes_loading_screen.dart';
import 'package:picnic/services/fridge_service.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/app_background.dart';
import 'package:picnic/widgets/food_placeholder.dart';
import 'package:picnic/widgets/recipe_card.dart';

void main() {
  Widget buildRecipes() => MaterialApp(
    theme: buildAppTheme(),
    home: RecipesLoadingScreen(
      items: <FoodItem>[
        FoodItem(name: 'Milk'),
        FoodItem(name: 'Eggs'),
      ],
    ),
  );

  testWidgets('loading state is the video view, not a recipe card', (
    tester,
  ) async {
    await tester.pumpWidget(buildRecipes());
    await tester.pump();

    expect(find.text('Building your recipes'), findsOneWidget);
    // The waiting visual is the full-bleed clip, the same treatment as the
    // fridge scan page.
    expect(
      find.byKey(const Key('recipes-loading-video')),
      findsOneWidget,
    );
    expect(find.byType(RecipeCard), findsNothing);
    expect(find.byType(FoodPlaceholder), findsNothing);
    // Loading pages use the soft-white canvas, not the app's background art.
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      kLoadingBg,
    );
    expect(find.byType(AppBackground), findsNothing);
    expect(tester.takeException(), isNull);

    // Unmount before the fake request finishes, then let its timer run out so
    // the test ends cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(kFakeDelay + const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
