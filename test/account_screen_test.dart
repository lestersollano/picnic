import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/screens/account_screen.dart';
import 'package:picnic/screens/recipes_screen.dart';
import 'package:picnic/theme/app_theme.dart';
import 'package:picnic/widgets/island_nav_bar.dart';

void main() {
  // Widget tests default to the square Ahem font, which is much wider than
  // Nunito and makes the fixed-width recipe card chips overflow. Loading the
  // real font keeps the pushed recipe library laid out like the app.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });

  Widget buildAccount() =>
      MaterialApp(theme: buildAppTheme(), home: const AccountScreen());

  /// The account page is taller than the test viewport; scroll [finder] into
  /// the middle of the screen, clear of the floating nav bar.
  Future<void> bringIntoView(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('account shows the profile, kitchen stats and preferences', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.text('@maya_cooks'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Dietary preferences'), findsOneWidget);
    expect(find.text('Vegetarian'), findsOneWidget);
    expect(find.text('Measurement units'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);

    // The Profile tab is the selected one and uses the accent color.
    final IslandNavBar nav = tester.widget<IslandNavBar>(
      find.byType(IslandNavBar),
    );
    expect(nav.currentIndex, 3);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.user)).color, kAccent);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.house)).color, kMuted);
  });

  testWidgets('notifications switch flips the local preference', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await bringIntoView(tester, find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('dietary preferences can be changed from the sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    await bringIntoView(tester, find.text('Dietary preferences'));
    await tester.tap(find.text('Dietary preferences'));
    await tester.pumpAndSettle();

    expect(find.text('Vegan'), findsOneWidget);
    await tester.tap(find.text('Vegan'));
    await tester.pumpAndSettle();

    expect(find.text('Vegan'), findsOneWidget);
    expect(find.text('Vegetarian'), findsNothing);
  });

  testWidgets('edit profile updates the name, handle and monogram', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Maya Chen');
    await tester.enterText(find.byType(TextFormField).last, 'maya.chen');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Maya Chen'), findsOneWidget);
    expect(find.text('@maya.chen'), findsOneWidget);
    expect(find.text('MC'), findsOneWidget);
  });

  testWidgets('recipes tab opens the recipe library', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.book_open));
    await tester.pumpAndSettle();

    expect(find.byType(RecipesScreen), findsOneWidget);
    expect(find.text('Your recipes'), findsOneWidget);
  });

  testWidgets('account page fits a narrow phone', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildAccount());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.byType(IslandNavBar), findsOneWidget);
  });
}
