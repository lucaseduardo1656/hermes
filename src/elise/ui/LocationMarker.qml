import QtQuick
import QtQuick.Shapes
import Elise

// The car's position on the map: the reference's frosted puck with a white
// arrow, inside a dashed range ring. Tapping it recentres.
Item {
    id: root
    property bool headingValid: false
    // Screen-space heading: the course minus the map bearing.
    property real headingAngle: 0
    // Accuracy radius in pixels at the current map scale.
    property real accuracyPx: 0
    signal tapped()

    width: 64; height: 64

    // A frosted disc with a white arrow, inside a dashed range ring (the fix
    // accuracy, never drawn smaller than the ring around the puck). Not real
    // glass: the backdrop captures the map, puck included, so sampling it here
    // would feed the puck back into itself.
    Item {
        anchors.fill: parent

        Shape {
            id: _range
            readonly property real _r: Math.max(root.accuracyPx, 52)
            anchors.centerIn: parent
            width: _r * 2; height: _r * 2
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Colours.map.puckRange
                strokeColor: Colours.map.markerOutline
                strokeWidth: 1.2
                strokeStyle: ShapePath.DashLine
                dashPattern: [4, 4]
                PathAngleArc {
                    centerX: _range._r; centerY: _range._r
                    radiusX: _range._r - 1; radiusY: _range._r - 1
                    startAngle: 0; sweepAngle: 360
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 40; height: 40; radius: 20
            color: Colours.map.puck
            border.color: Colours.map.puckEdge
            border.width: 1
        }
        Item {
            anchors.centerIn: parent; width: 40; height: 40
            // Without a heading the arrow points up, as the reference's does.
            rotation: root.headingValid ? root.headingAngle : 0
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Colours.map.markerOutline; strokeColor: "transparent"
                    PathMove { x: 20; y: 10 } PathLine { x: 28; y: 29 }
                    PathLine { x: 20; y: 25 } PathLine { x: 12; y: 29 }
                    PathLine { x: 20; y: 10 }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.tapped()
    }
}
