import QtQuick
import QtQuick.Layouts
import Elise

// Sidebar nav item: glyph, title and a quiet description. The active item is
// the reference's raised grey pill with the glyph in the accent; the others
// sit flat on the panel. first/last are kept for the menu's grouping.
Item {
    id: root

    property string icon
    property string label
    property string description: ""
    property bool   active: false
    property bool   first: false
    property bool   last:  false
    signal clicked()

    width:  parent ? parent.width : 0
    height: Tokens.px(56)

    StyledRect {
        id: bg
        anchors.fill: parent
        radius: Tokens.rounding.largeIncreased
        color: root.active ? Colours.palette.m3surfaceContainerHigh : "transparent"
        Behavior on color { CAnim {} }

        StateLayer {
            id: _area
            anchors.fill: parent
            radius: parent.radius
            onTapped: root.clicked()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.large
            anchors.rightMargin: Tokens.padding.medium
            spacing: Tokens.spacing.medium

            Icon {
                Layout.alignment: Qt.AlignVCenter
                name: root.icon
                color: root.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                size: Tokens.icon.medium
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: root.label
                    color: root.active ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: root.description !== ""
                    text: root.description
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.small
                    elide: Text.ElideRight
                }
            }
        }
    }
}
