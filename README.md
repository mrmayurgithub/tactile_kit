# tactile_kit

Flutter widgets that add press springs, haptics and optional sound to your own UI, plus hold-to-confirm and loading/success/error buttons.

`tactile_kit` wraps widgets you already own—Material, Cupertino, or custom design systems—without imposing colors, typography, or layout. It ships with zero third-party Dart dependencies (`Flutter >= 3.27.0`, `Dart >= 3.5.0`) and native haptic + procedural audio plugins for Android and iOS.

- **Wrapper-first, zero visual/theme lock-in:** Pass your own `child` or `builder`; `tactile_kit` drives transforms, size springs, haptics, and optional sound.
- **Zero third-party Dart dependencies:** Pure Flutter + Dart (`Flutter >= 3.27.0`, `Dart >= 3.5.0`).
- **Native haptics on iOS and Android:** iOS Core Haptics (`CHHapticEngine`) with intensity + sharpness sculpting, auto-shutdown, and `UISelectionFeedbackGenerator` / `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` fallback; Android `VibratorManager` (API 31+) / `VibrationEffect` (API 26+) / legacy `Vibrator` (API 24–25) off the UI thread with `android:required="false"` vibrator feature. Ships with Apple Privacy Manifest, Swift Package Manager + CocoaPods, and AGP 8/9 Gradle support.
- **Zero-asset procedural micro-audio (opt-in):** Five cues synthesized at 44.1 kHz mono PCM with cached buffers and bounded 3-voice concurrency (`soundEnabled: false` by default). iOS uses `AVAudioSession.Category.ambient` + `.mixWithOthers` (obeys the silent switch and never interrupts music); Android uses `AudioTrack` with `USAGE_ASSISTANCE_SONIFICATION`.

![tactile_kit checkout demo](doc/assets/demo.gif)

## Install

`tactile_kit` is not on pub.dev yet. Add it as a git dependency in `pubspec.yaml`:

```yaml
dependencies:
  tactile_kit:
    git:
      url: https://github.com/mrmayurgithub/tactile_kit.git
      ref: v0.1.0 # existing tag; omit ref to track main
```

Then run `flutter pub get`.

## Quick Start

Complete runnable `lib/main.dart`:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tactile_kit/tactile_kit.dart';

void main() => runApp(const TactileDemoApp());

