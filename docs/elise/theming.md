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

`System` (the C++ `SystemController`) owns theme **state** only — `darkTheme`
(pinned to dark: the light palette was not redesigned), `accentKey`, and the
accent options behind it. It has no colour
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

There is one visual language — the rebrand's
([design-reference-vexto.md](design-reference-vexto.md)). Containers are
near-neutral (a 7 % tint of the colour they carry), secondary is a neutral
raised grey for selection, and the accent (orange by default) is spent on
signal: primary actions, progress, active state.

Beyond the Material roles the palette adds `glassTint`, `glassTintPressed`,
`glassFallback` and `glassEdge` (the frosted surfaces over the map),
`panelGlass` and `panelCard` (the dashboard's dark veil and its cards) and
`numeralDim` (the less-significant digits of a `Numeral`).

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

- **`uiScale`, `px()`, `pt()`** — every pixel token is designed for the
  1024×600 panel and multiplied by `uiScale`, which `Main.qml` binds to the
  window (`min(w/1024, h/600)`, never below 1 — so the Pi is unaffected).
  Text also multiplies by `Settings.appearance.textScale` (Aparência → Tamanho
  do texto). Component geometry constants go through `Tokens.px(n)` /
  `Tokens.pt(n)` too, so a bigger screen grows the whole layout.
- **`spacing`, `padding`, `rounding`** — named steps (`small`, `medium`,
  `large`, `largeIncreased`, `extraLarge`, …).
- **`font`** — role-based fonts in Outfit: `body`, `label` (small / medium /
  large), `title` (medium / large, light) and `numeral` (medium / large,
  extra-light).
- **`fontSize`** — a pixel scale (`micro` 10 … `display` 26, plus `numeral`
  34 and `numeralLarge` 56) for call sites that set `font.pixelSize`.
- **`fontWeight`** — `hero`, `title`, `body`, `strong`. Nothing in the look is
  bold; hierarchy is size and ink strength.
- **`icon`**, **`control`** (minimum touch sizes — `medium` is the floor for
  anything tapped while driving), **`border.hairline`**.
- **`anim`** — durations and easing curves. Every duration is gated on the
  user's animation preference.
- **`transparency.glass`** — frosted glass over the map; off turns every
  `Glass` into a translucent fill.

## Rules

Enforced by `tests/ui_tokens.py` (run by `ctest`, and on its own with
`python3 src/elise/tests/ui_tokens.py`):

- no `System.<colour>` anywhere — use `Colours.palette`;
- no hex colour literal outside `Colours.qml` and `Poi.qml`, and no
  `"white"`/`"black"` outside `Colours.qml` — use a role, or `Colours.map`
  for world colours;
- no numeric `font.pixelSize` outside `Tokens.qml`;
- no heavy weight literal (`Font.Medium` … `Font.Black`) outside `Tokens.qml`
  — use `Tokens.fontWeight` (the speed-camera sign, drawn as road signage, is
  the exception);
- no `qrc:/icons/…` path and no `MaterialIcon`/`SvgIcon` — use
  `Icon { name: … }`.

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

## Icons

`src/elise/icons/` is generated: `tools/icons/build_icons.py` maps semantic
names ("close", "wifi-low", "weather-rain") to Hugeicons Stroke Rounded glyphs
from a pinned `@iconify-json/hugeicons` (MIT) and writes the SVGs plus
`icons.cmake`. Glyphs the free set lacks are drawn in the same style under
`tools/icons/custom/`. `--check` fails if the output is stale.

The SVGs keep `currentColor`. `Icon { name; color; size }` asks
`IconProvider` (`image://icon/<name>?color=`) for a raster at exactly that
size with the colour substituted — a 1.5 px stroke stays crisp, and no shader
pass runs per icon.
