import QtQuick
import Elise

// Synced-lyrics tab of the expanded PlayerCard. Reads Player.lyrics
// ({synced, lines: [{time_ms, text}], text}) fetched from LRCLIB by the
// daemon. Synced lyrics highlight and auto-center the active line as
// Player.positionMs advances; plain lyrics fall back to scrollable text.
Item {
    id: root

    readonly property var  lines:  (Player.lyrics && Player.lyrics.lines) ? Player.lyrics.lines : []
    readonly property bool synced: (Player.lyrics && Player.lyrics.synced) === true && lines.length > 0
    readonly property string plainText: (Player.lyrics && Player.lyrics.text) ? Player.lyrics.text : ""

    // Index of the last line whose timestamp has passed. Linear scan per
    // position tick — lyric files are ~100 lines, negligible.
    readonly property int activeIndex: {
        const pos = Player.positionMs
        let idx = -1
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].time_ms <= pos) idx = i
            else break
        }
        return idx
    }

    onActiveIndexChanged: {
        if (synced && activeIndex >= 0 && root.visible)
            _lyricsList.positionViewAtIndex(activeIndex, ListView.Center)
    }

    // ── Synced lyrics ─────────────────────────────────────────────────────
    ListView {
        id: _lyricsList
        anchors.fill: parent
        visible: root.synced
        model: root.lines
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Room to center the first/last lines.
        topMargin: height / 3
        bottomMargin: height / 3

        delegate: Item {
            required property var modelData
            required property int index
            readonly property bool isActive: index === root.activeIndex

            width: ListView.view.width
            height: _line.implicitHeight + Theme.spaceL

            Text {
                id: _line
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: modelData.text || "♪"
                wrapMode: Text.WordWrap
                color: isActive ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                opacity: isActive ? 1.0 : 0.45
                font.pixelSize: isActive ? Theme.fontDisplay : Theme.fontLarge
                font.weight:    isActive ? Font.DemiBold : Font.Normal
                Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
            }
            // Tap a line to seek there.
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (Player.durationMs > 0)
                        Player.seekTo(modelData.time_ms / Player.durationMs)
                }
            }
        }
    }

    // ── Plain lyrics fallback ─────────────────────────────────────────────
    VerticalFadeFlickable {
        anchors.fill: parent
        visible: !root.synced && root.plainText !== ""
        contentWidth: width
        contentHeight: _plain.implicitHeight
        clip: true

        Text {
            id: _plain
            width: parent.width
            text: root.plainText
            wrapMode: Text.WordWrap
            color: Colours.palette.m3onSurfaceVariant
            font.pixelSize: Theme.fontLarge
            lineHeight: 1.4
        }
    }

    // ── Empty state ───────────────────────────────────────────────────────
    Text {
        anchors.centerIn: parent
        visible: !root.synced && root.plainText === ""
        text: Player.trackTitle === "" ? "Nada tocando"
                                       : "Letra não disponível"
        color: Colours.palette.m3outline
        font.pixelSize: Theme.fontBody
    }
}
