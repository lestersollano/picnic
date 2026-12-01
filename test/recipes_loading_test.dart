import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/screens/loading/recipes_loading_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/app_background.dart';
import 'package:picnic/widgets/food_placeholder.dart';
import 'package:picnic/widgets/recipe_card.dart';

import 'fakes.dart';

void main() {
  testWidgets('loading state is the video view, not a recipe card', (
    tester,
  ) async {
    final FakeApi api = FakeApi();
    await tester.pumpWidget(
      testApp(
        RecipesLoadingScreen(
          items: <FoodItem>[
            FoodItem(name: 'Milk'),
            FoodItem(name: 'Eggs'),
          ],
        ),
        api: api,
      ),
    );
    await tester.pump();

    expect(find.text('Building your recipes'), findsOneWidget);
    expect(find.byKey(const Key('recipes-loading-video')), findsOneWidget);
    expect(find.byType(RecipeCard), findsNothing);
    expect(find.byType(FoodPlaceholder), findsNothing);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      kLoadingBg,
    );
    expect(find.byType(AppBackground), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(api.suggestDelay + const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
