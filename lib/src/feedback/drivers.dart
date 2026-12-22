import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'tactile_event.dart';

/// Interface for triggering physical haptic feedback from [TactileEvent]s.
///
/// Implement this interface to plug in custom platform haptic engines (for
/// example, custom `.ahap` waveforms or third-party haptic engines) or to
/// capture haptic events in unit/widget tests.
abstract interface class HapticDriver {
  /// Triggers a haptic cue for [event] scaled by [intensity] in `[0.0, 1.0]`.
  Future<void> trigger(TactileEvent event, {double intensity = 1.0});
}

/// Default [HapticDriver] that uses `tactile_kit`'s native platform engines
/// (Android `VibratorManager` / `VibrationEffect` and iOS Core Haptics
/// `CHHapticEngine`) when available, and falls back to Flutter's built-in
/// [HapticFeedback] on other platforms.
class NativeHapticDriver implements HapticDriver {
  /// Creates a native haptic driver.
  const NativeHapticDriver();

  static const MethodChannel _channel = MethodChannel('dev.tactilekit/haptics');

  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {
    if (!intensity.isFinite || event == TactileEvent.none) return;
    final clamped = intensity.clamp(0.0, 1.0);
    if (clamped <= 0.0) return;

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        final handled = await _channel.invokeMethod<bool>(
          'trigger',
          <String, Object>{
            'event': event.name,
            'intensity': clamped,
          },
        );
        if (handled == true) return;
      } on MissingPluginException {
        // Fall through to Flutter's built-in HapticFeedback (e.g. in tests).
      } on PlatformException {
        // Fall through to Flutter's built-in HapticFeedback.
      }
    }

    switch (event) {
      case TactileEvent.none:
        return;
      case TactileEvent.tick:
        if (clamped < 0.55) {
          await HapticFeedback.selectionClick();
        } else if (clamped < 0.80) {
          await HapticFeedback.lightImpact();
        } else {
          await HapticFeedback.mediumImpact();
        }
      case TactileEvent.tap:
        if (clamped < 0.50) {
          await HapticFeedback.selectionClick();
        } else {
          await HapticFeedback.lightImpact();
        }
      case TactileEvent.thud:
        await HapticFeedback.vibrate();
      case TactileEvent.confirm:
        await HapticFeedback.mediumImpact();
        await Future<void>.delayed(const Duration(milliseconds: 75));
        await HapticFeedback.heavyImpact();
      case TactileEvent.error:
        await HapticFeedback.heavyImpact();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await HapticFeedback.heavyImpact();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await HapticFeedback.vibrate();
    }
  }

  @override
  bool operator ==(Object other) => other is NativeHapticDriver;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A [HapticDriver] that performs no action.
class NoopHapticDriver implements HapticDriver {
  /// Creates a no-op haptic driver.
  const NoopHapticDriver();

  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async {}

  @override
  bool operator ==(Object other) => other is NoopHapticDriver;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// Interface for triggering subtle micro-audio cues from [TactileEvent]s.
///
/// Implement this interface to connect Web Audio synthesis, procedural PCM
/// clicks, or an app's existing sound player.
abstract interface class SoundDriver {
  /// Plays a micro-audio cue for [event] at [volume] in `[0.0, 1.0]`.
  Future<void> play(TactileEvent event, {double volume = 1.0});
}

/// Default [SoundDriver] backed by `tactile_kit`'s procedural micro-audio
/// synthesizers on Android (`AudioTrack`) and iOS (`AVAudioEngine`, ambient
/// mode). Built-in sound is Android and iOS only; provide a custom
/// [SoundDriver] for web or desktop audio.
class NativeSoundDriver implements SoundDriver {
  /// Creates a native procedural micro-audio driver.
  const NativeSoundDriver();

  static const MethodChannel _channel = MethodChannel('dev.tactilekit/sound');

  @override
  Future<void> play(TactileEvent event, {double volume = 1.0}) async {
    if (!volume.isFinite || event == TactileEvent.none) return;
    final clamped = volume.clamp(0.0, 1.0);
    if (clamped <= 0.0) return;

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        final handled = await _channel.invokeMethod<bool>(
          'play',
          <String, Object>{
            'event': event.name,
            'volume': clamped,
          },
        );
        if (handled == true) return;
      } on MissingPluginException {
        // Fall through to SystemSound fallback.
      } on PlatformException {
        // Fall through to SystemSound fallback.
      }
    }

    if (event == TactileEvent.tap || event == TactileEvent.tick) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  @override
  bool operator ==(Object other) => other is NativeSoundDriver;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A [SoundDriver] that performs no action, useful in tests or to disable audio
/// explicitly. (The default driver in `TactileConfig` is [NativeSoundDriver],
/// gated by `soundEnabled: false`.)
class NoopSoundDriver implements SoundDriver {
  /// Creates a no-op sound driver.
  const NoopSoundDriver();

  @override
  Future<void> play(TactileEvent event, {double volume = 1.0}) async {}

  @override
  bool operator ==(Object other) => other is NoopSoundDriver;

  @override
  int get hashCode => runtimeType.hashCode;
}
