import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/feed_post.dart';
import 'package:picnic/screens/account_screen.dart';
import 'package:picnic/screens/create_post_screen.dart';
import 'package:picnic/screens/pantry_screen.dart';
import 'package:picnic/screens/fridge_snap_screen.dart';
import 'package:picnic/screens/home_screen.dart';
import 'package:picnic/screens/recipe_detail_screen.dart';
import 'package:picnic/screens/recipe_library_screen.dart';
import 'package:picnic/services/auth_controller.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

import 'fakes.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester,
    FakeApi api, {
    AuthController? auth,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(const HomeScreen(), api: api, auth: auth));
    await tester.pumpAndSettle();
  }

  testWidgets('home loads the API feed and floats the island at the bottom', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, FakeApi());

    expect(find.text('maya_cooks'), findsOneWidget);
    expect(find.byIcon(LucideIcons.chef_hat), findsWidgets);
    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
    expect(find.byTooltip('Snap your fridge'), findsOneWidget);
    expect(find.byIcon(LucideIcons.house), findsOneWidget);

    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Rect navRect = tester.getRect(find.byType(IslandNavBar));
    expect(navRect.center.dx, moreOrLessEquals(screen.width / 2));
    expect(navRect.bottom, lessThan(screen.height));
    expect(navRect.bottom, greaterThan(screen.height - 40));
    expect(navRect.width, greaterThan(screen.width * 0.85));
    expect(navRect.width, lessThan(screen.width - 40));
  });

  testWidgets('recipe tab opens the API-backed recipe library', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, FakeApi());

    expect(tester.widget<Icon>(find.byIcon(LucideIcons.house)).color, kAccent);
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.book_open)).color,
      kMuted,
    );

    await tester.tap(find.byIcon(LucideIcons.book_open));
    await tester.pumpAndSettle();

    expect(find.byType(RecipeLibraryScreen), findsOneWidget);
    expect(find.text('Recipe library'), findsOneWidget);
  });

  testWidgets('tapping a post recipe opens that recipe page', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    await pumpHome(tester, api);

    await tester.tap(find.text('Lemon Garlic Chicken'));
    await tester.pumpAndSettle();

    expect(find.byType(RecipeDetailScreen), findsOneWidget);
    expect(
      find.text('Golden pan-seared chicken finished with lemon and garlic.'),
      findsOneWidget,
    );
    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Sear the chicken.'), findsOneWidget);
  });

  testWidgets('fridge nav opens the current fridge page', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, FakeApi());

    await tester.tap(find.byIcon(LucideIcons.refrigerator));
    await tester.pumpAndSettle();

    expect(find.byType(PantryScreen), findsOneWidget);
    expect(find.text('Current items'), findsOneWidget);
  });

  testWidgets('snap shortcut opens the fridge snap page', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, FakeApi());

    await tester.tap(find.byIcon(LucideIcons.camera));
    await tester.pumpAndSettle();

    expect(find.byType(FridgeSnapScreen), findsOneWidget);
    expect(find.textContaining('Take a snap of'), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrow_left), findsOneWidget);
  });

  testWidgets('multi-image posts page through their photos', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, FakeApi());

    expect(find.text('1/2'), findsOneWidget);
    await tester.drag(find.byType(PageView).first, const Offset(-420, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
  });

  testWidgets('liking a post writes through to the API', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    await pumpHome(tester, api);

    await tester.tap(find.byIcon(LucideIcons.heart).first);
    await tester.pumpAndSettle();

    expect(api.likeCalls, 1);
    expect(api.posts.first.likedByMe, isTrue);
    expect(find.text('129'), findsOneWidget);
  });

  testWidgets('plus opens the post composer', (WidgetTester tester) async {
    await pumpHome(tester, FakeApi());

    await tester.tap(find.byTooltip('Create a post'));
    await tester.pumpAndSettle();

    expect(find.byType(CreatePostScreen), findsOneWidget);
    expect(find.text('Share a dish'), findsOneWidget);
  });

  testWidgets('island fits on a narrow phone', (WidgetTester tester) async {
    await pumpHome(tester, FakeApi());
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(LucideIcons.house), findsOneWidget);
    expect(find.byIcon(LucideIcons.refrigerator), findsOneWidget);
    expect(find.byIcon(LucideIcons.book_open), findsOneWidget);
    expect(find.byIcon(LucideIcons.user), findsOneWidget);
  });

  testWidgets('a post removed by an admin is labelled and cannot be liked', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    api.posts = <FeedPost>[api.posts.last.copyWith(isRemovedByAdmin: true)];
    await pumpHome(tester, api);

    expect(find.text('Removed by admin'), findsOneWidget);
    expect(
      find.text('This post is hidden from the public feed.'),
      findsOneWidget,
    );
    expect(find.byIcon(LucideIcons.heart), findsNothing);
  });

  testWidgets('user icon opens the account page and back returns home', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    final auth = await signedInAuth(api);
    await pumpHome(tester, api, auth: auth);

    await tester.tap(find.byIcon(LucideIcons.user));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.arrow_left));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsNothing);
    expect(find.text('maya_cooks'), findsOneWidget);
  });
}
