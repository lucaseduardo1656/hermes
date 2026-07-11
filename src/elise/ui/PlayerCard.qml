import QtQuick
import QtQuick.Controls
import Elise

// Three-state collapsible player card.
//
// States:
//   collapsed → bottom bar (artwork + title + transport)
//   half      → expanded info row with progress + transport
//   expanded  → full screen with FAVORITES / TOP STATIONS browse area
//
// Owners are responsible for setting `playerState`. The card emits
// `stateChangeRequested(newState)` and never mutates its own state.
//
// Two views render simultaneously, cross-faded by opacity:
//   _collapsedView   — visible only when state === "collapsed"
//   _expandedView    — visible whenever state !== "collapsed"
//                      Bottom sections (search/tabs/grids) appear only when fully expanded.
Item {
    id: root

    // ── Public API ────────────────────────────────────────────────────────────
    property string playerState: "collapsed"     // "collapsed" | "half" | "expanded"
    signal stateChangeRequested(string newState)

    // ── Geometry ──────────────────────────────────────────────────────────────
    readonly property real collapsedH: Theme.playerCollapsedH
    readonly property real halfH:      Theme.playerHalfH
    readonly property real expandedH:  parent.height

    function _stateToH(s) {
        switch (s) {
            case "expanded": return expandedH
            case "half":     return halfH
            default:         return collapsedH
        }
    }

    // ── Drag state ────────────────────────────────────────────────────────────
    // While the user is actively dragging, height tracks `_liveH`. On release,
    // we snap to the nearest state's height via `_snapH` and the height Behavior.
    property bool _dragging: false
    property real _liveH:    collapsedH
    property real _snapH:    collapsedH

    onPlayerStateChanged:   _snapH = _stateToH(playerState)
    Component.onCompleted:  _snapH = _stateToH(playerState)

    height: _dragging ? _liveH : _snapH
    Behavior on height {
        enabled: !root._dragging
        NumberAnimation { duration: Theme.durSlow; easing.type: Easing.InOutCubic }
    }

    // ── Drag gesture ──────────────────────────────────────────────────────────
    // Only fires on actual drag translation (above DragHandler's internal threshold),
    // so taps never trigger it — buttons inside still get their clicks.
    DragHandler {
        id: _drag
        target: null
        // When the card is fully expanded, the browse feed below uses a
        // Flickable for vertical scroll. A card-wide DragHandler would
        // grab those gestures first and collapse the card instead of
        // scrolling. Disable the drag in expanded state — users still
        // close via the chevron-down button or by dragging from the
        // collapsed/half states.
        enabled: root.playerState !== "expanded"
        yAxis.enabled: true
        xAxis.enabled: false

        property real _startH: 0

        onActiveChanged: {
            if (active) {
                _startH = root.height
                root._liveH = root.height
                root._dragging = true
            } else {
                root._dragging = false
                const frac = root._liveH / root.expandedH
                const snap = frac < 0.28 ? "collapsed"
                           : frac < 0.72 ? "half"
                           :               "expanded"
                root._snapH = root._stateToH(snap)
                root.stateChangeRequested(snap)
            }
        }

        onTranslationChanged: {
            // Drag up = negative translation.y → height grows.
            root._liveH = Math.max(root.collapsedH,
                          Math.min(root.expandedH, _startH - translation.y))
        }
    }

    // ── Background card ───────────────────────────────────────────────────────
    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: Colours.palette.m3surfaceContainer

        // Top corners only — when expanded, the card is edge-to-edge so corners square off.
        topLeftRadius:  playerState === "expanded" ? 0 : Theme.radiusXL
        topRightRadius: playerState === "expanded" ? 0 : Theme.radiusXL
        Behavior on topLeftRadius  { NumberAnimation { duration: Theme.durSlow; easing.type: Easing.InOutCubic } }
        Behavior on topRightRadius { NumberAnimation { duration: Theme.durSlow; easing.type: Easing.InOutCubic } }

        // Drag-handle pill (cosmetic indicator at top of card)
        Rectangle {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter
                      topMargin: Theme.spaceS }
            width:  Theme.dragPillW
            height: Theme.dragPillH
            radius: Theme.dragPillR
            color:  Colours.palette.m3outlineVariant
            opacity: root.playerState !== "expanded" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
        }
    }

    // ── Content: Collapsed bar ────────────────────────────────────────────────
    Item {
        id: _collapsedView
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }

        // Swipe-to-dismiss: drag the bar sideways past a threshold to clear the
        // track (like dismissing a notification). Snaps back otherwise.
        transform: Translate { id: _dismissT; x: 0 }
        NumberAnimation { id: _dismissAnim
            target: _dismissT; property: "x"
            to: _dismissT.x >= 0 ? _collapsedView.width : -_collapsedView.width
            duration: Theme.durNormal; easing.type: Easing.OutCubic
            onFinished: { Player.clear(); _dismissT.x = 0 }
        }
        NumberAnimation { id: _snapBack
            target: _dismissT; property: "x"; to: 0
            duration: Theme.durFast; easing.type: Easing.OutCubic
        }
        height: root.collapsedH
        // Fade with both the state transition and the dismiss swipe.
        opacity: (root.playerState === "collapsed" ? 1.0 : 0.0)
               * (1 - Math.min(1, Math.abs(_dismissT.x) / (width * 0.6)))
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        // Tap zone (declared first → lowest z). Button MouseAreas inside the Row
        // sit above and capture taps on themselves; everything else falls through here.
        // onPositionChanged detects swipe-up before the map's DragHandler reaches
        // its grab threshold (~10-12 px), at which point it would steal the gesture.
        MouseArea {
            anchors.fill: parent
            property real _pressY: 0
            property real _pressX: 0
            property bool _swiping: false
            onPressed: (m) => { _pressY = m.y; _pressX = m.x; _swiping = false }
            onPositionChanged: (m) => {
                if (!pressed) return
                const dx = m.x - _pressX
                const dy = _pressY - m.y
                if (!_swiping && Math.abs(dx) > 12 && Math.abs(dx) > Math.abs(dy))
                    _swiping = true
                if (_swiping)      _dismissT.x = dx
                else if (dy > 8)   root.stateChangeRequested("half")
            }
            onReleased: {
                if (!_swiping) return
                if (Math.abs(_dismissT.x) > width * 0.35) _dismissAnim.start()
                else _snapBack.start()
            }
            onClicked: if (!_swiping) root.stateChangeRequested("half")
        }

        Row {
            anchors { fill: parent; leftMargin: Theme.spaceL; rightMargin: Theme.spaceM }
            spacing: Theme.spaceM

            // Artwork thumbnail
            Rectangle {
                width:  Theme.playerCollapsedArt
                height: Theme.playerCollapsedArt
                radius: Theme.radiusS
                anchors.verticalCenter: parent.verticalCenter
                color:  Colours.palette.m3surfaceContainerHigh
                layer.enabled: true

                Image {
                    anchors.fill: parent
                    source:   Player.trackArtwork
                    fillMode: Image.PreserveAspectCrop
                    visible:  Player.trackArtwork !== ""
                }
                SvgIcon {
                    anchors.centerIn: parent
                    source: "qrc:/icons/music-note.svg"
                    color:  Colours.palette.m3outline
                    size:   Theme.iconS
                    visible: Player.trackArtwork === ""
                }
            }

            // Title (fills remaining width before button cluster)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:  Player.trackTitle || "—"
                color: Colours.palette.m3onSurface
                font.pixelSize: Theme.fontBody
                font.weight:    Font.Medium
                elide:          Text.ElideRight
                width: parent.width
                       - Theme.playerCollapsedArt
                       - Theme.spaceM
                       - (Theme.btnSmall * 3 + Theme.spaceM * 3)
            }

            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                icon: "qrc:/icons/skip-back.svg"
                size: Theme.iconS
                onTapped: Player.previous()
            }

            // Play / pause (gold accent square)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width:  Theme.btnSmall
                height: Theme.btnSmall
                radius: Theme.radiusS
                color: _playArea.pressed ? Colours.palette.m3inversePrimary : Colours.palette.m3primary
                Behavior on color { ColorAnimation { duration: Theme.durFast } }

                SvgIcon {
                    anchors.centerIn: parent
                    source: Player.playing ? "qrc:/icons/pause.svg" : "qrc:/icons/play.svg"
                    color:  Colours.palette.m3onPrimary
                    size:   Theme.iconS
                    z: 1
                }
                StateLayer { id: _playArea; radius: Theme.radiusS
                             color: Colours.palette.m3onPrimary
                             onClicked: Player.togglePlay() }
            }

            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                icon: "qrc:/icons/skip-forward.svg"
                size: Theme.iconS
                onTapped: Player.next()
            }
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                icon: "qrc:/icons/close.svg"
                size: Theme.iconS
                // Clear the player — empties the queue + blanks the
                // track + stops mpv. Main.qml auto-hides the bar when
                // trackTitle goes empty.
                onTapped: Player.clear()
            }
        }
    }

    // ── Content: Half + Expanded (single layout, conditional sections) ───────
    Item {
        id: _expandedView
        anchors.fill: parent
        opacity: root.playerState !== "collapsed" ? 1.0 : 0.0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }

        readonly property bool fullExpanded: root.playerState === "expanded"

        Column {
            anchors {
                fill: parent
                topMargin:    Theme.spaceXXL
                bottomMargin: Theme.spaceXXL
                leftMargin:   Theme.space3XL
                rightMargin:  Theme.space3XL
            }
            spacing: Theme.spaceXXL

            // ── Top row: artwork + info + transport controls ──────────────────
            Item {
                id: _expTopRow
                width: parent.width
                height: Theme.playerExpandedArt

                // Tap zone — covers artwork + info area only (left of controls).
                // Step-up: half → expanded. Child MouseAreas (scrub) win over this one.
                MouseArea {
                    anchors {
                        left:   parent.left
                        right:  _expControls.left
                        top:    parent.top
                        bottom: parent.bottom
                    }
                    enabled:  root.playerState === "half"
                    onClicked: root.stateChangeRequested("expanded")
                }

                // Swipe-down-to-close gesture, scoped to the top row only
                // (artwork + info). The card-wide DragHandler is disabled
                // when expanded so the Flickable below can scroll; this
                // localised handler restores the familiar "drag from the
                // top to collapse" gesture without stealing scroll input
                // from the section feed.
                DragHandler {
                    id: _expDrag
                    target: null
                    enabled: root.playerState === "expanded"
                    yAxis.enabled: true
                    xAxis.enabled: false

                    property real _startH: 0

                    onActiveChanged: {
                        if (active) {
                            _startH = root.height
                            root._liveH = root.height
                            root._dragging = true
                        } else {
                            root._dragging = false
                            const frac = root._liveH / root.expandedH
                            const snap = frac < 0.28 ? "collapsed"
                                       : frac < 0.72 ? "half"
                                       :               "expanded"
                            root._snapH = root._stateToH(snap)
                            root.stateChangeRequested(snap)
                        }
                    }

                    onTranslationChanged: {
                        root._liveH = Math.max(root.collapsedH,
                                      Math.min(root.expandedH, _startH - translation.y))
                    }
                }

                // Artwork
                Rectangle {
                    id: _expArt
                    width:  Theme.playerExpandedArt
                    height: Theme.playerExpandedArt
                    radius: Theme.radiusL
                    color:  Colours.palette.m3surfaceContainerHigh
                    layer.enabled: true

                    Image {
                        anchors.fill: parent
                        source:   Player.trackArtwork
                        fillMode: Image.PreserveAspectCrop
                        visible:  Player.trackArtwork !== ""
                    }
                    SvgIcon {
                        anchors.centerIn: parent
                        source: "qrc:/icons/music-note.svg"
                        color:  Colours.palette.m3outline
                        size:   Theme.iconXL
                        visible: Player.trackArtwork === ""
                    }
                }

                // Right-side transport row
                Row {
                    id: _expControls
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Theme.spaceL

                    IconBtn {
                        icon: "qrc:/icons/skip-back.svg"
                        size: Theme.iconS
                        onTapped: Player.previous()
                    }

                    // Play / pause — gold accent square (matches collapsed bar play button)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width:  Theme.btnSmall
                        height: Theme.btnSmall
                        radius: Theme.radiusS
                        color:  _expPlay.pressed ? Colours.palette.m3inversePrimary : Colours.palette.m3primary
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }

                        SvgIcon {
                            anchors.centerIn: parent
                            source: Player.playing ? "qrc:/icons/pause.svg" : "qrc:/icons/play.svg"
                            color:  Colours.palette.m3onPrimary
                            size:   Theme.iconS
                            z: 1
                        }
                        StateLayer { id: _expPlay; radius: Theme.radiusS
                                     color: Colours.palette.m3onPrimary
                                     onClicked: Player.togglePlay() }
                    }

                    IconBtn {
                        icon: "qrc:/icons/skip-forward.svg"
                        size: Theme.iconS
                        onTapped: Player.next()
                    }
                    IconBtn {
                        icon:  "qrc:/icons/heart.svg"
                        size:  Theme.iconS
                        color: Player.liked ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        onTapped: Player.toggleFavorite()
                    }
                    // Manual refresh — re-fetches the home feed from the
                    // daemon. Always visible (not gated on empty state)
                    // so the user can recover from a stale or partial
                    // cache without restarting anything.
                    IconBtn {
                        icon: "qrc:/icons/refresh.svg"
                        size: Theme.iconS
                        visible: _expandedView.fullExpanded
                        onTapped: Player.loadHome()
                    }
                    IconBtn {
                        icon: "qrc:/icons/chevron-down.svg"
                        size: Theme.iconS
                        // Step-down: expanded → half → collapsed
                        onTapped: root.stateChangeRequested(
                            root.playerState === "expanded" ? "half" : "collapsed")
                    }
                }

                // Info column between artwork and controls
                Column {
                    anchors {
                        left:    _expArt.right;        leftMargin:  Theme.spaceXL
                        right:   _expControls.left;    rightMargin: Theme.spaceXL
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Theme.spaceXS

                    Text {
                        text:  Player.trackTitle || "—"
                        color: Colours.palette.m3onSurface
                        font.pixelSize: Theme.fontDisplay
                        font.weight:    Font.Medium
                        elide: Text.ElideRight; width: parent.width
                    }
                    Text {
                        text:  Player.trackArtist || ""
                        color: Colours.palette.m3onSurfaceVariant
                        font.pixelSize: Theme.fontBody
                        elide: Text.ElideRight; width: parent.width
                    }
                    Text {
                        text:  Player.trackAlbum || ""
                        color: Colours.palette.m3outline
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight; width: parent.width
                        visible: Player.trackAlbum !== ""
                    }

                    // Progress bar with remaining-time label aligned to the right
                    Item {
                        width: parent.width
                        height: Theme.progressRowH

                        Text {
                            id: _expRemaining
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: {
                                const rem = Math.max(0, (Player.durationMs || 0) - (Player.positionMs || 0))
                                return rem > 0 ? "-" + _formatMs(rem) : ""
                            }
                            color: Colours.palette.m3outline
                            font.pixelSize: Theme.fontCaption
                        }
                        Rectangle {
                            anchors {
                                left:  parent.left
                                right: _expRemaining.left; rightMargin: Theme.spaceM
                                verticalCenter: parent.verticalCenter
                            }
                            height: Theme.progressBarH
                            radius: Theme.progressBarR
                            color:  Colours.palette.m3surfaceContainerHigh

                            Rectangle {
                                width:  parent.width * Player.progress
                                height: parent.height
                                radius: parent.radius
                                color:  Colours.palette.m3primary
                                Behavior on width { NumberAnimation { duration: Theme.progressTickMs } }
                            }
                            // Larger hit area than visual bar
                            MouseArea {
                                anchors { fill: parent
                                          topMargin:    -Theme.progressRowH
                                          bottomMargin: -Theme.progressRowH }
                                onPressed:         (m) => Player.seekTo(Math.max(0, Math.min(1, m.x / width)))
                                onPositionChanged: (m) => { if (pressed) Player.seekTo(Math.max(0, Math.min(1, m.x / width))) }
                            }
                        }
                    }
                }
            }

            // ── Tab bar: Início / Buscar / Biblioteca / Letra ─────────────────
            MusicTabBar {
                id: _musicTabs
                width: parent.width
                height: visible ? implicitHeight : 0
                visible: _expandedView.fullExpanded
                tabs: [ "Início", "Buscar", "Biblioteca", "Letra" ]
            }

            // ── Browse area — one view per tab ───────────────────────────────
            Item {
                id: _browseArea
                width:   parent.width
                height: _expandedView.fullExpanded
                          ? (parent.height - y - Theme.spaceXXL)
                          : 0
                visible: _expandedView.fullExpanded
                clip:    true

                MusicHomeView {
                    anchors.fill: parent
                    visible: _musicTabs.currentIndex === 0
                }
                MusicSearchView {
                    anchors.fill: parent
                    visible: _musicTabs.currentIndex === 1
                }
                MusicLibraryView {
                    anchors.fill: parent
                    visible: _musicTabs.currentIndex === 2
                }
                LyricsPanel {
                    anchors.fill: parent
                    visible: _musicTabs.currentIndex === 3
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
        id: _iconBtn
        property url   icon
        property real  size:  Theme.iconM
        property color color: Colours.palette.m3onSurfaceVariant
        signal tapped()

        width:  Theme.btnMedium
        height: Theme.btnMedium

        // M3 ripple press feedback (same as the rest of the app).
        StateLayer {
            radius: Theme.radiusM
            onClicked: _iconBtn.tapped()
        }
        SvgIcon {
            anchors.centerIn: parent
            source: _iconBtn.icon
            color:  _iconBtn.color
            size:   _iconBtn.size
        }
    }

}
