# `tactile_kit` Interactive Checkout Playground

A cohesive coffee checkout demo showcasing every `tactile_kit` v0.1.0 primitive working together:

- **Feel Presets & Sensory Toggles:** Switch live between `Crisp`, `Snappy`, `Soft`, and `Heavy`, and toggle **Haptics**, **Micro-Audio**, and **Reduce Motion**.
- **`TactilePress.builder`:** Recessed 3D tip keycaps (`₹0`, `+₹20`, `+₹50`, `+₹100`) with spring-synced shadow & lip collapse.
- **`HoldToConfirm` + `MorphButton`:** Press-and-hold Pay pill with accelerating detents, `onShortTap` hint, early-release snap-back, and zero-jump morph into `loading → Paid` or `Declined` (horizontal spring shake).
- **Cue Pad:** Test `tick()`, `tap()`, `thud()`, `confirm()`, and `error()` individually on real hardware.

## Run

```bash
cd example
flutter pub get
flutter run
```

> Tip: Run on a physical Android or iOS device to experience native haptics and procedural micro-audio.
