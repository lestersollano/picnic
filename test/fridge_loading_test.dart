import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/loading/fridge_scan_loading_screen.dart';
import 'package:picnic/screens/review_items_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/app_background.dart';

import 'fakes.dart';

void main() {
  testWidgets('fridge detection has its own loading page', (tester) async {
    final FakeApi api = FakeApi();
    await tester.pumpWidget(
      testApp(
        FridgeScanLoadingScreen(photos: <Uint8List>[Uint8List(0)]),
        api: api,
      ),
    );
    await tester.pump();

    expect(find.textContaining('Looking at your fridge'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final Finder video = find.byKey(const Key('fridge-loading-video'));
    expect(video, findsOneWidget);
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getSize(video).width, moreOrLessEquals(screen.width));
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      kLoadingBg,
    );
    expect(find.byType(AppBackground), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(api.scanDelay + const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fridge loading page hands off to the review page', (
    tester,
  ) async {
    final FakeApi api = FakeApi();
    await tester.pumpWidget(
      testApp(
        FridgeScanLoadingScreen(photos: <Uint8List>[Uint8List(0)]),
        api: api,
      ),
    );
    await tester.pump();
    await tester.pump(api.scanDelay + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byType(FridgeScanLoadingScreen), findsNothing);
    expect(find.byType(ReviewItemsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
