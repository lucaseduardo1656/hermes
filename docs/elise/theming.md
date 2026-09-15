# Theming

Two singletons, and nothing else:

| | Owns | Values live in |
|---|---|---|
| **`Tokens`** | spacing, padding, rounding, type, icon and touch sizes, motion | `src/elise/ui/Tokens.qml` |
| **`Colours`** | every colour: the role palette, and the world colours | `src/elise/ui/Colours.qml` |

This page describes the structure and the rules. It deliberately does not
copy the values — the previous version of this page listed a gold accent
that no longer matched the code, which is exactly what copied numbers do.
Read the two files for values.

`System` (the C++ `SystemController`) owns theme **state** only — `darkTheme`,
`accentKey`, `designKey`, and the option lists behind them. It has no colour
properties; it used to, components read them directly, and that was a second
colour API beside the palette. `tests/ui_tokens.py` keeps it gone.

## Colours

### `Colours.palette` — the role palette

Material 3 roles, derived from theme state so dark/light and the accent flip
everything at once:

- **surfaces** — `m3background`, `m3surface`, `m3surfaceContainerLowest` …
  `m3surfaceContainerHighest`, `m3surfaceVariant` (an elevation ladder toned
  from surface toward the ink);
- **ink** — `m3onSurface`, `m3onSurfaceVariant`, `m3outline`,
  `m3outlineVariant`;
- **accent** — `m3primary` and its containers, `m3secondary`, `m3tertiary`,
  each with its `on…` colour;
- **status** — `m3error` (+ container), `m3success`; `m3scrim`, `m3shadow`.

Two roles are not Material and are named so they are not mistaken for it:

- `primaryPressed` — the pressed tone each accent preset picks by hand;
- `pressedOverlay` — the tint under a pressed row (`m3onSurface` at 7%).

The source values the palette is built from sit in `Colours._base`, keyed on
`System.darkTheme`; the accent comes from `System.accentOptions` by
`System.accentKey`. Components never read `_base`.

The **Nothing** design (`System.designKey === "nothing"`) keeps surfaces
neutral and spends the accent only on primary actions and alerts; it is
implemented inside the palette, so no call site changes with it.

### `Colours.map` — colours that belong to the world

A speed-limit sign is white with a red ring whatever the accent is, and map
pins sit on map tiles rather than on our surfaces. These are deliberately
**not** derived from the palette, and a rebrand should leave them alone:
marker outline and shadow, the dropped pin, the regulatory sign's face, ring
and text, the speed-camera amber-on-black, and the attribution text and halo.

### Data colours

POI category colours live in `Poi.qml` (`Poi.color(category)`). They are
data — fuel is orange, a pharmacy teal — not UI chrome.

## Tokens

- **`spacing`, `padding`, `rounding`** — named steps (`small`, `medium`,
  `large`, `largeIncreased`, `extraLarge`, …).
- **`font`** — role-based fonts: `body`, `label`, `title` (small / medium /
  large) and `icon`. The Nothing design changes these (wide-tracked caps for
  labels, bolder titles) in one place.
- **`fontSize`** — a pixel scale (`micro` 9 … `display` 20) for call sites that
  set `font.pixelSize`. Kept separate from `font` so migrating off the legacy
  library did not silently rescale text from px to pt; moving those sites onto
  role fonts is a visual change for its own pass.
- **`icon`**, **`control`** (minimum touch sizes — `medium` is the floor for
  anything tapped while driving), **`border.hairline`**.
- **`anim`** — durations and easing curves. Every duration is gated on the
  user's animation preference.

## Rules

Enforced by `tests/ui_tokens.py` (run by `ctest`, and on its own with
`python3 src/elise/tests/ui_tokens.py`):

- no `System.<colour>` anywhere — use `Colours.palette`;
- no hex colour literal outside `Colours.qml` and `Poi.qml`, and no
  `"white"`/`"black"` outside `Colours.qml` — use a role, or `Colours.map`
  for world colours;
- no numeric `font.pixelSize` outside `Tokens.qml`.

Not enforced, but the same principle:

- **Component geometry is not a design token.** The player bar's height, a
  keycap's type size, the speed readout sized against its 64 px disc — these
  describe one component, so they are named `readonly property` constants in
  that component. A token is a value shared across unrelated components that
  defines a look.
- Arithmetic on a token (`Tokens.spacing.large + 3`) usually means a token is
  missing.
- Accent is signal, not decoration: primary actions, progress, active state.

## Checking a restyle

Most of the map overlays never appear on a desk without GPS. They take their
data as properties, so they can be rendered with fixed values; see
`docs/elise/input-replay.md` for driving and grabbing the real app, which is
how the move onto this palette was compared screen by screen.

## SVG icons

Icons under `src/elise/icons/` are monochrome `fill="white"` SVGs; `SvgIcon`
recolours them at runtime with `MultiEffect.colorization` (default
`Colours.palette.m3onSurface`). Stroke-based icons do not colourise — convert
them to fills before adding.
