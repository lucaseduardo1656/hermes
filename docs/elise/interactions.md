# Interactions

How touch reaches the right handler on the home screen, and the rules that
keep buttons working inside tappable surfaces.

## What opens what

| Surface | Opens with | Closes with |
|---|---|---|
| Media browser (`MediaOverlay`, over the map tile) | the dashboard media card (anywhere on it, or "Explorar músicas") | chevron-down in its header |
| Settings (`SettingsMenu`, full screen) | the cog in the dashboard header | ✕ in the settings panel, or dragging the top strip down past 30 % |
| POI card (glass, left of the map) | a tap on bare map (drops a pin) or on a POI marker | ✕ on the card, or "Navegar" |
| Search panel | the search pill | a tap on the map, or picking a result |
| Route preview | picking a destination | "Iniciar" (becomes the manoeuvre card) or ✕ |

The window owns `mediaOpen`; components only request changes
(`mediaRequested`, `closeRequested`). While the media browser or settings
cover the map, or the keyboard is up, `CarMap.interactive` is false.

## Map gestures

- **Pan / pinch / rotate** — `CarMap`'s DragHandler and two-finger handler.
  The start-drag distance is raised to 28 px in `main.cpp`, because the
  resistive panel jitters the moment a finger lands.
- **Tap on bare map** drops a pin: the gesture must end within 35 px of where
  it started and within 600 ms. Double tap zooms in.
- **Zoom and locate** are also buttons (bottom-left glass column): the panel's
  firmware cannot report a sustained two-finger hold reliably. The locate
  button lights in the accent while the map is not following the car.

## Hit-testing model

Qt Quick's `MouseArea.pressed` event always accepts and never propagates to
sibling MouseAreas. So the rule is:

> **Declare the tap zone first, declare child interactive items after.**
> Qt Quick stacks declared-later items above declared-earlier ones at the
> same depth. The buttons declared after the tap zone win the hit test on
> their footprint; everything else falls through to the tap zone.

`PanelCard` is the pattern in practice. Its `StateLayer` (the whole-card tap
that opens the media browser) is declared before the content slot, so the
transport buttons inside `NowPlayingCard` take their own taps and a tap
anywhere else on the card opens the browser:

```qml
Item {                                  // PanelCard
    Rectangle { id: _bg }
    StateLayer { onTapped: root.opened() }   // declared first → below
    StyledText { id: _title }
    Item { id: _content }                    // NowPlayingCard's buttons land here
}
```

Taps go through a `TapHandler` with `gesturePolicy: DragThreshold` inside
`StateLayer` (see its header comment and [input-replay.md](input-replay.md)):
a passive grab still receives the release when a Flickable or MouseArea takes
the exclusive grab, which is what fixed rows needing several taps.

## Menu drag-to-dismiss

`Menu.qml`'s top strip hosts a `DragHandler`. While dragging, the menu's `y`
tracks the finger (down only). On release:

- Drag distance > 30 % of viewport height → emit `closed()` and snap to
  `y = parent.height`.
- Otherwise → snap back to `y = 0`.

The ✕ in the settings panel is the explicit close: on a resistive panel a
long vertical drag is not a reliable only way out.
