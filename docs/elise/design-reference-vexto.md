# Design reference — Vexto

The reference for the elise rebrand: **Vexto Dashboard – Traffic Management
Platform** by RonDesignLab on Dribbble, and its sibling **Vexto Mobile App**
(same design system, same map). It is a SaaS dashboard, not a head unit, so
this page keeps what carries over — colour, type, surfaces, effects, the map
look — and says where a car screen has to differ.

Everything below was measured from the full-resolution shots (3200×2400).
Most of them are photographed on a monitor or phone at an angle, so flat
colours are medians over clean patches and may drift a few units. The
style-guide slide gives four exact values; those are marked **(guide)**.

The images are third-party work and are **not** in the repo. They are
downloaded to `build/design-ref/` (gitignored):

| Path | What |
|---|---|
| `vexto/01…07-*.png` | dashboard shots: chart close-up, bus card, schedule table, efficiency chart, map close-up, full dashboard, style guide |
| `vexto-mobile/01…07-*.png` | mobile shots: map pills, glass card + puck, warning panel, full phone screens |
| `vexto/crop/06-*.png` | native-resolution crops of the full dashboard, one per region |
| `vexto-board.png` | extraction board: the palette, Outfit samples and key crops side by side |
| `fonts/` | Outfit, Urbanist and Lexend, fetched to identify the face |

The `.mp4` files on both shots are agency promos for other projects (TripAI,
"Let's talk"). They are not Vexto; ignore them.

## Character

Near-black, low-chroma, quiet. Almost everything is white ink at three
strengths on stacked charcoal surfaces. **One** warm accent (orange) marks
deltas and the thing that needs attention, pure red is reserved for counts
and alerts, and the only other colour is the map itself. Type is light and
large. Numbers are the heroes, and their less-significant part is dimmed.
Chrome sitting on the map is frosted glass, while chrome on the panel is flat.

## Colour

| Role | Value | Where it was measured |
|---|---|---|
| background | `#080808` | Dribbble palette; outer frame |
| app background | `#0C0D0D` | nav strip behind the tabs |
| panel | `#161717` | left column container |
| card | `#1C1D1E` | stats cards, schedule card, map buttons (`#1A1A1A`) |
| card raised / active pill | `#252626` | active "Live Map" tab |
| card high | `#2E2F31` | volume card, over-map panels (`#2D2F2B`) |
| ink | `#F8F8F8` **(guide)** | titles, big numerals |
| ink secondary | `#9B9B9B` | labels, timestamps, units ("today" measured `#ACACAC`) |
| ink tertiary | `#777879` | dimmed digits ("142,**580**", "78.**3**") |
| outline | `#565656` | chip outlines, dashed grid lines (drawn at low alpha) |
| accent | `#F39444` **(guide)** | measured `#F49545` on chart lines and clock icons |
| accent deep / dark / shadow | `#E04B0F` / `#9D390F` / `#5A2912` | Dribbble palette; glows and card gradients |
| alert | `#FF0000` **(guide)** | count badges, offline triangle (measured `#FF0606`) |
| alert container | `#382C2B` … `#3E3131` | warning cards: red at roughly 12% over the card |
| success | `#62C75C` | online check; "Online" chip text is a dimmer `#4C8F48` |
| deep black | `#040505` **(guide)** | style-guide bar; text on the accent |

The mobile shot's own palette adds nothing new: `#0A0C0B`, `#44362B`,
`#5A5C5B`, `#7E817E`, `#9B9C9B`, `#E9E9E9` and `#C40303`.

**Mapping onto `Colours`.**
- `_base.background` → `#080808`, `surface` → `#1C1D1E` and `surface2` →
  `#2E2F31`. The container ladder `_tone(...)` already spans these steps.
- `textPrimary` / `textSecondary` / `textMuted` → `#F8F8F8` / `#9B9B9B` /
  `#777879`, and `border` → `#565656` at about 35% alpha.
- `danger` → `#FF0000`, but only for badges and fills, never for body text on
  dark (use the container for that). `success` → `#62C75C`.
- Add an accent option `vexto` = `#F39444` with dim `#E04B0F`.
- The design is dark-only; a light theme would have to be invented.

## Typography

