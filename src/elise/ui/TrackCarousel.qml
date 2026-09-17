import QtQuick
import Elise

// Horizontal carousel of track cards. One row per home section; the
// expanded PlayerCard stacks several of these vertically (Spotify /
// YT Music style). Tap a card → emits `trackTapped(index)`.
//
// Track shape (from PlayerController / hermes-music daemon):
//   { id, source, title, artist, album, duration_ms, artwork, ... }
Item {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _cardW: 140   // home-feed card width

    property string heading: ""
    property var    tracks: []
    property int    currentIndex: -1
    property real   cardW: root._cardW
    property real   cardH: cardW + 48   // artwork + 2 lines of text

    signal trackTapped(int index)

    implicitHeight: _heading.height + _list.height + Tokens.spacing.medium

    Text {
        id: _heading
        anchors { left: parent.left; right: parent.right }
        text: root.heading
        color: Colours.palette.m3onSurface
        font.pixelSize:     Tokens.fontSize.label
        font.weight:        Tokens.fontWeight.body
        font.letterSpacing: 1
    }

    ListView {
        id: _list
        anchors {
            left: parent.left; right: parent.right
            top: _heading.bottom; topMargin: Tokens.spacing.medium
        }
        height: root.cardH
        model: root.tracks
        orientation: ListView.Horizontal
        spacing: Tokens.spacing.medium
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2500

        delegate: Item {
            required property var modelData
            required property int index
            readonly property bool isCurrent: index === root.currentIndex

            width:  root.cardW
            height: root.cardH

            Column {
                anchors.fill: parent
                spacing: Tokens.spacing.small

                Rectangle {
                    width:  root.cardW
                    height: root.cardW
                    radius: Tokens.rounding.medium
                    color:  isCurrent ? Colours.palette.m3surfaceContainerHigh
                          : _tap.pressed ? Colours.palette.pressedOverlay
                          : Colours.palette.m3surfaceContainerHigh
                    Behavior on color { ColorAnimation { duration: Tokens.anim.durations.fast } }

                    Image {
                        anchors.fill: parent
                        source:   modelData.artwork || ""
                        fillMode: Image.PreserveAspectCrop
                        visible:  (modelData.artwork || "") !== ""
                        asynchronous: true
                    }
                    Icon {
                        anchors.centerIn: parent
                        name: "music-note"
                        color:  Colours.palette.m3outline
                        size:   Tokens.icon.large
                        visible: (modelData.artwork || "") === ""
                    }
                }

                Text {
                    width: root.cardW
                    text:  modelData.title || "—"
                    color: isCurrent ? Colours.palette.m3primary : Colours.palette.m3onSurface
                    font.pixelSize: Tokens.fontSize.body
                    font.weight:    Tokens.fontWeight.body
                    elide: Text.ElideRight
                }
                Text {
                    width: root.cardW
                    text:  modelData.artist || ""
                    color: Colours.palette.m3outline
                    font.pixelSize: Tokens.fontSize.caption
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: _tap
                anchors.fill: parent
                onClicked: root.trackTapped(index)
            }
        }
    }
}
