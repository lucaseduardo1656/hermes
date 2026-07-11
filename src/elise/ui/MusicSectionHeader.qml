import QtQuick
import Elise

// Home-feed section header (Meld NavigationTitle style): bold title left,
// optional circular play-all button right that queues the whole section.
Item {
    id: root

    property string title: ""
    property bool   showPlayAll: false

    signal playAllTapped()

    // 44px play-all button = comfortable car touch target.
    implicitHeight: 44

    Text {
        anchors {
            left: parent.left
            right: _playAll.visible ? _playAll.left : parent.right
            rightMargin: _playAll.visible ? Theme.spaceM : 0
            verticalCenter: parent.verticalCenter
        }
        text:  root.title
        color: Colours.palette.m3onSurface
        font.pixelSize: Theme.fontTitle
        font.weight:    Font.DemiBold
        elide: Text.ElideRight
    }

    Rectangle {
        id: _playAll
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width:  44
        height: 44
        radius: 22
        visible: root.showPlayAll
        color:  Colours.palette.m3surfaceContainerHigh

        SvgIcon {
            anchors.centerIn: parent
            source: "qrc:/icons/play.svg"
            color:  Colours.palette.m3onSurface
            size:   16
        }
        StateLayer {
            radius: 22
            onClicked: root.playAllTapped()
        }
    }
}
