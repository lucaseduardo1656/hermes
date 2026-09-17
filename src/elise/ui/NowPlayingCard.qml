import QtQuick
import Elise

// Media on the dashboard panel, styled as the reference's featured vehicle
// card: a diagonal light sheen from the top-left, the progress as a strip of
// fine ticks with a glass knob, and the transport below. ↗ opens the browser.
PanelCard {
    id: root

    title: Player.trackTitle !== "" ? qsTr("Tocando agora") : qsTr("Música")
    opens: true

    readonly property bool _hasTrack: Player.trackTitle !== ""
    readonly property int  _artSize: 52
    readonly property int  _tickGap: 4

    // The sheen: light at the top-left corner fading into the plain card.
    background.gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: Colours.layer(Colours.palette.m3surface, 5) }
        GradientStop { position: 0.55; color: Colours.palette.m3surface }
    }
    Rectangle {
        parent: root.background
        anchors.fill: parent
        radius: parent.radius
        opacity: root._hasTrack ? 1 : 0
        Behavior on opacity { Anim {} }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(Colours.palette.m3onSurface, 0.07) }
            GradientStop { position: 0.6; color: "transparent" }
        }
    }

    // ── Track ────────────────────────────────────────────────────────────
    Row {
        id: _track
        anchors { left: parent.left; right: parent.right; top: parent.top }
        spacing: Tokens.spacing.medium

        Rectangle {
            width: root._artSize; height: root._artSize
            radius: Tokens.rounding.medium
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
                size: Tokens.icon.medium
                color: Colours.palette.m3outline
            }
        }
        Column {
            width: parent.width - root._artSize - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            StyledText {
                width: parent.width
                text: root._hasTrack ? Player.trackTitle : qsTr("Nada tocando")
                color: Colours.palette.m3onSurface
                font.pixelSize: Tokens.fontSize.medium
                font.weight: Tokens.fontWeight.body
                elide: Text.ElideRight
            }
            StyledText {
                width: parent.width
                text: root._hasTrack ? Player.trackArtist : qsTr("Toque para explorar")
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.small
                elide: Text.ElideRight
            }
        }
    }

    // ── Progress: fine ticks, played ones lit, a glass knob at the head ──
    Item {
        id: _progress
        anchors { left: parent.left; right: parent.right; top: _track.bottom; topMargin: Tokens.spacing.medium }
        height: 22
        visible: root._hasTrack

        Repeater {
            model: Math.floor(_progress.width / root._tickGap)
            Rectangle {
                required property int index
                x: index * root._tickGap
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: index * root._tickGap < _progress.width * Player.progress
                       ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3outlineVariant
            }
        }
        Rectangle {
            x: Math.max(0, Math.min(_progress.width - width, _progress.width * Player.progress - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 22; height: 22; radius: 11
            color: Colours.palette.m3surfaceContainerHighest
            border.color: Colours.palette.glassEdge
            border.width: Tokens.border.hairline
            Behavior on x { Anim { duration: 500 } }
        }
        MouseArea {
            anchors { fill: parent; topMargin: -8; bottomMargin: -8 }
            onPressed: (m) => Player.seekTo(Math.max(0, Math.min(1, m.x / width)))
            onPositionChanged: (m) => { if (pressed) Player.seekTo(Math.max(0, Math.min(1, m.x / width))) }
        }
    }

    // ── Nothing playing: a way in ────────────────────────────────────────
    IconTextButton {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: !root._hasTrack
        type: IconTextButton.Tonal
        icon: "music-note"
        text: qsTr("Explorar músicas")
        onClicked: root.opened()
    }

    // ── Transport ────────────────────────────────────────────────────────
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        spacing: Tokens.spacing.large
        visible: root._hasTrack

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            type: IconButton.Text
            icon: "skip-back"
            onClicked: Player.previous()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            type: IconButton.Filled
            icon: Player.playing ? "pause" : "play"
            iconSize: Tokens.icon.large
            padding: Tokens.padding.medium
            onClicked: Player.togglePlay()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            type: IconButton.Text
            icon: "skip-forward"
            onClicked: Player.next()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            type: IconButton.Text
            icon: "heart"
            label.color: Player.liked ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            onClicked: Player.toggleFavorite()
        }
    }
}
