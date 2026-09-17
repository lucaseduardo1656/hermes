import QtQuick
import QtQuick.Layouts
import Elise

// Page: About — mirrors Caelestia's modules/nexus/pages/AboutPage.qml: a hero
// ConnectedRect (logo + name + version), then grouped InfoRows under section
// headers. Flickable root (sized by the settings page Loader) so it scrolls.
//
// Bound to `Settings.sys` (SystemInfoController) over D-Bus.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    function _formatGB(bytes) {
        if (!bytes) return "—"
        return (bytes / 1073741824).toFixed(1) + " GB"
    }
    function _formatUptime(s) {
        if (!s) return "—"
        const d = Math.floor(s / 86400)
        const h = Math.floor((s % 86400) / 3600)
        const m = Math.floor((s % 3600) / 60)
        if (d > 0) return d + "d " + h + "h"
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }

    readonly property var _system: [
        { label: "Hostname",      value: Settings.sys.hostname || "—" },
        { label: "Dispositivo",   value: "Raspberry Pi 5" },
        { label: "Distribuição",  value: Settings.sys.osVersion || "—" },
        { label: "Kernel",        value: Settings.sys.kernelVersion || "—" },
        { label: "Armazenamento", value: _formatGB(Settings.sys.storageUsedBytes)
                                          + " / " + _formatGB(Settings.sys.storageTotalBytes) },
        { label: "Tempo ligado",  value: _formatUptime(Settings.sys.uptimeSeconds) }
    ]
    readonly property var _software: [
        { label: "Elise",               value: Settings.sys.appVersion || "—" },
        { label: "Serviço do sistema",  value: Settings.sys.online ? "Em execução" : "Sem resposta" },
        { label: "Serviço de música",   value: Player.daemonReady ? "Em execução" : "Sem resposta" }
    ]
    function _confirm(title, label, action) {
        ActionSheet.show({ title: title,
                           items: [{ label: label, destructive: true, onSelected: action }] })
    }

    // Section header (Caelestia nexus SectionHeader style).

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Hero ──────────────────────────────────────────────────────────
        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: hero.implicitHeight + Tokens.padding.extraLarge * 2

            ColumnLayout {
                id: hero
                anchors.centerIn: parent
                width: parent.width - Tokens.padding.largeIncreased * 2
                spacing: Tokens.spacing.small

                // The project mark: thinking-orbs' "composing" state, drawn
                // natively by core/orbs. Monochrome on purpose — that is the
                // look; ThinkingOrb.color can tint it if that ever changes.
                ThinkingOrb {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Tokens.px(96)
                    Layout.preferredHeight: Tokens.px(96)
                    state: ThinkingOrb.Composing
                    dark: System.darkTheme
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Tokens.spacing.small
                    text: "Elise"
                    font: Qt.font({ family:    Tokens.font.title.large.family,
                                    pixelSize: Tokens.font.title.large.pixelSize * 1.8,
                                    weight:    Tokens.fontWeight.title })
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "v" + (Settings.sys.appVersion || "0.1")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                }
            }
        }

        // ── Sistema ───────────────────────────────────────────────────────
        SectionHeader { first: true; text: "Sistema" }
        Repeater {
            model: root._system
            delegate: InfoRow {
                required property var modelData
                required property int index
                first: index === 0
                last: index === root._system.length - 1
                label: modelData.label
                value: modelData.value
            }
        }

        // ── Software ──────────────────────────────────────────────────────
        SectionHeader { text: "Software" }
        Repeater {
            model: root._software
            delegate: InfoRow {
                required property var modelData
                required property int index
                first: index === 0
                last: index === root._software.length - 1
                label: modelData.label
                value: modelData.value
            }
        }

        // ── Energia ───────────────────────────────────────────────────────
        SectionHeader { text: "Energia" }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            spacing: Tokens.spacing.medium
            TextButton {
                text: "Reiniciar"
                type: TextButton.Tonal
                onClicked: root._confirm(qsTr("Reiniciar o sistema?"), qsTr("Reiniciar"),
                                         function() { Settings.sys.reboot() })
            }
            TextButton {
                text: "Desligar"
                type: TextButton.Filled
                activeColour: Colours.palette.m3error
                inactiveColour: Colours.palette.m3error
                inactiveOnColour: Colours.palette.m3onError
                onClicked: root._confirm(qsTr("Desligar o sistema?"), qsTr("Desligar"),
                                         function() { Settings.sys.powerOff() })
            }
            Item { Layout.fillWidth: true }
        }
    }
}
