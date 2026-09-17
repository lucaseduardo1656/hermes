pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Aparência — accent, text size, map style, units and clock, motion.
//
// Every choice is made on the page itself: swatches, segmented pills and
// style cards, so the current value and the alternatives are visible at once
// and a change is one tap. (The pickers used to open an action sheet per row,
// and two rows — font size, layout density — did nothing at all.)
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    readonly property var _mapStyleNotes: ({
        "map-elise": qsTr("Escuro com relevo"),
        "map-dark":  qsTr("Escuro, plano"),
        "map-light": qsTr("Claro, plano")
    })

    // A labelled card holding one control, for the choices that are not a
    // plain row.
    component ChoiceCard: ConnectedRect {
        id: card
        property string label
        property string description
        default property alias control: _slot.data
        Layout.fillWidth: true
        implicitHeight: _cardCol.implicitHeight + Tokens.padding.large * 2

        ColumnLayout {
            id: _cardCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                      leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.largeIncreased }
            spacing: Tokens.spacing.medium
            ColumnLayout {
                spacing: 0
                StyledText {
                    text: card.label
                    font: Tokens.font.body.medium
                }
                StyledText {
                    visible: card.description !== ""
                    Layout.fillWidth: true
                    text: card.description
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.medium
                    wrapMode: Text.WordWrap
                }
            }
            Item {
                id: _slot
                Layout.fillWidth: true
                implicitHeight: childrenRect.height
            }
        }
    }

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Aparência ───────────────────────────────────────────────────────
        // No theme or visual-language pickers: the product has one look, dark
        // (SystemController pins darkTheme).
        SectionHeader { first: true; text: qsTr("Aparência") }

        ChoiceCard {
            first: true
            label: qsTr("Cor de destaque")
            description: qsTr("Usada em ações principais, progresso e alertas de velocidade.")

            Flow {
                width: parent.width
                spacing: Tokens.spacing.medium
                Repeater {
                    model: System.accentOptions
                    delegate: Item {
                        id: _swatch
                        required property var modelData
                        readonly property bool current: System.accentKey === modelData.key
                        width: Tokens.control.medium; height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.color: Colours.palette.m3onSurface
                            border.width: _swatch.current ? 2 : 0
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - Tokens.px(10); height: width
                            radius: width / 2
                            color: _swatch.modelData.color
                        }
                        StateLayer {
                            radius: width / 2
                            onTapped: System.accentKey = _swatch.modelData.key
                        }
                    }
                }
            }
        }

        ChoiceCard {
            last: true
            label: qsTr("Tamanho do texto")
            SegmentedControl {
                width: parent.width
                options: [ { key: 0.9,  label: qsTr("Menor") },
                           { key: 1.0,  label: qsTr("Padrão") },
                           { key: 1.15, label: qsTr("Grande") },
                           { key: 1.3,  label: qsTr("Maior") } ]
                current: Settings.appearance.textScale
                onSelected: (key) => Settings.appearance.setTextScale(key)
            }
        }

        // ── Mapa ────────────────────────────────────────────────────────────
        SectionHeader { text: qsTr("Mapa") }
        ChoiceCard {
            first: true; last: true
            label: qsTr("Estilo do mapa")

            RowLayout {
                width: parent.width
                spacing: Tokens.spacing.small
                Repeater {
                    model: Settings.appearance.mapStyleOptions
                    delegate: Rectangle {
                        id: _style
                        required property var modelData
                        readonly property bool current: Settings.appearance.mapStyle === modelData.key
                        Layout.fillWidth: true
                        implicitHeight: _styleCol.implicitHeight + Tokens.padding.medium * 2
                        radius: Tokens.rounding.large
                        color: current ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerLowest
                        border.color: current ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                        border.width: current ? 2 : Tokens.border.hairline

                        Column {
                            id: _styleCol
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                      leftMargin: Tokens.padding.medium; rightMargin: Tokens.padding.medium }
                            spacing: 2
                            StyledText {
                                width: parent.width
                                text: _style.modelData.label.replace(/ \(.*\)$/, "")
                                font: Tokens.font.body.medium
                                elide: Text.ElideRight
                            }
                            StyledText {
                                width: parent.width
                                text: root._mapStyleNotes[_style.modelData.key] || ""
                                color: Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.label.medium
                                elide: Text.ElideRight
                            }
                        }
                        StateLayer {
                            radius: parent.radius
                            onTapped: Settings.appearance.setMapStyle(_style.modelData.key)
                        }
                    }
                }
            }
        }

        // ── Unidades e hora ─────────────────────────────────────────────────
        SectionHeader { text: qsTr("Unidades e hora") }
        ChoiceCard {
            first: true
            label: qsTr("Distância e velocidade")
            SegmentedControl {
                width: Math.min(parent.width, Tokens.px(320))
                options: [ { key: "metric",   label: qsTr("km, km/h") },
                           { key: "imperial", label: qsTr("mi, mph") } ]
                current: Settings.appearance.units
                onSelected: (key) => Settings.appearance.setUnits(key)
            }
        }
        ChoiceCard {
            last: true
            label: qsTr("Relógio")
            SegmentedControl {
                width: Math.min(parent.width, Tokens.px(320))
                options: [ { key: "24h", label: qsTr("24 horas") },
                           { key: "12h", label: qsTr("12 horas") } ]
                current: Settings.appearance.timeFormat
                onSelected: (key) => Settings.appearance.setTimeFormat(key)
            }
        }

        // ── Movimento ───────────────────────────────────────────────────────
        SectionHeader { text: qsTr("Movimento") }
        ToggleRow {
            first: true; last: true
            label: qsTr("Animações")
            description: qsTr("Desligar deixa a interface mais leve em telas lentas.")
            checked: Settings.appearance.animationsEnabled
            onToggled: (checked) => Settings.appearance.setAnimationsEnabled(checked)
        }
    }
}
