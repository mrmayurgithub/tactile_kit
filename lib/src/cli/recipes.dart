/// Copy-paste UI recipes for the `tactile_kit` CLI.
///
/// This library is pure Dart (no `package:flutter/...` imports) so it can run
/// on the Dart VM via `dart run tactile_kit`. Each [TactileRecipe.source] is a
/// complete, standalone Flutter widget file that consumers copy into their
/// project and own outright.
library;

/// A single copy-paste recipe exposed by the `tactile_kit` CLI.
class TactileRecipe {
  /// Creates a [TactileRecipe].
  const TactileRecipe({
    required this.name,
    required this.fileName,
    required this.description,
    required this.source,
  });

  /// Stable CLI identifier (for example `keycap_button`).
  final String name;

  /// File name written into the target directory.
  final String fileName;

  /// One-line summary shown by `dart run tactile_kit list`.
  final String description;

  /// Complete Dart source for the recipe widget.
  final String source;
}

/// Returns the recipe registered under [name], or `null` when unknown.
TactileRecipe? tactileRecipeNamed(String name) {
  for (final recipe in tactileRecipes) {
    if (recipe.name == name) {
      return recipe;
    }
  }
  return null;
}

/// All recipes shipped with `tactile_kit` v0.1.0.
const List<TactileRecipe> tactileRecipes = <TactileRecipe>[
  TactileRecipe(
    name: 'keycap_button',
    fileName: 'tactile_keycap_button.dart',
    description:
        '3D keycap with a collapsing bottom lip, dual shadow, and selected '
        'state.',
    source: r'''import 'package:flutter/material.dart';
import 'package:tactile_kit/tactile_kit.dart';

/// A 3D keycap-style button with a spring-driven bottom lip and dual shadow
/// that collapse into the surface on press.
///
/// Wraps any [child] (icon, label, `Row`, …) and preserves 100% of your
/// colors, typography, and layout while adding physical depth, interruptible
/// press springs, and synced haptics.
///
/// ```dart
/// TactileKeycapButton(
///   onTap: () => addTip(20),
///   child: const Text('+₹20'),
/// )
/// ```
class TactileKeycapButton extends StatelessWidget {
  /// Creates a [TactileKeycapButton].
  const TactileKeycapButton({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.pressDepth = 6,
    this.surfaceColor,
    this.selectedColor,
    this.lipColor,
    this.borderRadius,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
  }) : assert(pressDepth >= 0, 'pressDepth must be >= 0.');

  /// Content rendered on the keycap surface.
  final Widget child;

  /// Called when the keycap is tapped.
  final VoidCallback? onTap;

  /// Whether the keycap renders in its selected (accent) state.
  final bool selected;

  /// Distance in logical pixels between the resting surface and the base lip.
  final double pressDepth;

  /// Surface color at rest. Defaults to the theme's
  /// `ColorScheme.surfaceContainerHighest`.
  final Color? surfaceColor;

  /// Surface color when [selected]. Defaults to the theme's
  /// `ColorScheme.primary`.
  final Color? selectedColor;

  /// Base lip color. Defaults to a darkened surface color.
  final Color? lipColor;

  /// Corner radius for both the surface and the lip.
  final BorderRadius? borderRadius;

  /// Inner padding around [child] on the surface.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = borderRadius ?? BorderRadius.circular(16);
    final surface = selected
        ? (selectedColor ?? scheme.primary)
        : (surfaceColor ?? scheme.surfaceContainerHighest);
    final lip =
        lipColor ??
        Color.alphaBlend(Colors.black.withValues(alpha: 0.30), surface);
    final foreground = selected ? scheme.onPrimary : scheme.onSurface;

    return TactilePress.builder(
      onTap: onTap,
      pressDepth: 0,
      pressFeedback: selected ? TactileEvent.tick : TactileEvent.tap,
      builder: (context, pressProgress) {
        final collapse = pressDepth * pressProgress;
        final lift = pressDepth - collapse;
        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: lift + 4,
                decoration: BoxDecoration(
                  color: lip,
                  borderRadius: radius,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.20 * (1 - pressProgress),
                      ),
                      blurRadius: 18 * (1 - pressProgress) + 2,
                      offset: Offset(0, 10 * (1 - pressProgress) + 1),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: collapse, bottom: lift),
              child: Container(
                padding: padding,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: radius,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: foreground),
                  child: IconTheme.merge(
                    data: IconThemeData(color: foreground),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
''',
  ),
  TactileRecipe(
    name: 'hold_pay_pill',
    fileName: 'tactile_hold_pay_pill.dart',
    description:
        'Hold-to-pay pill morphing idle → loading → success / error with '
        'accelerating detents and zero layout jump.',
    source: r'''import 'package:flutter/material.dart';
import 'package:tactile_kit/tactile_kit.dart';

/// A press-and-hold payment pill that morphs through
/// `idle → loading → success / error` with zero layout jump.
///
/// Composes [HoldToConfirm] (accelerating detents, spring snap-back on early
/// release) with [MorphButton] (spring morph, confirmation haptics, and error
/// shake). Hold to confirm; a quick tap fires [onShortTap] so you can surface a
/// “press and hold” hint.
///
/// ```dart
/// TactileHoldPayPill(
///   label: 'Hold to pay ₹470',
///   onConfirmed: () async => await checkout(),
///   onShortTap: () => showHoldHint(context),
/// )
/// ```
class TactileHoldPayPill extends StatefulWidget {
  /// Creates a [TactileHoldPayPill].
  const TactileHoldPayPill({
    super.key,
    required this.label,
    this.loadingLabel = 'Authorizing…',
    this.successLabel = 'Paid',
    this.errorLabel = 'Try again',
    this.onConfirmed,
    this.onShortTap,
    this.color,
    this.successColor,
    this.errorColor,
    this.foregroundColor,
    this.progressColor,
    this.duration = const Duration(milliseconds: 1150),
    this.hapticSteps = 6,
    this.height = 56,
    this.resetDelay = const Duration(milliseconds: 1500),
  }) : assert(height > 0, 'height must be > 0.');

  /// Idle label (for example `Hold to pay ₹470`).
  final String label;

  /// Semantics label announced while [onConfirmed] is running.
  final String loadingLabel;

  /// Label shown after a successful confirmation.
  final String successLabel;

  /// Label shown after a failed confirmation.
  final String errorLabel;

  /// Async action run when the hold completes.
  ///
  /// Return `true` for success and `false` for error. When omitted the pill
  /// confirms immediately.
  final Future<bool> Function()? onConfirmed;

  /// Called when the user taps quickly instead of holding.
  ///
  /// A discoverability hook for showing a “press and hold” hint.
  final VoidCallback? onShortTap;

  /// Idle pill color. Defaults to the theme's `ColorScheme.primary`.
  final Color? color;

  /// Success pill color. Defaults to `Color(0xFF16A34A)`.
  final Color? successColor;

  /// Error pill color. Defaults to the theme's `ColorScheme.error`.
  final Color? errorColor;

  /// Label and icon color. Defaults to a contrasting black or white based on
  /// the active pill color.
  final Color? foregroundColor;

  /// Hold-progress fill color. Defaults to a translucent white overlay.
  final Color? progressColor;

  /// Total hold time required to confirm.
  final Duration duration;

  /// Number of accelerating detent ticks across the hold.
  final int hapticSteps;

  /// Pill height, also used as the diameter of the loading spinner.
  final double height;

  /// Time the success/error state stays visible before returning to idle.
  final Duration resetDelay;

  @override
  State<TactileHoldPayPill> createState() => _TactileHoldPayPillState();
}

class _TactileHoldPayPillState extends State<TactileHoldPayPill> {
  MorphState _state = MorphState.idle;

  Future<void> _handleConfirmed() async {
    if (_state != MorphState.idle) {
      return;
    }
    setState(() => _state = MorphState.loading);

    var success = true;
    final action = widget.onConfirmed;
    if (action != null) {
      try {
        success = await action();
      } on Object {
        success = false;
      }
    }

    if (!mounted) {
      return;
    }
    setState(() => _state = success ? MorphState.success : MorphState.error);

    await Future<void>.delayed(widget.resetDelay);
    if (!mounted) {
      return;
    }
    setState(() => _state = MorphState.idle);
  }

  Color _colorFor(BuildContext context, MorphState state) {
    final scheme = Theme.of(context).colorScheme;
    return switch (state) {
      MorphState.success => widget.successColor ?? const Color(0xFF16A34A),
      MorphState.error => widget.errorColor ?? scheme.error,
      _ => widget.color ?? scheme.primary,
    };
  }

  Color _foregroundFor(Color background) {
    final override = widget.foregroundColor;
    if (override != null) {
      return override;
    }
    return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : const Color(0xFF111111);
  }

  Widget _labelRow(Color foreground, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18, color: foreground),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            color: foreground,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildHoldSurface(Color foreground) {
    final fill =
        widget.progressColor ?? Colors.white.withValues(alpha: 0.18);
    return HoldToConfirm(
      duration: widget.duration,
      hapticSteps: widget.hapticSteps,
      acceleratingDetents: true,
      scaleWhileHolding: 1.0,
      resetAfterConfirm: false,
      confirmFeedback: TactileEvent.none,
      onConfirmed: _handleConfirmed,
      onShortTap: widget.onShortTap,
      semanticLabel: widget.label,
      builder: (context, progress, isHolding) {
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.height / 2),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0).toDouble(),
                    heightFactor: 1,
                    child: ColoredBox(color: fill),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: widget.height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _labelRow(
                  foreground,
                  Icons.lock_outline_rounded,
                  widget.label,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MorphButton(
      state: _state,
      padding: EdgeInsets.zero,
      successFeedback: TactileEvent.confirm,
      errorFeedback: TactileEvent.error,
      decorationBuilder: (context, state) {
        return BoxDecoration(
          color: _colorFor(context, state),
          borderRadius: BorderRadius.circular(widget.height / 2),
        );
      },
      builder: (context, state) {
        final foreground = _foregroundFor(_colorFor(context, state));
        return switch (state) {
          MorphState.idle => _buildHoldSurface(foreground),
          MorphState.loading => SizedBox.square(
            dimension: widget.height,
            child: Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: widget.loadingLabel,
                  valueColor: AlwaysStoppedAnimation<Color>(foreground),
                ),
              ),
            ),
          ),
          MorphState.success => SizedBox(
            height: widget.height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _labelRow(
                foreground,
                Icons.check_rounded,
                widget.successLabel,
              ),
            ),
          ),
          MorphState.error => SizedBox(
            height: widget.height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _labelRow(
                foreground,
                Icons.refresh_rounded,
                widget.errorLabel,
              ),
            ),
          ),
        };
      },
    );
  }
}
''',
  ),
  TactileRecipe(
    name: 'cue_pad',
    fileName: 'tactile_cue_pad.dart',
    description:
        'Compact 5-key hardware feedback test pad with LED accent dots for '
        'tick, tap, thud, confirm, and error.',
    source: r'''import 'package:flutter/material.dart';
import 'package:tactile_kit/tactile_kit.dart';

/// Compact hardware-style feedback test pad with five semantic cue keys.
///
/// Each key fires its matching [TactileEvent] through the nearest
/// [TactileScope] and lights an LED accent dot while pressed. Use it to audit
/// haptics and micro-audio on a device, or as a tactile playground in your app.
///
/// ```dart
/// TactileCuePad(
///   onCueTriggered: (event) => debugPrint('cue: $event'),
/// )
/// ```
class TactileCuePad extends StatelessWidget {
  /// Creates a [TactileCuePad].
  const TactileCuePad({
    super.key,
    this.onCueTriggered,
    this.enabled = true,
    this.keySize = 58,
    this.spacing = 10,
    this.accentColor,
  }) : assert(keySize > 0, 'keySize must be > 0.'),
       assert(spacing >= 0, 'spacing must be >= 0.');

  /// Called with the [TactileEvent] of the pressed key.
  final ValueChanged<TactileEvent>? onCueTriggered;

  /// Whether the keys accept input.
  final bool enabled;

  /// Edge length of each square key.
  final double keySize;

  /// Gap between keys.
  final double spacing;

  /// LED accent color. Defaults to the theme's `ColorScheme.primary`.
  final Color? accentColor;

  static const List<_Cue> _cues = <_Cue>[
    _Cue(TactileEvent.tick, 'tick', Icons.adjust_rounded),
    _Cue(TactileEvent.tap, 'tap', Icons.touch_app_rounded),
    _Cue(TactileEvent.thud, 'thud', Icons.graphic_eq_rounded),
    _Cue(TactileEvent.confirm, 'confirm', Icons.check_circle_outline_rounded),
    _Cue(TactileEvent.error, 'error', Icons.error_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? Theme.of(context).colorScheme.primary;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: spacing,
      runSpacing: spacing,
      children: <Widget>[
        for (final cue in _cues)
          _CueKey(
            cue: cue,
            accent: accent,
            size: keySize,
            enabled: enabled,
            onTap: () => onCueTriggered?.call(cue.event),
          ),
      ],
    );
  }
}

class _Cue {
  const _Cue(this.event, this.label, this.icon);

  final TactileEvent event;
  final String label;
  final IconData icon;
}

class _CueKey extends StatelessWidget {
  const _CueKey({
    required this.cue,
    required this.accent,
    required this.size,
    required this.enabled,
    required this.onTap,
  });

  final _Cue cue;
  final Color accent;
  final double size;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surfaceContainerHighest;
    final lip =
        Color.alphaBlend(Colors.black.withValues(alpha: 0.32), surface);

    return TactilePress.builder(
      onTap: onTap,
      enabled: enabled,
      pressDepth: 0,
      pressFeedback: cue.event,
      builder: (context, press) {
        final lift = (1.0 - press).clamp(0.0, 1.0).toDouble();
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 4 + 4 * lift,
                  decoration: BoxDecoration(
                    color: lip,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18 * lift),
                        blurRadius: 10 * lift + 1,
                        offset: Offset(0, 4 * lift + 1),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 4 * (1.0 - lift),
                bottom: 4 * lift,
                child: Container(
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          cue.icon,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          cue.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(
                              alpha: 0.30 + 0.70 * press,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: accent.withValues(alpha: 0.60 * press),
                                blurRadius: 8 * press,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
''',
  ),
];
