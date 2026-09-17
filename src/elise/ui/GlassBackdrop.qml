import QtQuick
import QtQuick.Effects
import Elise

// The blurred copy of the map every Glass item shows through.
//
// One capture and one blur for the whole map, whatever the number of glass
// surfaces: each Glass samples its own rectangle of `texture` in a single
// shader pass, instead of every surface blurring the map again. The capture is
// taken at a third of the size — the blur hides the lost detail and the Pi
// saves eight ninths of the fill.
//
// Place it over the same area as `sourceItem` (it fills its parent), and
// give Glass items `backdrop: <this>`.
Item {
    id: root

    required property Item sourceItem
    // Radius of the frosting, in backdrop pixels (a third of screen pixels).
    property real blurMax: 32

    readonly property alias texture: _blurred

    ShaderEffectSource {
        id: _capture
        sourceItem: root.sourceItem
        textureSize: Qt.size(Math.max(1, Math.round(root.width / 3)),
                             Math.max(1, Math.round(root.height / 3)))
        live: true
        hideSource: false
        visible: false
    }

    MultiEffect {
        id: _blur
        anchors.fill: parent
        source: _capture
        blurEnabled: true
        blur: 1.0
        blurMax: root.blurMax
        autoPaddingEnabled: false
    }

    ShaderEffectSource {
        id: _blurred
        sourceItem: _blur
        textureSize: _capture.textureSize
        live: true
        hideSource: true
        visible: false
    }
}
