# tactile_kit

**You bring your own design. We bring the physical feel.**

`tactile_kit` is a zero-Dart-dependency, wrapper-first Flutter package for Apple / Family / Linear-grade tactile micro-interactions: interruptible spring physics, calibrated native haptics, and zero-asset procedural micro-audio — with **zero visual lock-in**.

| Checkout Flow (`TactilePress` → `HoldToConfirm` → `MorphButton`) | Error Recovery (`MorphState.error` Head-Shake → Tap to Retry) |
| :---: | :---: |
| ![tactile_kit interactive checkout flow demo](doc/assets/demo.gif) | ![tactile_kit error head-shake and retry demo](doc/assets/error_shake.gif) |

*Recorded live on Android. Every press, accelerating detent tick, snap-back, error shake, and confirmation also triggers synced native haptics and optional zero-asset procedural micro-audio.*

| TactilePress (Shadow Collapse) | HoldToConfirm (Accelerating Detents) | MorphButton (Zero-Jump Morph) |
| :---: | :---: | :---: |
| ![TactilePress keycap shadow collapse](doc/assets/tactile_press_keycaps.png) | ![HoldToConfirm progress fill](doc/assets/hold_to_confirm.png) | ![MorphButton Paid state](doc/assets/morph_button_paid.png) |

## Why `tactile_kit`?

- **Wrapper-first:** Wrap any custom widget or design-system component. `tactile_kit` never forces colors, fonts, or opinionated button styles.
- **100% interruptible springs:** Built directly on Flutter's `SpringSimulation` so rapid taps, drags, and early releases preserve velocity instead of snapping.
- **Synced multi-sensory feedback:** Semantic haptics (`tick`, `tap`, `thud`, `confirm`, `error`) plus a pluggable `SoundDriver` interface (with built-in zero-asset procedural PCM synthesizers on Android and iOS).
- **Accessible by default:** Keyboard focus/activation (`Enter`/`Space`), screen-reader semantics, global `TactileScope` mute toggles, and automatic OS reduced-motion (`MediaQuery.disableAnimationsOf`).

## For Coding Agents

- [`llms.txt`](llms.txt) — exact v0.1.0 public API, defaults, CLI, platform matrix, and guardrails.
- [`SKILL.md`](SKILL.md) — integration playbook: decision matrix, pitfalls, and testing tips.
- Read both before generating code, and never use APIs beyond the exported symbols listed there.

## Platform Support (`v0.1.0`)

| Platform | Haptics (`NativeHapticDriver`) | Micro-Audio (`NativeSoundDriver`) |
|---|---|---|
| **Android** (API 24+) | Native `VibratorManager` / `VibrationEffect` (off-main-thread, auto-merges `VIBRATE` permission) | Built-in zero-asset procedural PCM synth (`AudioTrack`, opt-in via `soundEnabled: true`) |
| **iOS** (iOS 13+) | Native Apple Core Haptics (`CHHapticEngine` intensity + sharpness, with `UIImpactFeedbackGenerator` fallback) | Built-in zero-asset procedural PCM synth (`AVAudioEngine`, ambient mode — respects mute switch & never interrupts music) |
| **Web / Desktop** | Graceful no-op fallback | Graceful fallback / custom `SoundDriver` |

## Quick Start

Wrap your app (or any subtree) in `TactileScope` to configure global feel presets and feedback settings:

```dart
TactileScope(
  config: const TactileConfig(
    feel: TactileFeel.crisp, // crisp | snappy | soft | heavy
    hapticsEnabled: true,
    soundEnabled: false,     // opt-in procedural micro-audio
  ),
  child: MyApp(),
)
```

### 1. `TactileFeedback`

```dart
// Inside build(); in event callbacks/timers use TactileScope.read(context).toFeedback()
final tactile = TactileFeedback.of(context);
tactile.tick();    // crisp detent click
tactile.tap();     // light physical press
tactile.thud();    // soft cancel / boundary bump
tactile.confirm(); // decisive double-pulse + rising chime
tactile.error();   // triple-pulse + low rejection knock
```

### 2. `TactilePress` & `TactilePress.builder`

