import QtQuick
import Elise

// Root window for the Elise infotainment UI.
// Layered, state-driven layout:
//   playerState === "collapsed" → MapView interactive, player is bottom bar
//   playerState === "half"      → player shows compact info row
//   playerState === "expanded"  → player covers full screen
//
// Z-order legend:
//   0     MapView (always behind)
//   50    GlobalInputBlocker (blocks map taps when player is open)
//   600   Floating action button (settings cog) — hidden behind expanded player
//   700   Player card (collapsed / half)
//   800   Navigation overlay (top toast for turn-by-turn)
//   900   Player card (expanded — promoted above nav)
//   1000  Notifications
//   1100  Virtual keyboard
//   1200  Settings menu (full-screen, drag-to-dismiss)
Window {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _navOverlayH: 90   // total slot in window
    // Mirrors the player's own height rather than a shared constant, so
    // the map inset can never drift out of step with the bar it avoids.
    readonly property real _playerCollapsedH: _player ? _player.collapsedH : 88
    readonly property int _playerSideInset: 12   // gap from screen edge
    width: 1024; height: 600
    visible: true
    title: "Elise"
    color: Colours.palette.m3background

    // Single source of truth for player state. PlayerCard is purely controlled.
    property string playerState: "collapsed"

    // Tesla-style chrome: the player bar only takes screen real estate
    // when there's actually media to surface (track loaded, queue
    // populated) or the user explicitly opened it. Otherwise it
    // collapses to a small Fab on the right edge.
    readonly property bool _playerVisible:
        Player.trackTitle !== ""
     || Player.queue.length > 0
     || root.playerState !== "collapsed"

    // ── Map ──────────────────────────────────────────────────────────────────
    // MapLibre reads its style at Plugin construction, so changing styles at
    // runtime means destroying and re-creating CarMap. Before the rebuild we
    // snapshot the camera + active destination and restore them on the new map
    // so a theme change doesn't reset the zoom/tilt or break an active route.
    property var _mapRestore: null
    Loader {
        id: _mapLoader
        anchors.fill: parent
        z: 0
        sourceComponent: _mapComponent
        property string _styleUrl: Settings.appearance.mapStyleUrl
        on_StyleUrlChanged: {
            if (item) {
                root._mapRestore = {
                    cam:       item.cameraState(),
                    dest:      item.destination,
                    destName:  item.destinationName,
                    navStarted: item.navStarted
                }
            }
            active = false; active = true
        }
        onLoaded: if (root._mapRestore) {
            const s = root._mapRestore; root._mapRestore = null
            item.applyCamera(s.cam)
            if (s.dest) {
                item.setDestination(s.dest, s.destName)
                if (s.navStarted) item.startNavigation()
            }
        }
    }
    // Alias for the rest of Main.qml — search bar, summary, etc.
    // bind through `_map`.
    property var _map: _mapLoader.item
    // True while the POI side panel is up; chrome on the right edge hides
    // so it never sits under the panel.
    readonly property bool _poiPanelOpen: _map && _map.poiPanelOpen

    Component {
        id: _mapComponent
        CarMap {
            interactive: root.playerState === "collapsed"
                      && !_settings.open
                      && !Keyboard.active
            styleUrl:    _mapLoader._styleUrl
            gestureBottomExclude: root._playerVisible && root.playerState === "collapsed"
                                    ? root._playerCollapsedH * 2 : 0
            bottomOffset: root._playerVisible && root.playerState === "collapsed"
                            ? root._playerCollapsedH : 0
            onSwipeUpFromBottom: root.playerState = "half"

            // Trip feedback. Both of these used to be silent: arriving simply
            // never happened, and a routing failure looked identical to having
            // no route at all.
            onArrived: (name) => Notifs.notify(
                qsTr("Você chegou"),
                name && name !== "" ? name : qsTr("Destino alcançado"), "normal")
            on_RouteErrorChanged: {
                if (_routeError && _routeError !== "")
                    Notifs.notify(qsTr("Rota"), _routeError, "critical")
            }
        }
    }

    // ── Top-left chip stack ──────────────────────────────────────────────────
    // Single Column owns the three chips (search → nav banner → route
    // summary) so they always stack with the same spacing and no
    // cross-item anchor weirdness.
    Column {
        id: _topStack
        anchors {
            top:  parent.top;  topMargin:  Tokens.spacing.large
            left: parent.left; leftMargin: Tokens.spacing.large
        }
        spacing: Tokens.spacing.small
        z: 700
        // Hidden while the POI card occupies the left column, so the search /
        // nav banner / route preview never stack under it.
        visible: root.playerState !== "expanded" && !root._poiPanelOpen

        MapSearchBar {
            id: _mapSearch
            width: 320
            map: root._map
        }

        NavigationOverlay {
            id: _navOverlay
            width: 320
            height: root._navOverlayH
            visible: Nav.active
        }

        // Route preview — shown after picking a destination, before the trip
        // starts. ETA + distance + a prominent "Iniciar" button. Once the
        // trip is running the NavigationOverlay above takes over.
        Rectangle {
            id: _routePreview
            width: 320
            height: _previewCol.implicitHeight + Tokens.spacing.large * 2
            visible: _map && _map.hasDestination && _map.routeDistanceM > 0 && !_map.navStarted
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainerHigh
            border.color: Colours.palette.m3outlineVariant
            border.width: 1

            readonly property real _durMin: _map ? _map.routeDurationS / 60 : 0
            readonly property string _eta: {
                const d = new Date(Date.now() + (_map ? _map.routeDurationS : 0) * 1000)
                return Qt.formatTime(d, "HH:mm")
            }
            readonly property string _distStr: {
                if (!_map) return ""
                const m = _map.routeDistanceM
                return Settings.appearance.units === "imperial"
                    ? (m / 1609.344).toFixed(1) + " mi" : (m / 1000).toFixed(1) + " km"
            }

            Column {
                id: _previewCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Tokens.spacing.large; rightMargin: Tokens.spacing.large }
                spacing: Tokens.spacing.medium

                Row {
                    width: parent.width
                    Column {
                        width: parent.width - _etaCol.width
                        spacing: 1
                        StyledText {
                            text: Math.round(_routePreview._durMin) + " min"
                            color: Colours.palette.m3onSurface
                            font.pixelSize: Tokens.fontSize.title; font.weight: Font.Bold
                        }
                        StyledText {
                            text: _routePreview._distStr + "  ·  chegada " + _routePreview._eta
                            color: Colours.palette.m3onSurfaceVariant; font.pixelSize: Tokens.fontSize.label
                        }
                    }
                    Item { id: _etaCol; width: 0; height: 1 }
                }

                Row {
                    width: parent.width
                    spacing: Tokens.spacing.small

                    IconTextButton {
                        width: parent.width - _cancelBtn.width - parent.spacing
                        height: 48
                        type: IconTextButton.Filled
                        icon: "navigation"
                        iconLabel.fill: 1
                        text: "Iniciar"
                        onClicked: if (_map) _map.startNavigation()
                    }
                    IconButton {
                        id: _cancelBtn
                        height: 48; width: 48
                        isRound: true
                        type: IconButton.Tonal
                        icon: "close"
                        onClicked: if (_map) _map.clearDestination()
                    }
                }
            }
        }
    }

    // ── Top-right status cluster: clock + weather ─────────────────────────────
    // Hidden while the player is expanded so it never overlaps.
    Column {
        anchors {
            top:   parent.top;   topMargin:   Tokens.spacing.large
            right: parent.right; rightMargin: Tokens.spacing.large
        }
        spacing: Tokens.spacing.small
        z: 700
        visible: root.playerState !== "expanded" && !root._poiPanelOpen

        // Clock chip — the at-a-glance time + date.
        Rectangle {
            anchors.right: parent.right
            width:  _clockRow.implicitWidth + Tokens.spacing.large * 2
            height: 44
            radius: Tokens.rounding.full
            color: Colours.palette.m3surfaceContainerHigh
            border.color: Colours.palette.m3outlineVariant
            border.width: 1

            property var _now: new Date()
            Timer {
                interval: 1000; repeat: true; running: true
                onTriggered: parent._now = new Date()
            }

            Row {
                id: _clockRow
                anchors.centerIn: parent
                spacing: Tokens.spacing.small

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(parent.parent._now,
                            Settings.appearance.timeFormat === "12h" ? "h:mm AP" : "HH:mm")
                    color: Colours.palette.m3onSurface
                    font.pixelSize: Tokens.fontSize.large
                    font.weight: Font.Bold
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 18
                    color: Colours.palette.m3outlineVariant
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(parent.parent._now, "ddd dd/MM")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                }
            }
        }

        WeatherCard {
            anchors.right: parent.right
            visible: Weather.valid
        }
    }

    // ── Right-edge FAB stack ──────────────────────────────────────────────────
    // One column owns every floating button (music · places · recenter ·
    // settings) so visibility and stacking live in a single place instead of
    // chained anchors and a condition repeated on each button. Children lay
    // top→down; settings is last so it sits nearest the player bar. Hidden
    // children drop out of the layout automatically, so the stack reflows.
    Column {
        id: _fabStack
        anchors {
            right:  parent.right; rightMargin: Tokens.spacing.large
            bottom: root._playerVisible ? _player.top : parent.bottom
            bottomMargin: Tokens.spacing.large
        }
        spacing: Tokens.spacing.large
        z: 600
        visible: root.playerState !== "expanded"

        Fab {     // summon player — only when it's hidden
            symbol: "music_note"
            primary: true
            visible: !root._playerVisible
            onClicked: root.playerState = "half"
        }
        CompassRose {     // recenter + snap-to-north
            bearing: _map ? _map.bearing : 0
            onResetRequested: if (_map) _map.recenter()
        }
        Fab {     // settings
            symbol: "settings"
            onClicked: _settings.open = true
        }
    }

    // ── Input blocker (covers only area above the player card) ───────────────
    GlobalInputBlocker {
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: parent.height - (root._playerVisible ? _player.height : 0)
        z: 50
        active: root.playerState !== "collapsed"
        onDismissed: root.playerState = "collapsed"
    }


    // ── Player card ──────────────────────────────────────────────────────────
    PlayerCard {
        id: _player
        visible: root._playerVisible
        anchors {
            bottom: parent.bottom; left: parent.left; right: parent.right
            // Side gaps shrink to 0 when fully expanded so it goes edge-to-edge.
            leftMargin:  root.playerState === "expanded" ? 0 : root._playerSideInset
            rightMargin: root.playerState === "expanded" ? 0 : root._playerSideInset
            Behavior on leftMargin  { NumberAnimation { duration: Tokens.anim.durations.normal; easing.type: Easing.InOutCubic } }
            Behavior on rightMargin { NumberAnimation { duration: Tokens.anim.durations.normal; easing.type: Easing.InOutCubic } }
        }
        z: root.playerState === "expanded" ? 900 : 700

        playerState: root.playerState
        onStateChangeRequested: (s) => root.playerState = s
    }


    // NavigationOverlay is mounted inside the top-left Column above.

    // ── Notifications ────────────────────────────────────────────────────────
    NotificationLayer {
        id: notifications
        anchors.fill: parent
        z: 1000

    }

    // ── Settings menu ────────────────────────────────────────────────────────
    SettingsMenu {
        id: _settings
        z: 1200
    }

    // Bare-mode dismiss catcher: while the map-search keyboard is up (no dim
    // overlay), a tap on the map should close it. Sits below the search stack
    // (z 700) so suggestions still receive taps, above the map so map taps
    // dismiss. The keyboard tray (z 1400) stays on top of this.
    MouseArea {
        anchors.fill: parent
        z: 650
        visible: Keyboard.active && Keyboard.bare
        enabled: visible
        onClicked: Keyboard.dismiss()
    }

    // ── Global on-screen keyboard ────────────────────────────────────────────
    // Top of the z-stack so it covers settings sidebar + modals.
    // Driven by the `Keyboard` singleton; any page does `Keyboard.show(...)`.
    SoftKeyboard {
        z: 1400
    }

    // ── Global action sheet (contextual menus) ───────────────────────────────
    // Above the keyboard so long-press menus over a field still get focus.
    ActionSheetView {
        z: 1500
    }

    // QtVirtualKeyboard's InputPanel is intentionally absent — Qt's IM plugin
    // refuses to attach client-side under cage/Wayland. We use the QML
    // SoftKeyboard above instead.
}
