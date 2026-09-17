import QtQuick
import Elise

// One glyph from the icon set, tinted and sized.
//
//   Icon { name: "wifi"; color: Colours.palette.m3primary; size: Tokens.icon.small }
//
// `name` is a semantic name from tools/icons/build_icons.py ("close",
// "wifi-low", "weather-rain"). IconProvider rasterises it at `size` in
// `color`, so the stroke stays crisp and no shader pass runs per icon.
Item {
    id: root

    property string name
    property color  color: Colours.palette.m3onSurface
    property real   size:  Tokens.icon.medium

    implicitWidth:  size
    implicitHeight: size

    Image {
        anchors.centerIn: parent
        width:  root.size
        height: root.size
        sourceSize: Qt.size(Math.max(1, Math.round(root.size)), Math.max(1, Math.round(root.size)))
        source: root.name === "" ? ""
              : "image://icon/" + root.name + "?color=" + encodeURIComponent(root.color.toString())
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
