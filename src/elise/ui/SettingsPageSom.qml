pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Áudio.
//
// Only what this unit can actually do: the car speakers' volume and mute
// (PipeWire via wpctl) and the equaliser the player applies (mpv audio filter).
// The input slider and per-app volumes that used to sit here had no backend —
// there is no capture device, and one sink — so they are gone rather than
// pretending.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Volume ──────────────────────────────────────────────────────────
        PageHero {
            icon: Icons.getVolumeIcon(Settings.audio.volume, Settings.audio.muted)
            active: !Settings.audio.muted
            title: qsTr("Alto-falantes do veículo")
            subtitle: Settings.audio.muted ? qsTr("Sem som") : qsTr("Saída de áudio")

            Numeral {
                major: Settings.audio.muted ? "—" : Settings.audio.volume
                unit: Settings.audio.muted ? "" : "%"
                color: Settings.audio.muted ? Colours.palette.m3outline : Colours.palette.m3onSurface
            }

            below: RowLayout {
                spacing: Tokens.spacing.medium
                IconButton {
                    type: Settings.audio.muted ? IconButton.Filled : IconButton.Tonal
                    icon: Settings.audio.muted ? "volume-off" : "volume"
                    onClicked: Settings.audio.setMuted(!Settings.audio.muted)
                }
                StyledSlider {
                    Layout.fillWidth: true
                    implicitHeight: Tokens.px(10)
                    radius: Tokens.rounding.full
                    bgColour: Colours.palette.m3surfaceContainerHighest
                    enabled: !Settings.audio.muted
                    value: Settings.audio.volume / 100
                    onInteraction: v => Settings.audio.setVolume(Math.round(v * 100))
                }
            }
        }

        // ── Equaliser ───────────────────────────────────────────────────────
        SectionHeader { text: qsTr("Equalizador") }
        ConnectedRect {
            Layout.fillWidth: true
            first: true; last: true
            implicitHeight: _eqCol.implicitHeight + Tokens.padding.large * 2

            ColumnLayout {
                id: _eqCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.largeIncreased }
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Aplica-se às músicas tocadas pelo Elise.")
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.medium
                    wrapMode: Text.WordWrap
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small
                    Repeater {
                        model: Settings.audio.eqOptions
                        delegate: Rectangle {
                            id: _chip
                            required property var modelData
                            readonly property bool current: Settings.audio.eqPreset === modelData.key
                                || (Settings.audio.eqPreset === "" && modelData.key === "flat")
                            width: _chipText.implicitWidth + Tokens.padding.extraLarge * 2
                            height: Tokens.control.medium
                            radius: height / 2
                            color: current ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerLowest
                            border.color: current ? "transparent" : Colours.palette.m3outlineVariant
                            border.width: Tokens.border.hairline
                            StyledText {
                                id: _chipText
                                anchors.centerIn: parent
                                text: _chip.modelData.label
                                color: _chip.current ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                font: Tokens.font.body.medium
                            }
                            StateLayer {
                                radius: parent.radius
                                onTapped: Settings.audio.setEqPreset(_chip.modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
