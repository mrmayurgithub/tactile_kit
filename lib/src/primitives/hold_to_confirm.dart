import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../config/tactile_scope.dart';
import '../feedback/tactile_event.dart';
import '../physics/spring_driver.dart';

/// Builder signature for [HoldToConfirm], providing the current hold
/// [progress] in `[0.0, 1.0]` and whether the user is actively holding.
typedef HoldToConfirmBuilder =
    Widget Function(BuildContext context, double progress, bool isHolding);

/// Reason a [HoldToConfirm] interaction ended without confirming.
enum HoldCancelReason {
  /// User tapped quickly (below the hold threshold) instead of holding.
  shortTap,

  /// User held past the threshold but released before reaching `1.0`.
  releasedEarly,

  /// User dragged their finger beyond `dragSlop` while holding.
  draggedOff,

  /// The pointer sequence was canceled by the system or a parent gesture.
  pointerCanceled,

  /// The widget was disabled mid-hold.
  disabled,
}

/// Telemetry details reported when a [HoldToConfirm] gesture cancels.
class HoldCancelDetails {
  /// Creates [HoldCancelDetails].
  const HoldCancelDetails({required this.progress, required this.reason});

  /// Normalized hold progress (`0.0` to `1.0`) reached before cancellation.
  final double progress;

  /// Why the hold did not reach completion.
  final HoldCancelReason reason;
}

/// Press-and-hold confirmation primitive with escalating haptic detents and
/// interruptible spring snap-back on early release.
///
/// Ideal for high-stakes financial or destructive actions (for example,
/// *"Hold to Pay ₹470"* or *"Hold to Delete"*) without jarring confirmation
/// dialogs. You control 100% of the visual rendering via [builder].
class HoldToConfirm extends StatefulWidget {
  /// Creates a [HoldToConfirm] primitive.
  const HoldToConfirm({
    super.key,
    required this.builder,
    this.duration = const Duration(milliseconds: 1200),
    this.hapticSteps = 5,
    this.acceleratingDetents = true,
    this.dragSlop = 36.0,
    this.onConfirmed,
    this.onCancel,
    this.onCancelDetails,
    this.onShortTap,
    this.onHoldStart,
    this.enabled = true,
    this.resetAfterConfirm = true,
    this.allowInstantKeyboardConfirm = false,
    this.scaleWhileHolding = 0.965,
    this.confirmPopVelocity = 1.6,
    this.snapBackSpring,
    this.pressSpring,
    this.startFeedback = TactileEvent.tap,
    this.stepFeedback = TactileEvent.tick,
    this.confirmFeedback = TactileEvent.confirm,
    this.cancelFeedback = TactileEvent.thud,
    this.alignment = Alignment.center,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.semanticLabel,
  }) : assert(duration >= Duration.zero, 'duration must be >= Duration.zero.'),
       assert(hapticSteps >= 0, 'hapticSteps must be >= 0.'),
       assert(dragSlop >= 0, 'dragSlop must be >= 0.'),
       assert(
         scaleWhileHolding > 0 && scaleWhileHolding <= 1.0,
         'scaleWhileHolding must be in (0, 1.0].',
       );

  /// Builds the visual surface for the current hold [progress] (`0.0` to `1.0`)
  /// and holding state.
  final HoldToConfirmBuilder builder;

  /// Total time the user must hold to reach confirmation (`1.0`).
  final Duration duration;

  /// Number of tactile intervals across the hold duration.
  ///
  /// For example, `5` fires 4 escalating [stepFeedback] ticks before
  /// [confirmFeedback] at 100%. Set to `0` or `1` to disable intermediate
  /// ticks.
  final int hapticSteps;

  /// When `true` (default), intermediate detent ticks accelerate as progress
  /// approaches `1.0`, building physical anticipation instead of firing at
  /// flat linear intervals.
  final bool acceleratingDetents;

  /// Maximum pointer drift (in logical pixels) tolerated before canceling an
  /// active hold. Defaults to `36.0`.
  final double dragSlop;

  /// Called once when the hold reaches `1.0`.
  final VoidCallback? onConfirmed;

  /// Called when the user releases or cancels after crossing the hold
  /// threshold but before reaching `1.0`.
  final VoidCallback? onCancel;

  /// Called with structured [HoldCancelDetails] (progress + [HoldCancelReason])
  /// whenever a hold ends without confirming, including quick taps and drags.
  final ValueChanged<HoldCancelDetails>? onCancelDetails;

  /// Called when the user quickly taps instead of holding (below the minimum
  /// hold threshold), ideal for showing a *"Press and hold"* discoverability
  /// hint.
  final VoidCallback? onShortTap;

  /// Called when the user begins holding.
  final VoidCallback? onHoldStart;

  /// Whether holding interactions are enabled.
  final bool enabled;

  /// Whether progress springs back to `0.0` immediately after confirmation.
  ///
  /// Set to `false` when composing [HoldToConfirm] inside a [MorphButton] so
  /// the filled progress bar stays latched while [MorphButton] transitions out.
  final bool resetAfterConfirm;

