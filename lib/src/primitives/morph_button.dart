import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../config/tactile_scope.dart';
import '../feedback/tactile_event.dart';
import '../physics/spring_driver.dart';
import 'tactile_press.dart';

/// Semantic lifecycle states supported by [MorphButton].
enum MorphState {
  /// Default interactive resting state.
  idle,

  /// Asynchronous work in progress (typically displays a compact spinner).
  loading,

  /// Action completed successfully (triggers confirmation feedback).
  success,

  /// Action failed (triggers horizontal spring shake and error feedback).
  error,
}

/// Smoothly spring-morphs size and content across [MorphState.idle],
/// [MorphState.loading], [MorphState.success], and [MorphState.error] with
/// zero layout jump, synced haptics, and physical error shake.
///
/// You own 100% of the visual design via [builder] (and optional
/// [decorationBuilder]).
class MorphButton extends StatefulWidget {
  /// Creates a [MorphButton].
  const MorphButton({
    super.key,
    required this.state,
    required this.builder,
    this.onTap,
    this.decorationBuilder,
    this.padding,
    this.enabled = true,
    this.allowTapWhileLoading = false,
    this.morphSpring,
    this.shakeSpring = const SpringDescription(
      mass: 1.0,
      stiffness: 2000,
      damping: 13,
    ),
    this.shakeVelocity = 850.0,
    this.tapFeedback = TactileEvent.tap,
    this.successFeedback = TactileEvent.confirm,
    this.errorFeedback = TactileEvent.error,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.hardEdge,
    this.contentTransitionBuilder,
    this.contentTransitionDuration = const Duration(milliseconds: 180),
    this.decorationDuration = const Duration(milliseconds: 220),
    this.semanticLabel,
  });

  /// Current button state driving size morphing, content transition, and
  /// synced feedback.
  final MorphState state;

  /// Builds the child content for each [MorphState].
  final Widget Function(BuildContext context, MorphState state) builder;

  /// Optional tap handler. Disabled automatically while [state] is
  /// [MorphState.loading] unless [allowTapWhileLoading] is `true`.
  final VoidCallback? onTap;

  /// Optional builder for an animated container decoration wrapping the
  /// morphing content. Omit to style everything inside [builder] or an outer
  /// widget.
  final BoxDecoration? Function(BuildContext context, MorphState state)?
  decorationBuilder;

  /// Optional inner padding applied inside the morphing surface.
  final EdgeInsetsGeometry? padding;

  /// Whether tap interactions are enabled.
  final bool enabled;

  /// Whether taps should still fire when [state] is [MorphState.loading].
  final bool allowTapWhileLoading;

  /// Spring used for width and height morphing. Defaults to the nearest
  /// `TactileScope`'s `feel.morphSpring`.
  final SpringDescription? morphSpring;

  /// Spring used for the horizontal error head-shake impulse.
  final SpringDescription shakeSpring;

  /// Initial horizontal velocity (px/s) applied on entering [MorphState.error].
  final double shakeVelocity;

  /// Feedback fired when the user presses the button.
  final TactileEvent tapFeedback;

  /// Feedback fired when [state] transitions to [MorphState.success].
  final TactileEvent successFeedback;

  /// Feedback fired when [state] transitions to [MorphState.error].
  final TactileEvent errorFeedback;

  /// Alignment of content inside the morphing bounds.
  final AlignmentGeometry alignment;

  /// Clip behavior during size morphing.
  ///
  /// Defaults to [Clip.hardEdge] so text stays neatly inside the morphing pill.
  /// Set to [Clip.none] if a child renders overflowing effects such as
  /// confetti bursts, sparkles, or outer glows.
  final Clip clipBehavior;

  /// Optional custom transition builder for swapping content between states.
  /// Defaults to a staggered fade + micro-scale (`0.90 → 1.0`).
  final AnimatedSwitcherTransitionBuilder? contentTransitionBuilder;

