import QtQuick
import Elise

// A known speed camera on the map.
Rectangle {
    width: 30; height: 30; radius: 15
    color: Colours.map.cameraFace
    border.color: Colours.map.cameraAccent; border.width: 3
    SvgIcon {
        anchors.centerIn: parent
        size: 16; color: Colours.map.cameraAccent
        source: "qrc:/icons/speed-camera.svg"
    }
}
