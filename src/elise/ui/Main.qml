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
    width: 1024; height: 600
    visible: true
    title: "Elise"
    color: System.background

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
        on_StyleUrlChanged: _reload()

        // MapLibre resolves the style's remote tile sources when the Plugin
        // is constructed. On a boot without network (WiFi-only car boot, the
        // user connects through the UI later) those DNS lookups fail and
        // mbgl's exponential backoff leaves the map blank for many minutes.
        // Rebuild the map once connectivity (re)appears — same snapshot /
        // restore as a theme change, so camera and route survive.
        property string _netIp: Settings.network.ipAddress
        property bool   _hadNet: Settings.network.ipAddress !== ""
        on_NetIpChanged: {
            if (_netIp !== "" && !_hadNet) {
                _hadNet = true
                _reload()
            } else if (_netIp === "") {
                _hadNet = false
            }
        }

        function _reload() {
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
                                    ? Theme.playerCollapsedH * 2 : 0
            bottomOffset: root._playerVisible && root.playerState === "collapsed"
                            ? Theme.playerCollapsedH : 0
            onSwipeUpFromBottom: root.playerState = "half"
        }
    }

    // ── Top-left chip stack ──────────────────────────────────────────────────
    // Single Column owns the three chips (search → nav banner → route
    // summary) so they always stack with the same spacing and no
    // cross-item anchor weirdness.
    Column {
        id: _topStack
        anchors {
            top:  parent.top;  topMargin:  Theme.spaceL
            left: parent.left; leftMargin: Theme.spaceL
        }
        spacing: Theme.spaceS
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
            height: Theme.navOverlayH
            visible: Nav.active
        }

        // Route preview — shown after picking a destination, before the trip
        // starts. ETA + distance + a prominent "Iniciar" button. Once the
        // trip is running the NavigationOverlay above takes over.
        Rectangle {
            id: _routePreview
            width: 320
            height: _previewCol.implicitHeight + Theme.spaceL * 2
            visible: _map && _map.hasDestination && _map.routeDistanceM > 0 && !_map.navStarted
            radius: Theme.radiusL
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
                          leftMargin: Theme.spaceL; rightMargin: Theme.spaceL }
                spacing: Theme.spaceM

                Row {
                    width: parent.width
                    Column {
                        width: parent.width - _etaCol.width
                        spacing: 1
                        StyledText {
                            text: Math.round(_routePreview._durMin) + " min"
                            color: Colours.palette.m3onSurface
                            font.pixelSize: Theme.fontTitle; font.weight: Font.Bold
                        }
                        StyledText {
                            text: _routePreview._distStr + "  ·  chegada " + _routePreview._eta
                            color: Colours.palette.m3onSurfaceVariant; font.pixelSize: Theme.fontLabel
                        }
                    }
                    Item { id: _etaCol; width: 0; height: 1 }
                }

                Row {
                    width: parent.width
                    spacing: Theme.spaceS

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
            top:   parent.top;   topMargin:   Theme.spaceL
            right: parent.right; rightMargin: Theme.spaceL
        }
        spacing: Theme.spaceS
        z: 700
        visible: root.playerState !== "expanded" && !root._poiPanelOpen

        // Clock chip — the at-a-glance time + date.
        Rectangle {
            anchors.right: parent.right
            width:  _clockRow.implicitWidth + Theme.spaceL * 2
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
                spacing: Theme.spaceS

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(parent.parent._now,
                            Settings.appearance.timeFormat === "12h" ? "h:mm AP" : "HH:mm")
                    color: Colours.palette.m3onSurface
                    font.pixelSize: Theme.fontLarge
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
            right:  parent.right; rightMargin: Theme.spaceL
            bottom: root._playerVisible ? _player.top : parent.bottom
            bottomMargin: Theme.spaceL
        }
        spacing: Theme.spaceL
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
            leftMargin:  root.playerState === "expanded" ? 0 : Theme.playerSideInset
            rightMargin: root.playerState === "expanded" ? 0 : Theme.playerSideInset
            Behavior on leftMargin  { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.InOutCubic } }
            Behavior on rightMargin { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.InOutCubic } }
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

    // System event toasts — Wi-Fi / Bluetooth connect-disconnect and GPS signal
    // loss feed the notification stack. Previous values are seeded on load so a
    // state that's already true at boot doesn't fire a spurious toast.
    Item {
        id: _sysToasts
        property string _prevSsid: ""
        property string _prevBt:   ""
        property bool   _prevGps:  false
        property bool   _ready:    false
        Component.onCompleted: {
            _prevSsid = Settings.network.currentSsid
            _prevBt   = Settings.bluetooth.connectedAlias
            _prevGps  = GPS.valid
            _ready    = true
        }

        Connections {
            target: Settings.network
            function onChanged() {
                if (!_sysToasts._ready) return
                const s = Settings.network.currentSsid
                if (s === _sysToasts._prevSsid) return
                if (s !== "") Notifs.notify("Wi-Fi conectado", "Conectado a " + s, 0)
                else          Notifs.notify("Wi-Fi desconectado", "", 1)
                _sysToasts._prevSsid = s
            }
        }
        Connections {
            target: Settings.bluetooth
            function onChanged() {
                if (!_sysToasts._ready) return
                const a = Settings.bluetooth.connectedAlias
                if (a === _sysToasts._prevBt) return
                if (a !== "")                       Notifs.notify("Bluetooth conectado", a, 0)
                else if (_sysToasts._prevBt !== "") Notifs.notify("Bluetooth desconectado", _sysToasts._prevBt, 0)
                _sysToasts._prevBt = a
            }
        }
        Connections {
            target: GPS
            function onPositionChanged() {
                if (!_sysToasts._ready) return
                const v = GPS.valid
                if (v === _sysToasts._prevGps) return
                if (!v) Notifs.notify("Sinal de GPS perdido", "Sem posição no momento", 1)
                else    Notifs.notify("GPS reconectado", "", 0)
                _sysToasts._prevGps = v
            }
        }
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