  /// Duration for content swap transitions between states.
  final Duration contentTransitionDuration;

  /// Duration for optional [decorationBuilder] transitions.
  final Duration decorationDuration;

  /// Optional semantic label for accessibility.
  final String? semanticLabel;

  @override
  State<MorphButton> createState() => _MorphButtonState();
}

class _MorphButtonState extends State<MorphButton>
    with SingleTickerProviderStateMixin {
  late final SpringDriver _shakeDriver;
  GlobalKey _currentStateKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _shakeDriver = SpringDriver(
      vsync: this,
      initialValue: 0.0,
      tolerance: const Tolerance(distance: 0.1, velocity: 0.5),
    );
  }

  @override
  void didUpdateWidget(MorphButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _currentStateKey = GlobalKey();
      final config = TactileScope.read(context);
      final feedback = config.toFeedback();
      final reduceMotion = config.readReduceMotion(context);

      if (widget.state == MorphState.success &&
          widget.successFeedback != TactileEvent.none) {
        unawaited(feedback.trigger(widget.successFeedback));
      } else if (widget.state == MorphState.error) {
        if (widget.errorFeedback != TactileEvent.none) {
          unawaited(feedback.trigger(widget.errorFeedback));
        }
        _shakeDriver.impulse(
          widget.shakeVelocity,
          target: 0.0,
          spring: widget.shakeSpring,
          snap: reduceMotion,
        );
      }
    }
  }

  @override
  void dispose() {
    _shakeDriver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = TactileScope.of(context);
    final reduceMotion = config.resolveReduceMotion(context);
    final morphSpring = widget.morphSpring ?? config.feel.morphSpring;
    final canTap =
        widget.enabled &&
        widget.onTap != null &&
        (widget.state != MorphState.loading || widget.allowTapWhileLoading);

    Widget content = AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : widget.contentTransitionDuration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: <Widget>[
            // Measure only currentChild so size morphing begins on frame 0
            // without LayoutBuilder (preserving IntrinsicWidth/Height support).
            for (final previous in previousChildren)
              Positioned.fill(
                child: OverflowBox(
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  alignment: Alignment.center,
                  child: IgnorePointer(child: previous),
                ),
              ),
            if (currentChild != null) currentChild,
          ],
        );
      },
      transitionBuilder: (child, animation) {
        if (reduceMotion) return child;
        if (widget.contentTransitionBuilder != null) {
          return widget.contentTransitionBuilder!(child, animation);
        }
        final isIncoming = child.key == _currentStateKey;
        if (!isIncoming) {
          // Clear outgoing content rapidly in the first ~38% of the transition
          // so wide labels never collide with a shrinking circular spinner.
          final fadeOut = animation.drive(
            CurveTween(
              curve: const Interval(0.62, 1.0, curve: Curves.easeInCubic),
            ),
          );
          return FadeTransition(opacity: fadeOut, child: child);
        }
        final fadeIn = animation.drive(
          CurveTween(
            curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
          ),
        );
        return FadeTransition(
          opacity: fadeIn,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(fadeIn),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(
        key: _currentStateKey,
        child: widget.builder(context, widget.state),
      ),
    );

    if (widget.padding != null) {
      content = Padding(padding: widget.padding!, child: content);
    }

    Widget morphed = SpringAnimatedSize(
      spring: morphSpring,
      reduceMotion: reduceMotion,
      alignment: widget.alignment,
      clipBehavior: widget.clipBehavior,
      child: content,
    );

    if (widget.decorationBuilder != null) {
      final decoration =
          widget.decorationBuilder!(context, widget.state) ??
          const BoxDecoration();
      morphed = AnimatedContainer(
        duration: reduceMotion ? Duration.zero : widget.decorationDuration,
        curve: Curves.easeOutCubic,
        decoration: decoration,
        clipBehavior: widget.clipBehavior,
        child: morphed,
      );
    }

    return AnimatedBuilder(
      animation: _shakeDriver.controller,
      child: TactilePress(
        onTap: canTap ? widget.onTap : null,
        enabled: canTap,
        pressFeedback: widget.tapFeedback,
        semanticLabel: widget.semanticLabel,
        child: morphed,
      ),
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_shakeDriver.value, 0),
          child: child,
        );
      },
    );
  }
}

