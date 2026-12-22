# `tactile_kit` Checkout Example

An interactive coffee checkout app demonstrating `tactile_kit` v0.1.0:

- **Lab controls:** Switch live between `Crisp`, `Snappy`, `Soft`, and `Heavy`, and toggle **Haptics**, **Procedural Micro-Audio**, **Reduce Motion**, and **Simulate Card Decline**.
- **Tip keycaps (`TactilePress.builder`):** Four tip buttons (`No tip`, `+₹20`, `+₹50`, `+₹100`) with spring-driven lip and shadow compression.
- **Pay pill (`HoldToConfirm` + `MorphButton`):** Press-and-hold payment pill with accelerating detents, `onShortTap` hint, early-release snap-back, and morphing across `idle → loading → success / error`.
- **Cue Pad:** Test `tick`, `tap`, `thud`, `confirm`, and `error` individually on a real device.

## Run

```bash
cd example
flutter pub get
flutter run
```

> Tip: Run on a real Android or iOS device to test native haptics and procedural micro-audio.
