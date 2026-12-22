import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tactile_kit/tactile_kit.dart';
import 'package:tactile_kit_example/main.dart';

Future<void> mount(WidgetTester tester,
    {Size size = const Size(390, 844)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const TactilePlaygroundApp());
  await tester.pumpAndSettle();
}

Future<void> holdToPay(WidgetTester tester) async {
  final gesture =
      await tester.startGesture(tester.getCenter(find.byType(HoldToConfirm)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1300));
  await gesture.up();
  await tester.pump();
}

void main() {
  for (final size in [
    const Size(360, 760),
    const Size(390, 844),
    const Size(430, 900)
  ]) {
    testWidgets('Checkout fits ${size.width} × ${size.height}', (tester) async {
      await mount(tester, size: size);
      expect(find.text('Kestrel'), findsOneWidget);
      expect(find.text('₹470'), findsOneWidget);
      expect(find.text('Hold to Pay ₹470'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('LAB'));
      await tester.pumpAndSettle();
      expect(find.text('HARDWARE CUE PAD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Tip keys spring the total and card selector switches cards',
      (tester) async {
    await mount(tester);
    await tester.tap(find.text('+₹50'));
    await tester.pumpAndSettle();
    expect(find.text('₹500'), findsOneWidget);
    expect(find.text('Tip ₹50'), findsOneWidget);
    expect(find.text('Hold to Pay ₹500'), findsNWidgets(2));
    await tester.tap(find.text('tactile / personal'));
    await tester.pumpAndSettle();
    expect(find.text('••••  ••••  ••••  8080'), findsOneWidget);
  });

  testWidgets('Short tap and early release explain holding without charging',
      (tester) async {
    await mount(tester);
    await tester.tap(find.byType(HoldToConfirm));
    await tester.pumpAndSettle();
    expect(
        find.text('Press and hold for a moment to authorize.'), findsOneWidget);
    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(HoldToConfirm)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Keep holding'), findsWidgets);
    expect(find.text('A little pressure. A little magic.'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
        find.text('Released early. Hold when you’re ready.'), findsOneWidget);
    expect(find.byType(HoldToConfirm), findsOneWidget);
  });

  testWidgets('Hold morphs to loading, then persistent success and replay',
      (tester) async {
    await mount(tester);
    await holdToPay(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Paid'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Paid'), findsOneWidget);
    await tester.tap(find.text('Paid'));
    await tester.pumpAndSettle();
    expect(find.byType(HoldToConfirm), findsOneWidget);
  });

  testWidgets('Lab settings update live; decline can be retried successfully',
      (tester) async {
    await mount(tester);
    await tester.tap(find.text('LAB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soft'));
    await tester.pumpAndSettle();
    expect(TactileScope.read(tester.element(find.text('Soft'))).feel,
        TactileFeel.soft);
    await tester.tap(find.text('Procedural Micro-Audio'));
    await tester.pumpAndSettle();
    expect(TactileScope.read(tester.element(find.text('Soft'))).soundEnabled,
        isTrue);
    await tester.tap(find.text('Reduce Motion'));
    await tester.pumpAndSettle();
    expect(TactileScope.read(tester.element(find.text('Soft'))).reduceMotion,
        isTrue);
    await tester.tap(find.text('Simulate Card Decline'));
    await tester.tap(find.byTooltip('Close lab'));
    await tester.pumpAndSettle();
    await holdToPay(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Card Declined'), findsOneWidget);
    await tester.tap(find.text('LAB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate Card Decline'));
    await tester.tap(find.byTooltip('Close lab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Card Declined'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Paid'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
