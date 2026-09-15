import QtQuick
import Elise

// Header at the top of the settings sidebar.
//
// Layout:
//   [Avatar] Name ▼                                          [📶]
//
// Avatar + name + chevron form a single tappable area that emits
// `profileMenuRequested()` (host wires this to a profile picker later).
// The connectivity icon recolors itself based on `connOnline`.
Item {
    id: root

    // ── Public props ─────────────────────────────────────────────────────────
    property string userName:   "Convidado"
    property bool   connOnline: false
    signal profileMenuRequested()

    width:  parent ? parent.width : 0
    height: 64

    // ── Profile chip (left) ──────────────────────────────────────────────────
    Row {
        id: _profile
        anchors {
            verticalCenter: parent.verticalCenter
            left:  parent.left;  leftMargin:  Tokens.spacing.large
            right: _connectivity.left; rightMargin: Tokens.spacing.medium
        }
        spacing: Tokens.spacing.medium

        Rectangle {
            id: _avatar
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40; radius: 20
            color: Colours.palette.m3surfaceContainerHigh
            SvgIcon {
                anchors.centerIn: parent
                source: "qrc:/icons/user.svg"
                color:  Colours.palette.m3onSurfaceVariant
                size:   Tokens.icon.small
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.extraSmall

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:  root.userName
                color: Colours.palette.m3onSurface
                font.pixelSize: Tokens.fontSize.label
                font.weight:    Font.Medium
                elide: Text.ElideRight
            }
            SvgIcon {
                anchors.verticalCenter: parent.verticalCenter
                source: "qrc:/icons/chevron-down.svg"
                color:  Colours.palette.m3onSurfaceVariant
                size:   Tokens.icon.extraSmall
            }
        }
    }

    MouseArea {
        anchors.fill: _profile
        onClicked:    root.profileMenuRequested()
    }

    // ── Connectivity icon (right) ────────────────────────────────────────────
    Item {
        id: _connectivity
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right; rightMargin: Tokens.spacing.large
        }
        width:  Tokens.icon.medium
        height: Tokens.icon.medium

        SvgIcon {
            anchors.centerIn: parent
            source: "qrc:/icons/wifi.svg"
            color:  root.connOnline ? Colours.palette.m3primary : Colours.palette.m3outline
            size:   Tokens.icon.small
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.fast } }
        }
    }

    // ── Bottom hairline divider ──────────────────────────────────────────────
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Tokens.border.hairline
        color:  Colours.palette.m3outlineVariant
    }
}
