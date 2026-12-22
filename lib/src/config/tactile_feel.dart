import 'package:flutter/physics.dart';

/// Physics feel preset controlling spring response and press squish across
/// `tactile_kit` primitives.
class TactileFeel {
  /// Creates a custom tactile feel configuration.
  const TactileFeel({
    required this.pressSpring,
    required this.morphSpring,
    required this.snapBackSpring,
    this.pressedScale = 0.93,
    this.pressDepth = 0.0,
    this.pressedOpacity = 1.0,
  }) : assert(
         pressedScale > 0 && pressedScale <= 1.0,
         'pressedScale must be in (0, 1.0].',
       ),
       assert(
         pressDepth >= 0,
         'pressDepth must be >= 0.',
       ),
       assert(
         pressedOpacity >= 0 && pressedOpacity <= 1.0,
         'pressedOpacity must be in [0, 1.0].',
       );

  /// Balanced, Apple-inspired crisp response (default).
  static const TactileFeel crisp = TactileFeel(
    pressSpring: SpringDescription(mass: 1.0, stiffness: 520, damping: 32),
    morphSpring: SpringDescription(mass: 1.0, stiffness: 420, damping: 30),
    snapBackSpring: SpringDescription(mass: 1.0, stiffness: 460, damping: 30),
    pressedScale: 0.93,
  );

  /// Fast, tight, Linear-inspired snappy response with zero bounce.
  static const TactileFeel snappy = TactileFeel(
    pressSpring: SpringDescription(mass: 1.0, stiffness: 850, damping: 55),
    morphSpring: SpringDescription(mass: 1.0, stiffness: 680, damping: 48),
    snapBackSpring: SpringDescription(mass: 1.0, stiffness: 740, damping: 50),
    pressedScale: 0.95,
  );

  /// Gentle, cushy, noticeably bouncier response with spring recoil.
  static const TactileFeel soft = TactileFeel(
    pressSpring: SpringDescription(mass: 1.0, stiffness: 300, damping: 14),
    morphSpring: SpringDescription(mass: 1.0, stiffness: 250, damping: 16),
    snapBackSpring: SpringDescription(mass: 1.0, stiffness: 280, damping: 14),
    pressedScale: 0.90,
  );

  /// Weighted, deliberate physical feel with higher mass.
  static const TactileFeel heavy = TactileFeel(
    pressSpring: SpringDescription(mass: 2.0, stiffness: 260, damping: 36),
    morphSpring: SpringDescription(mass: 1.8, stiffness: 240, damping: 34),
    snapBackSpring: SpringDescription(mass: 2.0, stiffness: 250, damping: 36),
    pressedScale: 0.89,
  );

  /// Spring used for press-down squish and release bounce.
  final SpringDescription pressSpring;

  /// Spring used for layout and state morphing transitions.
  final SpringDescription morphSpring;

  /// Spring used when a held gesture snaps back on early release.
  final SpringDescription snapBackSpring;

  /// Default scale factor while pressed (e.g. `0.93`).
  final double pressedScale;

  /// Default vertical downward travel (in logical pixels) while pressed.
  ///
  /// Defaults to `0.0` so flat surfaces (list rows, nav icons) stay crisp;
  /// set to `1.5–2.5` globally or per-widget for elevated 3D keycap surfaces.
  final double pressDepth;

  /// Default opacity factor while pressed (defaults to `1.0` for zero color
  /// wash-out).
  final double pressedOpacity;

  /// Returns a copy of this feel with the specified fields replaced.
  TactileFeel copyWith({
    SpringDescription? pressSpring,
    SpringDescription? morphSpring,
    SpringDescription? snapBackSpring,
    double? pressedScale,
    double? pressDepth,
    double? pressedOpacity,
  }) {
    return TactileFeel(
      pressSpring: pressSpring ?? this.pressSpring,
      morphSpring: morphSpring ?? this.morphSpring,
      snapBackSpring: snapBackSpring ?? this.snapBackSpring,
      pressedScale: pressedScale ?? this.pressedScale,
      pressDepth: pressDepth ?? this.pressDepth,
      pressedOpacity: pressedOpacity ?? this.pressedOpacity,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TactileFeel &&
        _springEquals(other.pressSpring, pressSpring) &&
        _springEquals(other.morphSpring, morphSpring) &&
        _springEquals(other.snapBackSpring, snapBackSpring) &&
        other.pressedScale == pressedScale &&
        other.pressDepth == pressDepth &&
        other.pressedOpacity == pressedOpacity;
  }

  @override
  int get hashCode => Object.hash(
    pressSpring.mass,
    pressSpring.stiffness,
    pressSpring.damping,
    morphSpring.mass,
    morphSpring.stiffness,
    morphSpring.damping,
    snapBackSpring.mass,
    snapBackSpring.stiffness,
    snapBackSpring.damping,
    pressedScale,
    pressDepth,
    pressedOpacity,
  );

  static bool _springEquals(SpringDescription a, SpringDescription b) {
    return a.mass == b.mass &&
        a.stiffness == b.stiffness &&
        a.damping == b.damping;
  }
}
