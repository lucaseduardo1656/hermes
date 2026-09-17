import QtQuick
import Elise

// Indeterminate spinner — the "loading" glyph spun continuously. Stands in for
// Caelestia's components/LoadingIndicator.qml at the call sites that show a
// connecting/pairing state.
Icon {
    id: root

    property int implicitSize: 18

    name: "loading"
    color: Colours.palette.m3primary
    size: implicitSize

    RotationAnimator on rotation {
        from: 0; to: 360
        duration: 1000
        loops: Animation.Infinite
        running: root.visible
    }
}
