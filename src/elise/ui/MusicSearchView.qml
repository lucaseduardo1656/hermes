import QtQuick
import Elise

// Search tab of the expanded PlayerCard: search field (wired to the shared
// bare Keyboard), Streaming/USB source selector, and a scrollable result
// list. Extracted from PlayerCard.qml when the browse area was split into
// Home / Buscar / Biblioteca / Letra tabs.
Item {
    id: root

    property var    searchResults: []
    property string lastQuery:     ""
    property string activeSource:  "Streaming"   // "Streaming" | "USB"

    Connections {
        target: Player
        function onTracksLoaded(tracks, context) {
            if (context === "search")
                root.searchResults = tracks
        }
    }

    function _runSearch(q) {
        lastQuery = q
        if (q.trim() === "")
            searchResults = []
        else
            Player.search(q, activeSource === "USB" ? "local" : "all")
    }

    Column {
        anchors.fill: parent
        spacing: Theme.spaceXXL

        // ── Search field + source tabs ────────────────────────────────────
        Item {
            width: parent.width
            height: Theme.btnMedium

            Rectangle {
                id: _searchField
                width:  Theme.searchFieldW
                height: Theme.btnMedium
                radius: Theme.radiusM
                color:  _searchArea.pressed ? System.pressOverlay : "transparent"
                border.color: Colours.palette.m3outlineVariant
                border.width: 1

                Row {
                    anchors { fill: parent; leftMargin: Theme.spaceL; rightMargin: Theme.spaceL }
                    spacing: Theme.spaceS

                    SvgIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        source: "qrc:/icons/search.svg"
                        color:  Colours.palette.m3outline
                        size:   Theme.iconXS
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text:  root.lastQuery !== "" ? root.lastQuery : "Buscar música"
                        color: root.lastQuery !== "" ? Colours.palette.m3onSurface
                                                     : Colours.palette.m3outline
                        font.pixelSize: Theme.fontLabel
                    }
                }

                // Live-mirror the keyboard buffer into the visible field while
                // this search is being typed (bare keyboard — no modal card).
                Connections {
                    target: Keyboard
                    function onBufferChanged() {
                        if (!(Keyboard.active && Keyboard.title === "Buscar música")) return
                        root._runSearch(Keyboard.buffer)
                    }
                }

                MouseArea {
                    id: _searchArea
                    anchors.fill: parent
                    onClicked: Keyboard.show({
                        title:    "Buscar música",
                        bare:     true,
                        initial:  root.lastQuery,
                        onSubmit: function(q) { root._runSearch(q) }
                    })
                }
            }

            // Source tabs aligned to the right
            Row {
                anchors {
                    left:  _searchField.right; leftMargin: Theme.space3XL
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: Theme.space3XL

                Repeater {
                    model: [ "Streaming", "USB" ]
                    delegate: Item {
                        required property string modelData
                        readonly property bool isActive: root.activeSource === modelData

                        width: _tabLbl.width; height: Theme.tabH

                        Text {
                            id: _tabLbl
                            anchors.centerIn: parent
                            text:  modelData
                            color: isActive ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                            font.pixelSize: Theme.fontLarge
                            font.weight:    isActive ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.activeSource = modelData
                        }
                    }
                }
            }
        }

        // ── Results ───────────────────────────────────────────────────────
        Item {
            width: parent.width
            height: parent.height - y

            Text {
                anchors.centerIn: parent
                visible: root.searchResults.length === 0
                text:  root.lastQuery === "" ? "Digite pra buscar em todas as fontes"
                                             : "Nenhum resultado"
                color: Colours.palette.m3outline
                font.pixelSize: Theme.fontBody
            }

            VerticalFadeFlickable {
                anchors.fill: parent
                visible: root.searchResults.length > 0
                contentWidth: width
                contentHeight: _searchList.implicitHeight
                clip: true

                TrackList {
                    id: _searchList
                    width: parent.width
                    heading: "RESULTADOS"
                    tracks: root.searchResults
                    showDownload: true
                    onTrackTapped: (idx) => Player.playQueue(root.searchResults, idx)
                    onDownloadTapped: (idx) => Player.enqueueDownload(root.searchResults[idx])
                }
            }
        }
    }
}
