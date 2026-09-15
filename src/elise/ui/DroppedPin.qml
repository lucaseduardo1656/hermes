import QtQuick
import Elise

// Pin marking a place dropped by tapping the map.
Item {
    width: 32; height: 40
    Rectangle {       // tip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top; anchors.topMargin: 20
        width: 12; height: 12; rotation: 45
        color: "#D32F2F"; border.color: "white"; border.width: 2; z: -1
    }
    Rectangle {       // head
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: 30; height: 30; radius: 15
        color: "#D32F2F"; border.color: "white"; border.width: 2
        Rectangle { anchors.centerIn: parent; width: 10; height: 10
                    radius: 5; color: "white" }
    }
}
