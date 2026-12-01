import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/app_nav_items.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

Widget _host({required ValueChanged<int> onSelected, int currentIndex = 0}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 320,
          child: IslandNavBar(
            items: kAppNavItems,
            currentIndex: currentIndex,
            onSelected: onSelected,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('nav items dip immediately on press and spring back on release', (
    WidgetTester tester,
  ) async {
    int? selected;
    await tester.pumpWidget(_host(onSelected: (int i) => selected = i));

    final Finder scales = find.byType(AnimatedScale);
    expect(scales, findsNWidgets(kAppNavItems.length));
    expect(tester.widget<AnimatedScale>(scales.at(1)).scale, 1.0);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Fridge')),
    );
    await tester.pump(const Duration(milliseconds: 20));

    expect(tester.widget<AnimatedScale>(scales.at(1)).scale, 0.9);
    expect(tester.widget<AnimatedScale>(scales.at(0)).scale, 1.0);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedScale>(scales.at(1)).scale, 1.0);
    expect(selected, 1);
  });

  testWidgets('selection shows a tinted pill and accent icon', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(onSelected: (_) {}, currentIndex: 1));

    final List<AnimatedContainer> pills = tester
        .widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byType(IslandNavBar),
            matching: find.byType(AnimatedContainer),
          ),
        )
        .toList();
    expect(pills, hasLength(kAppNavItems.length));
    expect((pills[0].decoration! as BoxDecoration).color, Colors.transparent);
    expect((pills[1].decoration! as BoxDecoration).color, kAccentWash);

    Icon iconFor(String label) {
      return tester.widget<Icon>(
        find.descendant(of: find.byTooltip(label), matching: find.byType(Icon)),
      );
    }

    expect(iconFor('Home').color, kMuted);
    expect(iconFor('Fridge').color, kAccent);
  });
}
