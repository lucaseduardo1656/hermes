import QtQuick
import QtQuick.Layouts
import QtPositioning
import Elise

// Map search.
//
// Resting: a dense glass pill over the map, "Para onde?" — or, while a route
// is set, the destination with a clear button.
// Searching: the pill grows into one sheet across the visible map, down to the
// keyboard: the field, Casa/Trabalho shortcuts, Recentes/Favoritos, and large
// result rows with distance. Picking a row routes there; while RoadInfo is in
// "set place" mode it saves Home/Work instead.
//
// Owners give it `availableWidth` / `availableHeight` (the space it may grow
// into) and `restingWidth`; it reports `expanded` so siblings can step aside.
Item {
    id: root

    property var map: null
    property GlassBackdrop backdrop: null
    property real restingWidth: 320
    property real availableWidth: 640
    property real availableHeight: 480

    property string query:   ""
    property var    results: []
    property bool   open:    false
    property string tab:     "recentes"     // recentes | favoritos

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _fieldH: Tokens.px(56)
    readonly property int _navFieldH: Tokens.px(64)
    readonly property int _chipH: Tokens.px(48)
    readonly property int _segmentH: Tokens.px(44)

    readonly property bool _editing:
        Keyboard.active && Keyboard.title === "Buscar endereço"
    readonly property bool _navigating: map && map.hasDestination && !_editing
    readonly property bool _typing: query.trim().length >= 3
    readonly property bool _setting: RoadInfo.pendingPlace !== ""
    readonly property bool expanded: (_editing || open) && !_navigating

    readonly property var _items: _typing ? results
                               : tab === "favoritos" ? RoadInfo.favorites
                               : RoadInfo.recents

    implicitWidth: expanded ? availableWidth : restingWidth
    implicitHeight: expanded ? availableHeight
                             : (_navigating ? _navFieldH : _fieldH)
    Behavior on implicitWidth  { Anim { type: Anim.DefaultSpatial } }
    Behavior on implicitHeight { Anim { type: Anim.DefaultSpatial } }

    // ── Helpers ─────────────────────────────────────────────────────────
    function _distStr(lat, lon) {
        if (!GPS.valid) return ""
        const d = QtPositioning.coordinate(lat, lon).distanceTo(GPS.coordinate)
        return d >= 1000 ? (d / 1000).toFixed(1) + " km" : Math.round(d) + " m"
    }
    // Nominatim's one long line ("praça, Pereirinhas, Desterro de Entre Rios,
    // Minas Gerais, Southeast Region, Brazil") → a title the eye can take in
    // while driving, and the rest as context without the region and country.
    function _splitAddress(text) {
        const parts = (text || "").split(",").map(p => p.trim()).filter(p => p !== "")
        const noise = /^(Brazil|Brasil|Southeast Region|South Region|North Region|Northeast Region|Central-West Region|Região .*)$/
        const kept = parts.filter(p => !noise.test(p))
        if (kept.length === 0) return { title: text || "", sub: "" }
        const title = kept[0].length < 4 && kept.length > 1 ? kept[0] + ", " + kept[1] : kept[0]
        const rest = kept.slice(title === kept[0] ? 1 : 2)
        return { title: title.charAt(0).toUpperCase() + title.slice(1), sub: rest.join(", ") }
    }
    function _pick(coord, name, address) {
        if (root._setting) {
            RoadInfo.savePlace(RoadInfo.pendingPlace, coord.latitude, coord.longitude, name)
        } else if (root.map) {
            root.map.setDestination(coord, name, address || "")
        }
        root.query = ""; root.results = []; root.open = false
        if (Keyboard.active) Keyboard.dismiss()
    }
    function _openKeyboard() {
        root.open = true
        Keyboard.show({
            title: "Buscar endereço", bare: true, initial: root.query,
            onSubmit: function(text) {
                root.query = text
                if (root.results.length === 0 && root.map && text.trim().length >= 3)
                    root.map.geocode(text, function(items) { root.results = items })
            },
            onCancel: function() {
                if (root.query === "") root.open = false
                RoadInfo.cancelSetPlace()
            }
        })
    }
    function _close() {
        root.query = ""; root.results = []; root.open = false
        RoadInfo.cancelSetPlace()
        if (Keyboard.active) Keyboard.dismiss()
    }
    function _placeTap(which) {
        const p = which === "home" ? RoadInfo.home : RoadInfo.work
        if (p && p.lat !== undefined) {
            _pick(QtPositioning.coordinate(p.lat, p.lon),
                  which === "home" ? "Casa" : "Trabalho", "")
        } else {
            RoadInfo.beginSetPlace(which)
            _openKeyboard()
        }
    }

    // True while a geocode request is in flight (drives the loading bar).
    property bool _searching: false

    // ── Debounced geocode ───────────────────────────────────────────────
    Timer {
        id: _geoDebounce; interval: 600; repeat: false
        onTriggered: {
            const q = root.query.trim()
            if (q.length < 3 || !root.map) { root._searching = false; return }
            root._searching = true
            root.map.geocode(q, function(items) {
                root.results = items
                root._searching = false
            })
        }
    }
    onQueryChanged: { if (query.trim().length >= 3) root._searching = true; _geoDebounce.restart() }
    Connections {
        target: Keyboard
        function onBufferChanged() { if (root._editing) root.query = Keyboard.buffer }
        // The keyboard closed some other way (a tap on the map): the sheet
        // goes with it unless there is something typed to come back to.
        function onActiveChanged() { if (!Keyboard.active && root.query === "") root.open = false }
    }

    // ── Surface: one glass sheet for pill and panel ──────────────────────
    Glass {
        id: _glass
        anchors.fill: parent
        backdrop: root.backdrop
        radius: root.expanded ? Tokens.rounding.extraLarge : height / 2
        tint: _fieldLayer.pressed ? Colours.palette.glassDensePressed : Colours.palette.glassDense
        // Dark enough that white text reads even where the panel shows no
        // frosting at all.
        shade: 0.35
    }
    // The edge does the work the blur cannot on a low-contrast screen.
    Rectangle {
        anchors.fill: parent
        radius: _glass.radius
        color: "transparent"
        border.color: root._editing ? Colours.palette.m3primary : Colours.palette.glassOutline
        border.width: Tokens.border.hairline
        Behavior on border.color { CAnim {} }
    }
    // Swallow taps inside the sheet so they never reach the map.
    MouseArea { anchors.fill: parent; enabled: root.expanded }

    // ── Field ────────────────────────────────────────────────────────────
    Item {
        id: _field
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: root._navigating ? root._navFieldH : root._fieldH

        StateLayer {
            id: _fieldLayer
            radius: height / 2
            enabled: !root.expanded
            onTapped: root._openKeyboard()
        }

        Icon {
            id: _leadIcon
            anchors { left: parent.left; leftMargin: Tokens.padding.large; verticalCenter: parent.verticalCenter }
            name: root._navigating ? "navigation" : "search"
            color: root._navigating || root._editing ? Colours.palette.m3primary : Colours.palette.m3onSurface
            size: Tokens.icon.medium
        }

        Column {
            anchors {
                left: _leadIcon.right; leftMargin: Tokens.spacing.medium
                right: _trailing.left; rightMargin: Tokens.spacing.small
                verticalCenter: parent.verticalCenter
            }
            spacing: 0
            StyledText {
                visible: root._navigating || root._setting
                width: parent.width
                text: root._setting
                        ? (RoadInfo.pendingPlace === "home" ? qsTr("Definindo casa") : qsTr("Definindo trabalho"))
                        : qsTr("Destino")
                color: Colours.palette.m3primary
                font.pixelSize: Tokens.fontSize.caption
            }
            Row {
                width: parent.width
                spacing: 1
                StyledText {
                    id: _fieldText
                    width: Math.min(implicitWidth, parent.width - 2)
                    text: root._navigating ? (root.map.destinationName || qsTr("Destino"))
                         : root.query !== "" ? root.query
                         : root._setting ? qsTr("Busque o endereço…")
                         : qsTr("Para onde?")
                    // White, placeholder included: the pill sits on a moving
                    // map, and grey-on-map is the first thing to disappear.
                    color: Colours.palette.m3onSurface
                    font.pixelSize: Tokens.fontSize.large
                    elide: Text.ElideLeft
                }
                // Caret while typing, so the pill reads as a field.
                Rectangle {
                    visible: root._editing
                    anchors.verticalCenter: _fieldText.verticalCenter
                    width: 2; height: Tokens.fontSize.large + 4
                    color: Colours.palette.m3primary
                    SequentialAnimation on opacity {
                        running: root._editing; loops: Animation.Infinite
                        NumberAnimation { to: 0; duration: 500 }
                        NumberAnimation { to: 1; duration: 500 }
                    }
                }
            }
        }

        Row {
            id: _trailing
            anchors { right: parent.right; rightMargin: Tokens.padding.small; verticalCenter: parent.verticalCenter }
            spacing: 0
            // Clear the typed text (keeps the sheet open) or the route.
            IconButton {
                visible: root.query !== "" || root._navigating
                type: IconButton.Text
                icon: "close"
                onClicked: {
                    if (root._navigating && root.map) root.map.clearDestination()
                    root.query = ""; root.results = []
                    if (root._editing) Keyboard.clear()
                }
            }
            // Leave the search entirely.
            IconButton {
                visible: root.expanded && root.query === ""
                type: IconButton.Text
                icon: "chevron-up"
                onClicked: root._close()
            }
        }
    }

    // ── Sheet body ───────────────────────────────────────────────────────
    ColumnLayout {
        anchors {
            left: parent.left; right: parent.right; top: _field.bottom; bottom: parent.bottom
            leftMargin: Tokens.padding.medium; rightMargin: Tokens.padding.medium
            bottomMargin: Tokens.padding.medium
        }
        spacing: Tokens.spacing.medium
        visible: opacity > 0.01
        opacity: root.expanded ? 1 : 0
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Tokens.border.hairline
            color: Colours.palette.m3outlineVariant
        }

        // Casa / Trabalho — shortcuts, or "set" actions when not saved yet.
        RowLayout {
            Layout.fillWidth: true
            visible: !root._typing && !root._setting
            spacing: Tokens.spacing.small

            component Shortcut: Rectangle {
                id: sc
                property string which
                property string icon
                property string label
                property bool   isSet
                Layout.fillWidth: true
                implicitHeight: root._chipH
                radius: height / 2
                color: Colours.palette.panelCard
                border.color: Colours.palette.m3outlineVariant
                border.width: Tokens.border.hairline

                StateLayer { radius: parent.radius; onTapped: root._placeTap(sc.which) }
                Row {
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.small
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: sc.icon
                        size: Tokens.icon.small
                        color: sc.isSet ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: sc.isSet ? sc.label : qsTr("Definir %1").arg(sc.label.toLowerCase())
                        color: sc.isSet ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                    }
                }
            }

            Shortcut {
                which: "home"; icon: "home"; label: qsTr("Casa")
                isSet: RoadInfo.home && RoadInfo.home.lat !== undefined
            }
            Shortcut {
                which: "work"; icon: "work"; label: qsTr("Trabalho")
                isSet: RoadInfo.work && RoadInfo.work.lat !== undefined
            }
        }

        // Recentes / Favoritos — a segmented pill.
        Rectangle {
            id: _segments
            Layout.fillWidth: true
            implicitHeight: root._segmentH
            visible: !root._typing
            radius: height / 2
            color: Colours.palette.panelCard

            Rectangle {
                width: parent.width / 2 - 4
                height: parent.height - 8
                y: 4
                x: root.tab === "recentes" ? 4 : parent.width / 2
                radius: height / 2
                color: Colours.palette.m3surfaceContainerHigh
                Behavior on x { Anim { type: Anim.FastSpatial } }
            }
            Row {
                anchors.fill: parent
                Repeater {
                    model: [ { k: "recentes",  t: qsTr("Recentes"),  ic: "clock" },
                             { k: "favoritos", t: qsTr("Favoritos"), ic: "star" } ]
                    delegate: Item {
                        id: _seg
                        required property var modelData
                        readonly property bool current: root.tab === modelData.k
                        width: _segments.width / 2
                        height: _segments.height
                        StateLayer { radius: height / 2; onTapped: root.tab = _seg.modelData.k }
                        Row {
                            anchors.centerIn: parent
                            spacing: Tokens.spacing.small
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: _seg.modelData.ic
                                size: Tokens.icon.small
                                color: _seg.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: _seg.modelData.t
                                color: _seg.current ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.body.medium
                            }
                        }
                    }
                }
            }
        }

        // Loading — shown while a geocode request is in flight.
        StyledProgressBar {
            Layout.fillWidth: true
            visible: root._searching
            implicitHeight: Tokens.rounding.extraSmall
            indeterminate: true
        }

        // Empty hint (not while loading).
        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: !root._searching && root._items.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: root._typing ? qsTr("Nenhum resultado para “%1”.").arg(root.query.trim())
                : root.query !== "" ? qsTr("Digite ao menos 3 letras.")
                : root.tab === "favoritos" ? qsTr("Sem favoritos ainda. Marque um local com a estrela.")
                : qsTr("Os destinos que você buscar aparecem aqui.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.medium
            wrapMode: Text.WordWrap
        }

        // Results / recents / favourites.
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root._items.length > 0
            model: root._items
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2

            delegate: ListRow {
                required property var modelData
                required property int index

                readonly property bool _isResult: root._typing
                readonly property var _coord: _isResult ? modelData.coordinate
                    : QtPositioning.coordinate(modelData.lat, modelData.lon)
                readonly property var _addr: root._splitAddress(modelData.address)

                radius: Tokens.rounding.large
                badgeColor: Colours.palette.panelCard
                badgeOnColor: Colours.palette.m3onSurfaceVariant
                icon: root._typing ? "place"
                    : root.tab === "favoritos" ? "star" : "clock"
                label: _isResult ? _addr.title
                     : (modelData.name && modelData.name.length ? modelData.name : _addr.title)
                description: _isResult || !(modelData.name && modelData.name.length)
                             ? _addr.sub : (modelData.address || "")
                onTapped: root._pick(_coord, label, description)

                StyledText {
                    text: root._distStr(_coord.latitude, _coord.longitude)
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                }
            }
        }

        Item { Layout.fillHeight: true; visible: root._items.length === 0 }
    }
}
