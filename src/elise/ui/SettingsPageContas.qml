pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Contas.
//
// The music services the daemon can use, with their real connection state
// (Player.sources, from hermes-music's /status). Signing in to Spotify or
// YouTube Music is done through the music daemon, not on this screen, so the
// page says where; it does not offer buttons that would do nothing. The old
// profile and "Conta Elise" rows had no backend behind them and are gone.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    readonly property var _services: [
        { key: "ytmusic",    label: "YouTube Music", icon: "music-note",
          hint: qsTr("Faça login enviando os cabeçalhos do navegador ao serviço de música.") },
        { key: "spotify",    label: "Spotify",       icon: "music-note",
          hint: qsTr("Faça login pelo fluxo OAuth do serviço de música.") },
        { key: "soundcloud", label: "SoundCloud",    icon: "music-note",
          hint: qsTr("Não precisa de login.") }
    ]
    readonly property int _connectedCount: {
        let n = 0
        for (const s of _services) if (Player.sources && Player.sources[s.key]) ++n
        return n
    }

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        PageHero {
            icon: "accounts"
            active: Player.daemonReady && root._connectedCount > 0
            title: Player.daemonReady ? qsTr("%1 de %2 serviços conectados").arg(root._connectedCount).arg(root._services.length)
                                      : qsTr("Serviço de música indisponível")
            subtitle: Player.daemonReady ? qsTr("As buscas e a página Música usam os serviços conectados.")
                                         : qsTr("O hermes-music não respondeu; as contas aparecem quando ele voltar.")
        }

        SectionHeader { text: qsTr("Música") }
        Repeater {
            model: root._services
            delegate: ConnectedRect {
                id: _svc
                required property var modelData
                required property int index
                readonly property bool connected: Player.daemonReady && Player.sources && Player.sources[modelData.key] === true
                Layout.fillWidth: true
                first: index === 0
                last: index === root._services.length - 1
                implicitHeight: _svcRow.implicitHeight + Tokens.padding.medium * 2

                RowLayout {
                    id: _svcRow
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                              leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.largeIncreased }
                    spacing: Tokens.spacing.medium
                    Icon {
                        name: _svc.modelData.icon
                        size: Tokens.icon.medium
                        color: _svc.connected ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            text: _svc.modelData.label
                            font: Tokens.font.body.large
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: _svc.connected ? qsTr("Conectado") : _svc.modelData.hint
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.medium
                            wrapMode: Text.WordWrap
                        }
                    }
                    Rectangle {
                        implicitWidth: _status.implicitWidth + Tokens.padding.large * 2
                        implicitHeight: Tokens.control.small
                        radius: height / 2
                        color: "transparent"
                        border.color: _svc.connected ? Colours.palette.m3success : Colours.palette.m3outlineVariant
                        border.width: Tokens.border.hairline
                        StyledText {
                            id: _status
                            anchors.centerIn: parent
                            text: _svc.connected ? qsTr("Ativo") : qsTr("Desconectado")
                            color: _svc.connected ? Colours.palette.m3success : Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.medium
                        }
                    }
                }
            }
        }
    }
}
