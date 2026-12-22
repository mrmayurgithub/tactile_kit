import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../config/tactile_scope.dart';
import '../feedback/tactile_event.dart';
import '../physics/spring_driver.dart';

/// Builder signature for [TactilePress.builder], providing the live spring
/// [pressProgress] (`0.0` at rest to `1.0` at full press) so custom surfaces
/// can compress shadows, elevation, or surface tint in sync with the squish.
typedef TactilePressBuilder =
    Widget Function(BuildContext context, double pressProgress);

/// Wraps any custom [child] widget with interruptible spring-physics press
/// squish, release bounce, and synced tactile feedback.
///
/// `TactilePress` imposes zero visual styling — your child controls 100% of
/// colors, borders, typography, and layout. Use [TactilePress.builder] when
/// you also want spring-synced elevation, shadow, or surface tint compression.
class TactilePress extends StatefulWidget {
  /// Creates a [TactilePress] wrapper around [child].
  const TactilePress({
    super.key,
    required Widget this.child,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.scaleDown,
    this.pressDepth,
    this.pressedOpacity,
    this.spring,
    this.pressFeedback = TactileEvent.tap,
    this.releaseFeedback = TactileEvent.none,
    this.alignment = Alignment.center,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.semanticLabel,
  }) : builder = null,
       assert(
         scaleDown == null || (scaleDown > 0 && scaleDown <= 1.0),
         'scaleDown must be in (0, 1.0].',
       ),
       assert(
         pressDepth == null || pressDepth >= 0,
         'pressDepth must be >= 0.',
       ),
       assert(
         pressedOpacity == null ||
             (pressedOpacity >= 0 && pressedOpacity <= 1.0),
         'pressedOpacity must be in [0, 1.0].',
       );

  /// Creates a [TactilePress] whose [builder] receives the live spring
  /// `pressProgress` (`0.0` at rest, `1.0` at full press) for shadow, light,
  /// or surface compression synced with the press spring.
  const TactilePress.builder({
    super.key,
    required TactilePressBuilder this.builder,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.scaleDown,
    this.pressDepth,
    this.pressedOpacity,
    this.spring,
    this.pressFeedback = TactileEvent.tap,
    this.releaseFeedback = TactileEvent.none,
    this.alignment = Alignment.center,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.semanticLabel,
  }) : child = null,
       assert(
         scaleDown == null || (scaleDown > 0 && scaleDown <= 1.0),
         'scaleDown must be in (0, 1.0].',
       ),
       assert(
         pressDepth == null || pressDepth >= 0,
         'pressDepth must be >= 0.',
       ),
       assert(
         pressedOpacity == null ||
             (pressedOpacity >= 0 && pressedOpacity <= 1.0),
         'pressedOpacity must be in [0, 1.0].',
       );

  /// The widget to wrap with tactile press physics.
  final Widget? child;

  /// Optional builder receiving spring-driven `pressProgress` in `[0.0, 1.0]`.
  final TactilePressBuilder? builder;

  /// Called when the user completes a tap on this widget.
  final VoidCallback? onTap;

  /// Called when the user long-presses this widget.
  final VoidCallback? onLongPress;

  /// Whether interactions are enabled.
  ///
  /// Interaction is also disabled when both [onTap] and [onLongPress] are
  /// `null`.
  final bool enabled;

  /// Scale factor applied while pressed. Defaults to the nearest
  /// `TactileScope`'s `feel.pressedScale`.
  final double? scaleDown;

  /// Vertical downward travel (in logical pixels) as the surface depresses
  /// into its shadow on press. Defaults to the nearest `TactileScope`'s
  /// `feel.pressDepth` (`0.0` by default).
  final double? pressDepth;

  /// Opacity applied while pressed. Defaults to the nearest `TactileScope`'s
  /// `feel.pressedOpacity` (`1.0` by default).
  final double? pressedOpacity;

  /// Spring description used for both press-down and release recoil.
  /// Defaults to the nearest `TactileScope`'s `feel.pressSpring`.
  final SpringDescription? spring;

  /// Tactile feedback triggered on press-down.
  final TactileEvent pressFeedback;

  /// Tactile feedback triggered on confirmed tap release.
  final TactileEvent releaseFeedback;

