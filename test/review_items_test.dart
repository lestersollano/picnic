import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/screens/review_items_screen.dart';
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
    expect(find.byTooltip('Remove'), findsOneWidget);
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
    expect(find.byTooltip('Remove'), findsOneWidget);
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

  testWidgets('removed items can be undone', (tester) async {
    await tester.pumpWidget(buildReview());

    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Undo'), findsOneWidget);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Remove'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
