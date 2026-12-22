---
name: tactile-kit
description: Integrate the tactile_kit Flutter package (v0.1.0) — wrapper-first spring press physics, synced haptics, and opt-in micro-audio — into an existing Flutter app. Use when a user asks for tactile or haptic feedback, springy button press interactions, hold-to-confirm payments or deletes, morphing async submit buttons, or Apple/Linear-grade feel without changing their visual design. Do NOT use for React/web/non-Flutter code, or when the user wants ready-made styled widgets or a full design system.
---

# Integrating `tactile_kit` (v0.1.0)

`tactile_kit` adds physical feel — interruptible springs, synced haptics, optional micro-audio — by **wrapping** widgets the user already has. It never owns colors, typography, layout, or animations of its own beyond transforms and size morphing. Full API reference lives in [llms.txt](llms.txt); read it before inventing any symbol, parameter, or default.

Ground rules for every integration:
- **Never replace the user's design tokens.** Wrap their existing widgets; pass their padding/colors through untouched.
- **Never invent APIs.** The exported surface is limited to: `TactileScope`, `TactileConfig`, `TactileFeel`, `TactileSpring`, `SpringDriver`, `SpringAnimatedSize`, `TactileFeedback`, `TactileEvent`, `HapticDriver`, `SoundDriver`, `NativeHapticDriver`, `NoopHapticDriver`, `NativeSoundDriver`, `NoopSoundDriver`, `TactilePress`, `MorphButton`, `MorphState`, `HoldToConfirm`, `HoldCancelDetails`, `HoldCancelReason`.
- **Import only** `package:tactile_kit/tactile_kit.dart`.

## When to Use

- User wants buttons, cards, chips, tiles, or list rows to feel physically pressable with bounce/spring recoil.
- User wants haptic or subtle sound cues tied to UI actions (`tick`, `tap`, `thud`, `confirm`, `error`).
- User wants async submit buttons that morph through loading/success/error without layout jump.
- User wants "hold to pay / hold to delete" safety interactions with progress and escalating haptics.
- User asks for spring-based size changes on custom expanding containers or Figma/SwiftUI-style spring values (`duration` + `bounce`).
- User wants an app-wide "feel" preset with mute toggles and reduced-motion support.

## When NOT to Use

- Non-Flutter projects (React, React Native, SwiftUI, web-only). This package is Flutter/Dart only.
- The user wants pre-styled components, a theme, or a visual redesign — `tactile_kit` is wrapper-first and unopinionated (recipes are only copy-paste starting points).
- The user wants a custom `.ahap` / arbitrary waveform authoring engine beyond semantic `TactileEvent` cues — they should plug a custom `HapticDriver` into `TactileScope` instead.
- Pure navigation/hero/page transitions unrelated to press or size physics.
- Features from the roadmap that do not exist in v0.1.0: `DetentScrubber`, `TactileDial`, `ElasticSegmentedControl`, `DynamicPill`, `MorphSurface`.

## Decision Matrix

| UI need | Use | Why / notes |
|---|---|---|
| Existing button, card, icon, list row | `TactilePress(child: ..., onTap: ...)` | Zero styling; adds press squish, bounce, `pressFeedback: tap` |
| Elevated 3D keycap / shadow that collapses on press | `TactilePress.builder` with `pressProgress` | Drive shadow, lip, elevation from `0.0 → 1.0`; keep `pressDepth: 0.0` and collapse manually, or use recipe `keycap_button` |
| Async submit button (`idle → loading → success / error`) | `MorphButton` | Spring width/height morph, confirms on success, shakes + error cue |
| High-stakes payment / delete | `HoldToConfirm` (or recipe `hold_pay_pill`) | Requires sustained hold; early release springs back; wire `onShortTap` |
| Hold-to-pay combined with async result | `hold_pay_pill` recipe, or `HoldToConfirm` inside `MorphButton` `idle` | See composition snippet below; avoid double confirm cues |
| Custom expanding/collapsing container | `SpringAnimatedSize` | Interruptible width/height springs; replaces `AnimatedSize` |
| Convert Figma/SwiftUI spring (`duration`, `bounce`) | `TactileSpring.perceptual(duration: ..., bounce: ...)` | Returns a `SpringDescription` for any spring param |
| App-wide feel/mute/reduced-motion settings | `TactileScope` + `TactileConfig` | `TactileFeel.crisp` default; presets `crisp`, `snappy`, `soft`, `heavy` |
| Manual cue on a custom gesture | `TactileScope.read(context).toFeedback().confirm()` etc. | Never use `TactileScope.of` / `TactileFeedback.of` in a callback (they subscribe) |
| Device haptic/audio audit or demo | `cue_pad` recipe (`TactileCuePad`) | Five keys firing `tick`, `tap`, `thud`, `confirm`, `error` |
| Custom platform haptics or audio | Implement `HapticDriver` / `SoundDriver` | Inject via `TactileConfig`; all driver errors are swallowed |

