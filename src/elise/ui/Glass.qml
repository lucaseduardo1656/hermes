import QtQuick
import Elise

// A frosted-glass surface over the map (docs/elise/design-reference-vexto.md,
// "Surfaces and effects"). Put content inside it like a Rectangle.
//
//   Glass { backdrop: _backdrop; radius: Tokens.rounding.full; ... }
//
// Without a backdrop — or with Tokens.transparency off — it falls back to a
// translucent surface, so a component never depends on the effect to be
// legible.
Item {
    id: root

    property GlassBackdrop backdrop: null
    property real  radius: Tokens.rounding.extraLarge
    // Pressed / active states tint the veil further.
    property color tint: Colours.palette.glassTint
    property real  shade: 0.78
    // The lit rim. Off for surfaces that meet the screen edge.
    property bool  edge: true

    readonly property bool _live: backdrop !== null && Tokens.transparency.glass

    // This item's rectangle in backdrop uv. Re-evaluated when anything that
    // moves it relative to the backdrop changes: its own geometry, and the
    // container chain's, which is what animates in practice.
    function _uvRect() {
        if (!_live || backdrop.width <= 0 || backdrop.height <= 0) return Qt.rect(0, 0, 1, 1)
        const p = root.mapToItem(backdrop, 0, 0)
        return Qt.rect(p.x / backdrop.width, p.y / backdrop.height,
                       root.width / backdrop.width, root.height / backdrop.height)
    }
    property rect _uv: Qt.rect(0, 0, 1, 1)
    function _sync() { _uv = _uvRect() }
    onXChanged: _sync()
    onYChanged: _sync()
    onWidthChanged: _sync()
    onHeightChanged: _sync()
    onVisibleChanged: _sync()
    Component.onCompleted: _sync()
    // Set when the item moves by a transform or an animation the geometry
    // signals above do not see (a slide); the rect is then re-read each frame.
    property bool tracking: false
    FrameAnimation {
        running: root.tracking && root.visible && root._live
        onTriggered: root._sync()
    }
    Connections {
        target: root.parent
        function onXChanged() { root._sync() }
        function onYChanged() { root._sync() }
    }
    Connections {
        target: root.parent ? root.parent.parent : null
        function onXChanged() { root._sync() }
        function onYChanged() { root._sync() }
    }
    Connections {
        target: root.backdrop
        function onWidthChanged() { root._sync() }
        function onHeightChanged() { root._sync() }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root._live
        property variant backdrop: root._live ? root.backdrop.texture : null
        property rect  uvRect: root._uv
        property size  itemSize: Qt.size(width, height)
        property real  radius: root.radius
        property vector3d tintColor: Qt.vector3d(root.tint.r, root.tint.g, root.tint.b)
        property real  tintAlpha: root.tint.a
        property vector3d edgeColor: Qt.vector3d(Colours.palette.glassEdge.r,
                                                 Colours.palette.glassEdge.g,
                                                 Colours.palette.glassEdge.b)
        property real  edgeAlpha: root.edge ? Colours.palette.glassEdge.a : 0
        property real  shade: root.shade
        fragmentShader: "qrc:/elise/shaders/glass.frag.qsb"
    }

    Rectangle {
        anchors.fill: parent
        visible: !root._live
        radius: root.radius
        color: root.tint.a > 0.5 ? root.tint : Colours.palette.glassFallback
        border.color: Colours.palette.m3outlineVariant
        border.width: root.edge ? Tokens.border.hairline : 0
    }
}
