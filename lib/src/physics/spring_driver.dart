import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Thin helper around an unbounded [AnimationController] that runs
/// velocity-preserving [SpringSimulation]s.
class SpringDriver {
  /// Creates a [SpringDriver] initialized at [initialValue].
  SpringDriver({
    required TickerProvider vsync,
    double initialValue = 0.0,
    this.tolerance = const Tolerance(distance: 0.0005, velocity: 0.005),
  }) : controller = AnimationController.unbounded(
         vsync: vsync,
         value: initialValue,
       );

  /// Underlying unbounded animation controller.
  final AnimationController controller;

  /// Stopping tolerance for spring simulations.
  final Tolerance tolerance;

  /// Current simulated value.
  double get value => controller.value;

  /// Current velocity in units per second.
  double get velocity => controller.velocity;

  /// Animates toward [target] using [spring], preserving current velocity.
  ///
  /// When [snap] is `true` (e.g., in reduced-motion mode), immediately jumps
  /// to [target] without starting a simulation.
  TickerFuture? animateTo(
    double target, {
    required SpringDescription spring,
    double? initialVelocity,
    bool snap = false,
  }) {
    if (!target.isFinite) return null;
    if (snap) {
      controller.value = target;
      return null;
    }

    final rawVelocity = initialVelocity ?? controller.velocity;
    final velocityToUse = rawVelocity.isFinite ? rawVelocity : 0.0;
    if ((controller.value - target).abs() <= tolerance.distance &&
        velocityToUse.abs() <= tolerance.velocity) {
      controller.value = target;
      return null;
    }

    final simulation = SpringSimulation(
      spring,
      controller.value,
      target,
      velocityToUse,
      tolerance: tolerance,
    );
    return controller.animateWith(simulation);
  }

  /// Applies an instantaneous [velocity] impulse while pulling toward [target].
  ///
  /// Useful for physical spring shakes (e.g., error feedback on `MorphButton`).
  TickerFuture? impulse(
    double velocity, {
    double target = 0.0,
    required SpringDescription spring,
    bool snap = false,
  }) {
    if (!target.isFinite || !velocity.isFinite) return null;
    if (snap) {
      controller.value = target;
      return null;
    }
    final simulation = SpringSimulation(
      spring,
      controller.value,
      target,
      velocity,
      tolerance: tolerance,
    );
    return controller.animateWith(simulation);
  }

  /// Immediately sets [value] and stops any running simulation.
  void jumpTo(double value) {
    if (!value.isFinite) return;
    controller.value = value;
  }

  /// Releases the underlying [AnimationController].
  void dispose() {
    controller.dispose();
  }
}
