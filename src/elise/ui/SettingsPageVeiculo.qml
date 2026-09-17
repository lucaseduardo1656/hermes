pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Veículo.
//
// The compass is the one vehicle sensor wired in today (the BN-880's
// magnetometer): its state and calibration live here. Lighting, locks and
// driver-assist switches used to be listed too, but there is no vehicle bus
// connection behind them, so they only moved on screen — they are gone until
// that integration exists.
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

        // A car is a lump of steel with its own permanent field, so the sensor
        // reads a fixed offset that averaging cannot remove — until it is
        // calibrated against a full turn, Compass.valid stays false and the map
        // falls back to GPS course.
        PageHero {
            icon: "compass"
            active: Compass.valid
            title: !Compass.available ? qsTr("Bússola não detectada")
                 : Compass.calibrated ? qsTr("Bússola calibrada")
                 : qsTr("Bússola sem calibração")
            subtitle: !Compass.available
                      ? qsTr("O sensor QMC5883L não respondeu no I2C. O mapa usa o rumo do GPS em movimento.")
                      : Compass.valid ? qsTr("Rumo atual: %1°").arg(Math.round(Compass.heading))
                      : qsTr("Calibre com o carro parado em área aberta, dando uma volta completa.")

            Numeral {
                visible: Compass.valid
                major: Math.round(Compass.heading)
                unit: "°"
            }
            IconTextButton {
                visible: Compass.available
                type: Compass.calibrated ? IconTextButton.Tonal : IconTextButton.Filled
                icon: "compass"
                text: Compass.calibrated ? qsTr("Recalibrar") : qsTr("Calibrar")
                onClicked: {
                    Compass.startCalibration()
                    _calibModal.open = true
                }
            }
        }

        SectionHeader { text: qsTr("Integração com o carro") }
        ConnectedRect {
            Layout.fillWidth: true
            first: true; last: true
            implicitHeight: _note.implicitHeight + Tokens.padding.large * 2
            StyledText {
                id: _note
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.largeIncreased }
                text: qsTr("Faróis, travas e assistências aparecem aqui quando a conexão com o barramento do veículo existir.")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
                wrapMode: Text.WordWrap
            }
        }
    }

    CompassCalibrationModal {
        id: _calibModal
        onDismissed: if (Compass.calibrating) Compass.clearCalibration()
    }
}