- **UI face: Outfit** (SIL OFL, Google Fonts, variable weight 100–900). It
  was identified by rendering candidates against the shots: the flagged
  `1` without a base, the double-storey `a`, single-storey `g`, straight `y`
  and round `C` match. Urbanist loses on the `a`, and Lexend is too wide.
- **Style guide says Helvetica Neue.** It shows in the largest title
  ("Traffic Management") and on the guide slide. It is proprietary, so it
  cannot ship in the image. Outfit Light is the substitute; the board shows
  the result.
- **Weights:** 200 (ExtraLight) for hero numerals, 300 (Light) for body and
  titles, 400 only for small labels that need to survive at 11–12 px.
  Nothing in the design is bold.
- **Two-tone numerals:** the integer part is in ink, the fractional or
  less-significant part is in ink tertiary, and a small unit sits on the
  baseline in ink secondary (`78.3 %`, `142,580 today`, `± 2.5 min`). This
  is the signature pattern, and it fits the speed HUD, trip distance, ETA and
  the audio volume.
- **Proportions** (flat bus card): title cap height ≈ 7% of card width, the
  secondary line ≈ 0.8× title, a hero numeral ≈ 2.5–3× title.

Applied: `Outfit-Variable.ttf` ships in the board overlay
(`/usr/share/fonts/outfit`), `main.cpp` registers it as the application font,
and `Tokens.fontSize` moved one step up from the monospace scale it replaced.

## Shape

Measured on the flat bus card and scaled so that title = 18 px (the current
`Tokens.fontSize.title`).

| Thing | Measured ratio | At title 18 px | Existing token |
|---|---|---|---|
| card corner radius | ≈ 1.4 × title | 26 | `rounding.extraLarge` (28) |
| card inner padding | ≈ 1.0 × title | 18–20 | `padding.largeIncreased` (20) |
| gap between cards | ≈ 0.5 × title | 8–10 | `spacing.small` (8) |
| chip / tab / pill | height ≈ 1.6 × title, radius full | 32 | `control.small` (36) |
| round map buttons | circle, 1 px outline | 44 | `control.medium` (44) |
| outlines | hairline, ink at 10–15% | 1 | `border.hairline` |

Cards nest: the panel radius is larger than the card radius inside it, and
the inset stays even all round. Every surface is rounded; there are no square
corners anywhere except the map.

## Surfaces and effects

1. **Flat card.** A surface step above the panel, no shadow and no border.
   Most of the UI is this.
2. **Frosted glass on the map** ("Passenger Load" card, "Bus 6023" and
   "Map 2" pills, the vehicle puck). The recipe:
   - blur the map behind it heavily (radius ~40 px at 1080p);
   - lay a neutral tint of about 10% white over the blur, so it reads green on
     vegetation and blue over water;
   - add a 1 px top-left edge highlight (white ~15%) and a very soft outer
     shadow.
   
   In Qt: `MultiEffect { blurEnabled; blurMax: 64; blur: 1.0 }` over a
   `ShaderEffectSource` of the map region, clipped by a rounded `Mask`.
   `MultiEffect` is already in use (`Elevation.qml`, `CarMap.qml`). The
   Pi 5 cost is unmeasured, so keep a no-blur fallback (tinted surface at
   85% alpha) behind a `Tokens.transparency` switch.
3. **Featured card sheen.** The selected bus card has a diagonal light
   gradient from the top-left corner (grey-green, about 25% white) to the plain
   card. In the orange shot the same card picks up an orange glow. It is used
   for "the one that is active": the current track, the active route.
4. **Alert container.** A warm dark red container (`#382C2B`–`#3E3131`)
   holds grouped warnings. Inside it there are:
   - a solid red count badge with a white numeral;
   - a thin vertical rule (1 px, ink secondary) indenting sub-items;
   - an expand chevron top-right.
5. **Status chips.** An outlined pill with 1 px ink at ~25% and a light label.
   Positive states tint the label and outline green, never the fill.
6. **Card affordance.** A thin `↗` arrow top-right means "opens a detail".
7. **Icons.** Thin line icons, stroke about 1.5 px at 20 px, rounded caps
   (bus, wifi, GPS broadcast, bell, headset, clock, sparkle). For elise that
   means Material Symbols Rounded at `wght` 200, `FILL` 0 — no new icon set.

## Charts and data

