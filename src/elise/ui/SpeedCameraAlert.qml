import QtQuick
import Elise

// Distance to the next speed camera, and its limit when known.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property bool active: false
    property real distance: 0
    property int limit: 0

    width: _camRow.width + 28; height: 48; radius: 24
    color: "#222"
    border.color: "#FFC107"; border.width: 2
    opacity: 0.96

    // Pulse to draw the eye
    SequentialAnimation on border.width {
        running: root.active
        loops: Animation.Infinite
        NumberAnimation { from: 2; to: 3.5; duration: 600 }
        NumberAnimation { from: 3.5; to: 2; duration: 600 }
    }

    Row {
        id: _camRow
        anchors.centerIn: parent; spacing: 8
        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 22; color: "#FFC107"
            source: "qrc:/icons/speed-camera.svg"
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                var d = root.distance
                var s = d >= 1000 ? (d/1000).toFixed(1) + " km" : Math.round(d/10)*10 + " m"
                return root.limit > 0
                         ? s + " · " + root.limit
                         : s
            }
            color: "white"; font.pixelSize: 17; font.weight: Font.Bold
        }
    }
}
