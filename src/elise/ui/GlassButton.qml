import QtQuick
import Elise

// Round icon button floating on the map: the reference's search / wifi /
// bell cluster. Glass when a backdrop is given; `active` lights the glyph in
// the accent (e.g. the locate button while the map is not following).
Item {
    id: root

    property GlassBackdrop backdrop: null
    property string icon
    property bool   active: false
    property int    badge: 0          // red count badge, hidden at 0
    signal tapped()

    implicitWidth:  Tokens.control.medium
    implicitHeight: Tokens.control.medium

    Glass {
        anchors.fill: parent
        backdrop: root.backdrop
        radius: width / 2
        tint: _layer.pressed ? Colours.palette.glassTintPressed : Colours.palette.glassDense
        shade: 0.45
    }

    // Same edge as the search pill: on a low-contrast panel the frosting is
    // nearly invisible and the button needs a shape of its own.
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.color: Colours.palette.glassOutline
        border.width: Tokens.border.hairline
    }

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: Tokens.icon.medium
        color: root.active ? Colours.palette.m3primary : Colours.palette.m3onSurface
    }

    StateLayer {
        id: _layer
        radius: width / 2
        onTapped: root.tapped()
    }

    Rectangle {
        visible: root.badge > 0
        anchors { top: parent.top; right: parent.right; topMargin: -2; rightMargin: -2 }
        width: Math.max(height, _badgeText.implicitWidth + Tokens.padding.small)
        height: 18
        radius: height / 2
        color: Colours.palette.m3error
        StyledText {
            id: _badgeText
            anchors.centerIn: parent
            text: root.badge
            color: Colours.palette.m3onError
            font.pixelSize: Tokens.fontSize.tiny
            font.weight: Tokens.fontWeight.strong
        }
    }
}