  /// Transform alignment for the press scale effect.
  final AlignmentGeometry alignment;

  /// Hit test behavior passed to the underlying [GestureDetector].
  final HitTestBehavior hitTestBehavior;

  /// Optional semantic label for accessibility.
  final String? semanticLabel;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress>
    with SingleTickerProviderStateMixin {
  static const Duration _minQuickTapHold = Duration(milliseconds: 65);
  static const Duration _scrollablePressDelay = Duration(milliseconds: 40);

  late final SpringDriver _scaleDriver;
  bool _isPressed = false;
  int? _activePointer;
  Offset? _downPosition;
  Timer? _releaseTimer;
  Timer? _scrollDeferTimer;

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  @override
  void initState() {
    super.initState();
    _scaleDriver = SpringDriver(vsync: this, initialValue: 1.0);
  }

  @override
  void didUpdateWidget(TactilePress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInteractive) {
      _cancelTimers();
      _activePointer = null;
      _downPosition = null;
      _releaseImmediate();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    _scaleDriver.dispose();
    super.dispose();
  }

  void _cancelReleaseTimer() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
  }

  void _cancelScrollDeferTimer() {
    _scrollDeferTimer?.cancel();
    _scrollDeferTimer = null;
  }

  void _cancelTimers() {
    _cancelReleaseTimer();
    _cancelScrollDeferTimer();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_isInteractive || _activePointer != null) return;
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    _activePointer = event.pointer;
    _downPosition = event.position;
    final hadPendingRelease = _releaseTimer != null;
    _cancelTimers();

    if (context.findAncestorStateOfType<ScrollableState>() != null) {
      // Inside a Scrollable, defer squish and pressFeedback briefly so scroll
      // drags do not trigger phantom dips or haptics before the gesture arena
      // resolves.
      _scrollDeferTimer = Timer(_scrollablePressDelay, () {
        _scrollDeferTimer = null;
        if (!mounted || _activePointer != event.pointer) return;
        _pressDown(forceRestart: hadPendingRelease);
      });
      return;
    }

