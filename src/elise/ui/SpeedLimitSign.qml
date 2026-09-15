import QtQuick
import Elise

// The posted limit as a Brazil/EU road sign: white disc, red ring, number.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property int limit: 0

    width: 60; height: 60; radius: 30
    color: "white"
    border.color: "#D32F2F"; border.width: 6

    Behavior on opacity { NumberAnimation { duration: 200 } }

    Text {
        anchors.centerIn: parent
        text: root.limit
        color: "#111111"
        font.pixelSize: root.limit >= 100 ? 22 : 26
        font.weight: Font.Black
    }
}
