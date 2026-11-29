import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/screens/loading/recipes_loading_screen.dart';
import 'package:picnic/screens/review_items_screen.dart';
import 'package:picnic/services/fridge_service.dart';
import 'package:picnic/theme/app_theme.dart';

void main() {
  Widget buildReview({List<FoodItem>? items}) => MaterialApp(
    theme: buildAppTheme(),
    home: ReviewItemsScreen(items: items ?? <FoodItem>[FoodItem(name: 'Milk')]),
  );

  testWidgets('item names are edited directly in the card', (tester) async {
    await tester.pumpWidget(buildReview());

    await tester.enterText(find.byType(TextField), 'Oat milk');
    await tester.pump();

    expect(find.text('Oat milk'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Rename item'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('name fields are borderless and unfilled', (tester) async {
    await tester.pumpWidget(buildReview());

    final InputDecoration decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;
    expect(decoration.filled, isFalse);
    expect(decoration.border, InputBorder.none);
    expect(decoration.enabledBorder, InputBorder.none);
    expect(decoration.focusedBorder, InputBorder.none);
    expect(decoration.disabledBorder, InputBorder.none);
  });

  testWidgets('tapping an item no longer opens a rename dialog', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing shows save and cancel instead of remove', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    await tester.enterText(find.byType(TextField), 'Oat milk');
    await tester.pump();

    expect(find.byTooltip('Save'), findsOneWidget);
    expect(find.byTooltip('Cancel'), findsOneWidget);
    expect(find.byTooltip('Remove'), findsNothing);
    expect(find.byTooltip('Undo edit'), findsNothing);
    expect(find.byIcon(LucideIcons.trash), findsNothing);
  });

  testWidgets('editing keeps save and cancel on the name row', (tester) async {
    await tester.pumpWidget(buildReview());

    await tester.enterText(find.byType(TextField), 'Oat milk');
    await tester.pump();

    final double nameCenterY = tester.getCenter(find.byType(TextField)).dy;
    expect(
      tester.getCenter(find.byTooltip('Save')).dy,
      closeTo(nameCenterY, 2),
    );
    expect(
      tester.getCenter(find.byTooltip('Cancel')).dy,
      closeTo(nameCenterY, 2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('save commits the name, unfocuses, and offers undo', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    await tester.enterText(find.byType(TextField), 'Oat milk');
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Oat milk'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byTooltip('Save'), findsNothing);
    expect(find.byTooltip('Remove'), findsNothing);
    expect(find.byIcon(LucideIcons.trash), findsNothing);
    expect(find.byTooltip('Undo edit'), findsOneWidget);

    await tester.tap(find.byTooltip('Undo edit'));
    await tester.pumpAndSettle();

    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Oat milk'), findsNothing);
    expect(find.byTooltip('Undo edit'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel restores the name and adds no undo', (tester) async {
    await tester.pumpWidget(buildReview());

    await tester.enterText(find.byType(TextField), 'Oat milk');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Oat milk'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byTooltip('Undo edit'), findsNothing);
    expect(find.byTooltip('Remove'), findsNothing);
    expect(find.byIcon(LucideIcons.trash), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving without letters restores the original name', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    for (final String invalid in <String>['', '   ', '123']) {
      await tester.enterText(find.byType(TextField), invalid);
      await tester.pump();
      await tester.tap(find.byTooltip('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Milk'), findsOneWidget, reason: 'input "$invalid"');
      expect(find.byTooltip('Undo edit'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('focusing another item commits the one being edited', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildReview(
        items: <FoodItem>[
          FoodItem(name: 'Milk'),
          FoodItem(name: 'Eggs'),
        ],
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'Oat milk');
    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();

    expect(find.text('Oat milk'), findsOneWidget);
    expect(find.byTooltip('Undo edit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Add item appends an editable card below the list', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(2));
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller?.text,
      isEmpty,
    );

    await tester.enterText(find.byType(TextField).last, 'Eggs');
    await tester.pump();

    expect(find.text('Eggs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('item cards flow in centered wrapping rows', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      buildReview(
        items: <FoodItem>[
          for (final String name in <String>[
            'Whole wheat bread',
            'Chicken breast',
            'Greek yogurt',
            'Peanut butter',
            'Olive oil',
          ])
            FoodItem(name: name),
        ],
      ),
    );

    final Wrap wrap = tester.widget<Wrap>(find.byType(Wrap));
    expect(wrap.alignment, WrapAlignment.center);

    // These names are wide enough that the last card starts a new row.
    final double firstRowY = tester.getTopLeft(find.byType(TextField).first).dy;
    final double secondRowY = tester.getTopLeft(find.byType(TextField).last).dy;
    expect(secondRowY, greaterThan(firstRowY));
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards take their width from the item name', (tester) async {
    await tester.pumpWidget(
      buildReview(
        items: <FoodItem>[
          FoodItem(name: 'Milk'),
          FoodItem(name: 'Whole wheat bread'),
        ],
      ),
    );

    final double shortWidth = tester
        .getSize(find.byType(TextField).first)
        .width;
    final double longWidth = tester.getSize(find.byType(TextField).last).width;
    expect(longWidth, greaterThan(shortWidth));

    // Typing makes the card follow the live text length too.
    await tester.enterText(find.byType(TextField).first, 'Milk and cookies');
    await tester.pump();
    expect(
      tester.getSize(find.byType(TextField).first).width,
      greaterThan(shortWidth),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the grid fits a narrow phone without overflowing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      buildReview(
        items: <FoodItem>[
          FoodItem(name: 'Peanut butter'),
          FoodItem(name: 'Milk'),
          FoodItem(name: 'Eggs'),
          FoodItem(name: 'Whole wheat bread'),
        ],
      ),
    );

    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byType(TextField).first,
      'Crunchy peanut butter',
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping right deselects a card and swiping again reselects it', (
    tester,
  ) async {
    await tester.pumpWidget(buildReview());

    expect(find.textContaining('1 of 1 selected'), findsOneWidget);
    expect(find.byTooltip('Remove'), findsNothing);
    expect(find.byIcon(LucideIcons.trash), findsNothing);

    await tester.dragFrom(
      tester.getCenter(find.byType(TextField)),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('0 of 1 selected'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.byTooltip('Remove'), findsNothing);

    await tester.dragFrom(
      tester.getCenter(find.byType(TextField)),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('1 of 1 selected'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Find recipes opens the recipes loading page', (tester) async {
    await tester.pumpWidget(buildReview());

    await tester.tap(find.text('Find recipes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(RecipesLoadingScreen), findsOneWidget);

    // Unmount before the fake request finishes, then let its timer run out so
    // the test ends cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(kFakeDelay + const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
