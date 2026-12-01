import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/account_screen.dart';
import 'package:picnic/models/app_user.dart';
import 'package:picnic/models/post_report.dart';
import 'package:picnic/screens/recipe_library_screen.dart';
import 'package:picnic/screens/reports_screen.dart';
import 'package:picnic/screens/roles_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

import 'fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });

  Future<FakeApi> buildAccount(
    WidgetTester tester, {
    Size? size,
    bool admin = false,
    List<PostReport>? reports,
    String? avatarUrl,
  }) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }
    final FakeApi api = FakeApi();
    if (admin) api.currentUser = sampleAdmin;
    if (avatarUrl != null) {
      api.currentUser = AppUser(
        id: sampleUser.id,
        username: sampleUser.username,
        email: sampleUser.email,
        displayName: sampleUser.displayName,
        role: sampleUser.role,
        avatarUrl: avatarUrl,
      );
    }
    if (reports != null) api.postReports = reports;
    final auth = await signedInAuth(api);
    await tester.pumpWidget(
      testApp(const AccountScreen(), api: api, auth: auth),
    );
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('account shows only schema-backed profile data', (
    WidgetTester tester,
  ) async {
    await buildAccount(tester);

    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.text('@maya_cooks'), findsOneWidget);
    expect(find.text('maya@picnic.app'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Recipe library'), findsOneWidget);
    expect(find.text('Scan your fridge'), findsOneWidget);
    expect(find.text('Reports'), findsNothing);
    expect(find.text('Roles'), findsNothing);

    expect(find.text('Dietary preferences'), findsNothing);
    expect(find.text('Measurement units'), findsNothing);
    expect(find.text('Notifications'), findsNothing);
    expect(find.text('Saved recipes'), findsNothing);

    final IslandNavBar nav = tester.widget<IslandNavBar>(
      find.byType(IslandNavBar),
    );
    expect(nav.currentIndex, 3);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.user)).color, kAccent);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.house)).color, kMuted);
  });

  testWidgets('admins see a reports button with the pending count', (
    WidgetTester tester,
  ) async {
    await buildAccount(
      tester,
      admin: true,
      reports: <PostReport>[
        sampleReport(post: samplePost1()),
        sampleReport(id: 'report-2', reason: 'Spam', post: samplePost2()),
      ],
    );

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('2 pending reports awaiting review'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Picnic Admin')).dy,
      lessThan(tester.getTopLeft(find.text('Reports')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Reports')).dy,
      lessThan(tester.getTopLeft(find.text('Your Picnic')).dy),
    );

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();

    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.text('Needs review'), findsNWidgets(2));
  });

  testWidgets('admins see a roles button below reports', (
    WidgetTester tester,
  ) async {
    await buildAccount(tester, admin: true);

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Roles'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Reports')).dy,
      lessThan(tester.getTopLeft(find.text('Roles')).dy),
    );

    await tester.tap(find.text('Roles'));
    await tester.pumpAndSettle();

    expect(find.byType(RolesScreen), findsOneWidget);
    expect(find.text('Admins'), findsOneWidget);
    expect(find.text('Normal users'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
  });

  testWidgets('edit profile updates the name, handle and monogram', (
    WidgetTester tester,
  ) async {
    await buildAccount(tester);

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Maya Chen');
    await tester.enterText(find.byType(TextFormField).last, 'maya.chen');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Maya Chen'), findsOneWidget);
    expect(find.text('@maya.chen'), findsOneWidget);
    expect(find.text('MC'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsNothing);
  });

  testWidgets('edit profile can remove the current photo', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildAccount(
      tester,
      avatarUrl: 'https://example.com/avatar.jpg',
    );

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(find.text('Change photo'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Add photo'), findsOneWidget);

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(api.currentUser.avatarUrl, isNull);
    expect(find.text('MA'), findsWidgets);
  });

  testWidgets('account lists every post the account has published', (
    WidgetTester tester,
  ) async {
    await buildAccount(tester, size: const Size(800, 1400));

    expect(find.text('Your posts'), findsOneWidget);
    expect(find.text('maya_cooks'), findsOneWidget);
    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
    expect(find.text('Shakshuka'), findsNothing);
  });

  testWidgets('account posts can be liked and deleted from the page', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildAccount(tester, size: const Size(800, 1400));

    await tester.ensureVisible(find.byIcon(LucideIcons.heart).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.heart).first);
    await tester.pumpAndSettle();
    expect(api.likeCalls, 1);
    expect(api.posts.first.likedByMe, isTrue);

    await tester.ensureVisible(find.byTooltip('Post options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.text('Lemon Garlic Chicken'), findsNothing);
    expect(api.posts.any((post) => post.id == 'post-1'), isFalse);
  });

  testWidgets('recipe library action opens the API-backed library', (
    WidgetTester tester,
  ) async {
    await buildAccount(tester);

    await tester.tap(find.text('Recipe library'));
    await tester.pumpAndSettle();

    expect(find.byType(RecipeLibraryScreen), findsOneWidget);
    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
  });

  testWidgets('sign out clears the session', (WidgetTester tester) async {
    final FakeApi api = await buildAccount(tester);

    await tester.scrollUntilVisible(
      find.text('Sign out'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    expect(api.loggedOut, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('account page fits a narrow phone', (WidgetTester tester) async {
    await buildAccount(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);
    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.byType(IslandNavBar), findsOneWidget);
  });
}
