import QtQuick
import QtQuick.Layouts
import Elise

// The music browser, over the map right of the dashboard panel.
//
//   ┌ Música              [Streaming | USB]                        ✕ ┐
//   │ ┌──────────┐   [ Buscar música                              ] │
//   │ │ artwork  │   A seguir  ▢ ▢ ▢ ▢ →                            │
//   │ └──────────┘   Section   ▢ ▢ ▢ ▢ →                            │
//   │ Title          Section   ▢ ▢ ▢ ▢ →                            │
//   │ Artist                                                         │
//   │ 1:02 ━━━━─── -2:31                                             │
//   │  ⏮   ⏯   ⏭   ♡                                                  │
//   └────────────────────────────────────────────────────────────────┘
//
// Now playing gets a column of its own at glanceable sizes; browsing takes
// the rest. The dashboard card is the transport the rest of the time.
Item {
    id: root

    property bool open: false
    signal closeRequested()

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property real _nowW: Math.max(Tokens.px(220), width * 0.36)
    readonly property int  _progressH: Tokens.px(4)

    // Browse state.
    //   source        — "all" (streaming) or "local" (USB), as Player.search takes it
    //   searchResults — non-empty after a query; replaces the home feed
    //   homeSections  — list of {id, title, type, items} from /home
    property string source: "all"
    property var    searchResults: []
    property var    homeSections:  []
    property string lastQuery:     ""

    readonly property bool _searching:
        Keyboard.active && Keyboard.title === "Buscar música"

    visible: opacity > 0.01
    opacity: open ? 1 : 0
    Behavior on opacity { Anim { type: Anim.DefaultEffects } }
    // Rises a little as it fades in, so it reads as opening from the card.
    transform: Translate {
        y: root.open ? 0 : Tokens.spacing.extraLarge
        Behavior on y { Anim { easing: Tokens.anim.emphasizedDecel } }
    }

    function _formatMs(ms) {
        if (!ms || ms <= 0) return "0:00"
        const total = Math.floor(ms / 1000)
        const m = Math.floor(total / 60)
        const s = total % 60
        return m + ":" + (s < 10 ? "0" + s : s)
    }
    function _runSearch(q) {
        root.lastQuery = q
        if (q.trim() === "") root.searchResults = []
        else Player.search(q, root.source)
    }

    Connections {
        target: Player
        function onTracksLoaded(tracks, context) {
            if (context === "search") root.searchResults = tracks
        }
        function onHomeLoaded(sections, replace) {
            root.homeSections = replace ? sections : root.homeSections.concat(sections)
        }
    }
    Connections {
        target: Keyboard
        // Live results while typing into the bare keyboard.
        function onBufferChanged() { if (root._searching) root._runSearch(Keyboard.buffer) }
    }
    // Kick off the daemon /home request once; sections arrive via onHomeLoaded.
    Component.onCompleted: Player.loadHome()

    // Swallow taps so they never reach the map underneath.
    MouseArea { anchors.fill: parent }

    Rectangle {
        anchors.fill: parent
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surface
    }

    // ── Header ───────────────────────────────────────────────────────────
    Item {
        id: _header
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.extraLarge; rightMargin: Tokens.padding.medium
                  topMargin: Tokens.padding.medium }
        height: Tokens.control.large

        StyledText {
            id: _title
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: qsTr("Música")
            font: Tokens.font.title.large
        }
        SegmentedControl {
            anchors { left: _title.right; leftMargin: Tokens.spacing.extraLarge; verticalCenter: parent.verticalCenter }
            width: Tokens.px(220)
            options: [ { key: "all", label: qsTr("Streaming") }, { key: "local", label: qsTr("USB") } ]
            current: root.source
            onSelected: (key) => {
                root.source = key
                if (root.lastQuery !== "") root._runSearch(root.lastQuery)
            }
        }
        IconButton {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            type: IconButton.Text
            icon: "close"
            onClicked: root.closeRequested()
        }
    }

    // ── Now playing ──────────────────────────────────────────────────────
    ColumnLayout {
        id: _now
        anchors { left: parent.left; top: _header.bottom; bottom: parent.bottom
                  leftMargin: Tokens.padding.extraLarge; topMargin: Tokens.spacing.medium
                  bottomMargin: Tokens.padding.extraLarge }
        width: root._nowW
        spacing: Tokens.spacing.medium

        Rectangle {
            // Square, as wide as the column but never more than ~half its height.
            readonly property real _side: Math.min(_now.width, _now.height * 0.46)
            Layout.preferredWidth: _side
            Layout.preferredHeight: _side
            Layout.alignment: Qt.AlignLeft
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.m3surfaceContainerHigh
            layer.enabled: true
            Image {
                anchors.fill: parent
                source: Player.trackArtwork
                fillMode: Image.PreserveAspectCrop
                visible: Player.trackArtwork !== ""
            }
            Icon {
                anchors.centerIn: parent
                visible: Player.trackArtwork === ""
                name: "music-note"
                size: Tokens.icon.extraLarge * 1.5
                color: Colours.palette.m3outline
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            StyledText {
                Layout.fillWidth: true
                text: Player.trackTitle !== "" ? Player.trackTitle : qsTr("Nada tocando")
                font: Tokens.font.title.medium
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                text: Player.trackTitle !== "" ? Player.trackArtist
                                               : qsTr("Escolha algo ao lado")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }
        }

        // Progress with elapsed / remaining; the whole row seeks.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            visible: Player.trackTitle !== ""
            Item {
                Layout.fillWidth: true
                implicitHeight: Tokens.control.small
                Rectangle {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    height: root._progressH
                    radius: height / 2
                    color: Colours.palette.m3surfaceContainerHighest
                    Rectangle {
                        width: parent.width * Player.progress
                        height: parent.height
                        radius: parent.radius
                        color: Colours.palette.m3primary
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onPressed: (m) => Player.seekTo(Math.max(0, Math.min(1, m.x / width)))
                    onPositionChanged: (m) => { if (pressed) Player.seekTo(Math.max(0, Math.min(1, m.x / width))) }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    text: root._formatMs(Player.positionMs)
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.medium
                }
                Item { Layout.fillWidth: true }
                StyledText {
                    text: "-" + root._formatMs(Math.max(0, (Player.durationMs || 0) - (Player.positionMs || 0)))
                    color: Colours.palette.m3outline
                    font: Tokens.font.label.medium
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            visible: Player.trackTitle !== ""
            IconButton { type: IconButton.Text; icon: "skip-back"; iconSize: Tokens.icon.large; onClicked: Player.previous() }
            IconButton {
                type: IconButton.Filled
                icon: Player.playing ? "pause" : "play"
                iconSize: Tokens.icon.large
                padding: Tokens.padding.large
                onClicked: Player.togglePlay()
            }
            IconButton { type: IconButton.Text; icon: "skip-forward"; iconSize: Tokens.icon.large; onClicked: Player.next() }
            Item { Layout.fillWidth: true }
            IconButton {
                type: IconButton.Text
                icon: "heart"
                label.color: Player.liked ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                onClicked: Player.toggleFavorite()
            }
        }

        Item { Layout.fillHeight: true }
    }

    // ── Browse ───────────────────────────────────────────────────────────
    Item {
        id: _browse
        anchors { left: _now.right; right: parent.right; top: _header.bottom; bottom: parent.bottom
                  leftMargin: Tokens.padding.extraLarge; rightMargin: Tokens.padding.large
                  topMargin: Tokens.spacing.medium; bottomMargin: Tokens.padding.medium }

        // Search pill.
        Rectangle {
            id: _search
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: Tokens.control.medium + Tokens.spacing.extraSmall
            radius: height / 2
            color: Colours.palette.m3surfaceContainerLowest
            border.color: root._searching ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
            border.width: Tokens.border.hairline

            StateLayer {
                radius: parent.radius
                onTapped: Keyboard.show({
                    title: "Buscar música", bare: true, initial: root.lastQuery,
                    onSubmit: function(q) { root._runSearch(q) }
                })
            }
            Icon {
                id: _searchIcon
                anchors { left: parent.left; leftMargin: Tokens.padding.large; verticalCenter: parent.verticalCenter }
                name: "search"
                size: Tokens.icon.small
                color: root._searching ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            }
            StyledText {
                anchors { left: _searchIcon.right; leftMargin: Tokens.spacing.medium
                          right: _clearSearch.left; verticalCenter: parent.verticalCenter }
                text: root.lastQuery !== "" ? root.lastQuery
                    : root.source === "local" ? qsTr("Buscar no USB") : qsTr("Buscar música, artista, álbum")
                color: root.lastQuery !== "" ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }
            IconButton {
                id: _clearSearch
                anchors { right: parent.right; rightMargin: Tokens.padding.small; verticalCenter: parent.verticalCenter }
                visible: root.lastQuery !== ""
                type: IconButton.Text
                icon: "close"
                onClicked: {
                    root._runSearch("")
                    if (root._searching) Keyboard.clear()
                }
            }
        }

        Item {
            anchors { left: parent.left; right: parent.right; top: _search.bottom; bottom: parent.bottom
                      topMargin: Tokens.spacing.medium }
            clip: true

            // Search results.
            TrackList {
                width: parent.width
                visible: root.searchResults.length > 0
                heading: qsTr("Resultados")
                tracks: root.searchResults
                onTrackTapped: (idx) => {
                    Player.playQueue(root.searchResults, idx)
                    if (Keyboard.active) Keyboard.dismiss()
                }
            }

            // Nothing to show yet: loading, offline, or an empty search.
            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Tokens.spacing.large
                visible: root.searchResults.length === 0
                      && (root.lastQuery !== "" || (root.homeSections.length === 0 && Player.queue.length === 0))

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: root.lastQuery !== "" ? "search" : "music-note"
                    size: Tokens.icon.extraLarge
                    color: Colours.palette.m3outline
                }
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.lastQuery !== "" ? qsTr("Nada encontrado para “%1”.").arg(root.lastQuery)
                        : Player.daemonReady ? qsTr("Carregando músicas…")
                        : qsTr("O serviço de música não respondeu.")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                }
                IconTextButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.lastQuery === "" && !Player.daemonReady
                    type: IconTextButton.Tonal
                    icon: "refresh"
                    text: qsTr("Tentar de novo")
                    onClicked: Player.loadHome()
                }
            }

            // Home feed: the queue, then one carousel per /home section.
            Flickable {
                anchors.fill: parent
                visible: root.searchResults.length === 0 && root.lastQuery === ""
                      && (root.homeSections.length > 0 || Player.queue.length > 0)
                contentWidth: width
                contentHeight: _feedCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                // Infinite scroll: within one screen of the end, ask for more.
                onContentYChanged: {
                    if (contentHeight - (contentY + height) < height) Player.loadMoreHome()
                }

                Column {
                    id: _feedCol
                    width: parent.width
                    spacing: Tokens.spacing.extraLarge

                    TrackCarousel {
                        width: parent.width
                        visible: Player.queue.length > 0
                        heading: qsTr("A seguir")
                        tracks: Player.queue
                        currentIndex: Player.queueIndex
                        onTrackTapped: (idx) => Player.playQueue(Player.queue, idx)
                    }
                    Repeater {
                        model: root.homeSections
                        delegate: TrackCarousel {
                            required property var modelData
                            width: _feedCol.width
                            heading: modelData.title || ""
                            tracks: modelData.items || []
                            onTrackTapped: (idx) => Player.playQueue(modelData.items, idx)
                        }
                    }
                }
            }
        }
    }
}
