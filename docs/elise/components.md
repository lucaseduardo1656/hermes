# Components

All QML components live in `src/elise/ui/` and are registered as the `Elise`
QML module. Import with `import Elise`.

---

## Tokens and Colours (singletons)

`Tokens.qml` holds spacing, rounding, type, icon and touch sizes, and motion.
`Colours.qml` is the only colour API: `Colours.palette` (Material 3 roles) and
`Colours.map` (world colours — road signs, pins). Structure, rules, and the
test that enforces them: [theming.md](theming.md).

---

## Main.qml

Root `Window`. Owns `playerState` (string). Lays out all layers by z-order
and propagates state changes from children.

**Properties**: `playerState ∈ { collapsed, half, expanded }`

---

## MapView

Fullscreen map base layer. Currently a placeholder gradient.

**Props**: `interactive: bool` — when false, a MouseArea blocks all touches.

---

## PlayerCard

Three-state collapsible media player anchored to the bottom of the screen.

**Props**: `playerState: string` — controlled by parent  
**Signals**: `stateChangeRequested(newState: string)`

**States**:
- `collapsed` (88 px, `collapsedH`): artwork + title + transport
- `half` (180 px, `halfH`): top section of expanded layout (info row only)
- `expanded` (full screen): info row + tabs + browse grids

**Drag**: a root-level `DragHandler` lets the user swipe the card up/down.
Snaps to nearest state by position on release. DragHandler does not fire on
taps (only on actual translation), so internal MouseAreas keep working.

**Tap zones** (one per view):
- `_collapsedView` — full-bar `MouseArea` declared first → buttons declared
  after the Row win their hits, the rest goes to the tap zone (→ half).
- `_expandedView` top section — `MouseArea` covering left+center area only
  (excludes the controls Row) → fires only when state is `half` (→ expanded).

**Inline components**:
- `IconBtn` — square tappable icon with subtle pressed-state background
- `BrowseSection` — heading + horizontal Repeater grid (used for FAVORITES /
  TOP STATIONS placeholder content)

---

## NavigationOverlay

Top toast card showing the next turn-by-turn instruction. Visible whenever
`Nav.active` is true. Reads `Nav.instruction`, `Nav.distance`, `Nav.direction`.

---

## NotificationLayer

Stack of toasts at the top of the screen. Newest first, slides in from above,
auto-dismisses after 4 s with a fade.

**Method**: `show(message: string, type?: "info" | "warning" | "error")`

---

## GlobalInputBlocker

Transparent full-screen overlay that catches taps when active. Used to
dismiss the player by tapping outside it.

**Props**: `active: bool`  
**Signals**: `dismissed()` — emitted when user taps the blocker

In Main.qml the blocker is sized to cover only the area *above* the player
card (`height: parent.height - _player.height`) so tapping inside the player
never dismisses it.

---

## SvgIcon

Colorizable monochrome SVG primitive. Uses `MultiEffect.colorization` to
tint a white-fill SVG to any color at runtime.

**Props**:
- `source: url` — SVG file (e.g. `"qrc:/icons/play.svg"`)
- `color: color` — target tint (default `Colours.palette.m3onSurface`)
- `size: real` — applied to both width and height (default 24)

All shipped icons must be `fill="white"` (not stroke) for colorization to
work.

---

## Fab

Circular floating action button for map actions. Tonal by default — a
surface-container circle, matching `CompassRose` — and accent-filled with
`primary: true`.

**Props**:
- `symbol: string` — Material Symbols name (e.g. `"settings"`)
- `primary: bool` — accent fill instead of tonal (default `false`)
- `size: int` — read-only, `Tokens.control.medium`

**Signals**: `clicked()`

---

## Menu

Reusable full-screen menu surface. Animates in from the bottom and is
dismissed by dragging its top region down.

**Props**:
- `open: bool` — toggle to show/hide
- default property `content` — anything placed inside fills the whole surface

**Signals**: `closed()` — emitted by `close()` or a successful drag dismissal

**Behavior**:
- Closed → sits at `y = parent.height` (off-screen below); open → animates to
  `y = 0`
- No header bar and no close button: pages get every pixel from the top. A
  `DragPill` marks the drag strip; pulling it down by more than 30 % of the
  viewport dismisses, less snaps back open

---

## SettingsMenu

`Menu` instance with placeholder sections (`GERAL`, `CONECTIVIDADE`).
Concrete actions wire here later.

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
| `SpeedHud` | `speedKph: real`, `overLimit: bool` | |
| `SpeedLimitSign` | `limit: int` | |
| `SpeedCameraAlert` | `active: bool` (pulse), `distance: real` (m), `limit: int` | |
| `LocationPill` | `street: string`, `area: string` | |
| `MarkerStylePicker` | `selectedStyle: int` (0 dot, 1 pulse, 2 arrow) | `styleChosen(style)` |
| `PoiCard` | `selectedPoi: var` (null closes) | `closeRequested()`, `navigateRequested(coordinate, name)` |
| `MapAttribution` | | |
| `LocationMarker` | `markerStyle: int`, `headingValid: bool`, `headingAngle: real` (screen space), `accuracyPx: real` | `tapped()` |
| `PoiMarker` | `category: string`, `isDot: bool`, `selected: bool` | `tapped()` |
| `DroppedPin`, `DestinationPin`, `SpeedCameraMarker` | | |

`PoiCard` is the exception that still reads `GPS` (distance) and `RoadInfo`
(favourites) directly. World colours — the sign's red ring, pins, the camera
amber — come from `Colours.map`, not from the palette.
