import QtQuick
import Elise

// The left column of the home screen — the reference's panel of stacked
// cards: clock and logo, weather and connection status, speed, and what is
// playing. Like the reference it is not a solid block beside the map but a
// dark frosted layer over it: square to the screen edges, the terrain faintly
// showing through, the cards translucent on top.
//
// It has two faces. Expanded, the full card stack; folded, a narrow rail with
// only what a driver glances at — time, speed and limit, play/next. Main.qml
// decides which (and animates the width); the panel only asks, through
// toggleRequested, from the edge tab, a tap on the rail or a sideways swipe.
Item {
    id: root

    property GlassBackdrop backdrop: null
    property bool expanded: true
    // Widths of the two faces. Each face is laid out at its own fixed width
    // and the panel clips it, so the cards never reflow while the width animates.
    property int fullWidth: Tokens.px(328)
    property int railWidth: Tokens.px(88)

    signal mediaRequested()
    signal settingsRequested()
    signal toggleRequested()

    readonly property bool _imperial: Settings.appearance.units === "imperial"
    readonly property int  _headerH: Tokens.px(56)
    readonly property int  _statH: Tokens.px(84)
    readonly property int  _speedH: Tokens.px(188)

    Glass {
        anchors.fill: parent
        backdrop: root.backdrop
        radius: 0
        edge: false
        tint: Colours.palette.panelGlass
        shade: 0.6
    }
    // Swallow taps between the cards so they never reach the map below. A
    // tap on the rail's empty space opens it; a sideways swipe on either face
    // folds or unfolds it.
    MouseArea {
        anchors.fill: parent
        // Or the map's drag handler underneath takes the swipe over and pans.
        preventStealing: true
        property real _pressX: 0
        onPressed: (m) => _pressX = m.x
        onReleased: (m) => {
            const dx = m.x - _pressX
            if (Math.abs(dx) > Tokens.px(40)) {
                if ((dx > 0) !== root.expanded) root.toggleRequested()
            } else if (!root.expanded) {
                root.toggleRequested()
            }
        }
    }

    property var _now: new Date()
    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: root._now = new Date()
    }

    readonly property real _speedFactor: _imperial ? 0.621371 : 1.0
    readonly property int  _limit: Math.round(RoadInfo.speedLimit * _speedFactor)

    clip: true

    // ── Expanded: the full card stack ────────────────────────────────────
    Column {
        id: _full
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Tokens.padding.medium }
        width: root.fullWidth - Tokens.padding.medium * 2
        spacing: Tokens.spacing.small
        opacity: root.expanded ? 1 : 0
        visible: opacity > 0.01
        enabled: root.expanded
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        // ── Header: logo, time, date ─────────────────────────────────────
        Item {
            width: parent.width
            height: root._headerH

            ThinkingOrb {
                id: _orb
                anchors { left: parent.left; leftMargin: Tokens.spacing.extraSmall; verticalCenter: parent.verticalCenter }
                width: Tokens.px(40); height: width
                state: Speech.listening ? ThinkingOrb.Listening : ThinkingOrb.Composing
                dark: true
            }
            Numeral {
                id: _clock
                anchors { left: _orb.right; leftMargin: Tokens.spacing.medium; verticalCenter: parent.verticalCenter }
                font: Qt.font({ family: Tokens.font.family, pixelSize: Tokens.fontSize.numeral,
                                weight: Tokens.fontWeight.hero })
                major: Qt.formatTime(root._now,
                          Settings.appearance.timeFormat === "12h" ? "h:mm" : "HH:mm")
                unit: Settings.appearance.timeFormat === "12h" ? Qt.formatTime(root._now, "AP") : ""
            }
            StyledText {
                anchors { right: _settingsBtn.left; rightMargin: Tokens.spacing.small; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignRight
                // pt-BR regardless of the system locale, which is "C" on the Pi.
                text: root._now.toLocaleDateString(Qt.locale("pt_BR"), "ddd\nd MMM")
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.caption
                lineHeight: 1.1
            }
            IconButton {
                id: _settingsBtn
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                type: IconButton.Text
                icon: "settings"
                onClicked: root.settingsRequested()
            }
        }

        // ── Weather · connections ────────────────────────────────────────
        Row {
            width: parent.width
            spacing: Tokens.spacing.small

            PanelCard {
                width: (parent.width - parent.spacing) / 2
                height: root._statH

                Icon {
                    anchors { left: parent.left; top: parent.top }
                    name: Weather.valid ? Weather.icon : "weather-cloud"
                    size: Tokens.icon.medium
                    color: Weather.valid ? Colours.palette.m3primary : Colours.palette.m3outline
                }
                StyledText {
                    anchors { left: parent.left; bottom: parent.bottom }
                    width: parent.width * 0.55
                    text: Weather.valid ? Weather.condition : qsTr("Clima")
                    color: Colours.palette.m3onSurfaceVariant
                    font.pixelSize: Tokens.fontSize.caption
                    elide: Text.ElideRight
                }
                Numeral {
                    anchors { right: parent.right; bottom: parent.bottom }
                    font: Qt.font({ family: Tokens.font.family, pixelSize: Tokens.fontSize.display + 4,
                                    weight: Tokens.fontWeight.hero })
                    major: Weather.valid
                           ? Math.round(root._imperial ? Weather.temperature * 9 / 5 + 32 : Weather.temperature) + "°"
                           : "—"
                }
            }

            PanelCard {
                width: (parent.width - parent.spacing) / 2
                height: root._statH

                Row {
                    anchors { left: parent.left; top: parent.top }
                    spacing: Tokens.spacing.small
                    Icon {
                        name: "gps"; size: Tokens.icon.small
                        color: GPS.valid ? Colours.palette.m3success : Colours.palette.m3outline
                    }
                    Icon {
                        name: Settings.network.online ? "wifi" : "wifi-off"; size: Tokens.icon.small
                        color: Settings.network.online ? Colours.palette.m3onSurface : Colours.palette.m3outline
                    }
                    Icon {
                        name: Settings.bluetooth.connectedAlias !== "" ? "bluetooth" : "bluetooth-off"
                        size: Tokens.icon.small
                        color: Settings.bluetooth.connectedAlias !== "" ? Colours.palette.m3onSurface : Colours.palette.m3outline
                    }
                }
                StyledText {
                    anchors { left: parent.left; bottom: parent.bottom }
                    width: parent.width
                    text: GPS.valid ? qsTr("GPS ativo") : qsTr("Sem GPS")
                    color: Colours.palette.m3onSurfaceVariant
                    font.pixelSize: Tokens.fontSize.caption
                    elide: Text.ElideRight
                }
                StyledText {
                    anchors { left: parent.left; bottom: parent.bottom; bottomMargin: Tokens.fontSize.caption + 6 }
                    width: parent.width
                    text: Settings.network.online
                          ? (Settings.network.currentSsid !== "" ? Settings.network.currentSsid : qsTr("Online"))
                          : qsTr("Offline")
                    color: Colours.palette.m3onSurface
                    font.pixelSize: Tokens.fontSize.body
                    elide: Text.ElideRight
                }
            }
        }

        SpeedCard {
            width: parent.width
            height: root._speedH
        }

        NowPlayingCard {
            width: parent.width
            height: parent.height - y
            onOpened: root.mediaRequested()
        }
    }

    // ── Folded: the rail ─────────────────────────────────────────────────
    Item {
        id: _rail
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: root.railWidth
        opacity: root.expanded ? 0 : 1
        visible: opacity > 0.01
        enabled: !root.expanded
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        readonly property bool _hasTrack: Player.trackTitle !== ""

        Column {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: Tokens.padding.medium }
            spacing: Tokens.spacing.small

            ThinkingOrb {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Tokens.px(32); height: width
                state: Speech.listening ? ThinkingOrb.Listening : ThinkingOrb.Composing
                dark: true
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root._now,
                          Settings.appearance.timeFormat === "12h" ? "h:mm" : "HH:mm")
                color: Colours.palette.m3onSurface
                font.pixelSize: Tokens.fontSize.large
                font.weight: Tokens.fontWeight.body
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Tokens.spacing.extraSmall
                visible: Weather.valid
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Weather.valid ? Weather.icon : "weather-cloud"
                    size: Tokens.icon.small
                    color: Colours.palette.m3primary
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root._imperial ? Weather.temperature * 9 / 5 + 32 : Weather.temperature) + "°"
                    color: Colours.palette.m3onSurfaceVariant
                    font.pixelSize: Tokens.fontSize.small
                }
            }
            IconButton {
                anchors.horizontalCenter: parent.horizontalCenter
                type: IconButton.Tonal
                icon: "chevron-right"
                onClicked: root.toggleRequested()
            }
        }

        // Speed and the posted limit, centred in the rail.
        Column {
            anchors.centerIn: parent
            spacing: Tokens.spacing.extraSmall

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: GPS.valid ? Math.round(GPS.speed * 3.6 * root._speedFactor) : "—"
                color: RoadInfo.overLimit ? Colours.palette.m3primary : Colours.palette.m3onSurface
                font: Qt.font({ family: Tokens.font.family, pixelSize: Tokens.fontSize.numeral + 6,
                                weight: Tokens.fontWeight.hero })
                Behavior on color { CAnim {} }
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root._imperial ? "mph" : "km/h"
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.caption
            }
            // The road-sign disc: red ring, number inside.
            Item { width: 1; height: Tokens.spacing.small; visible: _sign.visible }
            Rectangle {
                id: _sign
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root._limit > 0
                width: Tokens.px(40); height: width; radius: width / 2
                color: "#ffffff"
                border.color: Colours.palette.m3error
                border.width: Tokens.px(4)
                StyledText {
                    anchors.centerIn: parent
                    text: root._limit
                    color: "#111111"
                    font.pixelSize: Tokens.fontSize.small
                    font.weight: Font.DemiBold
                }
            }
        }

        Column {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: Tokens.padding.medium }
            spacing: Tokens.spacing.small

            // Artwork (or the note) opens the media browser.
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Tokens.px(48); height: width
                radius: Tokens.rounding.medium
                color: Colours.palette.m3surfaceContainerHigh
                layer.enabled: true
                Image {
                    anchors.fill: parent
                    source: Player.trackArtwork
                    fillMode: Image.PreserveAspectCrop
                    visible: Player.trackArtwork !== ""
                }
                Icon {
                    anchors.centerIn: parent
                    visible: Player.trackArtwork === ""
                    name: "music-note"
                    size: Tokens.icon.medium
                    color: _rail._hasTrack ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3outline
                }
                StateLayer {
                    radius: parent.radius
                    onTapped: root.mediaRequested()
                }
            }
            IconButton {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: _rail._hasTrack
                type: IconButton.Filled
                icon: Player.playing ? "pause" : "play"
                onClicked: Player.togglePlay()
            }
            IconButton {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: _rail._hasTrack
                type: IconButton.Text
                icon: "skip-forward"
                onClicked: Player.next()
            }
            IconButton {
                anchors.horizontalCenter: parent.horizontalCenter
                type: IconButton.Text
                icon: "settings"
                onClicked: root.settingsRequested()
            }
        }
    }
}
