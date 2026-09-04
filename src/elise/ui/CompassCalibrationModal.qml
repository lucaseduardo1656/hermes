pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Layouts
import Elise

// Calibration dial. A percentage alone never told the user *where* the sweep
// was still missing, and a "covered/needed" count could read 12/9, which looks
// like an error. This draws the circle itself: each of the twelve wedges fills
// as it is covered, the needle shows where the sensor points right now, and
// the cardinal marks give the turn a frame of reference.
Modal {
    id: root
    cardWidth: 360

    // Reparent to the window so the overlay actually covers the screen.
    // Declared inside a page it would otherwise be laid out as an ordinary
    // item — a Layout ignores anchors.fill, and a Flickable scrolls its
    // children away — so the dimmer and the card were being sized and
    // positioned as page content instead of floating above it.
    parent: root.Window.contentItem
    // Reparenting alone was not enough: the settings surface is created after
    // this and so paints over it. An explicit z puts the overlay above whatever
    // else is already attached to the window content item.
    z: 10000

    readonly property int _mask:   Compass.calibrationSectorMask
    readonly property int _count:  Compass.calibrationSectorCount
    readonly property int _seen:   Compass.calibrationSectors
    readonly property int _needed: Compass.calibrationSectorsNeeded
    readonly property int _pct:    Math.min(100, Math.round(root._seen / root._needed * 100))

    ColumnLayout {
        width: parent.width
        spacing: Tokens.spacing.large

        StyledText {
            Layout.fillWidth: true
            text: "Calibrar bússola"
            font: Tokens.font.title.medium
            horizontalAlignment: Text.AlignHCenter
        }

        StyledText {
            Layout.fillWidth: true
            text: Compass.calibrationUsable()
                    ? "Cobertura suficiente. Pode concluir."
                    : "Gire lentamente uma volta completa."
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        Item {
            id: _dial
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 228; implicitHeight: 228
            readonly property real cx: width / 2
            readonly property real cy: height / 2
            readonly property real rOuter: 104
            readonly property real rInner: 74

            // A ring of twelve segments rather than filled pie wedges: the
            // wedges met at the centre and read as a colour blob, which said
            // nothing about direction. A ring reads as a dial, and the gap
            // between segments makes each one countable at a glance.
            Repeater {
                model: root._count
                Item {
                    id: _seg
                    required property int index
                    anchors.fill: parent
                    readonly property bool lit: (root._mask & (1 << _seg.index)) !== 0

                    Rectangle {
                        width: 16
                        height: _dial.rOuter - _dial.rInner
                        radius: Tokens.rounding.extraSmall
                        antialiasing: true
                        color: _seg.lit ? Colours.palette.m3primary
                                        : Colours.palette.m3surfaceContainerHighest
                        Behavior on color { CAnim {} }
                        // Placed on the ring by angle: sector 0 at the top,
                        // advancing clockwise so it matches the cardinals.
                        x: _dial.cx - width / 2
                           + Math.sin((_seg.index + 0.5) * 30 * Math.PI / 180)
                             * ((_dial.rOuter + _dial.rInner) / 2)
                        y: _dial.cy - height / 2
                           - Math.cos((_seg.index + 0.5) * 30 * Math.PI / 180)
                             * ((_dial.rOuter + _dial.rInner) / 2)
                        rotation: (_seg.index + 0.5) * 30
                    }
                }
            }

            // North Up: the dial and its cardinals stay put and the needle
            // moves, which is the convention a fixed N/L/S/O ring implies.
            // Rotating the needle *and* pinning the labels mixes that with the
            // Bow Up convention, where the ring turns under a fixed marker —
            // the two cannot both be true, and the result reads as a needle
            // pointing nowhere in particular.
            //
            // It follows calibrationBearing, not heading: the sectors are binned
            // in that frame, so needle and segments now agree by construction.
            Rectangle {
                width: 3; height: _dial.rInner - 10
                radius: 1.5
                antialiasing: true
                color: Colours.palette.m3error
                x: _dial.cx - width / 2
                y: _dial.cy - height
                transformOrigin: Item.Bottom
                rotation: Compass.calibrationBearing
                Behavior on rotation {
                    RotationAnimation { duration: 120; direction: RotationAnimation.Shortest }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 2
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root._pct + "%"
                    font: Tokens.font.title.large
                }
                // The live bearing, so a needle that does not move can be told
                // apart from a value that is not updating.
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(Compass.calibrationBearing) + "°"
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                }
            }

            Repeater {
                model: [{ t: "N", a: 0 }, { t: "L", a: 90 },
                        { t: "S", a: 180 }, { t: "O", a: 270 }]
                StyledText {
                    required property var modelData
                    text: modelData.t
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                    x: _dial.cx - width / 2
                       + Math.sin(modelData.a * Math.PI / 180) * (_dial.rOuter + 12)
                    y: _dial.cy - height / 2
                       - Math.cos(modelData.a * Math.PI / 180) * (_dial.rOuter + 12)
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: root._seen + " de " + root._count + " setores"
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            horizontalAlignment: Text.AlignHCenter
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium
            TextButton {
                Layout.fillWidth: true
                text: "Cancelar"
                onClicked: { Compass.clearCalibration(); root.open = false }
            }
            TextButton {
                Layout.fillWidth: true
                text: "Concluir"
                type: TextButton.Filled
                enabled: Compass.calibrationUsable()
                onClicked: { Compass.finishCalibration(); root.open = false }
            }
        }

        // Absolute alignment, separate from the sweep. Calibration removes the
        // car's own magnetic field; this says which way the module is facing.
        // Without it the heading is correct but rotated by however the module
        // happens to sit.
        StyledText {
            Layout.fillWidth: true
            visible: Compass.calibrated
            text: "Aponte o módulo para o norte e toque abaixo"
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
        RowLayout {
            Layout.fillWidth: true
            visible: Compass.calibrated
            TextButton {
                Layout.fillWidth: true
                text: "Definir norte"
                onClicked: Compass.setNorthReference(0)
            }
        }
    }
}
