import QtQuick
import Elise

// One POI on the map: a full marker with its category glyph, or a small dot
// for the minor places the declutter pass keeps.
Rectangle {
    id: root
    property string category
    property bool isDot: false
    property bool selected: false
    signal tapped()

    width: root.isDot ? 12 : (root.selected ? 36 : 28)
    height: width
    radius: width / 2
    color: Poi.color(root.category)
    border.color: Colours.map.markerOutline
    border.width: root.isDot ? 1.5 : (root.selected ? 3 : 2)
    Behavior on width { NumberAnimation { duration: 120 } }

    // Only full markers carry a glyph; dots never request one. The size steps
    // with selection instead of following the width animation, so the icon is
    // rasterised twice at most rather than on every animation frame.
    Icon {
        anchors.centerIn: parent
        visible: !root.isDot
        name: root.isDot ? "" : Poi.icon(root.category)
        color: Colours.map.markerOutline
        size: root.selected ? 20 : 16
    }
    MouseArea {
        anchors.fill: parent
        onClicked: root.tapped()
    }
}
