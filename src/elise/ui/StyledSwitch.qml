import QtQuick
import QtQuick.Templates
import Elise

// A quiet switch in the rebrand's language: a pill track, the accent when on,
// a knob that slides and widens a little under the finger. No check/cross
// glyph — state reads from colour and position.
Switch {
    id: root

    // Kept for call sites written against the Material port; the look no
    // longer layers surfaces.
    property int cLayer: 1

    implicitWidth: implicitIndicatorWidth
    implicitHeight: implicitIndicatorHeight

    indicator: Rectangle {
        implicitWidth: 46
        implicitHeight: 26
        radius: height / 2
        color: root.checked ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest
        border.color: root.checked ? "transparent" : Colours.palette.m3outlineVariant
        border.width: Tokens.border.hairline
        Behavior on color { CAnim {} }

        Rectangle {
            readonly property real _d: parent.height - 6
            anchors.verticalCenter: parent.verticalCenter
            width: root.pressed ? _d + 6 : _d
            height: _d
            radius: height / 2
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
            Behavior on x { Anim { type: Anim.FastSpatial } }
            Behavior on width { Anim { type: Anim.FastSpatial } }
            Behavior on color { CAnim {} }
        }
    }
}
