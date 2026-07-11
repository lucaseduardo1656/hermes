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
    property bool   showDownload: false // per-row download-for-offline button

    signal trackTapped(int index)
    signal downloadTapped(int index)

    implicitHeight: _col.implicitHeight

    Column {
        id: _col
        width: parent.width
        spacing: Theme.spaceM

        Text {
            width: parent.width
            text:  root.heading
            color: Colours.palette.m3onSurface
            font.pixelSize:    Theme.fontLabel
            font.weight:       Font.Medium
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
                    radius: Theme.radiusM
                    color:  isCurrent ? Colours.palette.m3surfaceContainerHigh : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                }

                // M3 ripple press feedback.
                StateLayer {
                    radius: Theme.radiusM
                    onClicked: root.trackTapped(index)
                }

                Row {
                    anchors {
                        left: parent.left;  leftMargin:  Theme.spaceM
                        right: _dur.left;   rightMargin: Theme.spaceM
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Theme.spaceM

                    Rectangle {
                        width:  48; height: 48; radius: Theme.radiusS
                        color:  Colours.palette.m3surfaceContainerHigh
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true

                        Image {
                            id: _art
                            anchors.fill: parent
                            source:   modelData.artwork || ""
                            fillMode: Image.PreserveAspectCrop
                            visible:  (modelData.artwork || "") !== "" && status === Image.Ready
                            asynchronous: true
                        }
                        // Loading shimmer while the cover decodes.
                        Rectangle {
                            anchors.fill: parent
                            visible: _art.status === Image.Loading
                            color: Colours.palette.m3surfaceContainerHighest
                            SequentialAnimation on opacity {
                                running: _art.status === Image.Loading
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.4; to: 1; duration: 700 }
                                NumberAnimation { from: 1; to: 0.4; duration: 700 }
                            }
                        }
                        SvgIcon {
                            anchors.centerIn: parent
                            source: "qrc:/icons/music-note.svg"
                            color:  Colours.palette.m3outline
                            size:   Theme.iconS
                            visible: (modelData.artwork || "") === ""
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 48 - Theme.spaceM
                        spacing: 2

                        Text {
                            width: parent.width
                            text:  modelData.title || "—"
                            color: isCurrent ? Colours.palette.m3primary : Colours.palette.m3onSurface
                            font.pixelSize: Theme.fontBody
                            font.weight:    Font.Medium
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text:  modelData.artist || ""
                            color: Colours.palette.m3outline
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                Text {
                    id: _dur
                    anchors {
                        right: _dlBtn.visible ? _dlBtn.left : parent.right
                        rightMargin: Theme.spaceM
                        verticalCenter: parent.verticalCenter
                    }
                    text:  _fmtMs(modelData.duration_ms || 0)
                    color: Colours.palette.m3outline
                    font.pixelSize: Theme.fontCaption
                }

                // Download-for-offline. Declared after the row's StateLayer
                // so its own press area wins over the row tap.
                Item {
                    id: _dlBtn
                    visible: root.showDownload
                    width:  Theme.btnSmall
                    height: Theme.btnSmall
                    anchors {
                        right: parent.right; rightMargin: Theme.spaceS
                        verticalCenter: parent.verticalCenter
                    }

                    StateLayer {
                        radius: Theme.radiusS
                        onClicked: root.downloadTapped(index)
                    }
                    SvgIcon {
                        anchors.centerIn: parent
                        source: "qrc:/icons/download.svg"
                        color:  Colours.palette.m3onSurfaceVariant
                        size:   Theme.iconXS
                    }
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
