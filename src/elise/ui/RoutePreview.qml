import QtQuick
import Elise

// After a destination is picked and before the trip starts: duration as the
// hero numeral, distance and arrival time, and Start / cancel.
Item {
    id: root

    property var map: null
    property GlassBackdrop backdrop: null

    readonly property real _durMin: map ? map.routeDurationS / 60 : 0
    readonly property string _eta: {
        const d = new Date(Date.now() + (map ? map.routeDurationS : 0) * 1000)
        return Qt.formatTime(d, "HH:mm")
    }
    readonly property string _distStr: {
        if (!map) return ""
        const m = map.routeDistanceM
        return Settings.appearance.units === "imperial"
            ? (m / 1609.344).toFixed(1) + " mi" : (m / 1000).toFixed(1) + " km"
    }

    implicitHeight: _col.implicitHeight + Tokens.padding.large * 2

    Glass {
        anchors.fill: parent
        backdrop: root.backdrop
        radius: Tokens.rounding.extraLarge
    }

    Column {
        id: _col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.medium

        Row {
            spacing: Tokens.spacing.medium
            Numeral {
                major: Math.round(root._durMin)
                unit: "min"
            }
            StyledText {
                anchors.bottom: parent.bottom
                bottomPadding: Tokens.spacing.extraSmall
                text: root._distStr + "  ·  " + qsTr("chegada") + " " + root._eta
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.small
            }
        }

        Row {
            width: parent.width
            spacing: Tokens.spacing.small

            IconTextButton {
                width: parent.width - _cancelBtn.width - parent.spacing
                height: Tokens.control.medium + Tokens.spacing.extraSmall
                type: IconTextButton.Filled
                icon: "navigation"
                text: qsTr("Iniciar")
                onClicked: if (root.map) root.map.startNavigation()
            }
            IconButton {
                id: _cancelBtn
                height: Tokens.control.medium + Tokens.spacing.extraSmall
                width: height
                isRound: true
                type: IconButton.Tonal
                icon: "close"
                onClicked: if (root.map) root.map.clearDestination()
            }
        }
    }
}
