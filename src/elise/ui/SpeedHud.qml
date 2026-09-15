import QtQuick
import Elise

// Current speed, bottom-left of the map; red once over the posted limit.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property real speedKph: 0
    property bool overLimit: false

    width: 64; height: 64; radius: 32
    color: root.overLimit ? "#D32F2F" : Colours.palette.m3surfaceContainerHigh
    opacity: 0.92
    border.color: root.overLimit ? "#FF6B6B" : Colours.palette.m3outlineVariant
    border.width: 1

    Behavior on color { ColorAnimation { duration: 250 } }
    Behavior on anchors.bottomMargin {
        NumberAnimation { duration: 250; easing.type: Easing.InOutCubic }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
        text: Math.round(root.speedKph)
        color: root.overLimit ? "white" : Colours.palette.m3onSurface
        font.pixelSize: 22; font.weight: Font.Bold
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 9 }
        text: "km/h"
        color: root.overLimit ? "#FFE0E0" : Colours.palette.m3onSurfaceVariant
        font.pixelSize: 11
    }
}
