# Elise — Documentation

Qt 6 / QML car infotainment frontend running on Raspberry Pi 5 under cage.

## Index

- [architecture.md](architecture.md) — overview, controllers, state model, z-order
- [components.md](components.md) — every QML component and its public API
- [design-reference-vexto.md](design-reference-vexto.md) — the rebrand reference: measured palette, type, shape, glass, map look, and the decisions taken
- [theming.md](theming.md) — Tokens and Colours: structure, palette roles, icons, and the rules the build enforces
- [interactions.md](interactions.md) — gestures, state transitions, hit-testing model
- [build-deploy.md](build-deploy.md) — cross-compile and deploy to the Pi
- [desktop-dev.md](desktop-dev.md) — run the UI on a workstation, no Pi in the loop
- [dictation.md](dictation.md) — the keyboard's microphone key: offline speech to text
- [thinking-orb.md](thinking-orb.md) — the animated logo: native port of thinking-orbs, golden + pixel verified
- [input-replay.md](input-replay.md) — scripted touch for reproducing input bugs on the desktop

## Source layout

```
src/elise/
├─ main.cpp        # engine bootstrap
├─ core/           # C++ controllers (System, Player, Navigation)
├─ ui/             # QML module `Elise` (Theme is a singleton)
└─ icons/          # white-fill SVGs colorized at runtime
```

Docs live outside `src/` so they are never copied into the build tree or the
target image.
