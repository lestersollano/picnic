import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/models/fridge_state.dart';
import 'package:picnic/screens/pantry_screen.dart';
import 'package:picnic/screens/fridge_snap_screen.dart';
import 'package:picnic/theme/app_theme.dart';

import 'fakes.dart';

void main() {
  Future<void> pumpFridge(WidgetTester tester, FakeApi api) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(const PantryScreen(), api: api));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the current photos, items and update button', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi()
      ..pantry = <FoodItem>[FoodItem(name: 'eggs'), FoodItem(name: 'tomatoes')]
      ..fridgePhotos = <FridgePhoto>[
        const FridgePhoto(id: 'photo-1', imageUrl: ''),
      ];

    await pumpFridge(tester, api);

    expect(find.text('Current photos'), findsOneWidget);
    expect(find.text('Current items'), findsOneWidget);
    expect(find.text('eggs'), findsOneWidget);
    expect(find.text('tomatoes'), findsOneWidget);
    expect(find.text('Update fridge'), findsOneWidget);
    expect(find.text('No fridge photos yet'), findsNothing);
  });

  testWidgets('empty fridge explains how to fill it', (
    WidgetTester tester,
  ) async {
    await pumpFridge(tester, FakeApi());

    expect(find.text('No fridge photos yet'), findsOneWidget);
    expect(find.textContaining('No items saved yet'), findsOneWidget);
    expect(find.text('Update fridge'), findsOneWidget);
  });

  testWidgets('update fridge opens the photo picker', (
    WidgetTester tester,
  ) async {
    await pumpFridge(tester, FakeApi());

    await tester.tap(find.text('Update fridge'));
    await tester.pumpAndSettle();

    expect(find.byType(FridgeSnapScreen), findsOneWidget);
    expect(find.textContaining('Take a snap of'), findsOneWidget);
  });

  testWidgets('fridge nav item is selected on this page', (
    WidgetTester tester,
  ) async {
    await pumpFridge(tester, FakeApi());

    final Icon fridgeIcon = tester.widget<Icon>(
      find.byIcon(LucideIcons.refrigerator),
    );
    expect(fridgeIcon.color, kAccent);
  });
}