    _pressDown(forceRestart: hadPendingRelease);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _downPosition == null) return;
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _activePointer = null;
      _downPosition = null;
      _cancelTimers();
      _releaseImmediate();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    if (_scrollDeferTimer != null) {
      // Fast tap inside a Scrollable completed before the defer timer fired:
      // run the quick-tap dip so fast taps still feel responsive.
      _cancelScrollDeferTimer();
      _pressDown(forceRestart: true);
    }
    _scheduleOrFinishRelease();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _cancelTimers();
    _releaseImmediate();
  }

  void _handleTapUp(TapUpDetails details) {
    if (!_isInteractive) return;
    if (widget.releaseFeedback != TactileEvent.none) {
      final config = TactileScope.read(context);
      unawaited(config.toFeedback().trigger(widget.releaseFeedback));
    }
    if (_isPressed && _activePointer == null && _releaseTimer == null) {
      _scheduleOrFinishRelease();
    }
  }

  void _handleKeyboardActivate() {
    if (!_isInteractive || widget.onTap == null) return;
    _activePointer = null;
    _downPosition = null;
    _cancelTimers();
    _pressDown(forceRestart: true);
    if (widget.releaseFeedback != TactileEvent.none) {
      unawaited(
        TactileScope.read(context).toFeedback().trigger(widget.releaseFeedback),
      );
    }
    _scheduleOrFinishRelease();
    widget.onTap?.call();
  }

  void _handleCancel() {
    _activePointer = null;
    _downPosition = null;
    _cancelTimers();
    _releaseImmediate();
  }

  void _pressDown({bool forceRestart = false}) {
    if (!_isInteractive || (_isPressed && !forceRestart)) return;
    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final targetScale = widget.scaleDown ?? config.feel.pressedScale;
    final spring = widget.spring ?? config.feel.pressSpring;
    final needsRebuild =
        (widget.pressedOpacity ?? config.feel.pressedOpacity) < 1.0 ||
        (1.0 - targetScale) <= 0.0001;

    if (!_isPressed) {
      if (needsRebuild) {
        setState(() => _isPressed = true);
      } else {
        _isPressed = true;
      }
    }
    _scaleDriver.animateTo(
      reduceMotion ? 1.0 : targetScale,
      spring: spring,
      snap: reduceMotion,
    );

    if (widget.pressFeedback != TactileEvent.none) {
      unawaited(config.toFeedback().trigger(widget.pressFeedback));
    }
  }

  void _scheduleOrFinishRelease() {
    if (!_isPressed) return;
    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final targetScale = widget.scaleDown ?? config.feel.pressedScale;
    final travel = 1.0 - targetScale;
    final threshold = targetScale + travel * 0.25;

    // On quick taps (e.g. inside ListView), keep animating toward targetScale
    // briefly before rebounding so fast taps still produce a physical dip.
    if (!reduceMotion && travel > 0.001 && _scaleDriver.value > threshold) {
      _cancelReleaseTimer();
      _releaseTimer = Timer(_minQuickTapHold, () {
        _releaseTimer = null;
        if (!mounted) return;
        _releaseImmediate();
      });
      return;
    }

    _releaseImmediate();
  }

  void _releaseImmediate() {
    if (!_isPressed) return;
    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final targetScale = widget.scaleDown ?? config.feel.pressedScale;
    final spring = widget.spring ?? config.feel.pressSpring;
    final needsRebuild =
        (widget.pressedOpacity ?? config.feel.pressedOpacity) < 1.0 ||
        (1.0 - targetScale) <= 0.0001;

    if (needsRebuild) {
      setState(() => _isPressed = false);
    } else {
      _isPressed = false;
    }
    _scaleDriver.animateTo(1.0, spring: spring, snap: reduceMotion);
  }

  @override
  Widget build(BuildContext context) {
    final config = TactileScope.of(context);
    final effectivePressedOpacity =
        widget.pressedOpacity ?? config.feel.pressedOpacity;
    final targetOpacity = _isPressed ? effectivePressedOpacity : 1.0;

    final targetScale = widget.scaleDown ?? config.feel.pressedScale;
    final travel = 1.0 - targetScale;
    final reduceMotion = config.resolveReduceMotion(context);

    Widget content = AnimatedBuilder(
      animation: _scaleDriver.controller,
      child: widget.child,
      builder: (context, child) {
        final pressProgress = travel > 0.0001
            ? ((1.0 - _scaleDriver.value) / travel).clamp(0.0, 1.0)
            : (_isPressed ? 1.0 : 0.0);
        final builtChild = widget.builder != null
            ? widget.builder!(context, pressProgress)
            : child;
        final depth = widget.pressDepth ?? config.feel.pressDepth;
        final dy = reduceMotion ? 0.0 : depth * pressProgress;
        final scale = _scaleDriver.value;
        final matrix = Matrix4.diagonal3Values(scale, scale, 1.0)
          ..setTranslationRaw(0.0, dy, 0.0);
        return Transform(
          alignment: widget.alignment,
          transform: matrix,
          child: builtChild,
        );
      },
    );

    if (effectivePressedOpacity < 1.0) {
      content = AnimatedOpacity(
        opacity: targetOpacity,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 90),
        child: content,
      );
    }

    return Semantics(
      button: widget.onTap != null,
      enabled: _isInteractive,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: _isInteractive,
        mouseCursor: _isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _handleKeyboardActivate();
              return null;
            },
          ),
        },
        child: Listener(
          behavior: widget.hitTestBehavior,
          onPointerDown: _isInteractive ? _handlePointerDown : null,
          onPointerMove: _isInteractive ? _handlePointerMove : null,
          onPointerUp: _isInteractive ? _handlePointerUp : null,
          onPointerCancel: _isInteractive ? _handlePointerCancel : null,
          child: GestureDetector(
            behavior: widget.hitTestBehavior,
            onTapUp: _isInteractive && widget.onTap != null
                ? _handleTapUp
                : null,
            onTapCancel: _isInteractive && widget.onTap != null
                ? _handleCancel
                : null,
            onTap: _isInteractive ? widget.onTap : null,
            onLongPress: _isInteractive ? widget.onLongPress : null,
            onLongPressCancel: _isInteractive && widget.onLongPress != null
                ? _handleCancel
                : null,
            child: content,
          ),
        ),
      ),
    );
  }
}
