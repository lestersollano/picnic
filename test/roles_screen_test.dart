import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/models/app_user.dart';
import 'package:picnic/screens/roles_screen.dart';
import 'package:picnic/services/auth_controller.dart';

import 'fakes.dart';

const AppUser sampleSecondAdmin = AppUser(
  id: 'admin-2',
  username: 'nina_admin',
  email: 'nina@picnic.app',
  displayName: 'Nina Admin',
  role: 'admin',
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontLoader loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'));
    await loader.load();
  });

  Future<FakeApi> buildRoles(
    WidgetTester tester, {
    List<AppUser>? users,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final FakeApi api = FakeApi()..currentUser = sampleAdmin;
    if (users != null) api.adminUsers = List<AppUser>.of(users);
    final AuthController auth = await signedInAuth(api);
    await tester.pumpWidget(testApp(const RolesScreen(), api: api, auth: auth));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('admins are listed above normal users on the roles page', (
    WidgetTester tester,
  ) async {
    await buildRoles(
      tester,
      users: <AppUser>[sampleUser, sampleAdmin, sampleSecondAdmin],
    );

    expect(find.text('Roles'), findsOneWidget);
    expect(find.text('Admins'), findsOneWidget);
    expect(find.text('Normal users'), findsOneWidget);
    expect(find.text('Picnic Admin'), findsOneWidget);
    expect(find.text('Nina Admin'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Nina Admin')).dy,
      lessThan(tester.getTopLeft(find.text('Maya Alvarez')).dy),
    );
  });

  testWidgets('search filters admins and normal users', (
    WidgetTester tester,
  ) async {
    await buildRoles(
      tester,
      users: <AppUser>[sampleAdmin, sampleSecondAdmin, sampleUser],
    );

    await tester.enterText(find.byType(TextField), 'nina');
    await tester.pumpAndSettle();

    expect(find.text('Nina Admin'), findsOneWidget);
    expect(find.text('Picnic Admin'), findsNothing);
    expect(find.text('Maya Alvarez'), findsNothing);
    expect(find.text('No normal users match that search.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'maya@picnic.app');
    await tester.pumpAndSettle();

    expect(find.text('Maya Alvarez'), findsOneWidget);
    expect(find.text('Nina Admin'), findsNothing);
    expect(find.text('Picnic Admin'), findsNothing);
    expect(find.text('No admins match that search.'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('Picnic Admin'), findsOneWidget);
    expect(find.text('Nina Admin'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
  });

  testWidgets('a search with no matches can be cleared', (
    WidgetTester tester,
  ) async {
    await buildRoles(tester);

    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pumpAndSettle();

    expect(find.text('No accounts match "nobody".'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('Picnic Admin'), findsOneWidget);
    expect(find.text('Maya Alvarez'), findsOneWidget);
  });

  testWidgets('promoting a normal user makes them an admin', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildRoles(
      tester,
      users: <AppUser>[sampleAdmin, sampleUser],
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Make admin'));
    await tester.pumpAndSettle();

    expect(find.text('Make Maya Alvarez an admin?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Make admin'));
    await tester.pumpAndSettle();

    expect(
      api.adminUsers.firstWhere((AppUser user) => user.id == 'user-1').role,
      'admin',
    );
    expect(find.text('Maya Alvarez is now an admin.'), findsOneWidget);
    expect(find.text('Make user'), findsOneWidget);
  });

  testWidgets('demoting another admin turns them back into a normal user', (
    WidgetTester tester,
  ) async {
    final FakeApi api = await buildRoles(
      tester,
      users: <AppUser>[sampleAdmin, sampleSecondAdmin, sampleUser],
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Make user'));
    await tester.pumpAndSettle();

    expect(find.text('Remove Nina Admin as admin?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Make user'));
    await tester.pumpAndSettle();

    expect(
      api.adminUsers.firstWhere((AppUser user) => user.id == 'admin-2').role,
      'user',
    );
    expect(find.text('Nina Admin is no longer an admin.'), findsOneWidget);
  });

  testWidgets('your own admin row cannot demote you', (
    WidgetTester tester,
  ) async {
    await buildRoles(
      tester,
      users: <AppUser>[sampleAdmin, sampleSecondAdmin, sampleUser],
    );

    expect(find.text('You'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Make user'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Make admin'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Admins')).dy,
      lessThan(tester.getTopLeft(find.text('You')).dy),
    );
    expect(
      tester.getTopLeft(find.text('You')).dy,
      lessThan(tester.getTopLeft(find.text('Normal users')).dy),
    );
  });
}
