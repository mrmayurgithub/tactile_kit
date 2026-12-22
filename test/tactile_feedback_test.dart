import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tactile_kit/tactile_kit.dart';

class _RecordingHapticDriver implements HapticDriver {
  final List<(TactileEvent, double)> calls = <(TactileEvent, double)>[];

  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    calls.add((event, intensity));
  }
}

class _RecordingSoundDriver implements SoundDriver {
  final List<(TactileEvent, double)> calls = <(TactileEvent, double)>[];

  @override
  Future<void> play(TactileEvent event, {double volume = 1.0}) async {
    calls.add((event, volume));
  }
}

class _ThrowingHapticDriver implements HapticDriver {
  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    throw PlatformException(code: 'UNSUPPORTED');
  }
}

void main() {
  group('TactileFeedback', () {
    test('dispatches semantic events to enabled drivers', () async {
      final haptics = _RecordingHapticDriver();
      final sounds = _RecordingSoundDriver();
      final feedback = TactileFeedback(
        hapticsEnabled: true,
        soundEnabled: true,
        hapticDriver: haptics,
        soundDriver: sounds,
      );

      await feedback.tick();
      await feedback.tap(intensity: 0.7);
      await feedback.confirm();
      await feedback.thud();
      await feedback.error();
      await feedback.trigger(TactileEvent.none);
      await feedback.trigger(TactileEvent.tap, intensity: 0.0);

      expect(haptics.calls, <(TactileEvent, double)>[
        (TactileEvent.tick, 1.0),
        (TactileEvent.tap, 0.7),
        (TactileEvent.confirm, 1.0),
        (TactileEvent.thud, 1.0),
        (TactileEvent.error, 1.0),
      ]);
      expect(sounds.calls, haptics.calls);
    });

    test('respects hapticsEnabled and soundEnabled flags', () async {
      final haptics = _RecordingHapticDriver();
      final sounds = _RecordingSoundDriver();
      final feedback = TactileFeedback(
        hapticsEnabled: false,
        soundEnabled: true,
        hapticDriver: haptics,
        soundDriver: sounds,
      );

      await feedback.confirm();

      expect(haptics.calls, isEmpty);
      expect(sounds.calls, <(TactileEvent, double)>[
        (TactileEvent.confirm, 1.0),
      ]);
    });

    test('swallows PlatformException from drivers', () async {
      final feedback = TactileFeedback(
        hapticDriver: _ThrowingHapticDriver(),
      );

      await expectLater(feedback.tap(), completes);
    });
  });

  group('TactileScope', () {
    testWidgets('provides config to descendants and falls back when absent', (
      tester,
    ) async {
      TactileConfig? capturedWithoutScope;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              capturedWithoutScope = TactileScope.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(capturedWithoutScope, const TactileConfig());

      final haptics = _RecordingHapticDriver();
      TactileConfig? capturedWithScope;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TactileScope(
            config: TactileConfig(
              feel: TactileFeel.heavy,
              hapticsEnabled: true,
              reduceMotion: true,
              hapticDriver: haptics,
            ),
            child: Builder(
              builder: (context) {
                capturedWithScope = TactileScope.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(capturedWithScope?.feel, TactileFeel.heavy);
      expect(capturedWithScope?.reduceMotion, isTrue);
      expect(capturedWithScope?.hapticDriver, same(haptics));
    });
  });

  group('NativeHapticDriver', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    testWidgets(
      'maps every TactileEvent and tick tier to distinct cues',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        const nativeChannel = MethodChannel('dev.tactilekit/haptics');
        final calls = <Object?>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(nativeChannel, (_) async => false);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'HapticFeedback.vibrate') {
                calls.add(call.arguments);
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(nativeChannel, null);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

      const driver = NativeHapticDriver();

      await driver.trigger(TactileEvent.tick, intensity: 0.45);
      await driver.trigger(TactileEvent.tick, intensity: 0.65);
      await driver.trigger(TactileEvent.tick, intensity: 0.85);
      await driver.trigger(TactileEvent.tap);
      await driver.trigger(TactileEvent.thud);

      expect(calls, <Object?>[
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.lightImpact',
        null, // HapticFeedback.vibrate()
      ]);

      calls.clear();
      final confirmFuture = driver.trigger(TactileEvent.confirm);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await confirmFuture;
      expect(calls, <Object?>[
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.heavyImpact',
      ]);

      calls.clear();
      final errorFuture = driver.trigger(TactileEvent.error);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await errorFuture;
      expect(calls, <Object?>[
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.heavyImpact',
        null, // HapticFeedback.vibrate()
      ]);
    });

    testWidgets(
      'uses native channel on Android and iOS when available',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
      const channel = MethodChannel('dev.tactilekit/haptics');
      final channelCalls = <Map<Object?, Object?>>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'trigger') {
              channelCalls.add(call.arguments as Map<Object?, Object?>);
              return true;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      const driver = NativeHapticDriver();
      await driver.trigger(TactileEvent.tick, intensity: 0.65);
      await driver.trigger(TactileEvent.confirm);

      expect(channelCalls, <Map<Object?, Object?>>[
        <Object?, Object?>{'event': 'tick', 'intensity': 0.65},
        <Object?, Object?>{'event': 'confirm', 'intensity': 1.0},
      ]);
    });

    testWidgets(
      'uses native Core Haptics channel on iOS when available',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        const channel = MethodChannel('dev.tactilekit/haptics');
        final channelCalls = <Map<Object?, Object?>>[];

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'trigger') {
                channelCalls.add(call.arguments as Map<Object?, Object?>);
                return true;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        const driver = NativeHapticDriver();
        await driver.trigger(TactileEvent.tick, intensity: 0.75);
        await driver.trigger(TactileEvent.error);

        expect(channelCalls, <Map<Object?, Object?>>[
          <Object?, Object?>{'event': 'tick', 'intensity': 0.75},
          <Object?, Object?>{'event': 'error', 'intensity': 1.0},
        ]);
      },
    );
  });

  group('NativeSoundDriver', () {
    testWidgets(
      'uses native sound channel on Android and iOS when available',
      variant: const TargetPlatformVariant(
        <TargetPlatform>{TargetPlatform.android, TargetPlatform.iOS},
      ),
      (tester) async {
      const channel = MethodChannel('dev.tactilekit/sound');
      final soundCalls = <Map<Object?, Object?>>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'play') {
              soundCalls.add(call.arguments as Map<Object?, Object?>);
              return true;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      const driver = NativeSoundDriver();
      await driver.play(TactileEvent.tap, volume: 0.8);
      await driver.play(TactileEvent.confirm);

      expect(soundCalls, <Map<Object?, Object?>>[
        <Object?, Object?>{'event': 'tap', 'volume': 0.8},
        <Object?, Object?>{'event': 'confirm', 'volume': 1.0},
      ]);
    });
  });

  group('TactileSpring & global scalars', () {
    test('TactileSpring.perceptual produces valid critically/underdamped springs', () {
      final critical = TactileSpring.perceptual(duration: 0.35, bounce: 0.0);
      final bouncy = TactileSpring.perceptual(duration: 0.35, bounce: 0.35);

      expect(critical.stiffness, greaterThan(300));
      expect(bouncy.damping, lessThan(critical.damping));
    });

    test('TactileFeedback scales intensity and volume by global scalars', () async {
      final haptics = _RecordingHapticDriver();
      final sounds = _RecordingSoundDriver();
      final feedback = TactileFeedback(
        hapticsEnabled: true,
        soundEnabled: true,
        hapticIntensity: 0.5,
        soundVolume: 0.4,
        hapticDriver: haptics,
        soundDriver: sounds,
      );

      await feedback.tap(intensity: 0.8);

      expect(haptics.calls.single.$2, closeTo(0.4, 0.001));
      expect(sounds.calls.single.$2, closeTo(0.32, 0.001));
    });

    test('safely ignores NaN and negative intensity/volume values', () async {
      final haptics = _RecordingHapticDriver();
      final sounds = _RecordingSoundDriver();
      final feedback = TactileFeedback(
        hapticsEnabled: true,
        soundEnabled: true,
        hapticDriver: haptics,
        soundDriver: sounds,
      );

      await feedback.tap(intensity: double.nan);
      await feedback.tick(intensity: double.infinity);
      await feedback.confirm(intensity: -0.5);

      expect(haptics.calls, isEmpty);
      expect(sounds.calls, isEmpty);
    });
  });
}
