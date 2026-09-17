import QtQuick
import Elise

// One POI on the map, as the reference draws them: a light disc with a dark
// glyph and a soft ring, the accent disc when selected. Category shows in the
// glyph, not in a colour per category — a dozen saturated colours over the
// relief map was a large part of the clutter.
Item {
    id: root
    property string category
    property bool selected: false
    signal tapped()

    readonly property int _d: root.selected ? 40 : 32

    width: 48; height: 48   // touch target, larger than the disc

    Rectangle {
        anchors.centerIn: parent
        width: root._d + 8; height: width
        radius: width / 2
        color: Colours.map.poiRing
        Behavior on width { NumberAnimation { duration: 120 } }
    }
    Rectangle {
        anchors.centerIn: parent
        width: root._d; height: width
        radius: width / 2
        color: root.selected ? Colours.palette.m3primary : Colours.map.poiDisc
        Behavior on width { NumberAnimation { duration: 120 } }
    }
    Icon {
        anchors.centerIn: parent
        name: Poi.icon(root.category)
        color: root.selected ? Colours.palette.m3onPrimary : Colours.map.poiGlyph
        size: root.selected ? 22 : 18
    }
    MouseArea {
        anchors.fill: parent
        onClicked: root.tapped()
    }
}
