import QtQuick
import Elise

// Pin marking the active route's destination.
Item {
    width: 36; height: 44

    Rectangle {       // shadow under tip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: -2
        width: 14; height: 5
        radius: height / 2
        color: Colours.map.markerShadow
    }
    Rectangle {       // tip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top; anchors.topMargin: 24
        width: 14; height: 14
        rotation: 45
        color: Colours.palette.m3primary
        border.color: Colours.map.markerOutline
        border.width: 3
        z: -1
    }
    Rectangle {       // head
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: 36; height: 36
        radius: 18
        color: Colours.palette.m3primary
        border.color: Colours.map.markerOutline
        border.width: 3
        Rectangle {
            anchors.centerIn: parent
            width: 12; height: 12
            radius: 6
            color: Colours.map.markerOutline
        }
    }
}
