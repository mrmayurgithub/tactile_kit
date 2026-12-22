---
name: tactile-kit
description: Integrate tactile_kit (v0.1.8) into a Flutter app to add press springs, hold-to-confirm, state-morphing buttons, haptics, and optional sound around existing widgets. Do not use for non-Flutter projects or when a full styled component library is requested.
---

# Using `tactile_kit` (v0.1.8)

Read [llms.txt](llms.txt) for all exact signatures, defaults, CLI flags, and platform behavior. Import only `package:tactile_kit/tactile_kit.dart`, and keep the user's existing colors, typography, and layout untouched.

## When to Use Each Widget

- **`TactileScope` + `TactileConfig`:** Wrap the app or subtree to set global feel (`crisp`, `snappy`, `soft`, `heavy`), haptics, opt-in sound, reduced motion, or custom drivers.
- **`TactilePress`:** Wrap any existing button, card, chip, or row for press squish and tap feedback.
- **`TactilePress.builder`:** Use when press progress (`0.0` to `1.0`) should also drive shadows, lip collapse, or tint.
- **`MorphButton`:** Use for async actions transitioning across `idle`, `loading`, `success`, and `error` with spring size changes and error shake.
- **`SpringAnimatedSize`:** Use for standalone containers whose size should animate with springs instead of curves.
- **`HoldToConfirm`:** Use for high-stakes actions (payments, deletes) that require sustained holding with escalating ticks and snap-back on early release.
- **`TactileFeedback`:** Trigger `tick`, `tap`, `thud`, `confirm`, or `error` manually on custom gestures.
- **`TactileSpring.perceptual` / `SpringDriver`:** Build custom spring animations from `duration` and `bounce`.
- **CLI recipes (`dart run tactile_kit add ...`):** Copy starter widgets (`keycap_button`, `hold_pay_pill`, `cue_pad`) when the user wants editable UI scaffolding.

## Common Pitfalls

1. **Use `read` in callbacks, `of` in `build()`:** `TactileScope.of` and `TactileFeedback.of` subscribe the `BuildContext`. Inside tap handlers, timers, or listeners, call `TactileScope.read(context).toFeedback()`.
2. **Always wire `onShortTap` on `HoldToConfirm`:** Quick releases (`< 4%` progress) fire no `cancelFeedback`. Show a visible "Press and hold" hint in `onShortTap`.
3. **Inert widgets without callbacks:** `TactilePress` does nothing when both `onTap` and `onLongPress` are `null`; `HoldToConfirm` does nothing when `onConfirmed` is `null`.
4. **Composing `HoldToConfirm` inside `MorphButton`:** Put `HoldToConfirm` in the `MorphState.idle` branch with `resetAfterConfirm: false`, `scaleWhileHolding: 1.0`, and `confirmFeedback: TactileEvent.none`. Omit `onTap` on the outer `MorphButton` while idle so gestures and confirm cues do not collide.
5. **Do not double-wrap or double-scale:** `MorphButton` already wraps its child in `TactilePress`. Do not nest `TactilePress` around `MorphButton` or wrap either in `AnimatedScale`.
6. **Do not pin `MorphButton` in tight constraints:** Fixed `SizedBox` dimensions prevent `SpringAnimatedSize` from morphing. Size via child content and padding.
7. **Keep `pressDepth: 0.0` on flat UI:** Only apply positive `pressDepth` on elevated keycap-style surfaces, not flat list rows or icons.
8. **Avoid nested tap handlers:** Remove inner `GestureDetector` / `InkWell` tap handlers inside `TactilePress` or `HoldToConfirm` so gesture arenas do not conflict.
9. **Overflowing effects need `Clip.none`:** Set `clipBehavior: Clip.none` on `MorphButton` or `SpringAnimatedSize` if a child animates outside its bounds (confetti, glows).
10. **Transition-only feedback on `MorphButton`:** `successFeedback` and `errorFeedback` fire only on state changes after initial mount.
11. **Reduced motion does not mute feedback:** `reduceMotion: true` / `MediaQuery.disableAnimationsOf` removes motion (`scale` stays `1.0`, `TactilePress.builder` `pressProgress` stays `0.0`, sizes snap, shake is `0.0`), but haptics and sound still fire unless `hapticsEnabled` / `soundEnabled` are turned off.
12. **Springs vs fixed durations:** Press scale, morph sizing, error shake, and hold snap-back use springs; inside `Scrollable` ancestors, `TactilePress` delays press `40 ms` (cancels on `kTouchSlop` drift, so quick scroll swipes don't trigger it while a finger resting longer still will; `HoldToConfirm` starts immediately on touch-down), quick-tap hold (`65 ms` when released before reaching 75% of press travel), `pressedOpacity` (`90 ms`), `MorphButton` content/decoration transitions (`180 ms` / `220 ms`), and `HoldToConfirm` forward progress (`duration`, linear) use fixed durations.
13. **Testing:** Inject fake drivers or `NoopHapticDriver` / `NoopSoundDriver` via `TactileScope` instead of hitting platform channels, and verify real haptics/audio on a device.
