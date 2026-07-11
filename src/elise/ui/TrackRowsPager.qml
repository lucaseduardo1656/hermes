import QtQuick
import Elise

// Horizontally-paged grid of track rows — the YT Music / Meld "quick picks"
// layout: each page is a column of `rowsPerPage` TrackRows, pages snap one at
// a time and the next page peeks in from the right. With `showRank` the rows
// are numbered continuously across pages (charts / top-tracks ranking).
Item {
    id: root

    property var  tracks: []
    property int  rowsPerPage: 4
    property bool showRank: false
    property int  currentIndex: -1

    signal trackTapped(int index)

    readonly property real rowH: 64
    // Meld sizing: ~half the viewport per page on wide layouts so the next
    // page peeks in; near-full width on narrow ones.
    readonly property real pageW: width >= 700 ? width * 0.475 : width * 0.9
    readonly property int  pageCount: Math.ceil(tracks.length / rowsPerPage)

    implicitHeight: Math.min(rowsPerPage, tracks.length) * rowH

    ListView {
        anchors.fill: parent
        orientation: ListView.Horizontal
        model: root.pageCount
        spacing: Theme.spaceL
        snapMode: ListView.SnapOneItem
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2500
        clip: true

        delegate: Column {
            id: _page
            required property int index
            readonly property int pageIdx: index
            width: root.pageW

            Repeater {
                model: Math.min(root.rowsPerPage,
                                root.tracks.length - _page.pageIdx * root.rowsPerPage)
                delegate: TrackRow {
                    required property int index
                    readonly property int gIdx: _page.pageIdx * root.rowsPerPage + index
                    width:  _page.width
                    height: root.rowH
                    track:  root.tracks[gIdx] || ({})
                    rank:   root.showRank ? gIdx + 1 : 0
                    isCurrent: gIdx === root.currentIndex
                    onTapped: root.trackTapped(gIdx)
                }
            }
        }
    }
}
