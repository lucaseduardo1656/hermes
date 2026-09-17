pragma Singleton
import QtQuick
import Elise

// The design tokens: rounding / padding / spacing / sizes / type / motion /
// transparency. The member structure is Caelestia's `Caelestia.Config` Tokens,
// which the ported components reference; the values are the rebrand's
// (docs/elise/design-reference-vexto.md). There is one visual language.
QtObject {
    id: root

    // Everything measured in pixels was designed for the 1024×600 panel. On a
    // larger screen the UI scales with it instead of staying panel-sized in a
    // corner: Main binds uiScale to the window (1.0 on the panel, so the device
    // is unaffected). Text also follows the user's text size setting.
    property real uiScale: 1.0
    readonly property real textScale: uiScale * Settings.appearance.textScale
    function px(v) { return Math.round(v * uiScale) }
    function pt(v) { return Math.round(v * textScale) }

    // Generous radii: every surface in the reference is rounded, and nested
    // surfaces step down (panel → card → control).
    readonly property QtObject rounding: QtObject {
        readonly property int none:                 0
        readonly property int extraSmall:           root.px(4)
        readonly property int small:                root.px(8)
        readonly property int medium:               root.px(12)
        readonly property int large:                root.px(16)
        readonly property int largeIncreased:       root.px(20)
        readonly property int extraLarge:           root.px(28)
        readonly property int extraLargeIncreased:  root.px(32)
        readonly property int extraExtraLarge:      root.px(48)
        readonly property int full:                 9999
    }

    readonly property QtObject padding: QtObject {
        readonly property int extraSmall:           root.px(4)
        readonly property int small:                root.px(8)
        readonly property int medium:               root.px(12)
        readonly property int large:                root.px(16)
        readonly property int largeIncreased:       root.px(20)
        readonly property int extraLarge:           root.px(28)
        readonly property int extraLargeIncreased:  root.px(32)
        readonly property int extraExtraLarge:      root.px(48)
    }

    readonly property QtObject spacing: QtObject {
        readonly property int extraSmall:           root.px(4)
        readonly property int small:                root.px(8)
        readonly property int medium:               root.px(12)
        readonly property int large:                root.px(16)
        readonly property int largeIncreased:       root.px(20)
        readonly property int extraLarge:           root.px(28)
        readonly property int extraLargeIncreased:  root.px(32)
        readonly property int extraExtraLarge:      root.px(48)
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
        readonly property int extraSmall: root.px(14)
        readonly property int small:      root.px(18)
        readonly property int medium:     root.px(22)
        readonly property int large:      root.px(26)
        readonly property int extraLarge: root.px(32)
    }

    // Minimum touch sizes. `medium` is the floor for anything tappable while
    // driving; the smaller ones are for controls that are never the primary
    // target of a glanced-at tap.
    readonly property QtObject control: QtObject {
        readonly property int small:      root.px(36)
        readonly property int medium:     root.px(44)
        readonly property int large:      root.px(56)
        readonly property int extraLarge: root.px(64)
    }

    // Raw pixel sizes, for the call sites that still set font.pixelSize
    // directly rather than taking a whole font token. Kept so killing Theme
    // does not silently rescale text from px to pt — that is a visual change,
    // and it belongs in its own pass with someone looking at the screen.
    readonly property QtObject fontSize: QtObject {
        // One step larger than the monospace scale this replaced: Outfit has a
        // smaller x-height, and the panel is read at arm's length.
        readonly property int micro:   root.pt(10)
        readonly property int tiny:    root.pt(11)
        readonly property int caption: root.pt(12)
        readonly property int small:   root.pt(13)
        readonly property int body:    root.pt(14)
        readonly property int label:   root.pt(15)
        readonly property int medium:  root.pt(16)
        readonly property int large:   root.pt(18)
        readonly property int title:   root.pt(20)
        readonly property int display: root.pt(26)
        // Hero numerals — speed, time, temperature — set light and large, the
        // reference's signature ("78.3 %", "142,580").
        readonly property int numeral:      root.pt(34)
        readonly property int numeralLarge: root.pt(56)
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
        readonly property bool glass:   true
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
        // UI face: Outfit, loaded by main.cpp from the fonts dir.
        readonly property string family: "Outfit"
        readonly property QtObject body: QtObject {
            readonly property font small:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.small,  weight: Font.Normal })
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.body,   weight: Font.Normal })
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.medium, weight: Font.Normal })
        }
        // Labels: sentence case, normal tracking, set in the secondary ink by
        // the call site.
        readonly property QtObject label: QtObject {
            readonly property font small:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.caption, weight: Font.Normal })
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.small,   weight: Font.Normal })
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.body,    weight: Font.Normal })
        }
        // Titles are light and large: nothing in the reference is bold.
        readonly property QtObject title: QtObject {
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.display, weight: Font.Light })
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.title,   weight: Font.Light })
        }
        readonly property QtObject numeral: QtObject {
            readonly property font medium: Qt.font({ family: root.font.family, pixelSize: root.fontSize.numeral,      weight: Font.ExtraLight })
            readonly property font large:  Qt.font({ family: root.font.family, pixelSize: root.fontSize.numeralLarge, weight: Font.ExtraLight })
        }
    }
}
