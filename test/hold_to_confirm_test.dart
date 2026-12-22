import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tactile_kit/tactile_kit.dart';

class _FakeHapticDriver implements HapticDriver {
  final List<(TactileEvent, double)> calls = <(TactileEvent, double)>[];

  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    calls.add((event, intensity));
  }
}

void main() {
  group('HoldToConfirm', () {
    testWidgets(
      'completes after full duration with escalating ticks and confirm cue',
      (tester) async {
        final haptics = _FakeHapticDriver();
        var confirmed = 0;
        var cancelled = 0;
        double latestProgress = 0.0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: TactileConfig(hapticDriver: haptics),
              child: Center(
                child: HoldToConfirm(
                  duration: const Duration(milliseconds: 800),
                  hapticSteps: 4,
                  onConfirmed: () => confirmed++,
                  onCancel: () => cancelled++,
                  builder: (context, progress, isHolding) {
                    latestProgress = progress;
                    return const SizedBox(width: 200, height: 52);
                  },
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );

        // Pump in steps across the 800ms hold.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 90));
        }

        expect(confirmed, 1);
        expect(cancelled, 0);

        final events = haptics.calls.map((c) => c.$1).toList();
        expect(events.first, TactileEvent.tap);
        expect(events.where((e) => e == TactileEvent.tick).length, 3);
        expect(events.last, TactileEvent.confirm);

        // Verify escalating tick intensities.
        final tickIntensities = haptics.calls
            .where((c) => c.$1 == TactileEvent.tick)
            .map((c) => c.$2)
            .toList();
        expect(tickIntensities[0], lessThan(tickIntensities[1]));
        expect(tickIntensities[1], lessThan(tickIntensities[2]));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(latestProgress, closeTo(0.0, 0.01));
      },
    );

    testWidgets('snaps back and fires thud on early release', (tester) async {
      final haptics = _FakeHapticDriver();
      var confirmed = 0;
      var cancelled = 0;
      double latestProgress = 0.0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(hapticDriver: haptics),
            child: Center(
              child: HoldToConfirm(
                duration: const Duration(milliseconds: 1000),
                hapticSteps: 4,
                onConfirmed: () => confirmed++,
                onCancel: () => cancelled++,
                builder: (context, progress, isHolding) {
                  latestProgress = progress;
                  return const SizedBox(width: 200, height: 52);
                },
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(HoldToConfirm)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(latestProgress, greaterThan(0.3));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(confirmed, 0);
      expect(cancelled, 1);
      expect(latestProgress, closeTo(0.0, 0.01));
      expect(haptics.calls.last.$1, TactileEvent.thud);
    });

    testWidgets(
      'ignores sub-threshold quick tap cancel without calling onCancel or thud',
      (tester) async {
        final haptics = _FakeHapticDriver();
        var confirmed = 0;
        var cancelled = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: TactileConfig(hapticDriver: haptics),
              child: Center(
                child: HoldToConfirm(
                  duration: const Duration(milliseconds: 1200),
                  onConfirmed: () => confirmed++,
                  onCancel: () => cancelled++,
                  builder: (context, progress, isHolding) {
                    return const SizedBox(width: 200, height: 52);
                  },
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 25));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(confirmed, 0);
        expect(cancelled, 0);
        expect(haptics.calls.map((c) => c.$1), isNot(contains(TactileEvent.thud)));
      },
    );

    testWidgets(
      'tolerates minor 20px thumb drift without cancelling and cancels past slop',
      (tester) async {
        final haptics = _FakeHapticDriver();
        var confirmed = 0;
        var cancelled = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: TactileConfig(hapticDriver: haptics),
              child: Center(
                child: HoldToConfirm(
                  duration: const Duration(milliseconds: 600),
                  onConfirmed: () => confirmed++,
                  onCancel: () => cancelled++,
                  builder: (context, progress, isHolding) {
                    return const SizedBox(width: 200, height: 52);
                  },
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await gesture.moveBy(const Offset(12, 16)); // 20px total drift
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        expect(confirmed, 1);
        expect(cancelled, 0);

        // Now drag 50px (> 36px slop) after 200ms and confirm it cancels.
        final dragCancel = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await dragCancel.moveBy(const Offset(0, 50));
        await dragCancel.up();
        await tester.pumpAndSettle();

        expect(confirmed, 1);
        expect(cancelled, 1);
      },
    );

    testWidgets(
      'clamps snap-back cleanly at 0.0 with underdamped soft spring',
      (tester) async {
        final observed = <double>[];

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: const TactileConfig(feel: TactileFeel.soft),
              child: Center(
                child: HoldToConfirm(
                  duration: const Duration(milliseconds: 800),
                  onConfirmed: () {},
                  builder: (context, progress, isHolding) {
                    if (!isHolding) {
                      observed.add(progress);
                    }
                    return const SizedBox(width: 200, height: 52);
                  },
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        observed.clear();
        await gesture.up();

        // Step frame-by-frame during snap-back; once it reaches 0.0 it must
        // never rebound back above 0.0.
        var hitZero = false;
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final latest = observed.last;
          if (latest == 0.0) {
            hitZero = true;
          } else if (hitZero) {
            fail('Progress rebounded above 0.0 after hitting 0.0: $latest');
          }
        }
        expect(hitZero, isTrue);
      },
    );

    testWidgets('completes immediately when duration is zero or sub-millisecond', (
      tester,
    ) async {
      var confirmed = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: HoldToConfirm(
              duration: const Duration(microseconds: 500),
              onConfirmed: () => confirmed++,
              builder: (context, progress, isHolding) =>
                  const SizedBox(width: 180, height: 48),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(HoldToConfirm)),
      );
      await tester.pump();
      expect(confirmed, 1);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('resetAfterConfirm: false cleanly re-holds without bogus cancel', (
      tester,
    ) async {
      var confirmed = 0;
      var cancelled = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: HoldToConfirm(
              duration: const Duration(milliseconds: 200),
              resetAfterConfirm: false,
              onConfirmed: () => confirmed++,
              onCancel: () => cancelled++,
              builder: (context, progress, isHolding) =>
                  const SizedBox(width: 180, height: 48),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(HoldToConfirm));
      final g1 = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await g1.up();
      await tester.pumpAndSettle();
      expect(confirmed, 1);
      expect(cancelled, 0);

      final g2 = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await g2.up();
      await tester.pumpAndSettle();
      expect(confirmed, 2);
      expect(cancelled, 0);
    });

    testWidgets('fires onShortTap and HoldCancelDetails on quick tap', (
      tester,
    ) async {
      var shortTaps = 0;
      HoldCancelDetails? details;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: HoldToConfirm(
              duration: const Duration(milliseconds: 1200),
              onConfirmed: () {},
              onShortTap: () => shortTaps++,
              onCancelDetails: (d) => details = d,
              builder: (context, progress, isHolding) =>
                  const SizedBox(width: 180, height: 48),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(HoldToConfirm)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(shortTaps, 1);
      expect(details?.reason, HoldCancelReason.shortTap);
      expect(details?.progress, lessThan(0.04));
    });

    testWidgets(
      'skips outward confirm pop when scaleWhileHolding is 1.0',
      (tester) async {
        var confirmed = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: HoldToConfirm(
                duration: const Duration(milliseconds: 200),
                scaleWhileHolding: 1.0,
                resetAfterConfirm: false,
                onConfirmed: () => confirmed++,
                builder: (context, progress, isHolding) =>
                    const SizedBox(width: 180, height: 48),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(HoldToConfirm)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(confirmed, 1);

        // Verify no outward pop (> 1.0) across post-confirm frames.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final transform = tester.widget<Transform>(
            find.descendant(
              of: find.byType(HoldToConfirm),
              matching: find.byType(Transform),
            ),
          );
          expect(transform.transform.storage[0], closeTo(1.0, 0.001));
        }

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );
  });
}
