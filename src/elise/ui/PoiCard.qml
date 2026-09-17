import QtQuick
import QtQuick.Layouts
import QtPositioning
import Elise

// Details and actions for a tapped place or a dropped pin, sliding in from
// the left. Closing and navigating are requests; the map decides what they do.
// Distance and favourites still read GPS and RoadInfo directly.
Item {
    id: _poiCard
    // null closes the card; the last place stays shown while it slides out.
    property var selectedPoi: null
    property GlassBackdrop backdrop: null
    signal closeRequested()
    signal navigateRequested(var coordinate, string name)

    readonly property bool _open: _poiCard.selectedPoi !== null
    // Keep the card mounted while it animates out, and keep showing the last
    // place so the content doesn't blank mid-slide.
    property var _lastPoi: ({})
    on_OpenChanged: if (_open) _lastPoi = _poiCard.selectedPoi

    visible: opacity > 0.01
    width: 320

    Glass {
        anchors.fill: parent
        backdrop: _poiCard.backdrop
        radius: Tokens.rounding.extraLarge
        // It slides by a transform, which moves no x: follow it every frame.
        tracking: true
        shade: 0.55
    }

    // Slide in/out from the left edge + fade (Tesla-style), emphasized motion.
    opacity: _open ? 1 : 0
    Behavior on opacity { Anim { type: Anim.DefaultEffects } }

    readonly property var  poi: _poiCard.selectedPoi || _lastPoi || ({})
    readonly property color catColor: Poi.color(poi.category)
    readonly property real distM: _poiCard.selectedPoi && GPS.valid
        ? QtPositioning.coordinate(poi.lat, poi.lon).distanceTo(GPS.coordinate) : -1
    readonly property string distStr: distM < 0 ? ""
        : (distM >= 1000 ? (distM/1000).toFixed(1) + " km" : Math.round(distM) + " m")
    readonly property bool hasPhone: !!poi.phone   && ("" + poi.phone).length > 0
    readonly property bool hasWeb:   !!poi.website && ("" + poi.website).length > 0
    readonly property bool hasAddr:  !!poi.address && ("" + poi.address).length > 0
    property bool fav: false
    onPoiChanged: fav = _poiCard.selectedPoi
                    ? RoadInfo.isFavorite(poi.lat, poi.lon) : false

    transform: Translate { x: _poiCard._open ? 0 : -(_poiCard.width + Tokens.spacing.large * 2)
        Behavior on x { Anim { easing: Tokens.anim.emphasizedDecel } } }

    Flickable {
        anchors.fill: parent
        anchors.margins: Tokens.spacing.large
        contentHeight: _poiCol.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: _poiCol
            width: parent.width
            spacing: Tokens.spacing.large

            // Header: name + close. Name elides to two lines (Tesla-style);
            // anchored to the top so a long title never overflows upward and
            // hides behind the panel edge.
            Item {
                width: parent.width
                height: Math.max(_poiName.implicitHeight, _panelClose.height)
                StyledText {
                    id: _poiName
                    anchors { left: parent.left; right: _panelClose.left
                              rightMargin: Tokens.spacing.small; top: parent.top }
                    text: _poiCard.poi.name && _poiCard.poi.name.length
                            ? _poiCard.poi.name : Poi.catLabel(_poiCard.poi.category)
                    color: Colours.palette.m3onSurface
                    font: Tokens.font.title.large
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                }
                IconButton {
                    id: _panelClose
                    anchors { right: parent.right; top: parent.top }
                    isRound: true
                    type: IconButton.Text
                    icon: "close"
                    onClicked: _poiCard.closeRequested()
                }
            }

            // Category + distance sub-line
            Row {
                spacing: Tokens.spacing.small
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 16; color: _poiCard.catColor
                    name: Poi.icon(_poiCard.poi.category)
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Poi.label(_poiCard.poi)
                          + (_poiCard.distStr ? "   ·   " + _poiCard.distStr : "")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }

            // ── Actions — a prominent "Navegar" + round quick actions, all
            //    real ButtonBase components (ripple + radius morph). ────────
            RowLayout {
                width: parent.width
                spacing: Tokens.spacing.small

                // All action buttons share one height; the round quick
                // actions are square at that height so they line up with the
                // prominent "Navegar".
                readonly property int _btnH: Tokens.px(52)

                IconTextButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: parent._btnH
                    type: IconTextButton.Filled
                    icon: "navigation"
                    text: "Navegar"
                    onClicked: _poiCard.navigateRequested(
                        QtPositioning.coordinate(_poiCard.poi.lat, _poiCard.poi.lon),
                        _poiCard.poi.name || Poi.catLabel(_poiCard.poi.category))
                }
                IconButton {
                    Layout.preferredWidth: parent._btnH; Layout.preferredHeight: parent._btnH
                    isRound: true
                    type: IconButton.Tonal
                    icon: "phone"
                    disabled: !_poiCard.hasPhone
                }
                IconButton {
                    Layout.preferredWidth: parent._btnH; Layout.preferredHeight: parent._btnH
                    isRound: true
                    type: IconButton.Tonal
                    icon: "globe"
                    disabled: !_poiCard.hasWeb
                }
                IconButton {
                    Layout.preferredWidth: parent._btnH; Layout.preferredHeight: parent._btnH
                    isRound: true
                    isToggle: true
                    type: IconButton.Tonal
                    icon: "star"
                    checked: _poiCard.fav
                    onClicked: {
                        RoadInfo.toggleFavorite(_poiCard.poi.lat, _poiCard.poi.lon,
                            _poiCard.poi.name || Poi.catLabel(_poiCard.poi.category))
                        _poiCard.fav = !_poiCard.fav
                    }
                }
            }

            // Divider
            Rectangle { width: parent.width; height: 1; color: Colours.palette.m3outlineVariant
                        visible: _poiCard.hasAddr || _poiCard.hasPhone }

            // Address
            Row {
                width: parent.width
                visible: _poiCard.hasAddr
                spacing: Tokens.spacing.medium
                Icon {
                    name: "place"; size: Tokens.icon.small
                    color: Colours.palette.m3onSurfaceVariant
                }
                StyledText {
                    width: parent.width - Tokens.icon.small - Tokens.spacing.medium
                    text: "" + (_poiCard.poi.address || "")
                    color: Colours.palette.m3onSurface
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap; elide: Text.ElideRight; maximumLineCount: 3
                }
            }

            // Phone
            Row {
                width: parent.width
                visible: _poiCard.hasPhone
                spacing: Tokens.spacing.medium
                Icon {
                    name: "phone"; size: Tokens.icon.small
                    color: Colours.palette.m3onSurfaceVariant
                }
                StyledText {
                    text: "" + (_poiCard.poi.phone || "")
                    color: Colours.palette.m3onSurface
                    font: Tokens.font.body.small
                }
            }
        }
    }
}
