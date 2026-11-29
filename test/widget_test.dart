import 'package:flutter_test/flutter_test.dart';

import 'package:picnic/main.dart';

void main() {
  testWidgets('app starts on the home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const FridgeApp());
    await tester.pumpAndSettle();

    expect(find.text('Picnic'), findsOneWidget);
    expect(find.text('maya_cooks'), findsOneWidget);
  });
}
