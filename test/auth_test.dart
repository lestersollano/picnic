import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/main.dart';
import 'package:picnic/services/auth_controller.dart';
import 'package:picnic/services/picnic_api.dart';
import 'package:picnic/services/session_store.dart';

import 'fakes.dart';

void main() {
  testWidgets('login screen signs in and opens the feed', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    final auth = AuthController(api: api, store: InMemorySessionStore());
    await tester.pumpWidget(FridgeApp(api: api, auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'maya@picnic.app',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'picnic123',
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('maya_cooks'), findsOneWidget);
  });

  testWidgets('invalid credentials keep the login screen and show the error', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi()
      ..loginFailure = const ApiException(
        'The email or password is incorrect.',
        statusCode: 401,
      );
    final auth = AuthController(api: api, store: InMemorySessionStore());
    await tester.pumpWidget(FridgeApp(api: api, auth: auth));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'maya@picnic.app',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'wrong-password',
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('registration creates an account and opens the feed', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    final auth = AuthController(api: api, store: InMemorySessionStore());
    await tester.pumpWidget(FridgeApp(api: api, auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Join the picnic'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Nina Reyes');
    await tester.enterText(find.byKey(const Key('register-username')), 'nina');
    await tester.enterText(
      find.byKey(const Key('register-email')),
      'nina@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'picnic123',
    );
    await tester.enterText(
      find.byKey(const Key('register-confirm')),
      'picnic123',
    );
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Join the picnic'), findsNothing);
    expect(find.textContaining('Hi, Nina!'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('maya_cooks'), findsOneWidget);
    expect(api.currentUser.username, 'nina');
    expect(api.completeOnboardingCalls, 1);
  });
}
