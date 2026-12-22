import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tactile_kit/tactile_kit.dart';

class _FakeHapticDriver implements HapticDriver {
  final List<TactileEvent> events = <TactileEvent>[];

  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    events.add(event);
  }
}

void main() {
  group('TactilePress', () {
    testWidgets('squishes on press, bounces back on release, and fires onTap', (
      tester,
    ) async {
      final haptics = _FakeHapticDriver();
      var taps = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(hapticDriver: haptics),
            child: Center(
              child: TactilePress(
                scaleDown: 0.92,
                releaseFeedback: TactileEvent.tick,
                onTap: () => taps++,
                child: const SizedBox(width: 120, height: 48),
              ),
            ),
          ),
        ),
      );

      final transformFinder = find.descendant(
        of: find.byType(TactilePress),
        matching: find.byType(Transform),
      );

      double currentScale() =>
          tester.widget<Transform>(transformFinder).transform.storage[0];

      expect(currentScale(), closeTo(1.0, 0.001));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TactilePress)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(currentScale(), lessThan(0.99));
      expect(haptics.events, <TactileEvent>[TactileEvent.tap]);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(currentScale(), closeTo(1.0, 0.01));
      expect(haptics.events, <TactileEvent>[
        TactileEvent.tap,
        TactileEvent.tick,
      ]);
    });

    testWidgets('cancels cleanly when pointer moves out without firing onTap', (
      tester,
    ) async {
      final haptics = _FakeHapticDriver();
      var taps = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(hapticDriver: haptics),
            child: Center(
              child: TactilePress(
                releaseFeedback: TactileEvent.confirm,
                onTap: () => taps++,
                child: const SizedBox(width: 100, height: 48),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TactilePress)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(0, 200));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(taps, 0);
      expect(haptics.events, <TactileEvent>[TactileEvent.tap]);
    });

    testWidgets('does not squish or fire when disabled or reduced motion', (
      tester,
    ) async {
      final haptics = _FakeHapticDriver();
      var taps = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(
              hapticDriver: haptics,
              reduceMotion: true,
            ),
            child: Center(
              child: TactilePress(
                scaleDown: 0.90,
                onTap: () => taps++,
                child: const SizedBox(width: 100, height: 48),
              ),
            ),
          ),
        ),
      );

      final transformFinder = find.descendant(
        of: find.byType(TactilePress),
        matching: find.byType(Transform),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TactilePress)),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        tester.widget<Transform>(transformFinder).transform.storage[0],
        closeTo(1.0, 0.001),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets(
      'fast 50ms tap inside ListView visibly squishes and fires onTap',
      (tester) async {
        final haptics = _FakeHapticDriver();
        var taps = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: TactileConfig(hapticDriver: haptics),
              child: ListView(
                children: <Widget>[
                  Center(
                    child: TactilePress(
                      scaleDown: 0.92,
                      onTap: () => taps++,
                      child: const SizedBox(width: 160, height: 52),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final transformFinder = find.descendant(
          of: find.byType(TactilePress),
          matching: find.byType(Transform),
        );

        double currentScale() =>
            tester.widget<Transform>(transformFinder).transform.storage[0];

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(TactilePress)),
        );
        await tester.pump();
        // Release after 50ms — well under kPressTimeout (100ms).
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.up();

        // Check during the 65ms quick-tap dip right after lifting: squish must
        // be clearly visible even with the 40ms scrollable scroll-guard delay.
        await tester.pump(const Duration(milliseconds: 40));
        expect(currentScale(), lessThan(0.98));
        expect(haptics.events, <TactileEvent>[TactileEvent.tap]);

        await tester.pumpAndSettle();
        expect(taps, 1);
        expect(currentScale(), closeTo(1.0, 0.01));
      },
    );

    testWidgets('disposing mid quick-tap release leaks no timers', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactilePress(
            onTap: () {},
            child: const SizedBox(width: 120, height: 48),
          ),
        ),
      );

      await tester.tap(find.byType(TactilePress));
      await tester.pump(const Duration(milliseconds: 10));

      // Unmount while quick-tap peak timer is still pending.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('TactilePress.builder exposes live pressProgress and pressDepth', (
      tester,
    ) async {
      double latestProgress = 0.0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: TactilePress.builder(
              scaleDown: 0.90,
              pressDepth: 2.0,
              onTap: () {},
              builder: (context, progress) {
                latestProgress = progress;
                return const SizedBox(width: 100, height: 48);
              },
            ),
          ),
        ),
      );

      expect(latestProgress, closeTo(0.0, 0.01));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TactilePress)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(latestProgress, greaterThan(0.5));

      final transform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(TactilePress),
          matching: find.byType(Transform),
        ),
      );
      expect(transform.transform.getTranslation().y, greaterThan(1.0));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(latestProgress, closeTo(0.0, 0.02));
    });

    testWidgets(
      'omits AnimatedOpacity when pressedOpacity is 1.0 and includes it when < 1.0',
      (tester) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactilePress(
              onTap: () {},
              child: const SizedBox(width: 100, height: 48),
            ),
          ),
        );
        expect(find.byType(AnimatedOpacity), findsNothing);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactilePress(
              pressedOpacity: 0.85,
              onTap: () {},
              child: const SizedBox(width: 100, height: 48),
            ),
          ),
        );
        expect(find.byType(AnimatedOpacity), findsOneWidget);
      },
    );

    testWidgets(
      'scrolling a ListView does not squish or fire haptics on TactilePress',
      (tester) async {
        final haptics = _FakeHapticDriver();
        var taps = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: TactileConfig(hapticDriver: haptics),
              child: ListView(
                children: <Widget>[
                  for (var i = 0; i < 20; i++)
                    TactilePress(
                      scaleDown: 0.90,
                      onTap: () => taps++,
                      child: SizedBox(height: 80, child: Text('Row $i')),
                    ),
                ],
              ),
            ),
          ),
        );

        final firstPress = find.byType(TactilePress).first;
        final transformFinder = find.descendant(
          of: firstPress,
          matching: find.byType(Transform),
        );

        final gesture = await tester.startGesture(tester.getCenter(firstPress));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(0, -120));
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          tester.widget<Transform>(transformFinder).transform.storage[0],
          closeTo(1.0, 0.001),
        );
        expect(haptics.events, isEmpty);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(taps, 0);
        expect(haptics.events, isEmpty);
      },
    );

    testWidgets(
      'dragging past touch slop releases squish immediately before pointer up',
      (tester) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: TactilePress(
                scaleDown: 0.90,
                onTap: () {},
                child: const SizedBox(width: 140, height: 52),
              ),
            ),
          ),
        );

        final transformFinder = find.descendant(
          of: find.byType(TactilePress),
          matching: find.byType(Transform),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(TactilePress)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          tester.widget<Transform>(transformFinder).transform.storage[0],
          lessThan(0.96),
        );

        // Drag past kTouchSlop while still holding the pointer down.
        await gesture.moveBy(const Offset(0, 40));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Transform>(transformFinder).transform.storage[0],
          closeTo(1.0, 0.01),
        );

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );
  });
}
