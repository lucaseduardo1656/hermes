# Components

All QML components live in `src/elise/ui/` and are registered as the `Elise`
QML module. Import with `import Elise`. The look they implement is described
in [design-reference-vexto.md](design-reference-vexto.md); the layout they
form, in [architecture.md](architecture.md).

---

## Tokens and Colours (singletons)

`Tokens.qml` holds spacing, rounding, type (sizes, weights, numeral fonts),
icon and touch sizes, motion and the glass switch. `Colours.qml` is the only
colour API: `Colours.palette` (roles, plus glass and numeral roles) and
`Colours.map` (world colours — road signs, pins, the route, the puck).
Structure, rules, and the test that enforces them: [theming.md](theming.md).

---

## Main.qml

Root `Window`: the full-bleed map, `DashboardPanel` over its left side, the
map chrome right of the panel (street title, search, manoeuvre card, route
preview, glass buttons), then `MediaOverlay`, notifications, settings,
keyboard and action sheet by z-order.

**Properties**: `mediaOpen: bool` — the media browser is up.

---

## Icon

One glyph from the icon set, rendered by `IconProvider` at exact size and
colour.

**Props**: `name: string` (semantic, e.g. `"wifi-low"`), `color: color`,
`size: real`.

Names come from `tools/icons/build_icons.py`, which maps each to a Hugeicons
glyph and generates `src/elise/icons/`. Adding a glyph is a line there and a
rerun; nothing else registers icons.

---

## Glass, GlassBackdrop, GlassButton

`GlassBackdrop` fills the window over the map and keeps one blurred, one-third-size copy
of the map. `Glass` is a frosted surface that shows its own rectangle of that
copy — put content in it like a `Rectangle`.

**Glass props**: `backdrop: GlassBackdrop`, `radius: real`, `tint: color`
(`glassTint`, or `glassTintPressed` when pressed/focused), `shade: real`
(darkens the backdrop; lower for text-heavy panels), `edge: bool` (the lit rim;
off for surfaces that meet the screen edge), `tracking: bool` (re-read
the position every frame — for items that move by a transform, like the POI
card's slide).

Without a backdrop, or with `Tokens.transparency.glass` off, a Glass draws a
translucent surface instead.

**GlassButton**: round 44 px glass button. Props `backdrop`, `icon`,
`active` (glyph in the accent), `badge` (red count, hidden at 0); signal
`tapped()`.

---

## SegmentedControl

Mutually exclusive choices in one pill, the selected one on a sliding raised
segment. **Props**: `options: [{key, label}]`, `current`. **Signals**:
`selected(key)`. Used for text size, units, clock, the music source.

---

## Numeral

A number set as the reference does: significant part in ink, `minor` dimmed,
a small `unit` on the baseline.

**Props**: `major`, `minor`, `unit` (strings), `font` (default
`Tokens.font.numeral.medium`), `color`.

---

## DashboardPanel and its cards

`PanelCard` is the card base: charcoal tile, light `title`, and with
`opens: true` the ↗ arrow and a whole-card tap (`opened()`). Children go in
its content slot below the title.

| Component | Shows | Signals |
|---|---|---|
| `DashboardPanel` | dark glass over the map's left side (`backdrop`); orb, clock and date (pt-BR), weather card, connections card, `SpeedCard`, `NowPlayingCard` | `mediaRequested()`, `settingsRequested()` |
| `SpeedCard` | current speed, posted limit, peak, a 5-minute trace (1 Hz) with the limit dashed and over-limit spans in the accent | |
| `NowPlayingCard` | artwork, title/artist, tick-strip progress (seekable), transport; "Explorar músicas" when idle | `opened()` |

---

## MediaOverlay

The music browser over the map, right of the panel. Header: title,
Streaming/USB (`SegmentedControl`), close. Left column: now playing at
glanceable sizes (artwork, title, seekable progress with elapsed/remaining,
transport, favourite). Right: a search pill with live results, the "A seguir"
queue and one carousel per home section, and empty states that say what
happened (loading, service down with retry, nothing found).

**Props**: `open: bool`. **Signals**: `closeRequested()`.

---

## Map chrome

| Component | Props | Signals |
|---|---|---|
| `MapSearchBar` | `map`, `backdrop`, `restingWidth`, `availableWidth`, `availableHeight`; reads `expanded` | |
| `NavigationOverlay` | `backdrop`; reads `Nav` | |
| `RoutePreview` | `map`, `backdrop` | |

---

## NotificationLayer

Toast stack, top right. Critical alerts on the dark red error container with
a red badge; the rest on charcoal cards. Swipe or ✕ dismisses; hovering or
expanding pauses the timer.

**Method**: `show(message: string, type?: "info" | "warning" | "error")`

---

## Menu and SettingsMenu

`Menu` is the full-screen surface that animates in from the bottom and
dismisses by dragging its top strip down.

**Props**: `open: bool`, default property `content`.
**Signals**: `closed()` — from `close()` or a successful drag.

`SettingsMenu` builds on it: a left panel (title, ✕, search, sections) and
the active page on the right. Every page opens with a `PageHero` — the state
the page is about (network, connected device, volume, cache use, compass,
music services) with its actions on the card — and offers only controls with
a backend: choices inline (swatches, `SegmentedControl`, chips, cards), forget
and download on the row, confirmations for destructive actions.

**PageHero props**: `icon`, `title`, `subtitle`, `active` (accent badge),
`below` (content under the title row); default children go in the trailing
slot. Pages are `SettingsPage*.qml`; rows are
`NavRow`, `ToggleRow`, `SliderRow`, `InfoRow` on `ConnectedRect` (rows of a
group stack into one card), grouped under `SectionHeader`s.

```qml
SettingsMenu { id: _settings; z: 1200 }
// elsewhere: _settings.open = true
```

---

## Map overlays and markers

Split out of `CarMap` so each can be restyled on its own. They take their data
as properties, so they render without a GPS fix; `CarMap` binds them to `GPS`
and `RoadInfo`.

| Component | Props | Signals |
|---|---|---|
| `SpeedCameraAlert` | `active: bool` (pulse), `distance: real` (m), `limit: int` | |
| `MarkerStylePicker` | `selectedStyle: int` (0 puck, 1 pulse, 2 arrow) | `styleChosen(style)` |
| `PoiCard` | `selectedPoi: var` (null closes), `backdrop` | `closeRequested()`, `navigateRequested(coordinate, name)` |
| `MapAttribution` | | |
| `LocationMarker` | `markerStyle: int`, `headingValid: bool`, `headingAngle: real` (screen space), `accuracyPx: real` | `tapped()` |
| `PoiMarker` | `category: string`, `isDot: bool`, `selected: bool` | `tapped()` |
| `DroppedPin`, `DestinationPin`, `SpeedCameraMarker` | | |

`PoiCard` is the exception that still reads `GPS` (distance) and `RoadInfo`
(favourites) directly. World colours — pins, the route and its casing, the
puck, the camera amber — come from `Colours.map`, not from the palette.
Speed and the posted limit moved from the map to `SpeedCard`; the street name
moved to the title over the map.
