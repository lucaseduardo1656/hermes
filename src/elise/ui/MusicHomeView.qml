import QtQuick
import Elise

// Home feed of the expanded PlayerCard: "Próximas músicas" carousel built
// from Player.queue, then one section per /home entry with the layout picked
// by section id (Meld/YT Music style): paged track rows for "Pra você",
// numbered ranking for charts/top-tracks, cards in three sizes elsewhere.
// Infinite scroll grows the feed (daemon expands mood categories on demand).
Item {
    id: root

    // {id, title, type, items} sections from /home, accumulated across pages.
    property var homeSections: []

    // Playlist card awaiting its tracks (home "Suas playlists" → play whole
    // playlist on tap once /playlists/{id}/tracks lands).
    property string _pendingPlaylist: ""

    // Section id → visual layout. Sections accumulate append-only, so the
    // index is stable and can alternate looks for the generic YT rows.
    function _layoutFor(id, idx) {
        if (id === "recents")                       return "cards_small"
        if (id === "charts" || id === "top_tracks") return "ranked"
        if (id.indexOf("mood_") === 0)              return "cards_big"
        if (id === "playlists" || id === "liked")   return "cards"
        // yt_* / recommendations — alternate paged rows and cards for variety
        return idx % 2 === 0 ? "rows" : "cards"
    }

    Connections {
        target: Player
        function onHomeLoaded(sections, replace) {
            if (replace)
                root.homeSections = sections
            else
                root.homeSections = root.homeSections.concat(sections)
        }
        // Home playlist card tapped → its tracks arrive here; play them all.
        function onTracksLoaded(tracks, context) {
            if (context !== "" && context === root._pendingPlaylist) {
                root._pendingPlaylist = ""
                if (tracks.length > 0) Player.playQueue(tracks, 0)
            }
        }
    }

    // Kick off the daemon /home request once; sections populate
    // asynchronously via onHomeLoaded.
    Component.onCompleted: Player.loadHome()

    // Empty-state hint shown when the home feed hasn't loaded yet (boot
    // before sync / no network / daemon down). The user can poke
    // `Recarregar` to retry now; otherwise the PlayerController's status
    // poll auto-retries and the carousels appear as soon as data lands.
    Column {
        anchors.centerIn: parent
        spacing: Theme.spaceL
        visible: root.homeSections.length === 0 && Player.queue.length === 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Player.daemonReady ? "Carregando músicas…"
                                     : "Sem conexão com o servidor"
            color: Colours.palette.m3outline
            font.pixelSize: Theme.fontBody
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width:  140
            height: Theme.btnMedium
            radius: Theme.radiusM
            color:  _retryArea.pressed ? Colours.palette.m3inversePrimary : Colours.palette.m3primary

            Text {
                anchors.centerIn: parent
                text:  "Recarregar"
                color: Colours.palette.m3onPrimary
                font.pixelSize: Theme.fontBody
                font.weight:    Font.Medium
            }
            MouseArea {
                id: _retryArea
                anchors.fill: parent
                onClicked: Player.loadHome()
            }
        }
    }

    Flickable {
        id: _feed
        anchors.fill: parent
        visible: root.homeSections.length > 0 || Player.queue.length > 0
        contentWidth: width
        contentHeight: _feedCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        // Infinite scroll trigger — when the viewport is within one
        // screen-height of the bottom, request the next /home page.
        // PlayerController guards against re-entrancy and exhausted feeds.
        onContentYChanged: {
            const remaining = contentHeight - (contentY + height)
            if (remaining < height) Player.loadMoreHome()
        }

        Column {
            id: _feedCol
            width: parent.width
            spacing: Theme.spaceXXL

            // Próximas músicas — current queue, highlighting the playing
            // track. Hidden when queue is empty.
            Column {
                width:   parent.width
                visible: Player.queue.length > 0
                spacing: Theme.spaceM

                MusicSectionHeader {
                    width: parent.width
                    title: "Próximas músicas"
                }
                TrackCarousel {
                    width:   parent.width
                    heading: ""
                    cardW:   120
                    tracks:  Player.queue
                    currentIndex: Player.queueIndex
                    onTrackTapped: (idx) => Player.playQueue(Player.queue, idx)
                }
            }

            // One section per /home entry — header + layout picked by id.
            Repeater {
                model: root.homeSections
                delegate: Column {
                    id: _sec
                    required property var modelData
                    required property int index
                    readonly property bool isPlaylists: (modelData.type || "") === "playlists"
                    // Playlist sections ("Da comunidade", "Suas playlists") are
                    // always cover cards; track sections vary by section id.
                    readonly property string layout: isPlaylists ? "cards"
                                                    : root._layoutFor(modelData.id || "", index)

                    width: _feedCol.width
                    spacing: Theme.spaceM

                    MusicSectionHeader {
                        width: parent.width
                        title: modelData.title || ""
                        showPlayAll: !_sec.isPlaylists && (modelData.items || []).length > 0
                        onPlayAllTapped: Player.playQueue(modelData.items, 0)
                    }

                    // Paged rows (quick-picks) / numbered ranking.
                    TrackRowsPager {
                        width: parent.width
                        visible: _sec.layout === "rows" || _sec.layout === "ranked"
                        showRank: _sec.layout === "ranked"
                        tracks: visible ? (modelData.items || []) : []
                        onTrackTapped: (idx) => Player.playQueue(modelData.items, idx)
                    }

                    // Card carousel — small (recents), default, big (moods).
                    TrackCarousel {
                        width: parent.width
                        visible: _sec.layout.indexOf("cards") === 0
                        heading: ""
                        cardW: _sec.layout === "cards_big"   ? 170
                             : _sec.layout === "cards_small" ? 120
                             : Theme.carouselCardW
                        tracks: visible ? (modelData.items || []) : []
                        onTrackTapped: (idx) => {
                            if (_sec.isPlaylists) {
                                const p = (modelData.items || [])[idx] || {}
                                if (p.id) {
                                    root._pendingPlaylist = p.id
                                    Player.loadPlaylistTracks(p.id)
                                }
                            } else {
                                Player.playQueue(modelData.items, idx)
                            }
                        }
                    }
                }
            }
        }
    }
}
