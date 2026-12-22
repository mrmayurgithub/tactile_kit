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
  group('MorphButton', () {
    testWidgets('morphs across idle, loading, success, and error with feedback', (
      tester,
    ) async {
      final haptics = _FakeHapticDriver();
      var taps = 0;

      Widget buildApp(MorphState state) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(hapticDriver: haptics),
            child: Center(
              child: MorphButton(
                state: state,
                onTap: () => taps++,
                builder: (context, currentState) {
                  return switch (currentState) {
                    MorphState.idle => const SizedBox(width: 160, height: 44),
                    MorphState.loading => const SizedBox(width: 44, height: 44),
                    MorphState.success => const SizedBox(width: 120, height: 44),
                    MorphState.error => const SizedBox(width: 180, height: 44),
                  };
                },
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp(MorphState.idle));
      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(160, 0.5));

      // Tap works in idle.
      await tester.tap(find.byType(MorphButton));
      await tester.pumpAndSettle();
      expect(taps, 1);

      // Transition to loading: width shrinks and taps are ignored.
      await tester.pumpWidget(buildApp(MorphState.loading));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(44, 1.0));

      await tester.tap(find.byType(MorphButton));
      await tester.pumpAndSettle();
      expect(taps, 1);

      // Transition to success: fires confirm feedback.
      await tester.pumpWidget(buildApp(MorphState.success));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(120, 1.0));
      expect(haptics.events, contains(TactileEvent.confirm));

      // Transition to error: fires error feedback and shakes horizontally.
      await tester.pumpWidget(buildApp(MorphState.error));
      await tester.pump(const Duration(milliseconds: 25));

      final outerTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(MorphButton),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(outerTransform.transform.getTranslation().x.abs(), greaterThan(0.5));
      expect(haptics.events, contains(TactileEvent.error));

      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(180, 1.0));
    });

    testWidgets('snaps size and skips shake when reduceMotion is true', (
      tester,
    ) async {
      Widget buildApp(MorphState state) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: const TactileConfig(reduceMotion: true),
            child: Center(
              child: MorphButton(
                state: state,
                builder: (context, currentState) {
                  return switch (currentState) {
                    MorphState.idle => const SizedBox(width: 150, height: 40),
                    MorphState.error => const SizedBox(width: 90, height: 40),
                    _ => const SizedBox(width: 40, height: 40),
                  };
                },
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp(MorphState.idle));
      await tester.pumpWidget(buildApp(MorphState.error));
      await tester.pump(const Duration(milliseconds: 25));

      final outerTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(MorphButton),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(outerTransform.transform.getTranslation().x, closeTo(0.0, 0.001));
      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(90, 0.5));
    });

    testWidgets(
      'starts shrinking immediately within 40ms when switching idle to loading',
      (tester) async {
        Widget buildApp(MorphState state) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: TactileScope(
              config: const TactileConfig(),
              child: Center(
                child: MorphButton(
                  state: state,
                  onTap: () {},
                  builder: (context, currentState) {
                    return switch (currentState) {
                      MorphState.idle => const SizedBox(width: 160, height: 48),
                      MorphState.loading =>
                        const SizedBox(width: 48, height: 48),
                      _ => const SizedBox(width: 120, height: 48),
                    };
                  },
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildApp(MorphState.idle));
        expect(
          tester.getSize(find.byType(MorphButton)).width,
          closeTo(160, 0.5),
        );

        await tester.pumpWidget(buildApp(MorphState.loading));
        await tester.pump(const Duration(milliseconds: 40));

        final widthAt40ms = tester.getSize(find.byType(MorphButton)).width;
        expect(widthAt40ms, lessThan(145.0));

        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(MorphButton)).width,
          closeTo(48, 1.0),
        );
      },
    );

    testWidgets('works safely inside IntrinsicWidth without crashing', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: IntrinsicWidth(
              child: MorphButton(
                state: MorphState.idle,
                decorationBuilder: (context, state) => const BoxDecoration(),
                builder: (context, state) =>
                    const SizedBox(width: 140, height: 44),
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(MorphButton)).width, closeTo(140, 0.5));
    });

    testWidgets(
      'preserves outgoing stateful child State during state morph (no reset flash)',
      (tester) async {
        var initCount = 0;

        Widget buildApp(MorphState state) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: MorphButton(
                state: state,
                builder: (context, currentState) {
                  return switch (currentState) {
                    MorphState.idle => _InitCounterBox(
                      onInit: () => initCount++,
                    ),
                    _ => const SizedBox(width: 48, height: 48),
                  };
                },
              ),
            ),
          );
        }

        await tester.pumpWidget(buildApp(MorphState.idle));
        expect(initCount, 1);

        // Switch to loading: outgoing idle child moves into OverflowBox for
        // fade-out; its State must be reparented, NOT recreated.
        await tester.pumpWidget(buildApp(MorphState.loading));
        await tester.pump(const Duration(milliseconds: 32));
        expect(initCount, 1);

        // Rapidly switch back to idle mid-transition: must not throw duplicate
        // GlobalKey errors while the previous idle child is still fading out.
        await tester.pumpWidget(buildApp(MorphState.idle));
        await tester.pumpAndSettle();
        expect(initCount, 2);
      },
    );
  });
}

class _InitCounterBox extends StatefulWidget {
  const _InitCounterBox({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_InitCounterBox> createState() => _InitCounterBoxState();
}

class _InitCounterBoxState extends State<_InitCounterBox> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 160, height: 48);
}
