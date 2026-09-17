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

    // ── Scales the Caelestia tokens do not carry ────────────────────────────
    // Absorbed from the legacy Theme singleton so there is one design library
    // instead of two. Values are unchanged, so this migration is visual noise
    // free; what it buys is that a call site can no longer pick the "other"
    // scale by accident, which is how the two drifted apart in the first place.
    // Hairline separators and outlines. A genuine design token: the value is
    // shared across unrelated components and defines a look, unlike the
    // component dimensions that used to sit beside it in Theme.
    readonly property QtObject border: QtObject {
        readonly property int hairline: 1
    }

    readonly property QtObject icon: QtObject {
        readonly property int extraSmall: 14
        readonly property int small:      18
        readonly property int medium:     22
        readonly property int large:      26
        readonly property int extraLarge: 32
    }

    // Minimum touch sizes. `medium` is the floor for anything tappable while
    // driving; the smaller ones are for controls that are never the primary
    // target of a glanced-at tap.
    readonly property QtObject control: QtObject {
        readonly property int small:      36
        readonly property int medium:     44
        readonly property int large:      56
        readonly property int extraLarge: 64
    }

    // Raw pixel sizes, for the call sites that still set font.pixelSize
    // directly rather than taking a whole font token. Kept so killing Theme
    // does not silently rescale text from px to pt — that is a visual change,
    // and it belongs in its own pass with someone looking at the screen.
    readonly property QtObject fontSize: QtObject {
        // One step larger than the monospace scale this replaced: Outfit has a
        // smaller x-height, and the panel is read at arm's length.
        readonly property int micro:   10
        readonly property int tiny:    11
        readonly property int caption: 12
        readonly property int small:   13
        readonly property int body:    14
        readonly property int label:   15
        readonly property int medium:  16
        readonly property int large:   18
        readonly property int title:   20
        readonly property int display: 26
        // Hero numerals — speed, time, temperature — set light and large, the
        // reference's signature ("78.3 %", "142,580").
        readonly property int numeral:      34
        readonly property int numeralLarge: 56
    }

    // The reference sets nothing bold: hierarchy is size and ink strength.
    // Light for large text, Normal where small text must survive the panel.
    readonly property QtObject fontWeight: QtObject {
        readonly property int hero:   Font.ExtraLight
        readonly property int title:  Font.Light
        readonly property int body:   Font.Normal
        readonly property int strong: Font.Medium
    }

    readonly property QtObject transparency: QtObject {
        readonly property bool enabled: false
        readonly property real base:    1.0
        readonly property real layers:  1.0
        // Frosted glass over the map. Off falls back to translucent surfaces
        // (Glass.qml) — the switch to reach for if the Pi drops frames.
        readonly property bool glass:   !root.nothing
    }

    readonly property QtObject anim: QtObject {
        // Every duration is gated on the user's animation preference, which the
        // legacy Theme did and this did not — so turning animations off left
        // half the UI still animating depending on which scale a component
        // happened to use.
        readonly property bool enabled: Settings.appearance.animationsEnabled
        readonly property QtObject durations: QtObject {
            readonly property int fast:       root.anim.enabled ? 150 : 0
            readonly property int slow:       root.anim.enabled ? 260 : 0
            readonly property int slower:     root.anim.enabled ? 300 : 0
            readonly property int small:      root.anim.enabled ? 200 : 0
            readonly property int normal:     root.anim.enabled ? 300 : 0
            readonly property int large:      root.anim.enabled ? 400 : 0
            readonly property int extraLarge: root.anim.enabled ? 500 : 0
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
        // UI face. Outfit for the Elise look (loaded by main.cpp from the fonts
        // dir); the Nothing language keeps its monospace.
        readonly property string family: root.nothing ? "JetBrains Mono" : "Outfit"
        readonly property QtObject body: QtObject {
            readonly property font small:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.small,  weight: Font.Normal })
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.body,   weight: Font.Normal })
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.medium, weight: Font.Normal })
        }
        // Labels carry the language. The Elise look sets them in sentence case
        // in the secondary ink; the Nothing look puts them in wide-tracked caps,
        // which on a monospace face reads as instrument labelling.
        readonly property QtObject label: QtObject {
            readonly property font small:  root.nothing
                ? Qt.font({ family: root.font.family, pixelSize: 12,  letterSpacing: 1.2,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: root.font.family, pixelSize: root.fontSize.caption, weight: Font.Normal })
            readonly property font medium: root.nothing
                ? Qt.font({ family: root.font.family, pixelSize: 13, letterSpacing: 1.4,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: root.font.family, pixelSize: root.fontSize.small, weight: Font.Normal })
            readonly property font large:  root.nothing
                ? Qt.font({ family: root.font.family, pixelSize: 15, letterSpacing: 1.4,
                            capitalization: Font.AllUppercase, weight: Font.Medium })
                : Qt.font({ family: root.font.family, pixelSize: root.fontSize.body, weight: Font.Normal })
        }
        readonly property QtObject title: QtObject {
            // Light and large for Elise; heavier and tighter for Nothing, where
            // a bold title against a light label carries the hierarchy.
            readonly property font large:  root.nothing
                ? Qt.font({ family: root.font.family, pixelSize: 24, weight: Font.Bold, letterSpacing: -0.3 })
                : Qt.font({ family: root.font.family, pixelSize: root.fontSize.display, weight: Font.Light })
            readonly property font medium: root.nothing
                ? Qt.font({ family: root.font.family, pixelSize: 20, weight: Font.Bold, letterSpacing: -0.2 })
                : Qt.font({ family: root.font.family, pixelSize: root.fontSize.title, weight: Font.Light })
            readonly property var builders: ({
                medium: {
                    weight: function (w) {
                        return { build: function () {
                            return Qt.font({ family: root.font.family,
                                             pixelSize: root.fontSize.large,
                                             weight: root.nothing ? w : Font.Light }); } };
                    }
                }
            })
        }
        readonly property QtObject numeral: QtObject {
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.numeral,      weight: Font.ExtraLight })
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.numeralLarge, weight: Font.ExtraLight })
        }
    }
}
