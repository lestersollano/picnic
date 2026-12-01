import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/main.dart';

import 'fakes.dart';

void main() {
  testWidgets('app starts on the signed-in home screen', (
    WidgetTester tester,
  ) async {
    final FakeApi api = FakeApi();
    final auth = await signedInAuth(api);
    await tester.pumpWidget(FridgeApp(api: api, auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('Picnic'), findsOneWidget);
    expect(find.text('maya_cooks'), findsOneWidget);
    expect(find.text('Lemon Garlic Chicken'), findsOneWidget);
  });
}
