import QtQuick
import Elise

// Current speed, bottom-left of the map; red once over the posted limit.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property real speedKph: 0
    property bool overLimit: false

    // The speed readout is sized against the 64 px disc, not the type scale.
    readonly property int _valuePx: 22

    width: 64; height: 64; radius: 32
    color: root.overLimit ? Colours.palette.m3error : Colours.palette.m3surfaceContainerHigh
    opacity: 0.92
    border.color: root.overLimit ? Qt.alpha(Colours.palette.m3onError, 0.35) : Colours.palette.m3outlineVariant
    border.width: 1

    Behavior on color { ColorAnimation { duration: 250 } }
    Behavior on anchors.bottomMargin {
        NumberAnimation { duration: 250; easing.type: Easing.InOutCubic }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
        text: Math.round(root.speedKph)
        color: root.overLimit ? Colours.palette.m3onError : Colours.palette.m3onSurface
        font.pixelSize: root._valuePx; font.weight: Font.Bold
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 9 }
        text: "km/h"
        color: root.overLimit ? Qt.alpha(Colours.palette.m3onError, 0.88) : Colours.palette.m3onSurfaceVariant
        font.pixelSize: Tokens.fontSize.caption
    }
}
