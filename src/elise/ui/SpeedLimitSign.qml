import QtQuick
import Elise

// The posted limit as a Brazil/EU road sign: white disc, red ring, number.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property int limit: 0

    // Sized to fit the ring, as a road sign is: three digits get less room.
    readonly property int _twoDigitPx: 26
    readonly property int _threeDigitPx: 22

    width: 60; height: 60; radius: 30
    color: Colours.map.signFace
    border.color: Colours.map.signRing; border.width: 6

    Behavior on opacity { NumberAnimation { duration: 200 } }

    Text {
        anchors.centerIn: parent
        text: root.limit
        color: Colours.map.signText
        font.pixelSize: root.limit >= 100 ? root._threeDigitPx : root._twoDigitPx
        font.weight: Font.Black
    }
}
