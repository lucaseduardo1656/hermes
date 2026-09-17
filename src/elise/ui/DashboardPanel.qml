import QtQuick
import Elise

// The left column of the home screen — the reference's panel of stacked
// cards: clock and logo, weather and connection status, speed, and what is
// playing. Like the reference it is not a solid block beside the map but a
// dark frosted layer over it: square to the screen edges, the terrain faintly
// showing through, the cards translucent on top.
Item {
    id: root

    property GlassBackdrop backdrop: null

    signal mediaRequested()
    signal settingsRequested()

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
    // Swallow taps between the cards so they never reach the map below.
    MouseArea { anchors.fill: parent }

    property var _now: new Date()
    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: root._now = new Date()
    }

    Column {
        anchors { fill: parent; margins: Tokens.padding.medium }
        spacing: Tokens.spacing.small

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
}
