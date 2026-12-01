import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/feed_post.dart';
import 'package:picnic/models/post_report.dart';
import 'package:picnic/screens/reports_screen.dart';

import 'fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });

  Future<FakeApi> buildReports(
    WidgetTester tester, {
    List<PostReport> reports = const <PostReport>[],
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final FakeApi api = FakeApi()..postReports = List<PostReport>.of(reports);
    await tester.pumpWidget(testApp(const ReportsScreen(), api: api));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('one card per reported post, then a list of every report case', (
    WidgetTester tester,
  ) async {
    await buildReports(
      tester,
      reports: <PostReport>[
        sampleReport(post: samplePost2(), createdAt: DateTime(2026, 11, 30, 9)),
        sampleReport(
          id: 'report-2',
          post: samplePost2(),
          reason: 'Spam',
          createdAt: DateTime(2026, 11, 29, 14),
        ),
      ],
    );

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.textContaining('2 reports'), findsOneWidget);
    expect(find.text('View all 2'), findsOneWidget);
    expect(find.text('Harassment'), findsNothing);
    expect(find.text('Fridge clean-out fried rice.'), findsNothing);

    await tester.tap(find.text('Shakshuka'));
    await tester.pumpAndSettle();

    expect(find.text('Reports for this post'), findsOneWidget);
    expect(find.text('Fridge clean-out fried rice.'), findsOneWidget);
    expect(find.text('Nina Reyes'), findsNWidgets(2));
    expect(find.textContaining('Nov 30'), findsOneWidget);
    expect(find.textContaining('Nov 29'), findsOneWidget);
    expect(find.text('Harassment'), findsOneWidget);
    expect(find.text('Spam'), findsOneWidget);
  });

  testWidgets('different posts get separate cards', (
    WidgetTester tester,
  ) async {
    await buildReports(
      tester,
      reports: <PostReport>[
        sampleReport(post: samplePost1(), reason: 'Spam'),
        sampleReport(id: 'report-2', post: samplePost2(), reason: 'Harassment'),
      ],
    );

    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.text('View all 1'), findsNWidgets(2));
    expect(find.text('Needs review'), findsNWidgets(2));
  });

  testWidgets('keeping a post resolves every report on it', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildReports(
      tester,
      reports: <PostReport>[
        sampleReport(post: samplePost2()),
        sampleReport(
          id: 'report-2',
          post: samplePost2(),
          reason: 'Spam',
          createdAt: DateTime(2026, 11, 29, 14),
        ),
      ],
    );

    await tester.tap(find.text('Shakshuka'));
    await tester.pumpAndSettle();

    expect(find.text('Keep Post'), findsOneWidget);
    expect(find.text('Remove Post'), findsOneWidget);
    expect(find.text('Mark resolved'), findsNothing);

    await tester.tap(find.text('Keep Post'));
    await tester.pumpAndSettle();

    expect(
      api.postReports.every((PostReport report) => report.status == 'resolved'),
      isTrue,
    );
    expect(
      api.posts
          .firstWhere((FeedPost post) => post.id == 'post-2')
          .isRemovedByAdmin,
      isFalse,
    );
    expect(
      find.text('Post kept. Every report is now resolved.'),
      findsOneWidget,
    );
    expect(find.text('Reopen'), findsNWidgets(2));

    // Dismiss the sheet; the resolved post leaves the pending queue.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(
      find.text('No posts with pending reports. The feed is all clear.'),
      findsOneWidget,
    );
  });

  testWidgets('removing a post hides it and resolves its reports', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildReports(
      tester,
      reports: <PostReport>[sampleReport(post: samplePost2())],
    );

    await tester.tap(find.text('Shakshuka'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove Post'));
    await tester.pumpAndSettle();

    expect(api.postReports.single.status, 'resolved');
    expect(
      api.posts
          .firstWhere((FeedPost post) => post.id == 'post-2')
          .isRemovedByAdmin,
      isTrue,
    );
    expect(find.text('Removed by admin'), findsOneWidget);
    expect(
      find.text('Post removed. It is hidden from the public feed.'),
      findsOneWidget,
    );

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(
      find.text('No posts with pending reports. The feed is all clear.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Resolved'));
    await tester.pumpAndSettle();

    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.text('Removed by admin · @nina.picnic'), findsOneWidget);
  });

  testWidgets('resolved posts can be reopened from the resolved filter', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildReports(
      tester,
      reports: <PostReport>[
        sampleReport(post: samplePost2(), status: 'resolved'),
      ],
    );

    expect(
      find.text('No posts with pending reports. The feed is all clear.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Resolved'));
    await tester.pumpAndSettle();

    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.text('All reports reviewed'), findsOneWidget);

    await tester.tap(find.text('Shakshuka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reopen'));
    await tester.pumpAndSettle();

    expect(api.postReports.single.status, 'pending');
    expect(find.text('Report reopened.'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('No posts with resolved reports yet.'), findsOneWidget);
  });
}