class TactileDemoApp extends StatelessWidget {
  const TactileDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return TactileScope(
      config: const TactileConfig(
        feel: TactileFeel.crisp,
        hapticsEnabled: true,
        soundEnabled: false,
      ),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: CheckoutPage(),
      ),
    );
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  int _tip = 20;
  MorphState _state = MorphState.idle;
  String _hint = 'Press and hold to pay';
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startPayment() {
    _timer?.cancel();
    setState(() {
      _state = MorphState.loading;
      _hint = 'Processing...';
    });
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _state = MorphState.success;
        _hint = 'Tap Paid to reset';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = 450 + _tip;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final amount in [0, 20, 50])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: TactilePress(
                        onTap: _state == MorphState.idle
                            ? () => setState(() => _tip = amount)
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _tip == amount
                                ? Colors.black
                                : Colors.black12,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            amount == 0 ? 'No tip' : '+₹$amount',
                            style: TextStyle(
                              color: _tip == amount
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              MorphButton(
                state: _state,
                onTap: _state == MorphState.success
                    ? () => setState(() {
                          _state = MorphState.idle;
                          _hint = 'Press and hold to pay';
                        })
                    : null,
                decorationBuilder: (context, state) => BoxDecoration(
                  color: state == MorphState.success
                      ? Colors.green
                      : Colors.black,
                  borderRadius: BorderRadius.circular(28),
                ),
                builder: (context, state) => switch (state) {
                  MorphState.idle => SizedBox(
                      width: 240,
                      height: 52,
                      child: HoldToConfirm(
                        duration: const Duration(milliseconds: 1100),
                        resetAfterConfirm: false,
                        scaleWhileHolding: 1.0,
                        confirmFeedback: TactileEvent.none,
                        onConfirmed: _startPayment,
                        onShortTap: () => setState(
                          () => _hint = 'Keep holding to confirm payment',
                        ),
                        onCancel: () => setState(
                          () => _hint = 'Released early. Hold to pay',
                        ),
                        builder: (context, progress, isHolding) => ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: progress,
                                child: const ColoredBox(color: Colors.green),
                              ),
                              Center(
                                child: Text(
                                  isHolding
                                      ? 'Hold ${(progress * 100).round()}%'
                                      : 'Hold to Pay ₹$total',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  MorphState.loading => const SizedBox.square(
                      dimension: 52,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  MorphState.success => const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      child: Text(
                        'Paid',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  MorphState.error => const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      child: Text(
                        'Try again',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                },
              ),
              const SizedBox(height: 12),
              Text(_hint),
            ],
          ),
        ),
      ),
    );
  }
}
```

## TactilePress

Wraps any widget with velocity-preserving interruptible press scale and optional downward `pressDepth`. Use `TactilePress.builder` to read live `pressProgress` (`0.0` to `1.0`) for shadow, lip, or surface tint changes. When `pressedOpacity == 1.0` (the default), `AnimatedOpacity` is omitted completely so there is no extra opacity layer or ticker.

- **Spring animations:** press scale (`scaleDown` to `1.0`) and `pressDepth` offset run on `SpringSimulation` (`feel.pressSpring` by default).
- **Fixed durations:** quick taps inside or outside scrollables hold the dip for `65 ms` when released before reaching 75% of press travel; optional `pressedOpacity` (`< 1.0`) uses `AnimatedOpacity` over `90 ms`.

```dart
TactilePress.builder(
  pressDepth: 2.0,
  onTap: () => selectTip(20),
  builder: (context, pressProgress) => MyKeycap(
    label: '+₹20',
    elevation: 6 * (1 - pressProgress),
  ),
)
```

## MorphButton

Morphs size and content across `MorphState.idle`, `MorphState.loading`, `MorphState.success`, and `MorphState.error` from frame 0 with no layout jump. Supports `IntrinsicWidth` / `IntrinsicHeight`, preserves outgoing stateful child `State` during transitions (no reset flashes), auto-disables taps while `loading` (unless `allowTapWhileLoading: true`), and fires `successFeedback` on success and `errorFeedback` plus a horizontal shake on error.

- **Spring animations:** width and height via `SpringAnimatedSize` (`morphSpring`) and horizontal error shake (`shakeSpring`, `shakeVelocity`).
- **Fixed durations:** content swap via `AnimatedSwitcher` (`contentTransitionDuration`, default `180 ms`, staggered `easeInCubic` / `easeOutCubic`) and optional `decorationBuilder` via `AnimatedContainer` (`decorationDuration`, default `220 ms`, `easeOutCubic`).

![MorphButton error shake and retry demo](doc/assets/error_shake.gif)

```dart
MorphButton(
  state: checkoutState,
  onTap: submit,
  decorationBuilder: (context, state) => BoxDecoration(
    color: state == MorphState.error ? Colors.red : Colors.black,
    borderRadius: BorderRadius.circular(28),
  ),
  builder: (context, state) => switch (state) {
    MorphState.idle => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Pay', style: TextStyle(color: Colors.white)),
      ),
    MorphState.loading => const SizedBox.square(
        dimension: 48,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    MorphState.success => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Paid', style: TextStyle(color: Colors.white)),
      ),
    MorphState.error => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Try again', style: TextStyle(color: Colors.white)),
      ),
  },
)
```

## HoldToConfirm

Requires holding for `duration` before calling `onConfirmed`, with `acceleratingDetents` (default `true`) across `hapticSteps`, configurable `dragSlop` thumb-drift tolerance (default `36.0` logical px), outward `confirmPopVelocity` on lock-in (skipped when `scaleWhileHolding >= 1.0`), and structured `onCancelDetails` (`HoldCancelDetails` + `HoldCancelReason`). Always wire `onShortTap` so quick taps show a visible hint.

- **Spring animations:** scale while holding / confirm pop (`pressSpring`) and progress snap-back to `0.0` on cancel or post-confirm reset (`snapBackSpring`).
- **Fixed durations:** forward progress ramp from current progress to `1.0` uses `duration` (default `1200 ms`, `Curves.linear`).

```dart
HoldToConfirm(
  duration: const Duration(milliseconds: 1150),
  hapticSteps: 6,
  acceleratingDetents: true,
  dragSlop: 36.0,
  onConfirmed: executePayment,
  onShortTap: () => setState(() => hint = 'Press and hold to pay'),
  onCancelDetails: (details) => logCancel(details.reason, details.progress),
  builder: (context, progress, isHolding) => MyPayPill(
    label: isHolding ? 'Keep holding ${(progress * 100).round()}%' : 'Hold to Pay',
    fillFraction: progress,
  ),
)
```

## Custom Physics

The underlying spring primitives are exported directly for custom interactions:

- **`TactileSpring.perceptual(duration:, bounce:, mass:)`:** Converts perceptual `duration` (seconds) and `bounce` in `[-0.95, 0.95]` (`0.0` critically damped, `> 0.0` underdamped, `< 0.0` overdamped) into a `SpringDescription`.
- **`SpringDriver`:** Wraps an unbounded `AnimationController` with velocity-preserving `animateTo(...)`, `impulse(...)`, `jumpTo(...)`, and `snap: true` reduced-motion support.
- **`SpringAnimatedSize`:** Standalone `RenderShiftedBox` widget that animates width and height changes with `SpringDriver`s and supports dry/intrinsic layout.

```dart
final spring = TactileSpring.perceptual(duration: 0.32, bounce: 0.2);

