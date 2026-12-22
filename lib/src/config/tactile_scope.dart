import 'package:flutter/widgets.dart';

import 'tactile_config.dart';

/// Inherited scope providing [TactileConfig] (physics presets, haptics,
/// micro-audio, and reduced-motion settings) to descendant `tactile_kit`
/// primitives.
///
/// Wrapping your app in [TactileScope] is optional — if omitted, primitives
/// fall back to `const TactileConfig()`.
class TactileScope extends InheritedWidget {
  /// Creates a [TactileScope] providing [config] to [child].
  const TactileScope({
    super.key,
    required this.config,
    required super.child,
  });

  /// Active tactile configuration for this subtree.
  final TactileConfig config;

  /// Returns the nearest [TactileConfig] ancestor and subscribes [context]
  /// to updates, or returns `const TactileConfig()` when no [TactileScope]
  /// is present in the widget tree.
  static TactileConfig of(BuildContext context) {
    return maybeOf(context) ?? const TactileConfig();
  }

  /// Reads the nearest [TactileConfig] ancestor **without** registering an
  /// [InheritedWidget] dependency.
  ///
  /// Safe to call inside event handlers, timers, `didUpdateWidget`, and
  /// animation listeners.
  static TactileConfig read(BuildContext context) {
    return context.getInheritedWidgetOfExactType<TactileScope>()?.config ??
        const TactileConfig();
  }

  /// Returns the nearest [TactileConfig] ancestor, or `null` if none exists.
  static TactileConfig? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<TactileScope>()?.config;
  }

  @override
  bool updateShouldNotify(TactileScope oldWidget) {
    return oldWidget.config != config;
  }
}
