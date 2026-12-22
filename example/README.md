# `tactile_kit` Checkout Example

An interactive coffee checkout app demonstrating `tactile_kit` v0.1.8:

- **Lab controls:** Switch live between `Crisp`, `Snappy`, `Soft`, and `Heavy`, and toggle **Haptics**, **Procedural Micro-Audio**, **Reduce Motion**, and **Simulate Card Decline**.
- **Tappable wallet card (`TactilePress`):** Tap the brushed-metal card to switch between `tactile / personal` and `tactile / everyday` with spring press feedback.
- **Tip keycaps (`TactilePress.builder`) & spring-driven total (`SpringDriver`):** Four tip buttons (`No tip`, `+₹20`, `+₹50`, `+₹100`) with spring-driven lip/shadow compression that animate the checkout total with `SpringDriver`.
- **Pay pill (`HoldToConfirm` + `MorphButton`):** Press-and-hold payment pill with accelerating detents, `onShortTap` hint, hint reset on `onHoldStart`, early-release snap-back, and morphing across `idle → loading → success / error`.
- **Cue Pad:** Test `tick`, `tap`, `thud`, `confirm`, and `error` individually on a real device.

## Run

```bash
cd example
flutter pub get
flutter run
```

> Tip: Run on a real Android or iOS device to test native haptics and procedural micro-audio.
