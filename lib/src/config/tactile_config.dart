import 'package:flutter/widgets.dart';

import '../feedback/drivers.dart';
import '../feedback/tactile_feedback.dart';
import 'tactile_feel.dart';

/// Configuration shared across all `tactile_kit` primitives within a
/// [TactileScope].
class TactileConfig {
  /// Creates a [TactileConfig].
  const TactileConfig({
    this.feel = TactileFeel.crisp,
    this.hapticsEnabled = true,
    this.soundEnabled = false,
    this.hapticIntensity = 1.0,
    this.soundVolume = 1.0,
    this.reduceMotion,
    this.hapticDriver = const NativeHapticDriver(),
    this.soundDriver = const NativeSoundDriver(),
  }) : assert(
         hapticIntensity >= 0.0 && hapticIntensity <= 1.0,
         'hapticIntensity must be in [0.0, 1.0].',
       ),
       assert(
         soundVolume >= 0.0 && soundVolume <= 1.0,
         'soundVolume must be in [0.0, 1.0].',
       );

  /// Physics feel preset used by primitives when not overridden locally.
  final TactileFeel feel;

  /// Whether haptic feedback is enabled globally in this scope.
  final bool hapticsEnabled;

  /// Whether micro-audio feedback is enabled globally in this scope.
  final bool soundEnabled;

  /// Global multiplier (`0.0` to `1.0`) applied to all haptic intensities.
  final double hapticIntensity;

  /// Global multiplier (`0.0` to `1.0`) applied to all micro-audio volumes.
  final double soundVolume;

  /// Optional explicit override for reduced-motion mode.
  ///
  /// When `null` (default), primitives automatically follow the OS setting via
  /// `MediaQuery.disableAnimationsOf(context)`.
  final bool? reduceMotion;

  /// Haptic driver used by [TactileFeedback].
  final HapticDriver hapticDriver;

  /// Sound driver used by [TactileFeedback].
  final SoundDriver soundDriver;

  /// Resolves whether reduced motion is active for [context] and registers a
  /// `MediaQuery` dependency (for use inside `build`).
  bool resolveReduceMotion(BuildContext context) {
    return reduceMotion ?? MediaQuery.disableAnimationsOf(context);
  }

  /// Resolves whether reduced motion is active for [context] without
  /// registering an inherited dependency (safe for callbacks, timers, and
  /// `didUpdateWidget`).
  bool readReduceMotion(BuildContext context) {
    return reduceMotion ??
        (context
                .getInheritedWidgetOfExactType<MediaQuery>()
                ?.data
                .disableAnimations ??
            false);
  }

  /// Creates a [TactileFeedback] instance bound to this configuration.
  TactileFeedback toFeedback() {
    return TactileFeedback(
      hapticsEnabled: hapticsEnabled,
      soundEnabled: soundEnabled,
      hapticIntensity: hapticIntensity,
      soundVolume: soundVolume,
      hapticDriver: hapticDriver,
      soundDriver: soundDriver,
    );
  }

  /// Returns a copy of this configuration with selected fields replaced.
  TactileConfig copyWith({
    TactileFeel? feel,
    bool? hapticsEnabled,
    bool? soundEnabled,
    double? hapticIntensity,
    double? soundVolume,
    bool? reduceMotion,
    bool clearReduceMotion = false,
    HapticDriver? hapticDriver,
    SoundDriver? soundDriver,
  }) {
    return TactileConfig(
      feel: feel ?? this.feel,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticIntensity: hapticIntensity ?? this.hapticIntensity,
      soundVolume: soundVolume ?? this.soundVolume,
      reduceMotion: clearReduceMotion
          ? null
          : (reduceMotion ?? this.reduceMotion),
      hapticDriver: hapticDriver ?? this.hapticDriver,
      soundDriver: soundDriver ?? this.soundDriver,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TactileConfig &&
        other.feel == feel &&
        other.hapticsEnabled == hapticsEnabled &&
        other.soundEnabled == soundEnabled &&
        other.hapticIntensity == hapticIntensity &&
        other.soundVolume == soundVolume &&
        other.reduceMotion == reduceMotion &&
        other.hapticDriver == hapticDriver &&
        other.soundDriver == soundDriver;
  }

  @override
  int get hashCode => Object.hash(
    feel,
    hapticsEnabled,
    soundEnabled,
    hapticIntensity,
    soundVolume,
    reduceMotion,
    hapticDriver,
    soundDriver,
  );
}
