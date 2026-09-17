import QtQuick
import Elise

// Vertical list of tracks shown in the expanded PlayerCard. Either the
// current queue or search results, controlled by `showingResults`.
//
// Track shape (from PlayerController / hermes-music daemon):
//   { id, source, title, artist, album, duration_ms, artwork, ... }
Item {
    id: root

    property string heading: ""         // section title shown above the list
    property var    tracks: []          // QVariantList<QVariantMap>
    property int    currentIndex: -1    // highlighted row (queue's playing track)

    signal trackTapped(int index)

    implicitHeight: _col.implicitHeight

    Column {
        id: _col
        width: parent.width
        spacing: Tokens.spacing.medium

        Text {
            width: parent.width
            text:  root.heading
            color: Colours.palette.m3onSurface
            font.pixelSize:    Tokens.fontSize.label
            font.weight:       Tokens.fontWeight.body
            font.letterSpacing: 1
        }

        Repeater {
            model: root.tracks
            delegate: Item {
                required property var   modelData
                required property int   index
                readonly property bool isCurrent: index === root.currentIndex

                width:  parent.width
                height: 64

                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.rounding.medium
                    color:  _tap.pressed ? Colours.palette.pressedOverlay
                          : isCurrent     ? Colours.palette.m3surfaceContainerHigh
                          : "transparent"
                    Behavior on color { ColorAnimation { duration: Tokens.anim.durations.fast } }
                }

                Row {
                    anchors {
                        left: parent.left;  leftMargin:  Tokens.spacing.medium
                        right: _dur.left;   rightMargin: Tokens.spacing.medium
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Tokens.spacing.medium

                    Rectangle {
                        width:  48; height: 48; radius: Tokens.rounding.small
                        color:  Colours.palette.m3surfaceContainerHigh
                        anchors.verticalCenter: parent.verticalCenter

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
                            size:   Tokens.icon.small
                            visible: (modelData.artwork || "") === ""
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 48 - Tokens.spacing.medium
                        spacing: 2

                        Text {
                            width: parent.width
                            text:  modelData.title || "—"
                            color: isCurrent ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            font.pixelSize: Tokens.fontSize.body
                            font.weight:    Tokens.fontWeight.body
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text:  modelData.artist || ""
                            color: Colours.palette.m3outline
                            font.pixelSize: Tokens.fontSize.caption
                            elide: Text.ElideRight
                        }
                    }
                }

                Text {
                    id: _dur
                    anchors {
                        right: parent.right; rightMargin: Tokens.spacing.medium
                        verticalCenter: parent.verticalCenter
                    }
                    text:  _fmtMs(modelData.duration_ms || 0)
                    color: Colours.palette.m3outline
                    font.pixelSize: Tokens.fontSize.caption
                }

                MouseArea {
                    id: _tap
                    anchors.fill: parent
                    onClicked: root.trackTapped(index)
                }
            }
        }
    }

    function _fmtMs(ms) {
        if (!ms || ms <= 0) return ""
        const total = Math.floor(ms / 1000)
        const m = Math.floor(total / 60)
        const s = total % 60
        return m + ":" + (s < 10 ? "0" + s : s)
    }
}