  /// Whether pressing `Enter`/`Space` on a focused [HoldToConfirm] immediately
  /// confirms. Defaults to `false` to prevent accidental single-keystroke
  /// payments or deletions (firing [onShortTap] instead).
  final bool allowInstantKeyboardConfirm;

  /// Subtle scale squish applied while the user is holding.
  final double scaleWhileHolding;

  /// Outward spring velocity kick applied to scale on confirmation lock-in.
  /// Set to `0.0` for a plain spring return to `1.0`.
  final double confirmPopVelocity;

  /// Spring used when snapping progress back to `0.0` on early release.
  /// Defaults to the nearest `TactileScope`'s `feel.snapBackSpring`.
  final SpringDescription? snapBackSpring;

  /// Spring used for press squish while holding.
  /// Defaults to the nearest `TactileScope`'s `feel.pressSpring`.
  final SpringDescription? pressSpring;

  /// Feedback fired when the hold begins.
  final TactileEvent startFeedback;

  /// Feedback fired at each intermediate detent step while holding.
  final TactileEvent stepFeedback;

  /// Feedback fired when the hold completes at `1.0`.
  final TactileEvent confirmFeedback;

  /// Feedback fired when the user releases early before completion.
  final TactileEvent cancelFeedback;

  /// Transform alignment for the hold scale squish.
  final AlignmentGeometry alignment;

  /// Hit test behavior passed to the underlying [Listener].
  final HitTestBehavior hitTestBehavior;

  /// Optional semantic label for accessibility.
  final String? semanticLabel;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm>
    with TickerProviderStateMixin {
  static const double _minCancelProgress = 0.04;

  late final SpringDriver _progressDriver;
  late final SpringDriver _scaleDriver;
  late final Listenable _mergedAnimation;

  bool _isHolding = false;
  int _lastStepIndex = 0;
  int? _activePointer;
  Offset? _downPosition;

  bool get _isInteractive => widget.enabled && widget.onConfirmed != null;

  @override
  void initState() {
    super.initState();
    _progressDriver = SpringDriver(vsync: this, initialValue: 0.0);
    _scaleDriver = SpringDriver(vsync: this, initialValue: 1.0);
    _mergedAnimation = Listenable.merge(<Listenable>[
      _progressDriver.controller,
      _scaleDriver.controller,
    ]);
    _progressDriver.controller.addListener(_onProgressTick);
  }

  @override
  void didUpdateWidget(HoldToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInteractive && _isHolding) {
      _activePointer = null;
      _downPosition = null;
      _cancelHold(
        fireCallbacks: false,
        reason: HoldCancelReason.disabled,
      );
    }
  }