SpringAnimatedSize(
  spring: spring,
  child: expanded ? ExpandedCard() : CompactCard(),
)
```

## Feedback & Testing

Configure global feel (`TactileFeel.crisp`, `snappy`, `soft`, `heavy`), haptics, opt-in sound, intensity/volume, and custom `HapticDriver` / `SoundDriver` implementations via `TactileScope` + `TactileConfig`.

```dart
// In build():
final feedback = TactileFeedback.of(context);

// In callbacks, timers, or listeners (no InheritedWidget subscription):
final cbFeedback = TactileScope.read(context).toFeedback();
cbFeedback.tick();
cbFeedback.tap();
cbFeedback.thud();
cbFeedback.confirm();
cbFeedback.error();
```

In widget tests, inject fake drivers or `const NoopHapticDriver()` / `const NoopSoundDriver()` through `TactileScope` to record events or bypass platform channels cleanly.

## Recipes

Copy standalone starter widgets into your own source tree (`lib/ui/tactile/` by default) using the CLI:

```bash
dart run tactile_kit list
dart run tactile_kit add keycap_button hold_pay_pill cue_pad
dart run tactile_kit add --all
dart run tactile_kit add keycap_button --dir lib/widgets/tactile --force
```

| Recipe | File | Widget |
|---|---|---|
| `keycap_button` | `tactile_keycap_button.dart` | `TactileKeycapButton` |
| `hold_pay_pill` | `tactile_hold_pay_pill.dart` | `TactileHoldPayPill` |
| `cue_pad` | `tactile_cue_pad.dart` | `TactileCuePad` |

## Accessibility

- **Keyboard:** `TactilePress`, `MorphButton`, and `HoldToConfirm` use `FocusableActionDetector` with `ActivateIntent` (`Enter` / `Space`) when interactive. `TactilePress` runs the press dip and `onTap` (no-op if `onTap == null`). `MorphButton` delegates focus and activation to its inner `TactilePress` (disabled while `MorphState.loading` unless `allowTapWhileLoading: true`). `HoldToConfirm` calls `onShortTap` on `Enter` / `Space` by default so a single keystroke cannot trigger a hold action; set `allowInstantKeyboardConfirm: true` to confirm immediately on keyboard activation.
- **Screen readers:** `TactilePress` exposes `Semantics(button: onTap != null, enabled: ..., label: semanticLabel)`. `MorphButton` forwards `semanticLabel` and enabled state to `TactilePress`. `HoldToConfirm` exposes `Semantics(button: true, enabled: ..., label: semanticLabel, onLongPress: ...)` so screen-reader long-press confirms directly.
- **Reduced motion:** Follows `TactileConfig.reduceMotion`, or `MediaQuery.disableAnimationsOf(context)` when `reduceMotion` is `null`. Under reduced motion:
  - `TactilePress` keeps scale at `1.0`, sets `pressDepth` offset to `0.0`, skips the `65 ms` quick-tap hold, and applies `pressedOpacity` immediately (`Duration.zero`).
  - `MorphButton` and `SpringAnimatedSize` jump straight to the new size, zero the horizontal error shake, and swap content and decoration immediately (`Duration.zero`).
  - `HoldToConfirm` keeps scale at `1.0` (no hold squish or confirm pop) and snaps progress to `0.0` on cancel or post-confirm reset (the forward hold `duration` still runs).
  - **Reduced motion does not mute haptics or sound.** Control those separately with `hapticsEnabled` and `soundEnabled` in `TactileConfig`.

## Platform Support

Verified against `lib/src/feedback/drivers.dart`, `android/src/main/kotlin/dev/tactilekit/tactile_kit/TactileKitPlugin.kt`, and `ios/tactile_kit/Sources/tactile_kit/TactileKitPlugin.swift`:

| Platform | Haptics (`NativeHapticDriver`) | Sound (`NativeSoundDriver`, when `soundEnabled: true`) |
|---|---|---|
| **Android** (API 24+) | `MethodChannel('dev.tactilekit/haptics')` -> `VibratorManager` (API 31+) / `VibrationEffect` (API 26+) / legacy `Vibrator` (API 24–25) off the UI thread (`VIBRATE` permission merged, `android:required="false"`). Synchronously returns `false` when no vibrator or permission is available, triggering Dart `HapticFeedback` fallback. | `MethodChannel('dev.tactilekit/sound')` -> 44.1 kHz mono PCM on `AudioTrack` (`USAGE_ASSISTANCE_SONIFICATION`, cached buffers, max 3 concurrent tracks). Dispatches asynchronously and returns `true` immediately; Dart `SystemSound.play(SystemSoundType.click)` fallback only runs if the plugin channel is unavailable (`MissingPluginException` / `PlatformException` / tests). |
| **iOS** (13+) | `MethodChannel('dev.tactilekit/haptics')` -> Core Haptics (`CHHapticEngine`, intensity + sharpness, auto-shutdown) with `UISelectionFeedbackGenerator` (for `tick`), `UIImpactFeedbackGenerator`, and `UINotificationFeedbackGenerator` fallback. Dispatches asynchronously and returns `true` immediately; Dart `HapticFeedback` fallback only runs if the plugin channel is unavailable. | `MethodChannel('dev.tactilekit/sound')` -> 44.1 kHz mono PCM on `AVAudioEngine` (cached buffers, 3-node pool, `AVAudioSession.Category.ambient` + `.mixWithOthers`). Dispatches asynchronously and returns `true` immediately; Dart `SystemSound.play(SystemSoundType.click)` fallback only runs if the plugin channel is unavailable. |
| **Web** | Skips the method channel (`!kIsWeb`) and calls Flutter's `HapticFeedback` (`selectionClick`, `lightImpact`, `mediumImpact`, `heavyImpact`, `vibrate`); browser-dependent (no-op where unsupported). | Skips the method channel and calls `SystemSound.play(SystemSoundType.click)` for `tap` / `tick` only; silent for `thud`, `confirm`, `error` (browser-dependent). |
| **Desktop** (macOS / Windows / Linux) | Skips the method channel and calls Flutter's `HapticFeedback` (typically a no-op on desktop). | Skips the method channel and calls `SystemSound.play(SystemSoundType.click)` for `tap` / `tick` only; silent for `thud`, `confirm`, `error`. |

## References

- [`llms.txt`](llms.txt) — public API reference and defaults.
- [`SKILL.md`](SKILL.md) — widget selection guide and common pitfalls.
- [`example/`](example/) — interactive checkout app.
