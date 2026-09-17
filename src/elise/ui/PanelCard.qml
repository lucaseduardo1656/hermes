import QtQuick
import Elise

// A card on the dashboard panel: the reference's flat charcoal tile with a
// light title and, when it opens something, the thin ↗ arrow in the corner.
// Children go below the title row.
Item {
    id: root

    property string title
    property bool   opens: false      // show ↗ and make the whole card tappable
    property alias  background: _bg
    default property alias content: _content.data
    readonly property real contentTop: _content.y
    signal opened()

    Rectangle {
        id: _bg
        anchors.fill: parent
        radius: Tokens.rounding.large + Tokens.rounding.extraSmall
        color: Colours.palette.panelCard
    }

    StateLayer {
        visible: root.opens
        enabled: root.opens
        radius: _bg.radius
        onTapped: root.opened()
    }

    StyledText {
        id: _title
        visible: root.title !== ""
        anchors { left: parent.left; top: parent.top; leftMargin: Tokens.padding.large; topMargin: Tokens.padding.medium }
        text: root.title
        color: Colours.palette.m3onSurface
        font.pixelSize: Tokens.fontSize.label
        font.weight: Tokens.fontWeight.title
    }

    Icon {
        visible: root.opens
        anchors { right: parent.right; top: parent.top; rightMargin: Tokens.padding.large; topMargin: Tokens.padding.medium }
        name: "open"
        size: Tokens.icon.small
        color: Colours.palette.m3onSurfaceVariant
    }

    Item {
        id: _content
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            top: root.title !== "" ? _title.bottom : parent.top
            leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large
            topMargin: root.title !== "" ? Tokens.spacing.small : Tokens.padding.medium
            bottomMargin: Tokens.padding.medium
        }
    }
}
