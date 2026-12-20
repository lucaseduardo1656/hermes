import QtQuick
import Elise

// Root window for the Elise infotainment UI.
//
// Layout (the rebrand, docs/elise/design-reference-vexto.md):
//
//   ┌────────────────┬──────────────────────────────────────────────────┐
//   │ clock · orb    │ street title                  [≡ layers] [mute] │
//   │ weather · net  │ [search pill] / nav card / route preview         │
//   │ speed + trace  │                    ◎ car                         │
//   │ now playing    │ [+][◎][−]                         camera alert   │
//   └────────────────┴──────────────────────────────────────────────────┘
//    DashboardPanel      map, full-bleed under everything
//
// The map fills the window, edge to edge, as in the reference; the panel is a
// dark frosted layer over its left side. CarMap is told how much the panel
// covers (leftInset), so the car is centred in the part that stays visible.
// Everything floating on the map is glass sampled from one shared blur.
//
// Z-order legend:
//   0     map
//   600   dashboard panel (glass over the map)
//   700   map chrome (title, search, controls)
//   900   media browser (over the map, right of the panel)
//   1000  notifications
//   1200  settings menu (full-screen)
//   1400  keyboard
//   1500  action sheet
Window {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this layout, not the design system.
    readonly property int _panelW: Tokens.px(328)
    readonly property int _railW: Tokens.px(88)
    // Search pill, nav card and route preview scale with the map area, so a
    // larger screen gets wider chrome rather than the same 300 px strip.
    readonly property real _chromeW: Math.max(Tokens.px(300), Math.min(_mapArea.width * 0.46, Tokens.px(480)))

    width: 1024; height: 600
    visible: true
    title: "Elise"
    color: Colours.palette.m3background

    property bool mediaOpen: false

    // The layout is drawn for the 1024×600 panel; on a bigger window every
    // token scales by the smaller of the two ratios, so it grows as a whole
    // instead of leaving a panel-sized UI in a sea of map. Never below 1.
    Binding {
        target: Tokens
        property: "uiScale"
        value: Math.max(1, Math.min(root.width / 1024, root.height / 600))
    }

    // ── Map (full-bleed) ─────────────────────────────────────────────────────
    // MapLibre reads its style at Plugin construction, so changing styles at
    // runtime means destroying and re-creating CarMap. Before the rebuild we
    // snapshot the camera + active destination and restore them on the new map
    // so a style change doesn't reset the view or the trip.
    property var _mapRestore: null
    Loader {
        id: _mapLoader
        anchors.fill: parent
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

    GlassBackdrop {
        id: _backdrop
        anchors.fill: parent
        sourceItem: _mapLoader
    }

    // ── Dashboard panel (dark glass over the map's left side) ────────────────
    // Expanded while parked, folded to a rail while driving. _panelWanted is
    // what the driver (or the car's state) last asked for; anything that
    // needs the map's width — a place card, search, the media browser —
    // folds it for as long as it is up, without forgetting the wish.
    property bool _panelWanted: true
    readonly property bool _panelExpanded: _panelWanted && !_poiPanelOpen
                                           && !_mapSearch.expanded && !mediaOpen

    // Driving: above 12 km/h for 3 s. Parked: below 3 km/h for 20 s, so a
    // red light doesn't unfold it. Without a fix neither changes.
    property bool _driving: false
    readonly property real _kph: GPS.valid ? GPS.speed * 3.6 : -1
    Timer {
        interval: 3000
        running: !root._driving && root._kph > 12
        onTriggered: root._driving = true
    }
    Timer {
        interval: 20000
        running: root._driving && root._kph >= 0 && root._kph < 3
        onTriggered: root._driving = false
    }
    on_DrivingChanged: _panelWanted = !_driving
    // Starting a route folds it too; the trip card wants the room.
    Connections {
        target: Nav
        function onActiveChanged() { if (Nav.active) root._panelWanted = false }
    }
    // Opened by hand on the move, it folds itself away again.
    Timer {
        interval: 15000
        running: root._driving && root._panelExpanded
        onTriggered: root._panelWanted = false
    }

    DashboardPanel {
        id: _panel
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: expanded ? root._panelW : root._railW
        Behavior on width { Anim { type: Anim.Emphasized } }
        z: 600
        backdrop: _backdrop
        expanded: root._panelExpanded
        fullWidth: root._panelW
        railWidth: root._railW
        onMediaRequested: root.mediaOpen = true
        onSettingsRequested: _settings.open = true
        onToggleRequested: root._togglePanel()
    }

    function _togglePanel() {
        if (_panelExpanded) { _panelWanted = false; return }
        // Unfolding by hand dismisses whatever was holding it folded.
        _panelWanted = true
        mediaOpen = false
        if (_map && _map.poiPanelOpen) _map.closePoi()
    }

    // The fold tab on the expanded panel's edge, half over the map. The rail
    // carries its own unfold button: out here it would sit on the speed.
    GlassButton {
        anchors { left: _panel.right; leftMargin: -width / 2; verticalCenter: _panel.verticalCenter }
        width: Tokens.px(36); height: width
        z: 610
        backdrop: _backdrop
        icon: "chevron-left"
        visible: _panel.expanded && !_mapSearch.expanded
        onTapped: root._togglePanel()
    }

    // The part of the map the panel leaves visible; map chrome anchors here.
    Item {
        id: _mapArea
        anchors { left: _panel.right; right: parent.right; top: parent.top; bottom: parent.bottom }
    }

    // Alias for the rest of Main.qml.
    property var _map: _mapLoader.item
    readonly property bool _poiPanelOpen: _map && _map.poiPanelOpen

    Component {
        id: _mapComponent
        CarMap {
            interactive: !root.mediaOpen && !_settings.open && !Keyboard.active
            styleUrl:    _mapLoader._styleUrl
            glassBackdrop: _backdrop
            leftInset:   _panel.width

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

    // ── Map chrome: title and the search / trip stack ────────────────────────
    Column {
        id: _topStack
        anchors {
            top: _mapArea.top; topMargin: Tokens.padding.large
            left: _mapArea.left; leftMargin: Tokens.padding.large
        }
        spacing: Tokens.spacing.small
        z: 700
        // Hidden while the place card occupies the left of the map.
        visible: !root.mediaOpen && !root._poiPanelOpen

        // Where the car is — the reference's big light title over the map.
        Column {
            visible: _map && _map.currentStreet !== "" && !Nav.active && !_mapSearch.expanded
            spacing: 0
            StyledText {
                width: _mapArea.width - Tokens.padding.large * 2 - _topRight.width - Tokens.spacing.medium
                text: _map ? _map.currentStreet : ""
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.large
                elide: Text.ElideRight
                style: Text.Raised
                styleColor: Qt.alpha(Colours.palette.m3shadow, 0.35)
            }
            StyledText {
                visible: text !== ""
                text: _map ? _map.currentArea : ""
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.small
                style: Text.Raised
                styleColor: Qt.alpha(Colours.palette.m3shadow, 0.35)
            }
        }

        MapSearchBar {
            id: _mapSearch
            width: implicitWidth
            height: implicitHeight
            restingWidth: root._chromeW
            // Searching takes the whole visible map, down to the keyboard.
            availableWidth: _mapArea.width - Tokens.padding.large * 2
            availableHeight: _mapArea.height - Tokens.padding.large * 2
                             - (Keyboard.active && Keyboard.bare ? Keyboard.trayHeight - Tokens.padding.large + Tokens.spacing.small : 0)
            map: root._map
            backdrop: _backdrop
            visible: !Nav.active
        }

        NavigationOverlay {
            id: _navOverlay
            width: root._chromeW
            height: implicitHeight
            backdrop: _backdrop
            visible: Nav.active
        }

        RoutePreview {
            width: root._chromeW
            map: root._map
            backdrop: _backdrop
            visible: root._map && root._map.hasDestination
                     && root._map.routeDistanceM > 0 && !root._map.navStarted
        }
    }

    // ── Map chrome: top-right buttons ────────────────────────────────────────
    Row {
        id: _topRight
        anchors {
            top: _mapArea.top; topMargin: Tokens.padding.large
            right: _mapArea.right; rightMargin: Tokens.padding.large
        }
        spacing: Tokens.spacing.small
        z: 700
        visible: !root.mediaOpen && !_mapSearch.expanded

        GlassButton {
            backdrop: _backdrop
            icon: "layers"
            active: RoadInfo.poisVisible
            onTapped: RoadInfo.poisVisible = !RoadInfo.poisVisible
        }
        GlassButton {
            backdrop: _backdrop
            icon: Settings.audio.muted ? "volume-off" : "volume"
            active: Settings.audio.muted
            onTapped: Settings.audio.setMuted(!Settings.audio.muted)
        }
    }

    // ── Map chrome: zoom and locate ──────────────────────────────────────────
    Column {
        anchors {
            bottom: _mapArea.bottom; bottomMargin: Tokens.padding.large
            left: _mapArea.left; leftMargin: Tokens.padding.large
        }
        spacing: Tokens.spacing.small
        z: 700
        visible: !root.mediaOpen && !root._poiPanelOpen && !_mapSearch.expanded

        GlassButton {
            backdrop: _backdrop
            icon: "plus"
            onTapped: if (_map) _map.zoomIn()
        }
        GlassButton {
            backdrop: _backdrop
            icon: "locate"
            // Lit while the map is free, as a hint that it can snap back.
            active: _map && !_map.following
            onTapped: if (_map) _map.recenter()
        }
        GlassButton {
            backdrop: _backdrop
            icon: "minus"
            onTapped: if (_map) _map.zoomOut()
        }
    }

    // ── Media browser (over the map, right of the panel) ─────────────────────
    MediaOverlay {
        anchors { fill: _mapArea; margins: Tokens.spacing.medium }
        z: 900
        open: root.mediaOpen
        onCloseRequested: root.mediaOpen = false
    }

    // A track that cannot be fetched or opened says so, instead of the media
    // card sitting on a title that never starts.
    Connections {
        target: Player
        function onPlaybackFailed(reason) {
            Notifs.notify(qsTr("Música"), reason, "critical")
        }
    }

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
