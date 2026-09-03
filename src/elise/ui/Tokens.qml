pragma Singleton
import QtQuick
import Elise

// Port of Caelestia's `Caelestia.Config` Tokens (a compiled module upstream),
// reimplemented as a QML singleton with the same member structure the ported
// components reference: rounding / padding / spacing / anim (durations +
// easings) / font / transparency. Material 3 Expressive values.
QtObject {
    id: root

    // Which visual language is active. Everything below branches on this
    // rather than being replaced, so the two can be compared on the device
    // without a redeploy.
    readonly property bool nothing: System.designKey === "nothing"

    // Real Caelestia token values (plugin/src/Caelestia/Config/tokens.hpp),
    // with a squared variant. Material 3 is built on generous radii; the
    // Nothing language is the opposite — corners are near-square and the
    // hierarchy is carried by contrast and type instead of by shape.
    //
    // scale is a global multiplier the components already respect: ButtonBase
    // uses it for its pill radius and StyledSwitch switches to SquareCap when
    // it hits zero, so setting it here squares the controls too.
    readonly property QtObject rounding: QtObject {
        readonly property real scale:               root.nothing ? 0.0 : 1.0
        readonly property int none:                 0
        readonly property int extraSmall:           root.nothing ? 0  : 4
        readonly property int small:                root.nothing ? 0  : 8
        readonly property int medium:               root.nothing ? 2  : 12
        readonly property int large:                root.nothing ? 2  : 16
        readonly property int largeIncreased:       root.nothing ? 3  : 20
        readonly property int extraLarge:           root.nothing ? 4  : 28
        readonly property int extraLargeIncreased:  root.nothing ? 4  : 32
        readonly property int extraExtraLarge:      root.nothing ? 6  : 48
        readonly property int full:                 root.nothing ? 6  : 9999
    }

    readonly property QtObject padding: QtObject {
        readonly property int extraSmall:           4
        readonly property int small:                8
        readonly property int medium:               12
        readonly property int large:                16
        readonly property int largeIncreased:       20
        readonly property int extraLarge:           28
        readonly property int extraLargeIncreased:  32
        readonly property int extraExtraLarge:      48
    }

    readonly property QtObject spacing: QtObject {
        readonly property int extraSmall:           4
        readonly property int small:                8
        readonly property int medium:               12
        readonly property int large:                16
        readonly property int largeIncreased:       20
        readonly property int extraLarge:           28
        readonly property int extraLargeIncreased:  32
        readonly property int extraExtraLarge:      48
    }

    readonly property QtObject transparency: QtObject {
        readonly property bool enabled: false
        readonly property real base:    1.0
        readonly property real layers:  1.0
    }

    readonly property QtObject anim: QtObject {
        readonly property QtObject durations: QtObject {
            readonly property int small:      200
            readonly property int normal:     300
            readonly property int large:      400
            readonly property int extraLarge: 500
            readonly property int expressiveFastSpatial:    350
            readonly property int expressiveDefaultSpatial: 500
            readonly property int expressiveSlowSpatial:    650
            readonly property int expressiveFastEffects:    150
            readonly property int expressiveDefaultEffects: 200
            readonly property int expressiveSlowEffects:    300
        }
        // Material 3 easing curves (cubic bezier control points, ending at 1,1).
        readonly property var standard:      ({ type: Easing.BezierSpline, bezierCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0] })
        readonly property var standardAccel: ({ type: Easing.BezierSpline, bezierCurve: [0.3, 0.0, 1.0, 1.0, 1.0, 1.0] })
        readonly property var standardDecel: ({ type: Easing.BezierSpline, bezierCurve: [0.0, 0.0, 0.0, 1.0, 1.0, 1.0] })
        readonly property var emphasized:    ({ type: Easing.BezierSpline, bezierCurve: [0.3, 0.0, 0.0, 1.0, 1.0, 1.0] })
        readonly property var emphasizedAccel: ({ type: Easing.BezierSpline, bezierCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0] })
        readonly property var emphasizedDecel: ({ type: Easing.BezierSpline, bezierCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0] })
        readonly property var expressiveFastSpatial:    standard
        readonly property var expressiveDefaultSpatial: emphasized
        readonly property var expressiveSlowSpatial:    emphasized
        readonly property var expressiveFastEffects:    standard
        readonly property var expressiveDefaultEffects: standard
        readonly property var expressiveSlowEffects:    standard
    }

    readonly property QtObject font: QtObject {
        // UI text family (Caelestia uses JetBrains Mono).
        readonly property string family: "JetBrains Mono"
        readonly property QtObject body: QtObject {
            readonly property font small:  Qt.font({ family: "JetBrains Mono", pointSize: 11 })
            readonly property font medium: Qt.font({ family: "JetBrains Mono", pointSize: 13 })
            readonly property font large:  Qt.font({ family: "JetBrains Mono", pointSize: 15 })
        }
        // Labels carry the language. Material sets them in sentence case at
        // normal tracking; the Nothing look puts them in wide-tracked caps,
        // which on a monospace face reads as instrument labelling rather than
        // as phone UI — and stays legible at a glance, which is the whole job
        // on a dashboard.
        readonly property QtObject label: QtObject {
            readonly property font small:  root.nothing
                ? Qt.font({ family: "JetBrains Mono", pointSize: 9,  letterSpacing: 1.2,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: "JetBrains Mono", pointSize: 9 })
            readonly property font medium: root.nothing
                ? Qt.font({ family: "JetBrains Mono", pointSize: 10, letterSpacing: 1.4,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: "JetBrains Mono", pointSize: 10 })
            readonly property font large:  root.nothing
                ? Qt.font({ family: "JetBrains Mono", pointSize: 11, letterSpacing: 1.4,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: "JetBrains Mono", pointSize: 11 })
        }
        readonly property QtObject icon: QtObject {
            readonly property font small:  Qt.font({ family: "Material Symbols Rounded", pointSize: 16 })
            readonly property font medium: Qt.font({ family: "Material Symbols Rounded", pointSize: 20 })
            readonly property font large:  Qt.font({ family: "Material Symbols Rounded", pointSize: 28 })
            function size(pt) { return Qt.font({ family: "Material Symbols Rounded", pointSize: pt }); }
        }
        // Fluent font builders (upstream Tokens.font.title.builders.*). Each
        // builder exposes weight(w).build() → a `font` value.
        readonly property QtObject title: QtObject {
            // Heavier, slightly tighter. The contrast between a bold title and
            // a light wide-tracked label is what carries hierarchy once the
            // radii and the colour are gone.
            readonly property font large:  root.nothing
                ? Qt.font({ family: "JetBrains Mono", pointSize: 18, weight: Font.Bold, letterSpacing: -0.3 })
                : Qt.font({ family: "JetBrains Mono", pointSize: 18, weight: Font.Medium })
            readonly property font medium: root.nothing
                ? Qt.font({ family: "JetBrains Mono", pointSize: 15, weight: Font.Bold, letterSpacing: -0.2 })
                : Qt.font({ family: "JetBrains Mono", pointSize: 15, weight: Font.Medium })
            readonly property var builders: ({
                medium: {
                    weight: function (w) {
                        return { build: function () { return Qt.font({ family: "JetBrains Mono", pointSize: 16, weight: w }); } };
                    }
                }
            })
        }
    }
}
