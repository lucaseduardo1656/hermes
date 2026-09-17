import QtQuick
import QtQuick.Shapes
import Elise

// Paints `color` over the four corners outside a rounded rectangle of
// `radius` — rounding whatever sits underneath without clipping it. For live
// content (the map) a real rounded clip would need a full-size layer.
Shape {
    id: root

    property real  radius: Tokens.rounding.extraLarge
    property color color: Colours.palette.m3background

    preferredRendererType: Shape.CurveRenderer
    // Nothing to catch: taps go through to the map.
    enabled: false

    component Corner: ShapePath {
        id: corner
        // Corner point and the direction the rounded edge bows away from it.
        property real cx
        property real cy
        property real sx
        property real sy
        strokeWidth: -1
        fillColor: root.color
        startX: cx; startY: cy
        PathLine { x: corner.cx + corner.sx * root.radius; y: corner.cy }
        PathArc {
            x: corner.cx; y: corner.cy + corner.sy * root.radius
            radiusX: root.radius; radiusY: root.radius
            direction: corner.sx * corner.sy > 0 ? PathArc.Counterclockwise : PathArc.Clockwise
        }
        PathLine { x: corner.cx; y: corner.cy }
    }

    Corner { cx: 0;          cy: 0;           sx: 1;  sy: 1 }
    Corner { cx: root.width; cy: 0;           sx: -1; sy: 1 }
    Corner { cx: 0;          cy: root.height; sx: 1;  sy: -1 }
    Corner { cx: root.width; cy: root.height; sx: -1; sy: -1 }
}
