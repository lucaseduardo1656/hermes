pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Conectividade.
//
// The hero shows where you are connected — network, internet, IP — with
// Disconnect and Forget right there. Below: the Wi-Fi switch and the networks
// in range, largest signal first. Tapping a network connects (asking for the
// password on the keyboard when it needs one); saved networks carry a forget
// button on the row instead of a menu.
VerticalFadeFlickable {
    id: page
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    readonly property bool _connected: Settings.network.currentSsid !== ""
    readonly property var _current: {
        const ns = Settings.network.networks
        for (let i = 0; i < ns.length; ++i)
            if (ns[i].ssid === Settings.network.currentSsid) return ns[i]
        return null
    }
    // The current network is on the hero; the list shows the others.
    readonly property var _others: {
        const out = []
        const ns = Settings.network.networks
        for (let i = 0; i < ns.length; ++i)
            if (ns[i].ssid !== Settings.network.currentSsid) out.push(ns[i])
        return out.sort((a, b) => (b.strength || 0) - (a.strength || 0))
    }

    function _isSecure(n) { return n.security !== "none" }

    function _connect(n) {
        if (n.saved)               { Settings.network.reconnectSaved(n.ssid); return }
        if (!_isSecure(n))         { Settings.network.connectOpen(n.ssid);    return }
        const ssid = n.ssid
        Keyboard.show({
            title: qsTr("Senha do Wi-Fi"), subtitle: ssid, password: true,
            onSubmit: function(psk) { Settings.network.connectWithPassphrase(ssid, psk) }
        })
    }
    function _forget(ssid) {
        ActionSheet.show({
            title: qsTr("Esquecer “%1”?").arg(ssid),
            items: [{ label: qsTr("Esquecer rede"), destructive: true,
                      onSelected: function() { Settings.network.forgetSsid(ssid) } }]
        })
    }

    // Keep the list fresh while the page is open.
    Timer {
        interval: 8000; repeat: true; running: Settings.network.wifiPowered
        triggeredOnStart: true
        onTriggered: Settings.network.scanWifi()
    }

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Where you are ───────────────────────────────────────────────────
        PageHero {
            icon: !Settings.network.wifiPowered ? "wifi-off"
                : page._connected ? Icons.getNetworkIcon(page._current ? page._current.strength : 80, false)
                : Settings.network.connectingSsid !== "" ? "wifi-find" : "wifi-none"
            active: page._connected
            title: !Settings.network.wifiPowered ? qsTr("Wi-Fi desligado")
                 : page._connected ? Settings.network.currentSsid
                 : Settings.network.connectingSsid !== "" ? qsTr("Conectando a %1…").arg(Settings.network.connectingSsid)
                 : qsTr("Não conectado")
            subtitle: !Settings.network.wifiPowered ? qsTr("Ligue para ver as redes próximas.")
                    : page._connected
                      ? (Settings.network.online ? qsTr("Internet disponível") : qsTr("Sem internet"))
                        + (Settings.network.ipAddress !== "" ? "  ·  " + Settings.network.ipAddress : "")
                    : Settings.network.lastError !== "" ? Settings.network.lastError
                    : qsTr("Escolha uma rede abaixo.")

            LoadingIndicator {
                visible: Settings.network.connectingSsid !== ""
                implicitSize: Tokens.icon.large
            }
            TextButton {
                visible: page._connected
                type: TextButton.Tonal
                text: qsTr("Desconectar")
                onClicked: Settings.network.disconnectCurrent()
            }
            IconButton {
                visible: page._connected
                type: IconButton.Text
                icon: "close"
                onClicked: page._forget(Settings.network.currentSsid)
            }
        }

        // ── Wi-Fi ───────────────────────────────────────────────────────────
        SectionHeader { text: qsTr("Wi-Fi") }
        ToggleRow {
            first: true
            last: !Settings.network.wifiPowered
            label: qsTr("Wi-Fi")
            description: Settings.network.wifiPowered
                         ? (Settings.network.scanning ? qsTr("Procurando redes…") : qsTr("%n rede(s) por perto", "", page._others.length + (page._connected ? 1 : 0)))
                         : ""
            checked: Settings.network.wifiPowered
            onToggled: (checked) => Settings.network.setWifiPowered(checked)
        }

        Repeater {
            model: Settings.network.wifiPowered ? page._others : []
            delegate: ConnectedRect {
                id: net
                required property var modelData
                required property int index
                readonly property bool connecting: modelData.ssid === Settings.network.connectingSsid
                readonly property bool saved: modelData.saved === true

                Layout.fillWidth: true
                last: index === page._others.length - 1
                implicitHeight: Tokens.px(64)
                opacity: connecting ? 0.6 : 1

                StateLayer {
                    disabled: net.connecting
                    onTapped: page._connect(net.modelData)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.small
                    spacing: Tokens.spacing.medium

                    Icon {
                        name: Icons.getNetworkIcon(net.modelData.strength, page._isSecure(net.modelData))
                        color: Colours.palette.m3onSurfaceVariant
                        size: Tokens.icon.medium
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            text: net.modelData.ssid
                            font: Tokens.font.body.large
                            elide: Text.ElideRight
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: net.connecting ? qsTr("Conectando…")
                                : [net.saved ? qsTr("Salva") : "",
                                   page._isSecure(net.modelData) ? qsTr("Protegida") : qsTr("Aberta")]
                                  .filter(s => s !== "").join("  ·  ")
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.medium
                            elide: Text.ElideRight
                        }
                    }
                    LoadingIndicator {
                        visible: net.connecting
                        implicitSize: Tokens.icon.medium
                    }
                    IconButton {
                        visible: net.saved && !net.connecting
                        type: IconButton.Text
                        icon: "close"
                        onClicked: page._forget(net.modelData.ssid)
                    }
                }
            }
        }

        // Scanning found nothing yet.
        ConnectedRect {
            Layout.fillWidth: true
            last: true
            visible: Settings.network.wifiPowered && page._others.length === 0
            implicitHeight: Tokens.px(64)
            StyledText {
                anchors.centerIn: parent
                text: Settings.network.scanning ? qsTr("Procurando redes…") : qsTr("Nenhuma outra rede encontrada")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
            }
        }
    }
}