## Step-by-Step Integration Playbook

### 1. Wrap the root in `TactileScope`
Put it high in the tree (above `MaterialApp`/`WidgetsApp` is fine), keeping the user's existing app widget as `child`. Omitting it works (defaults apply), but explicit config is recommended.

```dart
TactileScope(
  config: TactileConfig(
    feel: TactileFeel.crisp,   // crisp | snappy | soft | heavy
    hapticsEnabled: true,
    soundEnabled: false,       // opt-in; full procedural audio on Android + iOS
    // reduceMotion: null,     // null => follows MediaQuery.disableAnimationsOf
  ),
  child: MyApp(),
)
```
If settings are user-toggleable, keep them in the user's existing state and rebuild `TactileScope` (value equality triggers updates).

### 2. Wrap existing widgets without touching their visuals
Find the user's actual widget (their `InkWell`-free custom container, `GestureDetector` button, card) and wrap it. Do **not** reimplement their styling.

```dart
// BEFORE: user's widget has its own GestureDetector/onTap
MyTipCard(label: '+₹20', onTap: () => selectTip(20))

// AFTER: remove the inner tap handler (or keep only visuals) and let TactilePress own gestures
TactilePress(
  onTap: () => selectTip(20),
  semanticLabel: '+₹20 Tip',
  child: MyTipCard(label: '+₹20'),   // colors, padding, radius untouched
)
```
- For custom 3D surfaces, use `TactilePress.builder` instead and consume `pressProgress` for shadow/elevation/tint. Keep `pressDepth: 0.0` unless the surface is genuinely an elevated keycap (`1.5–2.5`).
- Keep default `pressFeedback: TactileEvent.tap`; set `pressDepth`, `scaleDown`, `pressedOpacity`, or `spring` per-widget only when intentionally diverging from scope feel.
- Remember: with no `onTap` and no `onLongPress`, `TactilePress` is inert.

### 3. Wire high-stakes and async flows correctly
For async submits, drive `MorphButton` from the user's existing state (`setState` or their state manager):

```dart
MorphButton(
  state: _morphState, // map the user's existing state to MorphState.idle/loading/success/error
  onTap: _submit,     // optional; taps are disabled automatically while loading
  decorationBuilder: (_, state) => BoxDecoration(color: /* user tokens */, borderRadius: ...),
  builder: (context, state) => switch (state) {
    MorphState.idle => const Text('Pay ₹450'),
    MorphState.loading => const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
    MorphState.success => const Text('Paid'),
    MorphState.error => const Text('Try again'),
  },
)
```

For destructive/payment actions, use `HoldToConfirm` and always wire `onShortTap` + `onCancelDetails`:

```dart
HoldToConfirm(
  duration: const Duration(milliseconds: 1150),
  hapticSteps: 6,
  onConfirmed: _deleteAccount,
  onShortTap: () => _showHint('Press and hold to delete'),          // REQUIRED for discoverability
  onCancelDetails: (d) => analytics.track('hold_cancel', {'reason': d.reason.name, 'p': d.progress}),
  builder: (context, progress, isHolding) => MyDeletePill(progress: progress, holding: isHolding),
)
```
- Compose with `MorphButton` only when you need `loading → success/error` after the hold. Put `HoldToConfirm` in the **`MorphState.idle` branch**, set `confirmFeedback: TactileEvent.none` on it (the `MorphButton` fires `successFeedback: confirm`), and pass **no `onTap`** to the outer `MorphButton`:

```dart
MorphButton(
  state: _state,
  successFeedback: TactileEvent.confirm,
  errorFeedback: TactileEvent.error,
  decorationBuilder: (_, s) => BoxDecoration(color: _colorFor(s), /* user radius */),
  builder: (context, state) => switch (state) {
    MorphState.idle => HoldToConfirm(
        confirmFeedback: TactileEvent.none, // avoid double confirm haptic
        onConfirmed: _runHoldThenAsync,
        onShortTap: _showHoldHint,
        builder: (context, progress, holding) => MyPill(progress: progress, holding: holding),
      ),
    MorphState.loading => const CircularProgressIndicator(),
    MorphState.success => const Text('Paid'),
    MorphState.error => const Text('Try again'),
  },
)
```

### 4. Optionally add a CLI recipe
Only when the user wants a ready-made base for a keycap, hold-to-pay pill, or cue pad. Confirm with the user before scattering files, or if they asked for one directly:

