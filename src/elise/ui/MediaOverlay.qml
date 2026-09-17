import QtQuick
import QtQuick.Controls
import Elise

// The music browser: now-playing header, search, sources and the home feed.
// Opens over the map from the dashboard's media card and closes with the
// chevron; the dashboard card is the transport the rest of the time, so there
// is no bottom bar and no drag-to-expand sheet any more.
Item {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _expandedArt: 76   // artwork in the header
    readonly property int _progressRowH: 14   // hit-target around the bar
    readonly property int _progressBarH: 3
    readonly property real _progressBarR: 1.5
    readonly property int _progressTickMs: 500   // width animation cadence
    readonly property int _searchFieldW: 260
    readonly property int _tabH: 32

    property bool open: false
    signal closeRequested()

    visible: opacity > 0.01
    opacity: open ? 1 : 0
    Behavior on opacity { Anim { type: Anim.DefaultEffects } }
    // Rises a little as it fades in, so it reads as opening from the card.
    transform: Translate {
        y: root.open ? 0 : Tokens.spacing.extraLarge
        Behavior on y { Anim { easing: Tokens.anim.emphasizedDecel } }
    }

    // Swallow taps so they never reach the map underneath.
    MouseArea { anchors.fill: parent }

    Rectangle {
        anchors.fill: parent
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surface
    }

    // ── Content: Half + Expanded (single layout, conditional sections) ───────
    Item {
        id: _expandedView
        anchors.fill: parent

        property string activeTab: "Streaming"
        readonly property bool fullExpanded: true

        // Browse-area state.
        //   searchResults — non-empty after the user submits a query;
        //                   when populated, it replaces the section grid.
        //   homeSections  — list of {id, title, type, items} from /home.
        property var    searchResults: []
        property var    homeSections:  []
        property string lastQuery:     ""

        Connections {
            target: Player
            function onTracksLoaded(tracks, context) {
                if (context === "search")
                    _expandedView.searchResults = tracks
            }
            function onHomeLoaded(sections, replace) {
                if (replace)
                    _expandedView.homeSections = sections
                else
                    _expandedView.homeSections = _expandedView.homeSections.concat(sections)
            }
        }

        // Kick off the daemon /home request once; sections will populate
        // asynchronously via onHomeLoaded.
        Component.onCompleted: Player.loadHome()

        Column {
            anchors {
                fill: parent
                topMargin:    Tokens.spacing.extraLarge
                bottomMargin: Tokens.spacing.extraLarge
                leftMargin:   Tokens.spacing.extraLargeIncreased
                rightMargin:  Tokens.spacing.extraLargeIncreased
            }
            spacing: Tokens.spacing.extraLarge

            // ── Top row: artwork + info + transport controls ──────────────────
            Item {
                id: _expTopRow
                width: parent.width
                height: root._expandedArt

                // Artwork
                Rectangle {
                    id: _expArt
                    width:  root._expandedArt
                    height: root._expandedArt
                    radius: Tokens.rounding.large
                    color:  Colours.palette.m3surfaceContainerHigh
                    layer.enabled: true

                    Image {
                        anchors.fill: parent
                        source:   Player.trackArtwork
                        fillMode: Image.PreserveAspectCrop
                        visible:  Player.trackArtwork !== ""
                    }
                    Icon {
                        anchors.centerIn: parent
                        name: "music-note"
                        color:  Colours.palette.m3outline
                        size:   Tokens.icon.extraLarge
                        visible: Player.trackArtwork === ""
                    }
                }

                // Right-side transport row
                Row {
                    id: _expControls
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Tokens.spacing.large

                    IconBtn {
                        icon: "skip-back"
                        size: Tokens.icon.small
                        onTapped: Player.previous()
                    }

                    // Play / pause — the accent disc, as on the dashboard card
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width:  Tokens.control.medium
                        height: Tokens.control.medium
                        radius: width / 2
                        color:  _expPlay.pressed ? Colours.palette.primaryPressed : Colours.palette.m3primary
                        Behavior on color { ColorAnimation { duration: Tokens.anim.durations.fast } }

                        Icon {
                            anchors.centerIn: parent
                            name: Player.playing ? "pause" : "play"
                            color:  Colours.palette.m3onPrimary
                            size:   Tokens.icon.small
                        }
                        MouseArea { id: _expPlay; anchors.fill: parent; onClicked: Player.togglePlay() }
                    }

                    IconBtn {
                        icon: "skip-forward"
                        size: Tokens.icon.small
                        onTapped: Player.next()
                    }
                    IconBtn {
                        icon:  "heart"
                        size:  Tokens.icon.small
                        color: Player.liked ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        onTapped: Player.toggleFavorite()
                    }
                    // Manual refresh — re-fetches the home feed from the
                    // daemon. Always visible (not gated on empty state)
                    // so the user can recover from a stale or partial
                    // cache without restarting anything.
                    IconBtn {
                        icon: "refresh"
                        size: Tokens.icon.small
                        visible: _expandedView.fullExpanded
                        onTapped: Player.loadHome()
                    }
                    IconBtn {
                        icon: "chevron-down"
                        size: Tokens.icon.small
                        onTapped: root.closeRequested()
                    }
                }

                // Info column between artwork and controls
                Column {
                    anchors {
                        left:    _expArt.right;        leftMargin:  Tokens.spacing.largeIncreased
                        right:   _expControls.left;    rightMargin: Tokens.spacing.largeIncreased
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Tokens.spacing.extraSmall

                    Text {
                        text:  Player.trackTitle || "—"
                        color: Colours.palette.m3onSurface
                        font.pixelSize: Tokens.fontSize.display
                        font.weight:    Tokens.fontWeight.body
                        elide: Text.ElideRight; width: parent.width
                    }
                    Text {
                        text:  Player.trackArtist || ""
                        color: Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Tokens.fontSize.body
                        elide: Text.ElideRight; width: parent.width
                    }
                    Text {
                        text:  Player.trackAlbum || ""
                        color: Colours.palette.m3outline
                        font.pixelSize: Tokens.fontSize.caption
                        elide: Text.ElideRight; width: parent.width
                        visible: Player.trackAlbum !== ""
                    }

                    // Progress bar with remaining-time label aligned to the right
                    Item {
                        width: parent.width
                        height: root._progressRowH

                        Text {
                            id: _expRemaining
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: {
                                const rem = Math.max(0, (Player.durationMs || 0) - (Player.positionMs || 0))
                                return rem > 0 ? "-" + _formatMs(rem) : ""
                            }
                            color: Colours.palette.m3outline
                            font.pixelSize: Tokens.fontSize.caption
                        }
                        Rectangle {
                            anchors {
                                left:  parent.left
                                right: _expRemaining.left; rightMargin: Tokens.spacing.medium
                                verticalCenter: parent.verticalCenter
                            }
                            height: root._progressBarH
                            radius: root._progressBarR
                            color:  Colours.palette.m3surfaceContainerHigh

                            Rectangle {
                                width:  parent.width * Player.progress
                                height: parent.height
                                radius: parent.radius
                                color:  Colours.palette.m3primary
                                Behavior on width { NumberAnimation { duration: root._progressTickMs } }
                            }
                            // Larger hit area than visual bar
                            MouseArea {
                                anchors { fill: parent
                                          topMargin:    -root._progressRowH
                                          bottomMargin: -root._progressRowH }
                                onPressed:         (m) => Player.seekTo(Math.max(0, Math.min(1, m.x / width)))
                                onPositionChanged: (m) => { if (pressed) Player.seekTo(Math.max(0, Math.min(1, m.x / width))) }
                            }
                        }
                    }
                }
            }

            // ── Search field + source tabs ────────────────────────────────────
            Item {
                width: parent.width
                height: visible ? Tokens.control.medium : 0
                visible: _expandedView.fullExpanded

                Rectangle {
                    id: _searchField
                    width:  root._searchFieldW
                    height: Tokens.control.medium
                    radius: Tokens.rounding.medium
                    color:  _searchArea.pressed ? Colours.palette.pressedOverlay : "transparent"
                    border.color: Colours.palette.m3outlineVariant
                    border.width: 1

                    Row {
                        anchors { fill: parent; leftMargin: Tokens.spacing.large; rightMargin: Tokens.spacing.large }
                        spacing: Tokens.spacing.small

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "search"
                            color:  Colours.palette.m3outline
                            size:   Tokens.icon.extraSmall
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text:  _expandedView.lastQuery !== "" ? _expandedView.lastQuery
                                                                  : "Buscar música"
                            color: _expandedView.lastQuery !== "" ? Colours.palette.m3onSurface
                                                                  : Colours.palette.m3outline
                            font.pixelSize: Tokens.fontSize.label
                        }
                    }

                    // Live-mirror the keyboard buffer into the visible field while
                    // this search is being typed (bare keyboard — no modal card).
                    Connections {
                        target: Keyboard
                        function onBufferChanged() {
                            if (!(Keyboard.active && Keyboard.title === "Buscar música")) return
                            const q = Keyboard.buffer
                            _expandedView.lastQuery = q
                            if (q.trim() === "")
                                _expandedView.searchResults = []
                            else
                                Player.search(q, _expandedView.activeTab === "USB" ? "local" : "all")
                        }
                    }

                    MouseArea {
                        id: _searchArea
                        anchors.fill: parent
                        onClicked: Keyboard.show({
                            title:    "Buscar música",
                            bare:     true,
                            initial:  _expandedView.lastQuery,
                            onSubmit: function(q) {
                                _expandedView.lastQuery = q
                                if (q.trim() === "") {
                                    _expandedView.searchResults = []
                                } else {
                                    Player.search(q, _expandedView.activeTab === "USB"
                                                       ? "local" : "all")
                                }
                            }
                        })
                    }
                }

                // Tabs aligned to the right
                Row {
                    anchors {
                        left:  _searchField.right; leftMargin: Tokens.spacing.extraLargeIncreased
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Tokens.spacing.extraLargeIncreased

                    Repeater {
                        model: [ "Streaming", "USB" ]
                        delegate: Item {
                            required property string modelData
                            readonly property bool isActive: _expandedView.activeTab === modelData

                            width: _tabLbl.width; height: root._tabH

                            Text {
                                id: _tabLbl
                                anchors.centerIn: parent
                                text:  modelData
                                color: isActive ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                                font.pixelSize: Tokens.fontSize.large
                                font.weight:    isActive ? Tokens.fontWeight.strong : Tokens.fontWeight.body
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: _expandedView.activeTab = modelData
                            }
                        }
                    }
                }
            }

            // ── Browse area ──────────────────────────────────────────────────
            //
            // When the user has an active search, we show a flat vertical
            // list (TrackList). Otherwise we render the home feed: a
            // "Próximas músicas" carousel built from Player.queue, followed
            // by one carousel per /home section. The whole thing is in a
            // Flickable so the user can scroll vertically through sections.
            Item {
                id: _browseArea
                width:   parent.width
                height: _expandedView.fullExpanded
                          ? (parent.height - y - Tokens.spacing.extraLarge)
                          : 0
                visible: _expandedView.fullExpanded
                clip:    true

                // ── Search results overlay ──
                TrackList {
                    id: _searchList
                    width: parent.width
                    visible: _expandedView.searchResults.length > 0
                    heading: "RESULTADOS"
                    tracks: _expandedView.searchResults
                    onTrackTapped: (idx) => {
                        Player.playQueue(_expandedView.searchResults, idx)
                        _expandedView.searchResults = []
                        _expandedView.lastQuery     = ""
                    }
                }

                // ── Home feed (scrollable column of carousels) ──
                // Empty-state hint shown when the home feed hasn't loaded
                // yet (boot before sync / no network / daemon down). The
                // user can poke `Recarregar` to retry now; otherwise the
                // PlayerController's status poll auto-retries every few
                // seconds and the carousels appear as soon as data lands.
                Column {
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.large
                    visible: _expandedView.searchResults.length === 0
                          && _expandedView.homeSections.length === 0
                          && Player.queue.length === 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Player.daemonReady ? "Carregando músicas…"
                                                 : "Sem conexão com o servidor"
                        color: Colours.palette.m3outline
                        font.pixelSize: Tokens.fontSize.body
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width:  140
                        height: Tokens.control.medium
                        radius: Tokens.rounding.medium
                        color:  _retryArea.pressed ? Colours.palette.primaryPressed : Colours.palette.m3primary

                        Text {
                            anchors.centerIn: parent
                            text:  "Recarregar"
                            color: Colours.palette.m3onPrimary
                            font.pixelSize: Tokens.fontSize.body
                            font.weight:    Tokens.fontWeight.body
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
                    visible: _expandedView.searchResults.length === 0
                          && _expandedView.homeSections.length > 0
                    contentWidth: width
                    contentHeight: _feedCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    // Infinite scroll trigger — when the viewport is
                    // within one screen-height of the bottom, request
                    // the next /home page. PlayerController guards
                    // against re-entrancy and exhausted feeds.
                    onContentYChanged: {
                        const remaining = contentHeight - (contentY + height)
                        if (remaining < height) Player.loadMoreHome()
                    }

                    Column {
                        id: _feedCol
                        width: parent.width
                        spacing: Tokens.spacing.extraLarge

                        // Próximas músicas — current queue, highlighting
                        // the playing track. Hidden when queue is empty.
                        TrackCarousel {
                            width:   parent.width
                            visible: Player.queue.length > 0
                            heading: "PRÓXIMAS MÚSICAS"
                            tracks:  Player.queue
                            currentIndex: Player.queueIndex
                            onTrackTapped: (idx) => Player.playQueue(Player.queue, idx)
                        }

                        // One carousel per /home section.
                        Repeater {
                            model: _expandedView.homeSections
                            delegate: TrackCarousel {
                                required property var modelData
                                width:   _feedCol.width
                                heading: (modelData.title || "").toUpperCase()
                                tracks:  modelData.items || []
                                onTrackTapped: (idx) => Player.playQueue(modelData.items, idx)
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    function _formatMs(ms) {
        if (!ms || ms <= 0) return "—:——"
        const total = Math.floor(ms / 1000)
        const m     = Math.floor(total / 60)
        const s     = total % 60
        return m + ":" + (s < 10 ? "0" + s : s)
    }

    // ── Inline components ─────────────────────────────────────────────────────

    // Square tappable icon button with subtle pressed-state background.
    component IconBtn: Item {
        property string icon
        property real  size:  Tokens.icon.medium
        property color color: Colours.palette.m3onSurfaceVariant
        signal tapped()

        width:  Tokens.control.medium
        height: Tokens.control.medium

        Rectangle {
            anchors.fill: parent
            radius: Tokens.rounding.medium
            color:  _ia.pressed ? Colours.palette.pressedOverlay : "transparent"
            Behavior on color { ColorAnimation { duration: Tokens.anim.durations.fast } }
        }
        Icon {
            anchors.centerIn: parent
            name: parent.icon
            color:  parent.color
            size:   parent.size
        }
        MouseArea { id: _ia; anchors.fill: parent; onClicked: parent.tapped() }
    }

}