Wrap any button, card, or list item for velocity-preserving press squish, subtle downward `pressDepth`, and spring bounce:

```dart
TactilePress(
  onTap: () => selectTip(20),
  child: MyTipCard(label: '+₹20 Tip'),
)
```

Or use `TactilePress.builder` to drive live shadow/bevel/tint compression from `pressProgress` (`0.0 → 1.0`):

```dart
TactilePress.builder(
  pressDepth: 2.5,
  onTap: () => selectTip(20),
  builder: (context, pressProgress) => My3DKeycap(
    label: '+₹20',
    elevation: 6 * (1 - pressProgress),
  ),
)
```

### 3. `MorphButton`

Smoothly spring-morph width & height across `idle → loading → success / error` on frame 0 with zero layout jump, confirmation haptics, and physical error shake:

```dart
MorphButton(
  state: checkoutState, // MorphState.idle | loading | success | error
  onTap: runCheckout,
  decorationBuilder: (context, state) => BoxDecoration(
    color: state == MorphState.success ? Colors.green : Colors.black,
    borderRadius: BorderRadius.circular(999),
  ),
  builder: (context, state) => switch (state) {
    MorphState.idle    => const Text('Pay ₹450'),
    MorphState.loading => const SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
    MorphState.success => const Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(Icons.check_rounded, size: 18), SizedBox(width: 6), Text('Paid')],
    ),
    MorphState.error   => const Text('Try again'),
  },
)
```

### 4. `HoldToConfirm`

Press-and-hold confirmation with accelerating detent ticks, lock-in spring pop, and spring snap-back on early release:

```dart
HoldToConfirm(
  duration: const Duration(milliseconds: 1150),
  hapticSteps: 6,
  acceleratingDetents: true,
  onConfirmed: executePayment,
  builder: (context, progress, isHolding) => MyPayPill(
    label: isHolding ? 'Hold… ${(progress * 100).round()}%' : 'Hold to Pay ₹470',
    fillFraction: progress,
  ),
)
```

## Copy-Paste Recipes CLI (`dart run tactile_kit`)

`tactile_kit` is a **hybrid** package: the spring physics and native
haptics/audio engine ship on `pub.dev`, while polished UI is delivered as
**copy-paste recipes** you own outright. No wrappers to fight and no visual
lock-in — every recipe is a plain Dart file you edit in place.

```bash
# See what's available
dart run tactile_kit list

# Copy the hold-to-pay pill and keycap into lib/ui/tactile/
dart run tactile_kit add hold_pay_pill keycap_button
```

| Recipe | File | What you get |
|---|---|---|
| `keycap_button` | `tactile_keycap_button.dart` | 3D keycap with a collapsing lip, dual shadow, and selected state |
| `hold_pay_pill` | `tactile_hold_pay_pill.dart` | Hold-to-pay pill morphing `idle → loading → success / error` |
| `cue_pad` | `tactile_cue_pad.dart` | 5-key hardware feedback pad (`tick`, `tap`, `thud`, `confirm`, `error`) |

Options: `--dir <path>` changes the target directory (default
`lib/ui/tactile`) and `--force` overwrites existing files. Recipes import only
`package:flutter/material.dart` and `package:tactile_kit/tactile_kit.dart`, so
they stay editable, portable, and free of hidden framework coupling.

## Example Playground

Run the interactive coffee checkout showcase in [`example/`](example/) to experience all primitives composed together with live Feel, Haptics, Sound, and Reduce Motion controls.

## Roadmap

- **`v0.1.0`:** `TactileScope`, `TactileFeedback`, `TactilePress` / `.builder`, `MorphButton` / `SpringAnimatedSize`, `HoldToConfirm`, native Android (`VibrationEffect` + `AudioTrack`) & iOS (`CHHapticEngine` + `AVAudioEngine`) engines, copy-paste recipe CLI
- **`v0.2.0`:** `DetentScrubber` / `TactileDial`, `ElasticSegmentedControl`, Web Audio procedural synth driver
- **`v0.3.0`:** `DynamicPill` / `MorphSurface` + live interactive Flutter Web gallery