```bash
dart run tactile_kit list
dart run tactile_kit add keycap_button hold_pay_pill cue_pad
# custom location / overwrite:
dart run tactile_kit add keycap_button --dir lib/ui/tactile --force
```
Requires `tactile_kit` in `pubspec.yaml`. Recipes are copied into the repo for the user to own and restyle; default dir `lib/ui/tactile`. Widgets: `TactileKeycapButton`, `TactileHoldPayPill`, `TactileCuePad`.

## Common Pitfalls & Anti-Patterns

**Scope access — `read` in callbacks, `of` in `build`**
```dart
// DON'T: both register an InheritedWidget dependency inside a tap handler
onTap: () => TactileScope.of(context).toFeedback().tap(),
onTap: () => TactileFeedback.of(context).tap(),

// DO: in callbacks/timers/listeners, read the config without subscribing
onTap: () => TactileScope.read(context).toFeedback().tap(),
```
- `TactileFeedback.of(context)` subscribes via `TactileScope.of(context)` — reserve it (and `TactileScope.of`) for `build()`. In callbacks use `TactileScope.read(context).toFeedback()`.

**Hold-to-confirm needs `onConfirmed` and `onShortTap`**
```dart
// DON'T: inert widget (no onConfirmed) and silent quick taps (no onShortTap)
HoldToConfirm(builder: (_, p, h) => MyPill(progress: p)),

// DO:
HoldToConfirm(onConfirmed: _pay, onShortTap: _showHoldHint, builder: (_, p, h) => MyPill(progress: p)),
```

**Don't double-fire confirm haptics when nesting `HoldToConfirm` + `MorphButton`**
```dart
// DON'T: both default confirm cues fire; outer onTap competes with holding and adds an extra tap cue
MorphButton(onTap: _noop, state: _state, builder: (_, s) => s == MorphState.idle
    ? HoldToConfirm(onConfirmed: _pay, builder: ...) : ...),

// DO:
MorphButton(state: _state, successFeedback: TactileEvent.confirm, builder: (_, s) => s == MorphState.idle
    ? HoldToConfirm(confirmFeedback: TactileEvent.none, onConfirmed: _pay, onShortTap: _hint, builder: ...) : ...),
```

**Flat UI vs 3D keycaps**
```dart
// DON'T: add vertical travel to flat rows/icons (default pressDepth is already 0.0)
TactileScope(config: TactileConfig(feel: TactileFeel.crisp.copyWith(pressDepth: 3)), child: app)

// DO: per-widget depth only on elevated keycaps
TactilePress(pressDepth: 2.0, onTap: _tap, child: MyKeycap())
```

**Don't double-wrap `MorphButton`, and don't animate a second scale around a primitive**
```dart
// DON'T: MorphButton already contains TactilePress; wrapping adds a second press spring
TactilePress(onTap: _submit, child: MorphButton(state: _state, onTap: _submit, builder: ...))
// DON'T: wrap TactilePress in your own AnimatedScale; it owns the transform
AnimatedScale(scale: _pressed ? 0.95 : 1, child: TactilePress(onTap: _tap, child: MyCard()))

// DO: let the primitive own scale; use .builder for shadow/elevation/tint
MorphButton(state: _state, onTap: _submit, builder: ...)
TactilePress.builder(onTap: _tap, builder: (_, p) => MyCard(elevation: 6 * (1 - p)))
```

**Don't pin `MorphButton` in a tight box if size should morph**
```dart
// DON'T: tight width/height clamps SpringAnimatedSize
SizedBox(width: 120, height: 48, child: MorphButton(state: _state, builder: ...))

// DO: size the content/padding per state; give minimum via ConstrainedBox(minWidth: ...) only if needed
MorphButton(state: _state, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), builder: ...)
```

**Sound parity and reduced motion**
```dart
// DON'T: enable sound globally without checking whether the product wants audio cues
TactileScope(config: TactileConfig(soundEnabled: true), child: app)

// DO: keep soundEnabled false by default; enable when desired (full procedural synth on Android + iOS, fallback on Web/Desktop)
TactileScope(config: TactileConfig(soundEnabled: false), child: app)
```
- **External animations (Lottie, Rive, Hero, confetti, custom painters):** `TactilePress` skips `setState` on default press and `MorphButton` reparents outgoing children via `GlobalKey`, so external animations keep running smoothly without resetting. Drive external progress from `TactilePress.builder` (`pressProgress`) or `HoldToConfirm.builder` (`progress`), avoid nested `GestureDetector`/`InkWell` tap handlers inside `TactilePress`/`HoldToConfirm`, and pass `clipBehavior: Clip.none` on `MorphButton` / `SpringAnimatedSize` if a child animates outside its bounds (confetti, sparkles, outer glows).
- `reduceMotion` / OS `disableAnimations` keeps `TactilePress` and `HoldToConfirm` scale at `1.0` (no squish, `pressDepth: 0.0`, zero confirm pop, cancel snaps progress to `0.0`), snaps `MorphButton` / `SpringAnimatedSize` straight to the new size, zeroes `MorphButton` error shake, and makes content/decoration swaps immediate — but does **not** mute haptics or sound. Gate `hapticsEnabled` / `soundEnabled` separately.

