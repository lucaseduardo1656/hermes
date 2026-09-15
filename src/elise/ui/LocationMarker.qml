import QtQuick
import QtQuick.Shapes
import Elise

// The car's position on the map in one of three styles, with a heading
// chevron or arrow when the heading is known and an accuracy ring.
Item {
    id: root
    property int markerStyle: 0
    property bool headingValid: false
    // Screen-space heading: the course minus the map bearing.
    property real headingAngle: 0
    // Accuracy radius in pixels at the current map scale.
    property real accuracyPx: 0
    signal tapped()

    width: 64; height: 64

    // ── Style 0: classic dot + chevron ───────────────────────────
    Item {
        visible: root.markerStyle === 0
        anchors.fill: parent

        Rectangle {
            readonly property real _r: root.accuracyPx
            anchors.centerIn: parent
            width: _r * 2; height: _r * 2; radius: _r
            color: Colours.palette.m3primary; opacity: 0.15
            visible: _r > 18
        }
        Item {
            anchors.centerIn: parent; width: 64; height: 64
            rotation: root.headingValid ? root.headingAngle : 0
            visible: root.headingValid
            Shape { anchors.fill: parent
                ShapePath { fillColor: Colours.map.markerOutline; strokeColor: "transparent"
                    PathMove { x:32; y: 4 } PathLine { x:40; y:23 }
                    PathLine { x:32; y:18 } PathLine { x:24; y:23 }
                    PathLine { x:32; y: 4 } } }
        }
        Rectangle { anchors.centerIn: parent; width:28; height:28; radius:14; color:Colours.map.markerOutline }
        Rectangle { anchors.centerIn: parent; width:22; height:22; radius:11; color:Colours.palette.m3primary }
    }

    // ── Style 1: pulse beacon ─────────────────────────────────────
    Item {
        visible: root.markerStyle === 1
        anchors.fill: parent

        Rectangle {
            anchors.centerIn: parent; width:22; height:22; radius:11
            color:"transparent"; border.color:Colours.palette.m3primary; border.width:2
            SequentialAnimation on scale { loops:Animation.Infinite
                NumberAnimation { from:1; to:3.2; duration:1300; easing.type:Easing.OutQuad }
                PauseAnimation  { duration:400 } }
            SequentialAnimation on opacity { loops:Animation.Infinite
                NumberAnimation { from:0.75; to:0; duration:1300; easing.type:Easing.OutQuad }
                PauseAnimation  { duration:400 } }
        }
        Item {
            anchors.centerIn: parent; width:64; height:64
            rotation: root.headingValid ? root.headingAngle : 0
            visible: root.headingValid
            Shape { anchors.fill: parent
                ShapePath { fillColor:Colours.map.markerOutline; strokeColor:"transparent"
                    PathMove { x:32; y: 4 } PathLine { x:40; y:23 }
                    PathLine { x:32; y:18 } PathLine { x:24; y:23 }
                    PathLine { x:32; y: 4 } } }
        }
        Rectangle { anchors.centerIn: parent; width:20; height:20; radius:10; color:Colours.map.markerOutline }
        Rectangle { anchors.centerIn: parent; width:14; height:14; radius: 7; color:Colours.palette.m3primary }
    }

    // ── Style 2: navigation arrow ─────────────────────────────────
    Item {
        visible: root.markerStyle === 2
        anchors.fill: parent

        // The arrow is drawn in screen space over a map that
        // rotates under it, so subtracting the map bearing is what
        // keeps it aimed at a real direction on the ground rather
        // than following the camera.
        //
        // With no heading there is nothing to aim at. Rotating to
        // 0 would point it at the top of the screen — which reads
        // as "you are facing whichever way you just turned the
        // map", the one thing it must never claim. Fall back to a
        // plain dot: position known, heading not.
        Item {
            anchors.fill: parent
            visible: root.headingValid
            rotation: root.headingAngle
            Shape {
                anchors.fill: parent
                ShapePath {
                    fillColor: Colours.palette.m3primary; strokeColor:Colours.map.markerOutline; strokeWidth:2
                    PathMove { x:32; y: 5 }
                    PathLine { x:50; y:52 }
                    PathLine { x:32; y:40 }
                    PathLine { x:14; y:52 }
                    PathLine { x:32; y: 5 }
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            visible: !root.headingValid
            width: 26; height: 26; radius: 13
            color: Colours.palette.m3primary
            border.color: Colours.map.markerOutline; border.width: 2
        }
    }

    // Tap → open style picker
    MouseArea {
        anchors.fill: parent
        onClicked: root.tapped()
    }
}
