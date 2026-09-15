import QtQuick
import Elise

// A known speed camera on the map.
Rectangle {
    width: 30; height: 30; radius: 15
    color: "#222"
    border.color: "#FFC107"; border.width: 3
    SvgIcon {
        anchors.centerIn: parent
        size: 16; color: "#FFC107"
        source: "qrc:/icons/speed-camera.svg"
    }
}