/// Velocity-preserving spring size transition widget.
///
/// Unlike Flutter's curve-based `AnimatedSize`, [SpringAnimatedSize] animates
/// width and height with interruptible [SpringSimulation]s that preserve
/// velocity across rapid layout changes and support intrinsic/dry layout.
class SpringAnimatedSize extends StatefulWidget {
  /// Creates a [SpringAnimatedSize] around [child].
  const SpringAnimatedSize({
    super.key,
    required this.child,
    this.spring = const SpringDescription(
      mass: 1.0,
      stiffness: 420,
      damping: 30,
    ),
    this.reduceMotion = false,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.hardEdge,
  });

  /// Spring used to animate width and height changes.
  final SpringDescription spring;

  /// When `true`, snaps immediately to new sizes without animating.
  final bool reduceMotion;

  /// Alignment of [child] inside the morphing bounds.
  final AlignmentGeometry alignment;

  /// Clip behavior when the animated bounds are smaller than [child].
  final Clip clipBehavior;

  /// The widget whose size changes are animated.
  final Widget child;

  @override
  State<SpringAnimatedSize> createState() => _SpringAnimatedSizeState();
}

class _SpringAnimatedSizeState extends State<SpringAnimatedSize>
    with TickerProviderStateMixin {
  late final SpringDriver _widthDriver;
  late final SpringDriver _heightDriver;
  bool _hasInitialSize = false;
  Size _targetSize = Size.zero;

  @override
  void initState() {
    super.initState();
    const pixelTolerance = Tolerance(distance: 0.25, velocity: 1.0);
    _widthDriver = SpringDriver(vsync: this, tolerance: pixelTolerance);
    _heightDriver = SpringDriver(vsync: this, tolerance: pixelTolerance);
  }

  @override
  void dispose() {
    _widthDriver.dispose();
    _heightDriver.dispose();
    super.dispose();
  }

  void _handleChildSizeChanged(Size newSize) {
    if (!newSize.width.isFinite || !newSize.height.isFinite) return;
    if (!_hasInitialSize) {
      _hasInitialSize = true;
      _targetSize = newSize;
      _widthDriver.jumpTo(newSize.width);
      _heightDriver.jumpTo(newSize.height);
      return;
    }

    if (newSize == _targetSize) return;
    _targetSize = newSize;
    _widthDriver.animateTo(
      newSize.width,
      spring: widget.spring,
      snap: widget.reduceMotion,
    );
    _heightDriver.animateTo(
      newSize.height,
      spring: widget.spring,
      snap: widget.reduceMotion,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SpringSizeRenderObjectWidget(
      widthListenable: _widthDriver.controller,
      heightListenable: _heightDriver.controller,
      onChildSize: _handleChildSizeChanged,
      alignment: widget.alignment.resolve(Directionality.maybeOf(context)),
      clipBehavior: widget.clipBehavior,
      child: widget.child,
    );
  }
}

class _SpringSizeRenderObjectWidget extends SingleChildRenderObjectWidget {
  const _SpringSizeRenderObjectWidget({
    required this.widthListenable,
    required this.heightListenable,
    required this.onChildSize,
    required this.alignment,
    required this.clipBehavior,
    required super.child,
  });

  final Animation<double> widthListenable;
  final Animation<double> heightListenable;
  final ValueChanged<Size> onChildSize;
  final Alignment alignment;
  final Clip clipBehavior;

  @override
  _RenderSpringSize createRenderObject(BuildContext context) {
    return _RenderSpringSize(
      widthListenable: widthListenable,
      heightListenable: heightListenable,
      onChildSize: onChildSize,
      alignment: alignment,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _RenderSpringSize renderObject) {
    renderObject
      ..widthListenable = widthListenable
      ..heightListenable = heightListenable
      ..onChildSize = onChildSize
      ..alignment = alignment
      ..clipBehavior = clipBehavior;
  }
}

class _RenderSpringSize extends RenderShiftedBox {
  _RenderSpringSize({
    required Animation<double> widthListenable,
    required Animation<double> heightListenable,
    required this.onChildSize,
    required Alignment alignment,
    required Clip clipBehavior,
  }) : _widthListenable = widthListenable,
       _heightListenable = heightListenable,
       _alignment = alignment,
       _clipBehavior = clipBehavior,
       super(null);

  Animation<double> _widthListenable;
  Animation<double> _heightListenable;
  ValueChanged<Size> onChildSize;
  Alignment _alignment;
  Clip _clipBehavior;
  bool _isInPerformLayout = false;
  bool _hasLayout = false;
  final LayerHandle<ClipRectLayer> _clipRectLayer =
      LayerHandle<ClipRectLayer>();

  void _handleAnimationTick() {
    if (!_isInPerformLayout) {
      markNeedsLayout();
    }
  }

  set widthListenable(Animation<double> value) {
    if (_widthListenable == value) return;
    if (attached) _widthListenable.removeListener(_handleAnimationTick);
    _widthListenable = value;
    if (attached) _widthListenable.addListener(_handleAnimationTick);
  }

  set heightListenable(Animation<double> value) {
    if (_heightListenable == value) return;
    if (attached) _heightListenable.removeListener(_handleAnimationTick);
    _heightListenable = value;
    if (attached) _heightListenable.addListener(_handleAnimationTick);
  }

  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  set clipBehavior(Clip value) {
    if (_clipBehavior == value) return;
    _clipBehavior = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widthListenable.addListener(_handleAnimationTick);
    _heightListenable.addListener(_handleAnimationTick);
  }

  @override
  void detach() {
    _widthListenable.removeListener(_handleAnimationTick);
    _heightListenable.removeListener(_handleAnimationTick);
    super.detach();
  }

  @override
  void dispose() {
    _clipRectLayer.layer = null;
    super.dispose();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    if (!_hasLayout) {
      return constraints.constrain(child.getDryLayout(constraints));
    }
    return constraints.constrain(
      Size(
        _widthListenable.value.clamp(0.0, double.infinity),
        _heightListenable.value.clamp(0.0, double.infinity),
      ),
    );
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }

    child.layout(constraints, parentUsesSize: true);
    final childSize = child.size;
    _hasLayout = true;

    _isInPerformLayout = true;
    try {
      onChildSize(childSize);
    } finally {
      _isInPerformLayout = false;
    }

    final animatedWidth = _widthListenable.value.clamp(0.0, double.infinity);
    final animatedHeight = _heightListenable.value.clamp(0.0, double.infinity);

    size = constraints.constrain(Size(animatedWidth, animatedHeight));

    final childParentData = child.parentData! as BoxParentData;
    childParentData.offset = _alignment
        .inscribe(childSize, Offset.zero & size)
        .topLeft;
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    if (_clipBehavior == Clip.none) return null;
    return Offset.zero & size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) {
      _clipRectLayer.layer = null;
      return;
    }

    if (_clipBehavior == Clip.none) {
      _clipRectLayer.layer = null;
      super.paint(context, offset);
      return;
    }

    final childSize = child.size;
    final needsClip =
        childSize.width > size.width + 0.5 ||
        childSize.height > size.height + 0.5;
    if (!needsClip) {
      _clipRectLayer.layer = null;
      super.paint(context, offset);
      return;
    }

    _clipRectLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      clipBehavior: _clipBehavior,
      oldLayer: _clipRectLayer.layer,
    );
  }
}
