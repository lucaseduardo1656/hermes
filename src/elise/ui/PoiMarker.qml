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

    Image {
        anchors.centerIn: parent
        width: parent.width * 0.58; height: width
        // Empty source for dots so no icon is decoded for a
        // marker that never shows one.
        source: root.isDot
                  ? "" : Poi.icon(root.category)
        visible: !root.isDot
        sourceSize.width: 32; sourceSize.height: 32
        fillMode: Image.PreserveAspectFit; smooth: true
    }
    MouseArea {
        anchors.fill: parent
        onClicked: root.tapped()
    }
}
