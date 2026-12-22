import 'dart:math' as math;

import 'package:flutter/physics.dart';

/// Perceptual spring constructors matching Apple SwiftUI and Figma's spring
/// authoring model (`duration` + `bounce`).
abstract final class TactileSpring {
  /// Creates a [SpringDescription] from perceptual [duration] (in seconds)
  /// and [bounce] in `[-0.95, 0.95]`.
  ///
  /// - `bounce == 0.0`: critically damped (fast settle, zero overshoot).
  /// - `bounce > 0.0`: underdamped (increasingly bouncy recoil).
  /// - `bounce < 0.0`: overdamped (slower, heavier settle).
  static SpringDescription perceptual({
    required double duration,
    double bounce = 0.0,
    double mass = 1.0,
  }) {
    assert(duration > 0, 'duration must be > 0 seconds.');
    assert(mass > 0, 'mass must be > 0.');
    final safeDuration = duration.isFinite
        ? duration.clamp(0.01, 60.0)
        : 0.35;
    final safeMass = mass.isFinite && mass > 0 ? mass : 1.0;
    final clampedBounce = bounce.isFinite ? bounce.clamp(-0.95, 0.95) : 0.0;
    final omega = (2.0 * math.pi) / safeDuration;
    final stiffness = omega * omega * safeMass;
    final dampingRatio = clampedBounce >= 0.0
        ? (1.0 - clampedBounce)
        : (1.0 / (1.0 + clampedBounce));
    final damping = 2.0 * dampingRatio * math.sqrt(stiffness * safeMass);
    return SpringDescription(
      mass: safeMass,
      stiffness: stiffness,
      damping: damping,
    );
  }
}
