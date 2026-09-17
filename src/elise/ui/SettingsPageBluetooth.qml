pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Dispositivos (Bluetooth).
//
// The hero is the device that is connected — and, when it streams audio, what
// it is playing, with its transport. Saved devices connect or disconnect on a
// tap and carry Forget on the row. Pairing is a primary button that opens the
// scanning sub-view; the SettingsMenu header drives its title and back arrow
// through navTitle / canGoBack / goBack.
Item {
    id: root
    clip: true

    property string view: "main"      // "main" | "pair"
    property string navTitle:  view === "pair" ? qsTr("Parear novo dispositivo") : ""
    property bool   canGoBack: view === "pair"
    function goBack() { Settings.bluetooth.stopScan(); view = "main" }

    function _saved() {
        const out = []
        const ds = Settings.bluetooth.devices
        for (let i = 0; i < ds.length; ++i) if (ds[i].paired) out.push(ds[i])
        return out
    }
    function _available() {
        const out = []
        const ds = Settings.bluetooth.devices
        for (let i = 0; i < ds.length; ++i) if (!ds[i].paired) out.push(ds[i])
        return out
    }
    readonly property var _connectedDevice: {
        const ds = Settings.bluetooth.devices
        for (let i = 0; i < ds.length; ++i) if (ds[i].connected) return ds[i]
        return null
    }
    function _forget(d) {
        ActionSheet.show({
            title: qsTr("Esquecer “%1”?").arg(d.alias || d.address),
            items: [{ label: qsTr("Esquecer dispositivo"), destructive: true,
                      onSelected: function() { Settings.bluetooth.forget(d.address) } }]
        })
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.view === "main" ? _mainView : _pairView
    }

    // A device row: glyph, name, state; the whole row is the primary action.
    component DeviceRow: ConnectedRect {
        id: row
        property var device
        property string stateText
        property bool busy: false
        property bool highlighted: false
        property bool forgettable: false
        signal tapped()

        Layout.fillWidth: true
        implicitHeight: Tokens.px(64)
        opacity: busy ? 0.6 : 1

        StateLayer { disabled: row.busy; onTapped: row.tapped() }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.largeIncreased
            anchors.rightMargin: Tokens.padding.small
            spacing: Tokens.spacing.medium

            Icon {
                name: Icons.getBluetoothIcon(row.device ? (row.device.icon ?? "") : "")
                color: row.highlighted ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                size: Tokens.icon.medium
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    text: row.device ? (row.device.alias || row.device.address || qsTr("Dispositivo desconhecido")) : ""
                    font: Tokens.font.body.large
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: row.stateText
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.medium
                    elide: Text.ElideRight
                }
            }
            LoadingIndicator { visible: row.busy; implicitSize: Tokens.icon.medium }
            IconButton {
                visible: row.forgettable && !row.busy
                type: IconButton.Text
                icon: "close"
                onClicked: root._forget(row.device)
            }
        }
    }

    // ── Main view ───────────────────────────────────────────────────────────
    Component {
        id: _mainView
        VerticalFadeFlickable {
            clip: true
            contentWidth: width
            contentHeight: _mainCol.implicitHeight + topMargin + bottomMargin
            topMargin: Tokens.padding.large
            bottomMargin: Tokens.padding.extraLarge

            ColumnLayout {
                id: _mainCol
                anchors { left: parent.left; right: parent.right; top: parent.top
                          leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
                spacing: Tokens.spacing.extraSmall / 2

                PageHero {
                    readonly property var dev: root._connectedDevice
                    icon: !Settings.bluetooth.powered ? "bluetooth-off"
                        : dev ? Icons.getBluetoothIcon(dev.icon ?? "") : "bluetooth"
                    active: dev !== null
                    title: !Settings.bluetooth.powered ? qsTr("Bluetooth desligado")
                         : dev ? (dev.alias || dev.address)
                         : qsTr("Nenhum dispositivo conectado")
                    subtitle: !Settings.bluetooth.powered ? qsTr("Ligue para conectar o celular ou fones.")
                            : Settings.bluetooth.lastError !== "" ? Settings.bluetooth.lastError
                            : Settings.bluetooth.sourceActive && Settings.bluetooth.sourceTitle !== ""
                              ? qsTr("Tocando: %1").arg(Settings.bluetooth.sourceTitle
                                    + (Settings.bluetooth.sourceArtist !== "" ? " — " + Settings.bluetooth.sourceArtist : ""))
                            : dev ? qsTr("Conectado")
                            : qsTr("Toque em um dispositivo salvo ou pareie um novo.")

                    TextButton {
                        visible: root._connectedDevice !== null
                        type: TextButton.Tonal
                        text: qsTr("Desconectar")
                        onClicked: Settings.bluetooth.disconnectDevice(root._connectedDevice.address)
                    }

                    // Transport for a phone streaming over Bluetooth.
                    below: RowLayout {
                        visible: Settings.bluetooth.sourceActive
                        spacing: Tokens.spacing.small
                        IconButton { type: IconButton.Text; icon: "skip-back"; onClicked: Settings.bluetooth.sourcePrevious() }
                        IconButton {
                            type: IconButton.Filled
                            icon: Settings.bluetooth.sourceStatus === "playing" ? "pause" : "play"
                            onClicked: Settings.bluetooth.sourcePlayPause()
                        }
                        IconButton { type: IconButton.Text; icon: "skip-forward"; onClicked: Settings.bluetooth.sourceNext() }
                    }
                }

                SectionHeader { text: qsTr("Bluetooth") }
                ToggleRow {
                    first: true
                    label: qsTr("Bluetooth")
                    checked: Settings.bluetooth.powered
                    onToggled: (checked) => Settings.bluetooth.setPowered(checked)
                }
                ToggleRow {
                    last: true
                    label: qsTr("Visível para outros")
                    description: qsTr("Deixa o celular encontrar o carro para parear")
                    enabled: Settings.bluetooth.powered
                    opacity: Settings.bluetooth.powered ? 1 : 0.5
                    checked: Settings.bluetooth.discoverable
                    onToggled: (checked) => Settings.bluetooth.setDiscoverable(checked)
                }

                SectionHeader {
                    text: qsTr("Dispositivos salvos")
                    visible: Settings.bluetooth.powered
                }
                Repeater {
                    model: Settings.bluetooth.powered ? root._saved() : []
                    delegate: DeviceRow {
                        required property var modelData
                        required property int index
                        device: modelData
                        first: index === 0
                        last: index === root._saved().length - 1
                        busy: modelData.address === Settings.bluetooth.connectingAddr
                        highlighted: modelData.connected === true
                        forgettable: true
                        stateText: busy ? qsTr("Conectando…")
                                 : modelData.connected ? qsTr("Conectado · toque para desconectar")
                                 : qsTr("Toque para conectar")
                        onTapped: modelData.connected ? Settings.bluetooth.disconnectDevice(modelData.address)
                                                      : Settings.bluetooth.connectDevice(modelData.address)
                    }
                }
                ConnectedRect {
                    Layout.fillWidth: true
                    first: true; last: true
                    visible: Settings.bluetooth.powered && root._saved().length === 0
                    implicitHeight: Tokens.px(64)
                    StyledText {
                        anchors.centerIn: parent
                        text: qsTr("Nenhum dispositivo salvo ainda")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                    }
                }

                IconTextButton {
                    Layout.topMargin: Tokens.spacing.large
                    visible: Settings.bluetooth.powered
                    type: IconTextButton.Filled
                    icon: "plus"
                    text: qsTr("Parear novo dispositivo")
                    onClicked: { Settings.bluetooth.startScan(); root.view = "pair" }
                }
            }
        }
    }

    // ── Pair view (scan sub-page) ───────────────────────────────────────────
    Component {
        id: _pairView
        VerticalFadeFlickable {
            clip: true
            contentWidth: width
            contentHeight: _pairCol.implicitHeight + topMargin + bottomMargin
            topMargin: Tokens.padding.large
            bottomMargin: Tokens.padding.extraLarge

            ColumnLayout {
                id: _pairCol
                anchors { left: parent.left; right: parent.right; top: parent.top
                          leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
                spacing: Tokens.spacing.extraSmall / 2

                PageHero {
                    icon: "bluetooth-searching"
                    active: Settings.bluetooth.discovering
                    title: Settings.bluetooth.discovering ? qsTr("Procurando dispositivos…") : qsTr("Busca parada")
                    subtitle: qsTr("No celular, abra o Bluetooth e deixe-o visível. Toque no aparelho abaixo para parear.")
                    LoadingIndicator { visible: Settings.bluetooth.discovering; implicitSize: Tokens.icon.large }
                    TextButton {
                        visible: !Settings.bluetooth.discovering
                        type: TextButton.Tonal
                        text: qsTr("Procurar de novo")
                        onClicked: Settings.bluetooth.startScan()
                    }
                }

                SectionHeader { text: qsTr("Disponíveis") }
                Repeater {
                    model: root._available()
                    delegate: DeviceRow {
                        required property var modelData
                        required property int index
                        device: modelData
                        first: index === 0
                        last: index === root._available().length - 1
                        busy: modelData.address === Settings.bluetooth.connectingAddr
                        stateText: busy ? qsTr("Pareando…") : (modelData.address ?? "")
                        onTapped: Settings.bluetooth.pair(modelData.address)
                    }
                }
                ConnectedRect {
                    Layout.fillWidth: true
                    first: true; last: true
                    visible: root._available().length === 0
                    implicitHeight: Tokens.px(64)
                    StyledText {
                        anchors.centerIn: parent
                        text: Settings.bluetooth.discovering ? qsTr("Nada encontrado ainda…") : qsTr("Nenhum dispositivo encontrado")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                    }
                }
            }
        }
    }
}
