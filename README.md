<p align="center">
  <img src="https://raw.githubusercontent.com/mrmayurgithub/tactile_kit/main/doc/assets/banner.png" alt="tactile_kit" width="260" />
</p>

<p align="center">
  Flutter widgets that add press springs, haptics and optional sound to your own UI, plus hold-to-confirm and loading/success/error buttons.
</p>

<p align="center">
  <a href="https://pub.dev/packages/tactile_kit"><img src="https://img.shields.io/pub/v/tactile_kit?color=blue" alt="pub package" /></a>
  <a href="https://github.com/mrmayurgithub/tactile_kit/actions/workflows/ci.yml"><img src="https://github.com/mrmayurgithub/tactile_kit/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/platform-flutter-blue?logo=flutter" alt="Platform Flutter" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="License MIT" /></a>
</p>

## Table of contents

- [About](#about)
- [Getting Started](#getting-started)
- [Usage](#usage)
- [Custom Physics](#custom-physics)
- [Feedback & Testing](#feedback--testing)
- [Recipes CLI](#recipes-cli)
- [Accessibility](#accessibility)
- [Platform Support](#platform-support)
- [Scope](#scope)
- [Bugs or Requests](#bugs-or-requests)
- [License](#license)

## About

- **Wrapper-first:** Works with Material, Cupertino, or custom widgets — no forced theme or styling.
- **Zero third-party Dart dependencies:** `Flutter >= 3.27.0`, `Dart >= 3.5.0`.
- **Native mobile engines:** iOS Core Haptics (`CHHapticEngine`) + `AVAudioEngine` (ambient, obeys mute switch); Android `VibratorManager` / `VibrationEffect` off the UI thread + `AudioTrack` (`USAGE_ASSISTANCE_SONIFICATION`). Synthesized 44.1 kHz PCM audio with cached buffers and 3-voice cap (opt-in, `soundEnabled: false` by default). Ships with Apple Privacy Manifest and Swift Package Manager + CocoaPods support.

<p align="center">
  <img src="https://raw.githubusercontent.com/mrmayurgithub/tactile_kit/main/doc/assets/demo.gif" alt="tactile_kit interactive primitives demo" width="640" />
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/mrmayurgithub/tactile_kit/main/doc/assets/architecture.png" alt="tactile_kit 3-layer architecture" width="640" />
</p>

## Getting Started

Add the package:

```bash
flutter pub add tactile_kit
```

Wrap your app in `TactileScope`, then wrap your own widgets (`lib/main.dart`):

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tactile_kit/tactile_kit.dart';

void main() => runApp(const TactileDemoApp());

class TactileDemoApp extends StatelessWidget {
  const TactileDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const TactileScope(
      config: TactileConfig(feel: TactileFeel.crisp),
      child: MaterialApp(home: CheckoutPage()),
    );
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  MorphState _state = MorphState.idle;
  String _hint = 'Press and hold to pay';
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pay() {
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
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MorphButton(
              state: _state,
              onTap: _state == MorphState.success
                  ? () => setState(() {
                        _state = MorphState.idle;
                        _hint = 'Press and hold to pay';
                      })
                  : null,
              decorationBuilder: (_, s) => BoxDecoration(
                color: s == MorphState.success ? Colors.green : Colors.black,
                borderRadius: BorderRadius.circular(28),
              ),
              builder: (_, s) => switch (s) {
                MorphState.idle => SizedBox(
                    width: 220,
                    height: 52,
                    child: HoldToConfirm(
                      resetAfterConfirm: false,
                      scaleWhileHolding: 1.0,
                      confirmFeedback: TactileEvent.none,
                      onConfirmed: _pay,
                      onShortTap: () =>
                          setState(() => _hint = 'Keep holding to pay'),
                      builder: (_, progress, holding) => ClipRRect(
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
                                holding
                                    ? 'Keep holding ${(progress * 100).round()}%'
                                    : 'Hold to Pay',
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
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    child: Text('Paid', style: TextStyle(color: Colors.white)),
                  ),
                MorphState.error => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    child: Text('Retry', style: TextStyle(color: Colors.white)),
                  ),
              },
            ),
            const SizedBox(height: 12),
            Text(_hint),
          ],
        ),
      ),
    );
  }
}
```

## Usage

### `TactilePress`
Velocity-preserving press scale and optional downward `pressDepth`. Use `TactilePress.builder` to drive shadows or tints from `pressProgress` (`0.0` to `1.0`). Omits `AnimatedOpacity` when `pressedOpacity == 1.0`.

```dart
TactilePress.builder(
  pressDepth: 2.0,
  onTap: () => selectTip(20),
  builder: (_, p) => MyKeycap(label: '+₹20', elevation: 6 * (1 - p)),
)
```

*Springs:* scale and `pressDepth` (`feel.pressSpring`). *Fixed durations:* inside scrollables, press is delayed `40 ms` (cancels on `kTouchSlop` drift), so quick scroll swipes don't trigger it while a finger resting longer before scrolling still will; `65 ms` quick-tap dip hold when released before 75% of press travel; `90 ms` `AnimatedOpacity` if `pressedOpacity < 1.0`.

### `MorphButton`
Frame-0 size and content morphing across `idle`, `loading`, `success`, and `error` (`IntrinsicWidth`-safe, preserves outgoing child `State`, auto-disables taps while `loading`, shakes horizontally on `error`).

```dart
MorphButton(
  state: checkoutState,
  onTap: submit,
  decorationBuilder: (_, s) => BoxDecoration(
    color: s == MorphState.error ? Colors.red : Colors.black,
    borderRadius: BorderRadius.circular(28),
  ),
  builder: (_, s) => switch (s) {
    MorphState.idle => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Pay', style: TextStyle(color: Colors.white)),
      ),
    MorphState.loading => const SizedBox.square(
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
        ),
      ),
    MorphState.success => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Paid', style: TextStyle(color: Colors.white)),
      ),
    MorphState.error => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Text('Retry', style: TextStyle(color: Colors.white)),
      ),
  },
)
```

*Springs:* width/height via `SpringAnimatedSize` (`morphSpring`) and horizontal error shake (`shakeSpring`). *Fixed durations:* content swap (`180 ms`, staggered cubic curves) and optional `decorationBuilder` (`220 ms`, `easeOutCubic`).

### `HoldToConfirm`
Press-and-hold confirmation with `acceleratingDetents`, `dragSlop` (`36.0` px), outward `confirmPopVelocity`, and `onCancelDetails` (`HoldCancelReason`). Always wire `onShortTap` for a visible hint.

```dart
HoldToConfirm(
  duration: const Duration(milliseconds: 1150),
  hapticSteps: 6,
  onConfirmed: pay,
  onShortTap: () => setState(() => hint = 'Keep holding to pay'),
  builder: (_, progress, holding) => MyPayPill(progress: progress, holding: holding),
)
```

*Springs:* hold scale / confirm pop (`pressSpring`) and cancel/reset snap-back (`snapBackSpring`). *Fixed duration:* forward ramp (`duration`, default `1200 ms`, `Curves.linear`). Starts immediately on touch-down with no scrollable delay.

## Custom Physics

Exported directly for custom widgets:
- `TactileSpring.perceptual(duration:, bounce:, mass:)` — builds a `SpringDescription` (`bounce` in `[-0.95, 0.95]`).
- `SpringDriver` — velocity-preserving `animateTo`, `impulse`, `jumpTo`, and `snap: true`.
- `SpringAnimatedSize` — standalone spring size-transition widget with dry/intrinsic layout.

```dart
SpringAnimatedSize(
  spring: TactileSpring.perceptual(duration: 0.32, bounce: 0.2),
  child: expanded ? ExpandedCard() : CompactCard(),
)
```

## Feedback & Testing

Presets: `TactileFeel.crisp` (default), `snappy`, `soft`, `heavy`. Trigger cues manually:

```dart
// In build():
final feedback = TactileFeedback.of(context);

// In callbacks/timers (no InheritedWidget subscription):
TactileScope.read(context).toFeedback().confirm(); // tick | tap | thud | confirm | error
```

In tests, inject fake drivers or `const NoopHapticDriver()` / `const NoopSoundDriver()` via `TactileScope`.

## Recipes CLI

Copy editable starter widgets into `lib/ui/tactile/`:

```bash
dart run tactile_kit list
dart run tactile_kit add keycap_button hold_pay_pill cue_pad
dart run tactile_kit add --all
```

## Accessibility

- **Keyboard:** `FocusableActionDetector` (`Enter`/`Space`), with no built-in focus indicator (render your own in `child`/`builder`). `TactilePress` and `MorphButton` activate `onTap`; `HoldToConfirm` has no keyboard press-and-hold and calls `onShortTap` by default (set `allowInstantKeyboardConfirm: true` to confirm on key press).
- **Screen readers:** `Semantics` button/enabled/label on all primitives; `HoldToConfirm` wires `Semantics.onLongPress` to confirm directly.
- **Reduced motion:** Follows `TactileConfig.reduceMotion` or `MediaQuery.disableAnimationsOf`. Scale stays `1.0` (`TactilePress.builder`'s `pressProgress` stays `0.0`), `pressDepth` is `0.0`, sizes and cancel progress snap immediately, shake is `0.0`, and transitions use `Duration.zero` (forward hold `duration` still runs). **Does not mute haptics or sound** — control `hapticsEnabled` and `soundEnabled` separately.

## Platform Support

| Platform | Haptics (`NativeHapticDriver`) | Sound (`NativeSoundDriver`, `soundEnabled: true`) |
|---|---|---|
| **Android** (API 24+) | `VibratorManager` (31+) / `VibrationEffect` (26+) / `Vibrator` (24–25) off UI thread (`android:required="false"`). `intensity` is ignored on API 24–25 and by `error`, and has little effect without amplitude control. Sync `false` when unavailable triggers Dart `HapticFeedback` fallback. | 44.1 kHz PCM on `AudioTrack` (`USAGE_ASSISTANCE_SONIFICATION`, 3-voice cap). Async `true`; Dart `SystemSound.click` fallback only if channel is unavailable. |
| **iOS** (13+) | `CHHapticEngine` (intensity + sharpness, auto-shutdown) with `UISelectionFeedbackGenerator` (`tick`), `UIImpactFeedbackGenerator`, and `UINotificationFeedbackGenerator` fallback. Async `true`; Dart fallback only if channel is unavailable. | 44.1 kHz PCM on `AVAudioEngine` (3-node pool). The first sound cue sets the app's shared `AVAudioSession` category to `.ambient` with `.mixWithOthers` (note for apps managing their own audio session). Async `true`; Dart fallback only if channel is unavailable. |
| **Web** | Skips channel (`!kIsWeb`); calls Flutter `HapticFeedback` (browser-dependent). | Built-in sound is Android and iOS only; provide a custom `SoundDriver`. |
| **Desktop** | Skips channel; calls Flutter `HapticFeedback` (typically no-op). | Built-in sound is Android and iOS only; provide a custom `SoundDriver`. |

## Scope

**What `tactile_kit` does:**
- Adds spring-driven press response (`TactilePress`), state/size morphing (`MorphButton`, `SpringAnimatedSize`), and press-and-hold confirmation (`HoldToConfirm`) around your own widgets.
- Provides five semantic feedback cues (`tick`, `tap`, `thud`, `confirm`, `error`) backed by native Android/iOS haptics and opt-in procedural PCM audio, plus pluggable `HapticDriver` / `SoundDriver` interfaces.
- Ships copy-paste starter recipes via `dart run tactile_kit add ...`.

**What `tactile_kit` does not do:**
- Does not ship a themed component library, color scheme, or design system.
- Does not author arbitrary `.ahap` or custom raw vibration waveforms beyond the five semantic cues (implement `HapticDriver` if you need custom waveforms).
- Does not ship built-in sound for Web or Desktop (built-in sound is Android and iOS only; implement `SoundDriver` for other platforms).

## Bugs or Requests

File issues or feature requests on [GitHub Issues](https://github.com/mrmayurgithub/tactile_kit/issues). Pull requests are welcome.

For more details, see [`example/`](example/), [`llms.txt`](llms.txt), and [`SKILL.md`](SKILL.md).

## License

MIT — see [LICENSE](LICENSE).
