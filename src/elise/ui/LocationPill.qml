import QtQuick
import Elise

// Street and area of the current fix, bottom-centre of the map.
// Extracted from CarMap so it can be restyled on its own. Takes its data as
// properties rather than reading GPS/RoadInfo, so it renders without a fix.
Rectangle {
    id: root
    property string street: ""
    property string area: ""

    width: _locCol.width + Tokens.spacing.large * 2
    height: _locCol.height + Tokens.spacing.small * 2
    radius: Tokens.rounding.medium
    color: Colours.palette.m3surfaceContainerHigh
    opacity: 0.94
    border.color: Colours.palette.m3outlineVariant; border.width: 1

    Column {
        id: _locCol
        anchors.centerIn: parent
        spacing: 1
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.street
            color: Colours.palette.m3onSurface
            font.pixelSize: Tokens.fontSize.medium; font.weight: Font.Bold
            elide: Text.ElideRight
            width: Math.min(implicitWidth, 360)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.area !== ""
            text: root.area
            color: Colours.palette.m3onSurfaceVariant; font.pixelSize: Tokens.fontSize.small
            elide: Text.ElideRight
            width: Math.min(implicitWidth, 360)
        }
    }
}
