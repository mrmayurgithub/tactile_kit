## 0.1.8

* Clarified platform, scrollable delay, accessibility, and reduced-motion documentation across `README.md`, `llms.txt`, `SKILL.md`, and dartdoc comments.
* Fixed `MorphButton` example contrast in `README.md` and aligned podspec/Gradle/doc versions.

## 0.1.7

* Added GitHub Actions CI workflow, 3-layer architecture diagram, Scope section in `README.md`, and `context7.json` for AI coding agents.
* Fixed Flutter 3.27 compatibility in `example/lib/main.dart` (`SwitchListTile.adaptive` `thumbColor`) and cut package archive size to ~528 KB by removing redundant per-widget GIFs.

## 0.1.6

* Removed `pubspec.yaml` `screenshots:` sidebar thumbnails and unused static PNGs (README GIFs remain the primary visuals).

## 0.1.5

* Delayed `TactilePress` squish and press feedback by `40 ms` inside `Scrollable` ancestors so quick scroll swipes do not trigger it (a finger resting longer before scrolling still will), while keeping fast taps responsive.
* Added `kTouchSlop` drag-off cancellation in `TactilePress` so dragging off a button immediately rebounds before pointer-up, and hardened pointer state cleanup on disable/keyboard activation.

## 0.1.4

* Replaced the full-phone About GIF with a focused `2x2` interactive bento hero (`demo.gif`, 217 KB) showcasing `TactilePress.builder`, `SpringAnimatedSize`, `MorphButton`, and `HoldToConfirm` with live touch indicators.

## 0.1.3

* Added focused per-primitive component GIFs (`tactile_press.gif`, `morph_button.gif`, `hold_to_confirm.gif`) in `README.md` and replaced portrait sidebar thumbnails with landscape `800x500` `pub.dev` screenshot cards.

## 0.1.2

* Added wordmark banner, package badges, table of contents, and bugs/license sections to `README.md`.

## 0.1.1

* Trimmed `README.md` for readability, updated install instructions to `flutter pub add tactile_kit`, and switched embedded demo GIFs to absolute raw GitHub URLs for `pub.dev` rendering.

## 0.1.0

* Initial release with zero third-party Dart dependencies.
* Added app-wide feel, feedback, and reduced-motion configuration with four presets (`crisp`, `snappy`, `soft`, `heavy`).
* Added press-response, state-morphing, and hold-to-confirm widgets that wrap your own UI.
* Added native Android and iOS haptics and opt-in procedural micro-audio, plus Flutter fallbacks on web and desktop.
* Added `dart run tactile_kit` CLI for copying standalone starter widgets into a project.
* Added `example/` checkout app and `llms.txt` / `SKILL.md` references.
