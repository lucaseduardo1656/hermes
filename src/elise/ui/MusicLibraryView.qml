import QtQuick
import Elise

// Library tab of the expanded PlayerCard: Playlists / Curtidas / Downloads.
// Playlists come from all connected sources (/playlists); tapping one loads
// its tracks in place with a back row. Downloads show live progress while
// the daemon's queue is working and double as the offline library.
Item {
    id: root

    // "playlists" | "liked" | "downloads"
    property string activeSection: "playlists"

    property var playlists:     []
    property var sectionTracks: []      // liked songs or the opened playlist
    property var openPlaylist:  null    // {id, title, ...} while drilled in

    Connections {
        target: Player
        function onPlaylistsLoaded(playlists) {
            root.playlists = playlists
        }
        function onTracksLoaded(tracks, context) {
            if (context === "liked" && root.activeSection === "liked")
                root.sectionTracks = tracks
            else if (root.openPlaylist && context === root.openPlaylist.id)
                root.sectionTracks = tracks
        }
    }

    function _selectSection(section) {
        activeSection = section
        openPlaylist  = null
        sectionTracks = []
        if (section === "playlists")      Player.loadPlaylists()
        else if (section === "liked")     Player.loadLiked("all")
        else if (section === "downloads") Player.loadDownloads()
    }

    Component.onCompleted: _selectSection(activeSection)

    // Refresh download progress while the user is watching the queue work.
    Timer {
        interval: 1500
        repeat:   true
        running:  root.visible && root.activeSection === "downloads"
        onTriggered: Player.loadDownloads()
    }

    Column {
        anchors.fill: parent
        spacing: Theme.spaceXXL

        // ── Section chips ─────────────────────────────────────────────────
        Row {
            spacing: Theme.spaceM

            Repeater {
                model: [
                    { key: "playlists", label: "Playlists" },
                    { key: "liked",     label: "Curtidas" },
                    { key: "downloads", label: "Downloads" },
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isActive: root.activeSection === modelData.key

                    width:  _chipLbl.width + Theme.spaceXL * 2
                    height: Theme.btnMedium
                    radius: height / 2
                    color:  isActive ? Colours.palette.m3secondaryContainer : "transparent"
                    border.color: Colours.palette.m3outlineVariant
                    border.width: isActive ? 0 : 1

                    Text {
                        id: _chipLbl
                        anchors.centerIn: parent
                        text:  modelData.label
                        color: isActive ? Colours.palette.m3onSecondaryContainer
                                        : Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Theme.fontLabel
                        font.weight:    isActive ? Font.DemiBold : Font.Normal
                    }
                    StateLayer {
                        radius: parent.radius
                        onClicked: root._selectSection(parent.modelData.key)
                    }
                }
            }
        }

        // ── Section content ───────────────────────────────────────────────
        Item {
            width: parent.width
            height: parent.height - y

            // Playlists grid → drill into a playlist's tracks.
            VerticalFadeFlickable {
                anchors.fill: parent
                visible: root.activeSection === "playlists"
                contentWidth: width
                contentHeight: _plCol.implicitHeight
                clip: true

                Column {
                    id: _plCol
                    width: parent.width
                    spacing: Theme.spaceM

                    // Back row while inside a playlist.
                    Item {
                        width: parent.width
                        height: root.openPlaylist ? 48 : 0
                        visible: root.openPlaylist !== null

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spaceM

                            SvgIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                source: "qrc:/icons/chevron-left.svg"
                                color:  Colours.palette.m3onSurfaceVariant
                                size:   Theme.iconS
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text:  root.openPlaylist ? (root.openPlaylist.title || "") : ""
                                color: Colours.palette.m3onSurface
                                font.pixelSize: Theme.fontBody
                                font.weight:    Font.Medium
                            }
                        }
                        StateLayer {
                            radius: Theme.radiusM
                            onClicked: { root.openPlaylist = null; root.sectionTracks = [] }
                        }
                    }

                    // Playlist rows (hidden while drilled into one).
                    Repeater {
                        model: root.openPlaylist ? [] : root.playlists
                        delegate: Item {
                            required property var modelData

                            width:  parent.width
                            height: 64

                            StateLayer {
                                radius: Theme.radiusM
                                onClicked: {
                                    root.openPlaylist  = modelData
                                    root.sectionTracks = []
                                    Player.loadPlaylistTracks(modelData.id)
                                }
                            }

                            Row {
                                anchors {
                                    left: parent.left;  leftMargin: Theme.spaceM
                                    right: parent.right; rightMargin: Theme.spaceM
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: Theme.spaceM

                                Rectangle {
                                    width:  48; height: 48; radius: Theme.radiusS
                                    color:  Colours.palette.m3surfaceContainerHigh
                                    anchors.verticalCenter: parent.verticalCenter
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source:   modelData.artwork || ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible:  (modelData.artwork || "") !== ""
                                        asynchronous: true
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
                                        color: Colours.palette.m3onSurface
                                        font.pixelSize: Theme.fontBody
                                        font.weight:    Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: (modelData.source || "")
                                              + (modelData.count ? "  ·  " + modelData.count + " músicas" : "")
                                        color: Colours.palette.m3outline
                                        font.pixelSize: Theme.fontCaption
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // Tracks of the opened playlist.
                    TrackList {
                        width: parent.width
                        visible: root.openPlaylist !== null && root.sectionTracks.length > 0
                        heading: ""
                        tracks: root.sectionTracks
                        showDownload: true
                        onTrackTapped: (idx) => Player.playQueue(root.sectionTracks, idx)
                        onDownloadTapped: (idx) => Player.enqueueDownload(root.sectionTracks[idx])
                    }

                    Text {
                        visible: root.playlists.length === 0 && !root.openPlaylist
                        text:  Player.loading ? "Carregando…" : "Nenhuma playlist — conecte uma conta em Config › Contas"
                        color: Colours.palette.m3outline
                        font.pixelSize: Theme.fontBody
                    }
                    Text {
                        visible: root.openPlaylist !== null && root.sectionTracks.length === 0
                        text:  "Carregando…"
                        color: Colours.palette.m3outline
                        font.pixelSize: Theme.fontBody
                    }
                }
            }

            // Liked songs.
            VerticalFadeFlickable {
                anchors.fill: parent
                visible: root.activeSection === "liked"
                contentWidth: width
                contentHeight: _likedList.implicitHeight
                clip: true

                TrackList {
                    id: _likedList
                    width: parent.width
                    heading: "MÚSICAS CURTIDAS"
                    tracks: root.sectionTracks
                    showDownload: true
                    onTrackTapped: (idx) => Player.playQueue(root.sectionTracks, idx)
                    onDownloadTapped: (idx) => Player.enqueueDownload(root.sectionTracks[idx])
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.activeSection === "liked" && root.sectionTracks.length === 0
                text:  Player.loading ? "Carregando…" : "Nada curtido ainda"
                color: Colours.palette.m3outline
                font.pixelSize: Theme.fontBody
            }

            // Downloads: progress while downloading, offline library when done.
            VerticalFadeFlickable {
                anchors.fill: parent
                visible: root.activeSection === "downloads"
                contentWidth: width
                contentHeight: _dlCol.implicitHeight
                clip: true

                Column {
                    id: _dlCol
                    width: parent.width
                    spacing: Theme.spaceM

                    Text {
                        text:  "DOWNLOADS"
                        color: Colours.palette.m3onSurface
                        font.pixelSize:     Theme.fontLabel
                        font.weight:        Font.Medium
                        font.letterSpacing: 1
                        visible: Player.downloads.length > 0
                    }

                    Repeater {
                        model: Player.downloads
                        delegate: Item {
                            required property var modelData

                            width:  parent.width
                            height: 64

                            // Tap plays the download (resolver serves the
                            // local file — works offline).
                            StateLayer {
                                radius: Theme.radiusM
                                enabled: modelData.state === "done"
                                onClicked: Player.playTrack({
                                    id:      modelData.track_id,
                                    title:   modelData.title,
                                    artist:  modelData.artist,
                                    artwork: modelData.artwork,
                                })
                            }

                            Row {
                                anchors {
                                    left: parent.left;   leftMargin:  Theme.spaceM
                                    right: _dlDelete.left; rightMargin: Theme.spaceM
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: Theme.spaceM

                                Rectangle {
                                    width:  48; height: 48; radius: Theme.radiusS
                                    color:  Colours.palette.m3surfaceContainerHigh
                                    anchors.verticalCenter: parent.verticalCenter
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source:   modelData.artwork || ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible:  (modelData.artwork || "") !== ""
                                        asynchronous: true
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
                                    spacing: 4

                                    Text {
                                        width: parent.width
                                        text:  modelData.title || modelData.track_id
                                        color: Colours.palette.m3onSurface
                                        font.pixelSize: Theme.fontBody
                                        font.weight:    Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        visible: modelData.state !== "downloading"
                                        text: {
                                            if (modelData.state === "done")   return (modelData.artist || "") + "  ·  offline"
                                            if (modelData.state === "failed") return "Falhou: " + (modelData.error || "")
                                            return "Na fila…"
                                        }
                                        color: modelData.state === "failed" ? Colours.palette.m3error
                                                                            : Colours.palette.m3outline
                                        font.pixelSize: Theme.fontCaption
                                        elide: Text.ElideRight
                                    }
                                    // Progress bar while downloading.
                                    Rectangle {
                                        width:  parent.width
                                        height: Theme.progressBarH
                                        radius: Theme.progressBarR
                                        color:  Colours.palette.m3surfaceContainerHigh
                                        visible: modelData.state === "downloading"

                                        Rectangle {
                                            width:  parent.width * (modelData.progress || 0)
                                            height: parent.height
                                            radius: parent.radius
                                            color:  Colours.palette.m3primary
                                        }
                                    }
                                }
                            }

                            Item {
                                id: _dlDelete
                                width:  Theme.btnSmall
                                height: Theme.btnSmall
                                anchors {
                                    right: parent.right; rightMargin: Theme.spaceS
                                    verticalCenter: parent.verticalCenter
                                }

                                StateLayer {
                                    radius: Theme.radiusS
                                    onClicked: Player.deleteDownload(modelData.track_id)
                                }
                                SvgIcon {
                                    anchors.centerIn: parent
                                    source: "qrc:/icons/close.svg"
                                    color:  Colours.palette.m3onSurfaceVariant
                                    size:   Theme.iconXS
                                }
                            }
                        }
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.activeSection === "downloads" && Player.downloads.length === 0
                text:  "Nenhum download — use o ícone de baixar nas listas"
                color: Colours.palette.m3outline
                font.pixelSize: Theme.fontBody
            }
        }
    }
}