## Testing & Verification Tips

1. **Inject recording drivers through `TactileScope`** — never hit platform channels in tests:
```dart
class RecordingHapticDriver implements HapticDriver {
  final calls = <(TactileEvent, double)>[];
  @override
  Future<void> trigger(TactileEvent event, {double intensity = 1.0}) async => calls.add((event, intensity));
}
class RecordingSoundDriver implements SoundDriver {
  final calls = <(TactileEvent, double)>[];
  @override
  Future<void> play(TactileEvent event, {double volume = 1.0}) async => calls.add((event, volume));
}

await tester.pumpWidget(TactileScope(
  config: TactileConfig(
    hapticDriver: haptics, soundDriver: sounds, soundEnabled: true,
  ),
  child: MaterialApp(home: TactilePress(onTap: () => taps++, child: const SizedBox(width: 100, height: 48))),
));
```
2. **Assert events, not wall-clock feels:** `tester.startGesture(center)`, `await tester.pump()`, `await tester.pump(const Duration(milliseconds: 50))` → expect `(TactileEvent.tap, 1.0)`; then `gesture.up()` + `tester.pumpAndSettle()`. For `HoldToConfirm`, advance with `tester.pump(const Duration(milliseconds: 100))` steps until `onConfirmed` fires; release before `duration` to test cancel.
3. **Test cancel reasons:** quick release (`< 4%` progress) → `onShortTap` + `HoldCancelReason.shortTap`; release after partial hold → `HoldCancelReason.releasedEarly` + `onCancel`; drag past `dragSlop` → `HoldCancelReason.draggedOff`. Remember `onConfirmed == null` makes the widget inert, and a tap does not fire `cancelFeedback`.
4. **Test reduced motion** two ways: `TactileConfig(reduceMotion: true)` or the OS route:
```dart
MediaQuery(data: const MediaQueryData(disableAnimations: true), child: /* scope + widget */)
```
Pump once and assert snap behavior: on `TactilePress` / `HoldToConfirm` the scale transform stays `1.0` (no squish at all, and `pressDepth` contributes `0.0` offset); on `MorphButton` / `SpringAnimatedSize` the size jumps straight to the new target and the error shake offset is `0.0` (content/decoration swaps are instant). Assert haptic events are still recorded, because reduced motion does not mute feedback.
5. **Respect scope config:** verify `hapticsEnabled: false`, `hapticIntensity: 0.5`, and `soundEnabled: false` propagate; `TactileFeedback` scales intensity/volume and swallows throwing drivers (`PlatformException` / `MissingPluginException`).
6. **Verify on a physical device** for actual haptics/audio: emulators and simulators often have no haptic hardware (Android `VibrationEffect` + `AudioTrack` and iOS `CHHapticEngine` + `AVAudioEngine` run natively on physical devices). Use the `cue_pad` recipe (`TactileCuePad`) to audit all five cues on hardware. Run `flutter analyze` after integration.

## Verification Checklist

- [ ] `TactileScope` wraps the app/subtree; settings changes rebuild it (value equality).
- [ ] Every wrapped widget keeps the user's original visuals, padding, and tokens.
- [ ] `TactilePress` instances have `onTap` or `onLongPress`; flat surfaces keep `pressDepth: 0.0`.
- [ ] `HoldToConfirm` has `onConfirmed`, `onShortTap`, and ideally `onCancelDetails`; nested composition inside `MorphButton` uses `scaleWhileHolding: 1.0`, `resetAfterConfirm: false`, `confirmFeedback: TactileEvent.none`, and no outer `MorphButton.onTap`.
- [ ] In callbacks use `TactileScope.read(context).toFeedback()`; use `TactileScope.of` / `TactileFeedback.of` only in `build()`.
- [ ] No `TactilePress` wrapping `MorphButton`; no manual scale animation around primitives; `clipBehavior: Clip.none` set on `MorphButton` if children overflow bounds (confetti/sparkles).
- [ ] `soundEnabled` decision is deliberate (opt-in `false` by default; full procedural audio on Android + iOS).
- [ ] Tests inject fake drivers and cover reduced motion; `flutter analyze` passes.
