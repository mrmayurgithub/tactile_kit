import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../config/tactile_scope.dart';
import 'drivers.dart';
import 'tactile_event.dart';

/// Unified semantic feedback engine coordinating native haptics and optional
/// micro-audio cues.
class TactileFeedback {
  /// Creates a [TactileFeedback] instance with explicit settings and drivers.
  const TactileFeedback({
    this.hapticsEnabled = true,
    this.soundEnabled = false,
    this.hapticIntensity = 1.0,
    this.soundVolume = 1.0,
    this.hapticDriver = const NativeHapticDriver(),
    this.soundDriver = const NativeSoundDriver(),
  });

  /// Default global instance using native haptics and opt-in procedural audio
  /// (muted by default via `soundEnabled: false`).
  static const TactileFeedback instance = TactileFeedback();

  /// Resolves a [TactileFeedback] configured by the nearest [TactileScope]
  /// ancestor (or defaults if none is present).
  static TactileFeedback of(BuildContext context) {
    return TactileScope.of(context).toFeedback();
  }

  /// Whether haptic cues are enabled.
  final bool hapticsEnabled;

  /// Whether micro-audio cues are enabled.
  final bool soundEnabled;

  /// Global multiplier (`0.0` to `1.0`) applied to haptic intensity.
  final double hapticIntensity;

  /// Global multiplier (`0.0` to `1.0`) applied to micro-audio volume.
  final double soundVolume;

  /// Underlying haptic driver.
  final HapticDriver hapticDriver;

  /// Underlying sound driver.
  final SoundDriver soundDriver;

  /// Triggers a semantic [TactileEvent] across enabled drivers.
  ///
  /// Platform exceptions (for example on platforms without a haptic engine)
  /// are safely swallowed so feedback never crashes UI flows.
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    if (event == TactileEvent.none || !intensity.isFinite) return;
    final clamped = intensity.clamp(0.0, 1.0);
    if (clamped <= 0.0) return;

    final futures = <Future<void>>[];

    final scaledHaptic = hapticIntensity.isFinite
        ? (clamped * hapticIntensity).clamp(0.0, 1.0)
        : 0.0;
    if (hapticsEnabled && scaledHaptic > 0.0) {
      futures.add(
        _safeInvoke(() => hapticDriver.trigger(event, intensity: scaledHaptic)),
      );
    }

    final scaledSound = soundVolume.isFinite
        ? (clamped * soundVolume).clamp(0.0, 1.0)
        : 0.0;
    if (soundEnabled && scaledSound > 0.0) {
      futures.add(
        _safeInvoke(() => soundDriver.play(event, volume: scaledSound)),
      );
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  /// Triggers a crisp detent tick (steps, notches, toggles).
  Future<void> tick({double intensity = 1.0}) =>
      trigger(TactileEvent.tick, intensity: intensity);

  /// Triggers a light physical tap (press-down, card selection).
  Future<void> tap({double intensity = 1.0}) =>
      trigger(TactileEvent.tap, intensity: intensity);

  /// Triggers a decisive confirmation cue (completion, success).
  Future<void> confirm({double intensity = 1.0}) =>
      trigger(TactileEvent.confirm, intensity: intensity);

  /// Triggers a soft muted bump (early-release cancel, boundary hit).
  Future<void> thud({double intensity = 1.0}) =>
      trigger(TactileEvent.thud, intensity: intensity);

  /// Triggers a distinct error cue (validation failure, declined action).
  Future<void> error({double intensity = 1.0}) =>
      trigger(TactileEvent.error, intensity: intensity);

  static Future<void> _safeInvoke(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException {
      // Ignore unsupported platform haptic/audio errors.
    } on MissingPluginException {
      // Ignore missing platform channel implementations (e.g. desktop/tests).
    } on Object {
      // Prevent custom driver failures from breaking UI interaction flows.
    }
  }
}
