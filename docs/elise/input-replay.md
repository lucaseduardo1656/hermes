# Input replay

Scripted touch and mouse for an unmodified elise, to reproduce input bugs on
the desktop without the panel, a finger or the Pi.

```bash
./scripts/dev.sh --no-build --replay=src/elise/tools/input-replay/scenarios/sidebar-lock-touch.json
echo $?   # 0 when every expectation passed
```

Add `QT_LOGGING_RULES=qt.pointer.grab.debug=true` in front to get Qt's own
record of every pointer-grab transition in `src/elise/build/dev.log`, with
`REPLAY` markers from the script interleaved.

## How it works

`tools/input-replay/InputReplay.cpp` is a Qt *generic plugin*. `dev.sh
--replay` sets `QT_PLUGIN_PATH` and `QT_QPA_GENERIC_PLUGINS=elise-replay:<script>`,
Qt loads it at startup, and it feeds events into `QWindowSystemInterface` —
the queue a compositor's input arrives on. Grabs, Flickable press-stealing,
TapHandler policies and touch-to-mouse synthesis therefore behave as they do
under a real finger. Nothing in elise knows it is there.

Chosen over the alternatives on this machine: `/dev/uinput` is root-only,
niri has no input injection, and a plugin needs no hook in the app.

A script is a JSON array of steps (full reference at the top of
`InputReplay.cpp`): `wait`, `log`, `tap` (with `hold` and `jitter`), `press`,
`move`, `release`, `drag` (`to` or `by`), `expect`, `print`, `geometry`,
`grab`, `quit`. Any step takes `"via": "mouse"`; touch is the default. Targets
are window coordinates or items: `{"item": "SettingsSidebarItem", "where":
{"label": "Áudio"}}` finds the visible item of that QML type whose properties
match. A target clipped out of view fails instead of tapping whatever happens
to be underneath.

## The sidebar lock

`scenarios/sidebar-lock-{touch,mouse}.json` — 24 expectations: clean taps,
taps with 6 px of wobble, a drag that starts on an item, wobble past the
28 px drag threshold, a long press, rapid taps, and a tap on the page pane
before returning to the sidebar. Each tap checks `SettingsMenu.activePage`.

| StateLayer tap policy | touch | mouse |
|---|---|---|
| `DragThreshold` (shipped) | 24/24 | 24/24 |
| `ReleaseWithinBounds` (what the Pi ran when the lock was reported) | 24/24 | **3/24** |

The grab trace for the failing case shows the mechanism:

```
Pressed : grab QObject(0x0) -> QQuickTapHandler         (exclusive)
Pressed : grab QQuickTapHandler -> StateLayer_QMLTYPE    (the MouseArea steals it)
Released: grab StateLayer_QMLTYPE -> QObject(0x0)        (TapHandler never sees it)
```

A bounds-based TapHandler policy takes the exclusive grab on press; the
StateLayer's own MouseArea takes it away; the handler never receives the
release, so `tapped()` never fires — the ripple shows and nothing happens.
With `DragThreshold` the handler holds only a passive grab, which still
receives the release:

```
Pressed : grab (passive) QQuickTapHandler
Pressed : grab QObject(0x0) -> StateLayer_QMLTYPE
Released: clearing QList(QQuickTapHandler)               (passive grabber released → tapped)
```

What this does not prove: the intermittent, touch-only variant seen on the
resistive panel — a lock cleared by tapping the page pane — did not
reproduce with synthetic touch under either policy. The shipped policy
removes the exclusive grab that the failure depends on, but confirming it on
the Pi is still outstanding.
