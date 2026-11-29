import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/main.dart';
import 'package:picnic/screens/fridge_snap_screen.dart';
import 'package:picnic/screens/home_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/theme/page_transitions.dart';

/// The visible opacity of a route, i.e. the product of the fades nested above
/// [page]. Fades *inside* the page (such as the background image load fade) are
/// descendants and deliberately excluded.
double _pageOpacity(WidgetTester tester, Finder page) {
  return tester
      .widgetList<FadeTransition>(
        find.ancestor(of: page, matching: find.byType(FadeTransition)),
      )
      .fold<double>(
        1,
        (double opacity, FadeTransition fade) => opacity * fade.opacity.value,
      );
}

void main() {
  test('every platform uses the fade-through transition', () {
    final PageTransitionsTheme transitions =
        buildAppTheme().pageTransitionsTheme;

    for (final TargetPlatform platform in TargetPlatform.values) {
      expect(
        transitions.builders[platform],
        isA<FadeThroughPageTransitionsBuilder>(),
        reason: '$platform should use the fade-through transition',
      );
    }
  });

  testWidgets('the empty frame is the app white canvas', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FridgeApp());
    await tester.pump();

    final ColoredBox backdrop = tester.widget<ColoredBox>(
      find.byKey(kPageTransitionBackdropKey),
    );
    expect(backdrop.color, kBg);
  });

  testWidgets('push fades out, shows the empty screen, then fades in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildAppTheme(), home: const HomeScreen()),
    );

    await tester.tap(find.byIcon(LucideIcons.camera));
    await tester.pump(); // The route animation starts at t = 0.

    // First quarter: home is fading out, the snap page has not appeared yet.
    await tester.pump(kPageTransitionDuration * 0.25);
    expect(
      _pageOpacity(tester, find.byType(HomeScreen)),
      inExclusiveRange(0.0, 1.0),
    );
    expect(_pageOpacity(tester, find.byType(FridgeSnapScreen)), 0.0);

    // Halfway: both routes are transparent, so only the empty screen shows.
    await tester.pump(kPageTransitionDuration * 0.25);
    expect(_pageOpacity(tester, find.byType(HomeScreen)), 0.0);
    expect(_pageOpacity(tester, find.byType(FridgeSnapScreen)), 0.0);

    // Last quarter: the snap page is fading in over the empty screen.
    await tester.pump(kPageTransitionDuration * 0.3);
    expect(_pageOpacity(tester, find.byType(HomeScreen)), 0.0);
    expect(
      _pageOpacity(tester, find.byType(FridgeSnapScreen)),
      inExclusiveRange(0.0, 1.0),
    );

    await tester.pumpAndSettle();
    expect(find.byType(FridgeSnapScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pop fades out, shows the empty screen, then fades back in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildAppTheme(), home: const HomeScreen()),
    );
    await tester.tap(find.byIcon(LucideIcons.camera));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pump();

    // First quarter: the snap page is fading out, home stays gone.
    await tester.pump(kPageTransitionDuration * 0.25);
    expect(
      _pageOpacity(tester, find.byType(FridgeSnapScreen)),
      inExclusiveRange(0.0, 1.0),
    );
    expect(_pageOpacity(tester, find.byType(HomeScreen)), 0.0);

    // Halfway: both routes are transparent, so only the empty screen shows.
    await tester.pump(kPageTransitionDuration * 0.25);
    expect(_pageOpacity(tester, find.byType(FridgeSnapScreen)), 0.0);
    expect(_pageOpacity(tester, find.byType(HomeScreen)), 0.0);

    // Last quarter: home is fading back in under the empty screen.
    await tester.pump(kPageTransitionDuration * 0.3);
    expect(_pageOpacity(tester, find.byType(FridgeSnapScreen)), 0.0);
    expect(
      _pageOpacity(tester, find.byType(HomeScreen)),
      inExclusiveRange(0.0, 1.0),
    );

    await tester.pumpAndSettle();
    expect(find.byType(FridgeSnapScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
