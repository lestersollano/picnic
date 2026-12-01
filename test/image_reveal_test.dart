import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnic/widgets/image_reveal.dart';
import 'package:picnic/widgets/soft_loading_gradient.dart';

Widget _host(Widget child) {
  return MaterialApp(
    home: Center(child: SizedBox(width: 120, height: 120, child: child)),
  );
}

void main() {
  testWidgets('a loading image shows the soft gradient', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ImageReveal(
          hasFrame: false,
          child: ColoredBox(color: Colors.red),
        ),
      ),
    );

    expect(find.byType(SoftLoadingGradient), findsOneWidget);
  });

  testWidgets('the gradient fades away once the frame arrives', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ImageReveal(
          hasFrame: false,
          child: ColoredBox(color: Colors.red),
        ),
      ),
    );
    expect(find.byType(SoftLoadingGradient), findsOneWidget);

    await tester.pumpWidget(
      _host(
        const ImageReveal(hasFrame: true, child: ColoredBox(color: Colors.red)),
      ),
    );

    // The image is mid-fade and the gradient is still behind it.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SoftLoadingGradient), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SoftLoadingGradient), findsNothing);
  });

  testWidgets('a completed image skips the placeholder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ImageReveal(hasFrame: true, child: ColoredBox(color: Colors.red)),
      ),
    );

    expect(find.byType(SoftLoadingGradient), findsNothing);
  });

  testWidgets('a bounded gradient stops scheduling frames', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const SoftLoadingGradient(cycles: 1)));

    // One pass is 1.8s; after that the gradient should be static.
    await tester.pumpAndSettle();
    expect(find.byType(SoftLoadingGradient), findsOneWidget);
  });

  testWidgets('reduced motion keeps the gradient still', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: SizedBox(width: 120, height: 120)),
      ),
    );
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Center(
            child: SizedBox(
              width: 120,
              height: 120,
              child: SoftLoadingGradient(),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.byType(SoftLoadingGradient), findsOneWidget);
  });
}
