pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtPositioning
import Elise

// Details and actions for a tapped place or a dropped pin, Tesla-style: a
// tall card on the left of the map that reads top to bottom like a place page
// — photos, name, rating, whether it is open, how far — and scrolls on into
// the details and reviews. The "Traçar rota" footer stays put, so the one
// action that matters is always under the thumb however far it scrolled.
//
// Everything past name/category is optional and the card only draws what it
// is given; the offline road data has no photos, ratings or hours, so a place
// straight from it shows the compact header. A details lookup fills the rest
// by re-assigning selectedPoi with more fields — it re-renders in place:
//
//   photos:      [url, …]                      first is the hero
//   rating:      4.6          ratingCount: 1284
//   hours:       { openNow: bool, nextChange: "22:00",
//                  week: ["segunda-feira: 08:00–22:00", …] }   Monday first
//   reviews:     [{ author, rating, when: "há 2 semanas", text }, …]
//   source:      "Google"                       credited under the reviews
//   detailsLoading: true                        placeholder while it fetches
//
// No call or website buttons: the car can place neither, and a button that
// does nothing is worse than none. The number is shown as text instead.
//
// Closing and navigating are requests; the map decides what they do.
// Distance and favourites still read GPS and RoadInfo directly.
Item {
    id: _poiCard
    // null closes the card; the last place stays shown while it slides out.
    property var selectedPoi: null
    property GlassBackdrop backdrop: null
    // The map's bearing, so the arrow points where the place is on screen.
    property real mapBearing: 0
    signal closeRequested()
    signal navigateRequested(var coordinate, string name)

    readonly property bool _open: selectedPoi !== null
    // Keep showing the last place while the card slides out, and follow
    // later updates (reverse geocode, details) while it is open.
    property var _lastPoi: ({})
    onSelectedPoiChanged: if (selectedPoi) _lastPoi = selectedPoi

    readonly property var  poi: selectedPoi || _lastPoi || ({})
    readonly property color catColor: Poi.color(poi.category)
    readonly property string _name: poi.name && poi.name.length ? poi.name : Poi.catLabel(poi.category)
    readonly property bool hasPhone:  !!poi.phone   && ("" + poi.phone).length > 0
    readonly property bool hasAddr:   !!poi.address && ("" + poi.address).length > 0
    readonly property var  _photos:   poi.photos  || []
    readonly property var  _reviews:  poi.reviews || []
    readonly property var  _hours:    poi.hours   || null
    readonly property bool _hasRating: poi.rating !== undefined && poi.rating > 0
    readonly property bool _loading:  !!poi.detailsLoading

    readonly property var  _coord: QtPositioning.coordinate(poi.lat, poi.lon)
    readonly property real distM: _open && GPS.valid ? _coord.distanceTo(GPS.coordinate) : -1

    // 850 m, 2,4 km, 38 km — whole metres are noise at driving scale.
    function _dist(m) {
        if (m < 100)  return Math.round(m) + " m"
        if (m < 1000) return Math.round(m / 10) * 10 + " m"
        return (m / 1000).toLocaleString(Qt.locale("pt_BR"), "f", m < 10000 ? 1 : 0) + " km"
    }
    // +553733532240 → (37) 3353-2240; anything unrecognised as given.
    function _phone(p) {
        const d = ("" + p).replace(/\D/g, "").replace(/^55(?=\d{10,11}$)/, "")
        if (d.length === 11) return "(" + d.slice(0, 2) + ") " + d.slice(2, 7) + "-" + d.slice(7)
        if (d.length === 10) return "(" + d.slice(0, 2) + ") " + d.slice(2, 6) + "-" + d.slice(6)
        return "" + p
    }
    function _count(n) { return Number(n).toLocaleString(Qt.locale("pt_BR"), "f", 0) }

    property bool fav: false
    onPoiChanged: fav = selectedPoi ? RoadInfo.isFavorite(poi.lat, poi.lon) : false
    // A new place starts at the top, with the week folded.
    on_OpenChanged: if (_open) { _scroll.contentY = 0; _week.open = false }

    visible: opacity > 0.01
    opacity: _open ? 1 : 0
    Behavior on opacity { Anim { type: Anim.DefaultEffects } }
    // Slides in from the left edge, emphasized motion.
    transform: Translate {
        x: _poiCard._open ? 0 : -(_poiCard.width + Tokens.spacing.large * 2)
        Behavior on x { Anim { easing: Tokens.anim.emphasizedDecel } }
    }

    Glass {
        anchors.fill: parent
        backdrop: _poiCard.backdrop
        radius: Tokens.rounding.extraLarge
        // It slides by a transform, which moves no x: follow it every frame.
        tracking: true
        shade: 0.6
    }
    // Taps on the card's empty space never reach the map underneath.
    MouseArea { anchors.fill: parent }

    // Five stars at `value` (0–5), partly filled to the half.
    component Stars: Row {
        id: _stars
        property real value: 0
        property real size: Tokens.px(14)
        spacing: 1
        Repeater {
            model: 5
            Item {
                id: _star
                required property int index
                readonly property real fill: Math.max(0, Math.min(1, Math.round((_stars.value - index) * 2) / 2))
                width: _stars.size; height: _stars.size
                Icon { name: "star"; size: _stars.size; color: Colours.palette.m3outline }
                Item {
                    width: _stars.size * _star.fill; height: _stars.size
                    clip: true
                    Icon { name: "star-filled"; size: _stars.size; color: Colours.palette.m3primary }
                }
            }
        }
    }

    component Divider: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small; Layout.bottomMargin: Tokens.spacing.small
        implicitHeight: 1
        color: Colours.palette.m3outlineVariant
    }

    // An icon and a line of detail — address, phone.
    component Detail: RowLayout {
        property alias icon: _dIcon.name
        property alias text: _dText.text
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium
        Icon {
            id: _dIcon
            Layout.alignment: Qt.AlignTop
            size: Tokens.icon.small
            color: Colours.palette.m3onSurfaceVariant
        }
        StyledText {
            id: _dText
            Layout.fillWidth: true
            color: Colours.palette.m3onSurface
            font: Tokens.font.body.medium
            wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
        }
    }

    // As tall as what it has to say, up to the height it is given: a place
    // from the offline data is a short card, a rich one fills and scrolls.
    implicitHeight: _col.implicitHeight + Tokens.padding.medium + Tokens.spacing.small
                    + _footer.implicitHeight + Tokens.padding.large

    // Fades out above the footer (and under the top, once scrolled) rather
    // than being cut by it.
    VerticalFadeFlickable {
        id: _scroll
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: _footer.top
                  bottomMargin: Tokens.spacing.small }
        contentHeight: _col.implicitHeight + Tokens.padding.medium
        fadeAmount: 0.08
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: _col
            width: _scroll.width
            spacing: 0

            // ── Photos ───────────────────────────────────────────────────
            Item {
                id: _hero
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.px(184)
                Layout.margins: Tokens.spacing.small
                Layout.bottomMargin: 0
                visible: _poiCard._photos.length > 0 || _poiCard._loading

                Rectangle {
                    id: _heroMask
                    anchors.fill: parent
                    radius: Tokens.rounding.large
                    visible: false
                    layer.enabled: true
                }
                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: Mask { maskSource: _heroMask }

                    Rectangle {
                        anchors.fill: parent
                        color: Colours.palette.m3surfaceContainerHigh
                        // Breathes while the details are on their way.
                        SequentialAnimation on opacity {
                            running: _poiCard._loading && _poiCard._open
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.5; duration: 700; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                        }
                    }
                    ListView {
                        id: _gallery
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        snapMode: ListView.SnapOneItem
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        boundsBehavior: Flickable.StopAtBounds
                        model: _poiCard._photos
                        delegate: Image {
                            required property string modelData
                            width: _gallery.width; height: _gallery.height
                            source: modelData
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { Anim { type: Anim.DefaultEffects } }
                        }
                    }
                }
                // Which photo, when there is more than one.
                Row {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: Tokens.spacing.small }
                    spacing: Tokens.spacing.extraSmall
                    visible: _poiCard._photos.length > 1
                    Repeater {
                        model: Math.min(_poiCard._photos.length, 8)
                        Rectangle {
                            required property int index
                            width: index === _gallery.currentIndex ? 16 : 6; height: 6; radius: 3
                            color: index === _gallery.currentIndex ? "#ffffff" : Qt.alpha("#ffffff", 0.5)
                            Behavior on width { Anim { type: Anim.FastSpatial } }
                        }
                    }
                }
            }

            // ── Name, rating, open, how far ──────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: Tokens.padding.large
                Layout.topMargin: _hero.visible ? Tokens.padding.medium : Tokens.padding.large
                Layout.bottomMargin: 0
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium
                    // Without a photo, the pin's disc stands in as the image.
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        visible: !_hero.visible
                        implicitWidth: Tokens.px(40); implicitHeight: implicitWidth
                        radius: width / 2
                        color: _poiCard.catColor
                        border.color: Qt.alpha("#ffffff", 0.85)
                        border.width: 2
                        Icon {
                            anchors.centerIn: parent
                            name: Poi.icon(_poiCard.poi.category)
                            size: Tokens.icon.small
                            color: "#ffffff"
                        }
                    }
                    StyledText {
                        Layout.fillWidth: true
                        // Clear of the close button, which floats over the top right.
                        Layout.rightMargin: _hero.visible ? 0 : Tokens.px(36)
                        text: _poiCard._name
                        color: Colours.palette.m3onSurface
                        font: Tokens.font.title.large
                        wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                    }
                }

                RowLayout {
                    visible: _poiCard._hasRating
                    spacing: Tokens.spacing.small
                    StyledText {
                        text: Number(_poiCard.poi.rating || 0).toLocaleString(Qt.locale("pt_BR"), "f", 1)
                        color: Colours.palette.m3onSurface
                        font.pixelSize: Tokens.fontSize.body
                        font.weight: Font.Medium
                    }
                    Stars { value: _poiCard.poi.rating || 0 }
                    StyledText {
                        visible: (_poiCard.poi.ratingCount || 0) > 0
                        text: "(" + _poiCard._count(_poiCard.poi.ratingCount || 0) + ")"
                        color: Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Tokens.fontSize.small
                    }
                }

                // Open or closed — said in words and weight, not colour alone.
                RowLayout {
                    visible: _poiCard._hours !== null && _poiCard._hours.openNow !== undefined
                    spacing: Tokens.spacing.small
                    StyledText {
                        text: _poiCard._hours && _poiCard._hours.openNow ? qsTr("Aberto") : qsTr("Fechado")
                        color: _poiCard._hours && _poiCard._hours.openNow ? Colours.palette.m3success : Colours.palette.m3error
                        font.pixelSize: Tokens.fontSize.body
                        font.weight: Font.DemiBold
                    }
                    StyledText {
                        visible: !!(_poiCard._hours && _poiCard._hours.nextChange)
                        text: _poiCard._hours
                              ? (_poiCard._hours.openNow ? qsTr("fecha às %1") : qsTr("abre às %1")).arg(_poiCard._hours.nextChange || "")
                              : ""
                        color: Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Tokens.fontSize.body
                    }
                }

                RowLayout {
                    spacing: Tokens.spacing.medium
                    StyledText {
                        text: Poi.label(_poiCard.poi)
                        color: Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Tokens.fontSize.small
                    }
                    // Where the place lies from the car, as seen on the map.
                    // The glyph points up-right at rest, hence the −45°.
                    Icon {
                        visible: _poiCard.distM >= 0
                        name: "navigation"
                        size: Tokens.icon.extraSmall
                        color: Colours.palette.m3onSurfaceVariant
                        rotation: GPS.valid
                                  ? GPS.coordinate.azimuthTo(_poiCard._coord) - _poiCard.mapBearing - 45 : 0
                    }
                    StyledText {
                        Layout.leftMargin: -Tokens.spacing.small
                        visible: _poiCard.distM >= 0
                        text: _poiCard.distM >= 0 ? _poiCard._dist(_poiCard.distM) : ""
                        color: Colours.palette.m3onSurface
                        font.pixelSize: Tokens.fontSize.small
                        font.weight: Font.Medium
                    }
                }
            }

            // ── Details ──────────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.large; Layout.rightMargin: Tokens.padding.large
                Layout.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.medium
                visible: _poiCard.hasAddr || _poiCard.hasPhone || _week.visible

                Divider {}
                Detail { visible: _poiCard.hasAddr; icon: "place"; text: "" + (_poiCard.poi.address || "") }
                Detail { visible: _poiCard.hasPhone; icon: "phone"; text: _poiCard._phone(_poiCard.poi.phone || "") }

                // The week, folded to today's line until tapped.
                ColumnLayout {
                    id: _week
                    property bool open: false
                    readonly property var days: _poiCard._hours && _poiCard._hours.week ? _poiCard._hours.week : []
                    // Monday-first list; JS getDay() is Sunday = 0.
                    readonly property int today: (new Date().getDay() + 6) % 7
                    Layout.fillWidth: true
                    visible: days.length === 7
                    spacing: Tokens.spacing.extraSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.medium
                        Icon { name: "clock"; size: Tokens.icon.small; color: Colours.palette.m3onSurfaceVariant }
                        StyledText {
                            Layout.fillWidth: true
                            text: _week.open ? qsTr("Horário") : (_week.days[_week.today] || "")
                            color: Colours.palette.m3onSurface
                            font: Tokens.font.body.medium
                            elide: Text.ElideRight
                        }
                        Icon {
                            name: _week.open ? "chevron-up" : "chevron-down"
                            size: Tokens.icon.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                        TapHandler { onTapped: _week.open = !_week.open }
                    }
                    Repeater {
                        model: _week.open ? _week.days : []
                        StyledText {
                            required property string modelData
                            required property int index
                            Layout.leftMargin: Tokens.icon.small + Tokens.spacing.medium
                            text: modelData
                            color: index === _week.today ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                            font.pixelSize: Tokens.fontSize.small
                            font.weight: index === _week.today ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }

            // ── Reviews ──────────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.large; Layout.rightMargin: Tokens.padding.large
                Layout.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.large
                visible: _poiCard._reviews.length > 0

                Divider { Layout.bottomMargin: 0 }
                StyledText {
                    text: qsTr("Avaliações")
                    color: Colours.palette.m3onSurface
                    font.pixelSize: Tokens.fontSize.medium
                    font.weight: Font.Medium
                }
                Repeater {
                    model: _poiCard._reviews
                    ColumnLayout {
                        id: _review
                        required property var modelData
                        property bool full: false
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.extraSmall

                        StyledText {
                            Layout.fillWidth: true
                            text: _review.modelData.author || ""
                            color: Colours.palette.m3onSurface
                            font.pixelSize: Tokens.fontSize.small
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        RowLayout {
                            spacing: Tokens.spacing.small
                            Stars { value: _review.modelData.rating || 0; size: Tokens.px(12) }
                            StyledText {
                                text: _review.modelData.when || ""
                                color: Colours.palette.m3outline
                                font.pixelSize: Tokens.fontSize.caption
                            }
                        }
                        // Four lines; a tap reads the rest.
                        StyledText {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: _review.modelData.text || ""
                            color: Colours.palette.m3onSurfaceVariant
                            font.pixelSize: Tokens.fontSize.small
                            lineHeight: 1.15
                            wrapMode: Text.WordWrap
                            maximumLineCount: _review.full ? 40 : 4
                            elide: Text.ElideRight
                            TapHandler { onTapped: _review.full = !_review.full }
                        }
                    }
                }
                StyledText {
                    visible: !!_poiCard.poi.source
                    text: qsTr("Fotos e avaliações: %1").arg(_poiCard.poi.source || "")
                    color: Colours.palette.m3outline
                    font.pixelSize: Tokens.fontSize.caption
                }
            }
        }
    }

    // ── Go ───────────────────────────────────────────────────────────────
    RowLayout {
        id: _footer
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large
            bottomMargin: Tokens.padding.large
        }
        spacing: Tokens.spacing.small

        IconTextButton {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.px(56)
            type: IconTextButton.Filled
            icon: "navigation"
            text: qsTr("Traçar rota")
            font: Tokens.font.body.large
            onClicked: _poiCard.navigateRequested(_poiCard._coord, _poiCard._name)
        }
        IconButton {
            Layout.preferredWidth: Tokens.px(56); Layout.preferredHeight: Tokens.px(56)
            isRound: true
            isToggle: true
            type: IconButton.Tonal
            icon: "star"
            checked: _poiCard.fav
            onClicked: {
                RoadInfo.toggleFavorite(_poiCard.poi.lat, _poiCard.poi.lon, _poiCard._name)
                _poiCard.fav = !_poiCard.fav
            }
        }
    }

    // Close floats over the photo's corner (or the header's), always in reach.
    GlassButton {
        anchors { top: parent.top; right: parent.right; margins: Tokens.spacing.medium }
        width: Tokens.px(36); height: width
        backdrop: _poiCard.backdrop
        icon: "close"
        onTapped: _poiCard.closeRequested()
    }
}