- Lines are 1 px, in ink secondary for history and ink for the highlighted
  span.
- The highlighted span has white dot endpoints and a faint vertical band
  behind it, running from the curve down to the axis.
- Negative or late spans use accent orange, both the line and the
  delta text ("−8%", "+1min" with a clock glyph).
- Reference lines are dashed, 1 px, outline colour; axis labels are small
  ink secondary; there are no chart borders or backgrounds.
- In the "segment" style of the volume chart, each period is a short
  horizontal bar, with the value above it and the delta below.
- Tick strips such as "||||" are dense 1 px rules; the timeline scrubber is a
  strip of them with a glass knob holding the vehicle icon.

These fit the audio (level and progress), trip stats, the consumption history
and the compass or speed history.

## Map

This is the look the user singled out.

- **Base:** desaturated terrain relief (hillshade-like, grey), with vegetation
  kept as muted green and water as dark slate blue `#1F3037`. No labels.
- **Active route:** solid white, about 3 px, with a dark casing.
- **Other or planned route:** white dashed, the same width.
- **Highway:** thin olive-amber line, minor roads thin grey. The line is under
  depth-of-field blur and measures `#5B5A29`, so take the hue, not the value.
- **Vehicle:** frosted glass puck (circle ~44 px) with a white arrow, inside a
  1 px white dashed range ring (~3× the puck). This maps onto
  `LocationMarker` plus its accuracy circle.
- **POIs:** filled discs with a dark glyph. Neutral is light grey (measured `#B1B1B1` through the blur),
  then blue `#0D5E94`, pink `#AD6776` and lime. This is close to the current
  `PoiMarker` dot style; only the colours and the glyph contrast change.
- **Map controls:** round dark buttons (`+`, locate, `−`) in a vertical or
  horizontal cluster with a hairline outline.

### Getting there with MapLibre

The current styles (`board/hermes-pi5/rootfs-overlay/usr/share/hermes/styles/
map-dark.json`) use OpenFreeMap vector tiles plus a Natural Earth shaded
raster below zoom 6.
- **Colours alone get most of the way:** background and land `#161717`,
  landcover wood/grass in muted greens, water `#1F3037`, roads in greys,
  motorway amber, labels off or very dim.
- **Relief needs a DEM:** a `raster-dem` source plus a `hillshade` layer,
  which MapLibre Native supports. Applied in `map-elise.json` with AWS Terrain
  Tiles (Terrarium PNG — MapLibre decodes PNG itself, where Mapterhorn's WebP
  would need an image plugin on the Pi). DEM tiles go through the same HTTP
  cache as the vector tiles, so "Salvar área visível" keeps the relief
  offline: saving a region z13–15 took the cached Terrarium tiles at z15 from
  9 to 53. Downloading automatically as the car moves is backlog
  (docs/improvements.md).
- **The photographic texture in the shots is satellite imagery.** It is not a
  goal: imagery licensing and offline size rule it out. Hillshade plus
  landcover is the realistic target.

## What does not carry over

- **Density.** The dashboard packs 11–12 px text for a desk monitor. A
  1024×600 screen at arm's length while driving needs the same *look* at
  larger sizes, with touch targets ≥ 44 px (`Tokens.control`).
- **Top text tabs.** They are a mouse pattern; elise keeps its sidebar.
- **Hairline-only affordances.** The chips and `↗` arrows work on a monitor.
  In a car the tap target around them must be full size even when the drawing
  stays thin.
- **Pure red body text.** It vibrates on near-black; use it only for fills.

## Decisions

- **Orange is the default accent** (`#F39444`, pressed `#E04B0F`); the other
  presets remain. A one-time migration moves saved settings onto it.
- **Dark only.** The light palette was not redesigned, so the theme toggle is
  gone and `darkTheme` is pinned; light can come back with its own design.
- **One visual language.** The Material 3 and Nothing variants are removed.
- **Glass everywhere it floats on the map**, measured on the Pi later;
  `Tokens.transparency.glass` is the fallback switch.
- **Relief online, cached per saved region**; automatic download is backlog.
- **Structure follows the reference:** the map full-bleed under everything,
  with the dashboard panel as a dark translucent layer over its left side —
  no rounded frame around the map, no bottom player sheet
  ([architecture.md](architecture.md)).
