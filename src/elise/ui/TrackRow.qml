import QtQuick
import Elise

// Compact list row for a track — small artwork left, title + artist•duration,
// optional chart-rank number. The home feed stacks 4 of these per page inside
// TrackRowsPager (YT Music "quick picks" look).
//
// Track shape: { id, source, title, artist, album, duration_ms, artwork, ... }
Item {
    id: root

    property var  track: ({})
    property int  rank: 0            // > 0 → show rank number left of artwork
    property bool isCurrent: false

    signal tapped()

    // Car-multimedia sizing: the whole row is a finger target (≥64px) and
    // text reads at arm's length.
    height: 64

    Text {
        id: _rank
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: root.rank > 0 ? 34 : 0
        visible: root.rank > 0
        text: root.rank
        color: root.isCurrent ? Colours.palette.m3primary : Colours.palette.m3outline
        font.pixelSize: Theme.fontTitle
        font.weight:    Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }

    Rectangle {
        id: _art
        anchors { left: _rank.right; leftMargin: root.rank > 0 ? Theme.spaceS : 0
                  verticalCenter: parent.verticalCenter }
        width:  52
        height: 52
        radius: Theme.radiusS
        color:  Colours.palette.m3surfaceContainerHigh
        clip: true

        Image {
            id: _img
            anchors.fill: parent
            source:   root.track.artwork || ""
            fillMode: Image.PreserveAspectCrop
            visible:  (root.track.artwork || "") !== "" && status === Image.Ready
            asynchronous: true
        }
        SvgIcon {
            anchors.centerIn: parent
            source: "qrc:/icons/music-note.svg"
            color:  Colours.palette.m3outline
            size:   Theme.iconS
            visible: (root.track.artwork || "") === ""
        }
    }

    Column {
        anchors {
            left:  _art.right;   leftMargin: Theme.spaceM
            right: parent.right; rightMargin: Theme.spaceS
            verticalCenter: parent.verticalCenter
        }
        spacing: 2

        Text {
            width: parent.width
            text:  root.track.title || "—"
            color: root.isCurrent ? Colours.palette.m3primary : Colours.palette.m3onSurface
            font.pixelSize: Theme.fontLabel
            font.weight:    Font.Medium
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: {
                const artist = root.track.artist || ""
                const dur    = root._formatMs(root.track.duration_ms || 0)
                return dur !== "" ? (artist !== "" ? artist + " • " + dur : dur) : artist
            }
            color: Colours.palette.m3outline
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
        }
    }

    StateLayer {
        radius: Theme.radiusS
        onClicked: root.tapped()
    }

    function _formatMs(ms) {
        if (!ms || ms <= 0) return ""
        const total = Math.floor(ms / 1000)
        const m = Math.floor(total / 60)
        const s = total % 60
        return m + ":" + (s < 10 ? "0" + s : s)
    }
}
