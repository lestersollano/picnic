import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/fridge_snap_screen.dart';
import 'package:picnic/screens/home_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

void main() {
  Widget buildHome() =>
      MaterialApp(theme: buildAppTheme(), home: const HomeScreen());

  testWidgets(
    'home shows the snap button and the island floats at the bottom',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildHome());

      expect(find.text('Snap your fridge'), findsOneWidget);
      expect(find.byIcon(LucideIcons.house), findsOneWidget);

      // The island is anchored to the bottom and inset from the screen edges.
      final Size screen =
          tester.view.physicalSize / tester.view.devicePixelRatio;
      final Rect navRect = tester.getRect(find.byType(IslandNavBar));
      expect(navRect.center.dx, moreOrLessEquals(screen.width / 2));
      expect(navRect.bottom, lessThan(screen.height));
      expect(navRect.bottom, greaterThan(screen.height - 40));
      expect(navRect.width, lessThan(screen.width - 40));
    },
  );

  testWidgets('icons are muted until selected, then use the accent color', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildHome());

    expect(tester.widget<Icon>(find.byIcon(LucideIcons.house)).color, kAccent);
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.book_open)).color,
      kMuted,
    );

    await tester.tap(find.byIcon(LucideIcons.book_open));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.book_open)).color,
      kAccent,
    );
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.house)).color, kMuted);
  });

  testWidgets('snap button opens the fridge snap page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildHome());

    await tester.tap(find.text('Snap your fridge'));
    await tester.pumpAndSettle();

    expect(find.byType(FridgeSnapScreen), findsOneWidget);
    expect(find.text('Take a snap of your fridge'), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrow_left), findsOneWidget);
  });

  testWidgets('island fits on a narrow phone', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHome());

    expect(tester.takeException(), isNull);
    expect(find.byType(Tooltip), findsNWidgets(4));
  });
}
