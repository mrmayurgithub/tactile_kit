# Project Intent: Tactile Micro-Interactions Kit (Physics + Haptics + Micro-Audio)

> **Working Folder:** `packages/tactile-kit`  
> **Target Registry:** Decide in Phase 0: `pub.dev` (Flutter) OR `npm` (React/Web) — or dual-roadmap starting with one  
> **Current Phase:** Phase 0 — Initial Understanding, Platform Choice, Naming & `v0.1.0` Architecture Planning (do NOT write package implementation code yet until the user approves the plan)

---

## 1. The Core Idea & Why It Exists

In the vibe-coding era, anyone can generate a functional screen in 30 seconds — which is why so many apps now feel flat, generic, and lifeless ("AI slop UI"). What immediately makes an app feel **Apple / Family / Stripe / Linear-grade** isn't flashy rainbow borders or heavy page transitions; it's **physical tactile feel**: interruptible spring physics, velocity-aware gestures, crisp haptic detents, and subtle micro-audio feedback.

### Verified Market Gap (December 2026)
- On **`npm`**, tactile pieces are fragmented across 5+ separate libraries (`@number-flow/react`, `@animate-ui/react`, `smoothui`, `beUI`/`soundcn`, `use-haptic`). Nobody bundles **interruptible spring primitives + synced Web Audio micro-sounds + mobile-web haptics** into one cohesive, zero-gimmick, headless-first kit.
- On **`pub.dev`**, `motor` and `flutter_physics` provide low-level spring math, and `flutter_micro_interactions` (v0.3) provides pre-styled flashy widgets (`BorderBeam`, `ThinkingOrb`, `JellyRadioGroup`) — but there is **no clean, non-gimmicky, wrapper-first tactile feel kit** where the developer owns 100% of the visual design and the package supplies Apple/Family-grade physical interactions + synced haptics.

---

## 2. Core Design Principle: Wrapper-First, Zero-Gimmick Developer Control

> **You bring your own design. We bring the physical feel.**

Every primitive must:
- **Wrap any custom child widget/element** (never lock developers into hardcoded colors, fonts, or opinionated button styles).
- **Be 100% interruptible** (physics-driven springs that preserve velocity if the user taps, drags, or cancels mid-animation).
- **Pair motion with subtle tactile feedback** (native haptics on mobile, optional zero-MP3 synthesized Web Audio clicks on web — always respecting global mute and OS reduced-motion settings).

### The Focused Catalog of 7 Signature Primitives
1. **`TactileFeedback` (Engine):** Unified semantic API (`tactile.tick()`, `tactile.confirm()`, `tactile.thud()`, `tactile.error()`) mapping to crisp native haptics (mobile) and/or zero-asset synthesized Web Audio micro-clicks (web).
2. **`TactilePress`:** Wraps any button/card to add realistic velocity-aware press squish + spring release bounce + synced micro-feedback.
3. **`MorphButton`:** Smooth spring-width and content morph across `idle → loading → success / error` (checkmark draw, subtle error shake + haptic) with zero layout jump — developer styles every state.
4. **`HoldToConfirm`:** Press-and-hold progressive fill with rising haptic intensity for financial/destructive actions (*"Hold to Pay ₹450"*), cleanly snapping back on early release.
5. **`DetentScrubber` / `TactileDial`:** Smooth ruler/slider with rubber-banded edges and magnetic notches firing crisp haptic ticks at each step (prices, tips, quantities, timers, scrubbing).
6. **`ElasticSegmentedControl`:** Sliding spring pill indicator that stretches subtly with velocity around any custom tab children.
7. **`DynamicPill` / `MorphSurface`:** Interruptible spring expansion from a compact floating pill/badge/card into an expanded panel (Dynamic Island / Family app feel) with drag-to-dismiss momentum.

---

## 3. Incremental Release Roadmap

- **`v0.1.0` — The Core 3 + Feedback Engine (Target: 1 week):**
  - `TactileFeedback` engine (haptics + optional zero-asset synthesized micro-sounds + reduced-motion/mute config)
  - `TactilePress`, `MorphButton`, and `HoldToConfirm`
  - Interactive showcase playground app demonstrating all 3 side-by-side with live feel toggles
- **`v0.2.0` — Gesture-Driven Primitives:**
  - `DetentScrubber` (magnetic notch ruler/slider)
  - `ElasticSegmentedControl` (stretchy velocity-aware pill tabs)
- **`v0.3.0` — Signature Surface & Distribution:**
  - `DynamicPill` / `MorphSurface` (interruptible pill ↔ panel transition with drag momentum)
  - Live interactive web demo / gallery + copy-paste recipes & `llms.txt`

---

## 4. Phase 0: What This Thread Should Plan First

Before writing any implementation code, align with the user on:
1. **Primary Platform First:** `pub.dev` (Flutter — mobile-first where haptics & gestures shine) vs. `npm` (React/Tailwind — huge web reach, copy-paste shadcn + headless hooks).
2. **Final Package Name** (check live registry availability — short, crisp, memorable).
3. **Exact `v0.1.0` API Taste** (show concise snippets for `TactilePress`, `MorphButton`, `HoldToConfirm`, and `TactileFeedback` proving zero visual lock-in).
4. **Spring Physics & Haptic/Audio Architecture** (e.g., leveraging `motor` or pure `SpringSimulation` on Flutter; `motion`/CSS springs + Web Audio oscillator synthesis on Web).
