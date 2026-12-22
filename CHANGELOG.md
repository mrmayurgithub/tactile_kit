## 0.1.0

* Initial release of `tactile_kit` — wrapper-first tactile micro-interactions for Flutter with zero external Dart dependencies.
* **Config & Physics:**
  * Added `TactileScope` (`of`, `read`, `maybeOf`), `TactileConfig` (with global `hapticIntensity`, `soundVolume`, and automatic `MediaQuery.disableAnimationsOf` reduced-motion support), and `TactileFeel` presets (`crisp`, `snappy`, `soft`, `heavy`) with configurable `pressDepth`.
  * Added `TactileSpring.perceptual(duration, bounce)` (1:1 with Figma & SwiftUI spring authoring) and `SpringDriver` for velocity-preserving `SpringSimulation`s.
* **Feedback Engine:**
  * Added `TactileFeedback` semantic API (`tick`, `tap`, `thud`, `confirm`, `error`) with pluggable `HapticDriver` and `SoundDriver` interfaces.
  * Added native Android (`TactileKitPlugin.kt`, Built-in Kotlin Gradle, API 24+) and iOS (`TactileKitPlugin.swift`, Core Haptics `CHHapticEngine` + `AVAudioEngine`, iOS 13+, with `PrivacyInfo.xcprivacy`) engines providing calibrated off-main-thread haptics and opt-in zero-asset procedural PCM micro-audio (`NativeSoundDriver`), with graceful fallbacks on Web/Desktop.
* **Primitives:**
  * Added `TactilePress` & `TactilePress.builder` — interruptible press squish, optional `pressDepth`, live `pressProgress`, keyboard focus/activation, and quick-tap dip guarantee inside scrollables.
  * Added `MorphButton` & public `SpringAnimatedSize` — frame-0 spring width/height morphing across `idle`, `loading`, `success`, and `error` with zero layout jump, custom `contentTransitionBuilder`, confirmation feedback, and horizontal spring error shake.
  * Added `HoldToConfirm` — press-and-hold confirmation with accelerating detents, lock-in pop, spring snap-back, `onShortTap` discoverability hook, `HoldCancelDetails` telemetry, and configurable `dragSlop`.
* **Hybrid CLI & Agent Docs:**
  * Added `dart run tactile_kit` pure-Dart copy-paste recipe CLI (`list`, `add keycap_button hold_pay_pill cue_pad`, `--all`, `--dir`, `--force`).
  * Added agent-ready `llms.txt` and `SKILL.md` references.
  * Added cohesive interactive coffee checkout showcase in `example/`.
