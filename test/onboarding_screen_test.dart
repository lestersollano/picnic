import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/onboarding_screen.dart';

import 'fakes.dart';

void main() {
  testWidgets('the welcome tour greets, explains, and finishes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    bool finished = false;
    await tester.pumpWidget(
      testApp(
        OnboardingScreen(firstName: 'Nina', onFinished: () => finished = true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Hi, Nina!'), findsOneWidget);
    expect(find.textContaining('no setup, no checklist'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('A peek inside\nyour fridge.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Recipes for\nright now.'), findsOneWidget);
    expect(find.textContaining('nothing here is required'), findsOneWidget);

    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
  });

  testWidgets('skip leaves immediately without walking the pages', (
    WidgetTester tester,
  ) async {
    bool finished = false;
    await tester.pumpWidget(
      testApp(OnboardingScreen(onFinished: () => finished = true)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    expect(finished, isTrue);
  });

  testWidgets('the tour fits a small phone without overflowing', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(testApp(const OnboardingScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Next'), findsOneWidget);
  });
}