  @override
  void dispose() {
    _progressDriver.controller.removeListener(_onProgressTick);
    _progressDriver.dispose();
    _scaleDriver.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_isInteractive || _activePointer != null) return;
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    _activePointer = event.pointer;
    _downPosition = event.position;
    _startHold();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _downPosition == null) return;
    if ((event.position - _downPosition!).distance > widget.dragSlop) {
      _activePointer = null;
      _downPosition = null;
      _cancelHold(
        fireCallbacks: true,
        reason: HoldCancelReason.draggedOff,
      );
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _cancelHold(
      fireCallbacks: true,
      reason: HoldCancelReason.releasedEarly,
    );
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _cancelHold(
      fireCallbacks: true,
      reason: HoldCancelReason.pointerCanceled,
    );
  }

  void _startHold() {
    if (!_isInteractive || _isHolding) return;

    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final pressSpring = widget.pressSpring ?? config.feel.pressSpring;

    // Always start cleanly from 0.0 if a previous confirmation is still at 1.0
    // (either latched via resetAfterConfirm: false or a same-frame re-hold).
    if (_progressDriver.value >= 1.0) {
      _progressDriver.jumpTo(0.0);
    }

    final current = _progressDriver.value.clamp(0.0, 1.0);
    _lastStepIndex = _stepIndexFor(current);

    setState(() => _isHolding = true);

    if (widget.startFeedback != TactileEvent.none) {
      unawaited(config.toFeedback().trigger(widget.startFeedback));
    }
    widget.onHoldStart?.call();
    if (!mounted) return;

    if (widget.duration.inMilliseconds <= 0) {
      _completeHold();
      return;
    }

    _scaleDriver.animateTo(
      reduceMotion ? 1.0 : widget.scaleWhileHolding,
      spring: pressSpring,
      snap: reduceMotion,
    );

    final remainingFraction = (1.0 - current).clamp(0.0, 1.0);
    final totalMs = widget.duration.inMilliseconds;
    final remainingMs = (totalMs * remainingFraction).round().clamp(1, totalMs);

    _progressDriver.controller.animateTo(
      1.0,
      duration: Duration(milliseconds: remainingMs),
      curve: Curves.linear,
    );
  }

  int _stepIndexFor(double progress) {
    if (widget.hapticSteps <= 1) return 0;
    final clamped = progress.clamp(0.0, 1.0);
    if (!widget.acceleratingDetents) {
      return (clamped * widget.hapticSteps).floor();
    }
    if (clamped >= 1.0) return widget.hapticSteps;
    final inverted =
        1.0 - math.pow(1.0 - clamped, 1.0 / 1.55).toDouble();
    return (inverted * widget.hapticSteps).floor().clamp(0, widget.hapticSteps);
  }

  void _onProgressTick() {
    if (!_isHolding) {
      // Clamp snap-back at 0.0 so underdamped springs never rebound past the
      // left edge into positive territory.
      if (_progressDriver.controller.isAnimating &&
          (_progressDriver.value < 0.0 ||
              (_progressDriver.value <= 0.0 &&
                  _progressDriver.velocity < 0.0))) {
        _progressDriver.jumpTo(0.0);
      }
      return;
    }

    final progress = _progressDriver.value.clamp(0.0, 1.0);

    if (widget.hapticSteps > 1 && progress < 1.0) {
      final stepIndex = _stepIndexFor(progress);
      if (stepIndex > _lastStepIndex && stepIndex < widget.hapticSteps) {
        _lastStepIndex = stepIndex;
        if (widget.stepFeedback != TactileEvent.none) {
          final escalatingIntensity =
              0.38 + 0.60 * (stepIndex / (widget.hapticSteps - 1));
          unawaited(
            TactileScope.read(context).toFeedback().trigger(
              widget.stepFeedback,
              intensity: escalatingIntensity.clamp(0.0, 1.0),
            ),
          );
        }
      }
    }

    if (progress >= 1.0) {
      _completeHold();
    }
  }

  void _triggerAccessibleConfirm() {
    if (!_isInteractive) return;
    _isHolding = true;
    _completeHold();
  }

  void _completeHold() {
    if (!_isHolding) return;
    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final pressSpring = widget.pressSpring ?? config.feel.pressSpring;
    final snapBackSpring = widget.snapBackSpring ?? config.feel.snapBackSpring;

    _activePointer = null;
    _downPosition = null;
    setState(() => _isHolding = false);
    _progressDriver.jumpTo(1.0);

    if (widget.confirmFeedback != TactileEvent.none) {
      unawaited(
        config.toFeedback().trigger(widget.confirmFeedback, intensity: 1.0),
      );
    }

    final effectivePopVelocity =
        reduceMotion || widget.scaleWhileHolding >= 1.0
        ? 0.0
        : widget.confirmPopVelocity;
    _scaleDriver.animateTo(
      1.0,
      spring: pressSpring,
      initialVelocity: effectivePopVelocity,
      snap: reduceMotion,
    );
    widget.onConfirmed?.call();

    if (widget.resetAfterConfirm && mounted) {
      _progressDriver.animateTo(
        0.0,
        spring: snapBackSpring,
        snap: reduceMotion,
      );
    }
  }

  void _cancelHold({
    required bool fireCallbacks,
    required HoldCancelReason reason,
  }) {
    if (!_isHolding) return;
    final config = TactileScope.read(context);
    final reduceMotion = config.readReduceMotion(context);
    final pressSpring = widget.pressSpring ?? config.feel.pressSpring;
    final snapBackSpring = widget.snapBackSpring ?? config.feel.snapBackSpring;
    final currentProgress = _progressDriver.value.clamp(0.0, 1.0);
    final isShortTap =
        reason == HoldCancelReason.releasedEarly &&
        currentProgress < _minCancelProgress;
    final effectiveReason = isShortTap ? HoldCancelReason.shortTap : reason;

    setState(() => _isHolding = false);

    if (fireCallbacks) {
      widget.onCancelDetails?.call(
        HoldCancelDetails(progress: currentProgress, reason: effectiveReason),
      );
      if (!mounted) return;

      if (isShortTap) {
        widget.onShortTap?.call();
        if (!mounted) return;
      } else if (currentProgress >= _minCancelProgress) {
        if (widget.cancelFeedback != TactileEvent.none) {
          unawaited(config.toFeedback().trigger(widget.cancelFeedback));
        }
        widget.onCancel?.call();
        if (!mounted) return;
      }
    }

    _scaleDriver.animateTo(1.0, spring: pressSpring, snap: reduceMotion);
    _progressDriver.animateTo(
      0.0,
      spring: snapBackSpring,
      initialVelocity: currentProgress < _minCancelProgress ? 0.0 : null,
      snap: reduceMotion || currentProgress <= 0.001,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.semanticLabel,
      onLongPress: _isInteractive ? _triggerAccessibleConfirm : null,
      child: FocusableActionDetector(
        enabled: _isInteractive,
        mouseCursor: _isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.allowInstantKeyboardConfirm) {
                _triggerAccessibleConfirm();
              } else {
                widget.onShortTap?.call();
              }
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
          child: AnimatedBuilder(
            animation: _mergedAnimation,
            builder: (context, _) {
              final progress = _progressDriver.value.clamp(0.0, 1.0);
              return Transform.scale(
                scale: _scaleDriver.value,
                alignment: widget.alignment,
                child: widget.builder(context, progress, _isHolding),
              );
            },
          ),
        ),
      ),
    );
  }
}
