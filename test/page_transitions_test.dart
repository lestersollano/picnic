import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/main.dart';
import 'package:picnic/screens/fridge_snap_screen.dart';
import 'package:picnic/screens/home_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/theme/page_transitions.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

import 'fakes.dart';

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

/// The opacity actually painted for a widget, following render-tree ancestors.
///
/// [OverlayPortal] children sit below their host in the element tree but are
/// reparented into the route's [Overlay] for painting, so the element-tree
/// helper above would report fades that never reach the screen.
double _paintedOpacity(WidgetTester tester, Finder finder) {
  double opacity = 1;
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderAnimatedOpacity) {
      opacity *= node.opacity.value;
    }
    node = node.parent;
  }
  return opacity;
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
    final FakeApi api = FakeApi();
    final auth = await signedInAuth(api);
    await tester.pumpWidget(FridgeApp(api: api, auth: auth));
    await tester.pump();

    final ColoredBox backdrop = tester.widget<ColoredBox>(
      find.byKey(kPageTransitionBackdropKey),
    );
    expect(backdrop.color, kBg);
  });

  testWidgets('push fades out, shows the empty screen, then fades in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(testApp(const HomeScreen(), api: FakeApi()));
    await tester.pumpAndSettle();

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
    await tester.pumpWidget(testApp(const HomeScreen(), api: FakeApi()));
    await tester.pumpAndSettle();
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

  testWidgets('the island nav bar is immune to the page fade', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    final auth = await signedInAuth(api);
    await tester.pumpWidget(testApp(const HomeScreen(), api: api, auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.user));
    await tester.pump();
    await tester.pump(kPageTransitionDuration * 0.25);

    // The outgoing page is mid-fade...
    expect(
      _pageOpacity(tester, find.byType(HomeScreen)),
      inExclusiveRange(0.0, 1.0),
    );

    // ...but every island painted at that moment is still fully opaque.
    final Finder navBars = find.byType(IslandNavBar);
    expect(navBars, findsWidgets);
    for (int i = 0; i < navBars.evaluate().length; i++) {
      expect(_paintedOpacity(tester, navBars.at(i)), moreOrLessEquals(1.0));
    }

    await tester.pumpAndSettle();
    expect(
      tester.widget<IslandNavBar>(find.byType(IslandNavBar)).currentIndex,
      3,
    );
    expect(tester.takeException(), isNull);
  });
}
