import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/loading/fridge_scan_loading_screen.dart';
import 'package:picnic/screens/review_items_screen.dart';
import 'package:picnic/services/fridge_service.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/app_background.dart';

void main() {
  testWidgets('fridge detection has its own loading page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const FridgeScanLoadingScreen(photos: <Uint8List>[]),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Looking at your fridge'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final Finder video = find.byKey(const Key('fridge-loading-video'));
    expect(video, findsOneWidget);
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getSize(video).width, moreOrLessEquals(screen.width));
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

  testWidgets('fridge loading page hands off to the review page', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const FridgeScanLoadingScreen(photos: <Uint8List>[]),
      ),
    );
    await tester.pump();
    await tester.pump(kFakeDelay + const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.byType(FridgeScanLoadingScreen), findsNothing);
    expect(find.byType(ReviewItemsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
