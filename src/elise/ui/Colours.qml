pragma Singleton
import QtQuick
import Elise

// The role palette. Values come from the rebrand reference
// (docs/elise/design-reference-vexto.md): near-black stacked surfaces, white
// ink at three strengths, one warm accent spent on signal. Role names stay
// Material 3's so the components did not have to learn a new vocabulary.
QtObject {
    id: root

    readonly property bool light: !System.darkTheme

    // The theme's source values. They were QColor properties on the C++
    // SystemController, readable by any component — so components did read
    // them, bypassing the roles below. System now holds theme state only (dark,
    // accent key, design); every colour starts here.
    readonly property var _accentOption: {
        const opts = System.accentOptions
        for (let i = 0; i < opts.length; ++i)
            if (opts[i].key === System.accentKey)
                return opts[i]
        return opts[0]
    }
    readonly property QtObject _base: QtObject {
        readonly property bool dark: System.darkTheme
        // Dark values are measured from the reference; light is the old
        // palette, unreachable while the product is dark only.
        readonly property color background:    dark ? "#080808" : "#F5F5F5"
        readonly property color panel:         dark ? "#161717" : "#EDEDED"
        readonly property color surface:       dark ? "#1C1D1E" : "#FFFFFF"
        readonly property color surface2:      dark ? "#2E2F31" : "#EBEBEB"
        readonly property color textPrimary:   dark ? "#F8F8F8" : "#111111"
        readonly property color textSecondary: dark ? "#9B9B9B" : "#555555"
        readonly property color textMuted:     dark ? "#777879" : "#999999"
        // Hairlines are ink at low alpha rather than a grey, so the same
        // outline reads on a card, on glass and on the map.
        readonly property color border:        dark ? Qt.rgba(1, 1, 1, 0.10) : "#DDDDDD"
        readonly property color danger:        "#FF0000"
        readonly property color success:       "#62C75C"
        readonly property color accent:        root._accentOption.color
        readonly property color accentDim:     root._accentOption.dim
    }

    function _mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t, 1);
    }
    // Higher container levels move toward the ink (lighter in dark, darker in
    // light) — the M3 surface-container elevation ladder.
    function _tone(t) { return _mix(root._base.surface, root._base.textPrimary, t); }

    // Elevation tint: raise a colour toward the ink by `n` steps.
    function layer(c, n) { return _mix(c, root._base.textPrimary, n * 0.018); }

    readonly property QtObject transparency: QtObject {
        readonly property bool enabled: false
        readonly property real base:    1.0
        readonly property real layers:  1.0
    }
    readonly property QtObject tPalette: palette

    // A *container* is a low tone and its *on* colour a high tone, so text on
    // it is always legible. Containers stay near-neutral — a warm dark brown for
    // the accent, a dark red for errors (the reference's alert card, #3A2E2D) —
    // and the ink is never tinted.
    function _container(tint) {
        return root._mix(root._base.surface2, tint, 0.07);   // #3C2C2D for red
    }
    function _onContainer(tint) {
        return root._base.textPrimary;
    }

    readonly property QtObject palette: QtObject {
        // Primary (accent)
        readonly property color m3primary:              root._base.accent
        // The reference sets ink on the accent in its deep black, #040505.
        readonly property color m3onPrimary:            "#040505"
        readonly property color m3primaryContainer:     root._container(root._base.accent)
        readonly property color m3onPrimaryContainer:   root._onContainer(root._base.accent)
        readonly property color m3inversePrimary:       root._base.accentDim
        // Secondary is neutral: the reference's active tab is a raised grey
        // pill, not a tinted one. It carries selection, not brand.
        readonly property color m3secondary:            root._base.textSecondary
        readonly property color m3onSecondary:          root._base.background
        readonly property color m3secondaryContainer:   root._tone(0.06)
        readonly property color m3onSecondaryContainer: root._base.textPrimary
        // Tertiary (reuse accent)
        readonly property color m3tertiary:             root._base.accent
        readonly property color m3onTertiary:           "#040505"
        readonly property color m3tertiaryContainer:    root._container(root._base.accent)
        readonly property color m3onTertiaryContainer:  root._onContainer(root._base.accent)
        // Surfaces — distinct elevation ladder
        readonly property color m3background:           root._base.background
        readonly property color m3onBackground:         root._base.textPrimary
        readonly property color m3surface:              root._base.surface
        readonly property color m3surfaceDim:           root._base.background
        readonly property color m3surfaceBright:        root._tone(0.12)
        readonly property color m3surfaceContainerLowest: root._base.panel
        readonly property color m3surfaceContainerLow:  root._tone(0.02)
        readonly property color m3surfaceContainer:     root._tone(0.04)
        readonly property color m3surfaceContainerHigh: root._tone(0.07)
        readonly property color m3surfaceContainerHighest: root._tone(0.10)
        readonly property color m3surfaceVariant:       root._tone(0.06)
        readonly property color m3onSurface:            root._base.textPrimary
        readonly property color m3onSurfaceVariant:     root._base.textSecondary
        readonly property color m3inverseSurface:       root._base.textPrimary
        readonly property color m3inverseOnSurface:     root._base.surface
        // Outline / utility
        readonly property color m3outline:              root._base.textMuted
        readonly property color m3outlineVariant:       root._base.border
        readonly property color m3error:                root._base.danger
        readonly property color m3onError:              "#ffffff"
        readonly property color m3errorContainer:       root._container(root._base.danger)
        readonly property color m3onErrorContainer:     root._onContainer(root._base.danger)
        readonly property color m3success:              root._base.success
        // Not Material roles, and named so nobody mistakes them for one.
        // primaryPressed is the pressed tone each accent preset defines by
        // hand (it hid behind m3inversePrimary before). pressedOverlay tints
        // whatever sits under a pressed row: it was plain white in both themes,
        // invisible on light surfaces; onSurface keeps the dark look exactly.
        readonly property color primaryPressed:         root._base.accentDim
        readonly property color pressedOverlay:         Qt.alpha(m3onSurface, 0.07)
        // Glass: what floats on the map. A neutral white veil over the blurred
        // map (so it reads green on forest, blue on water) with a lit edge.
        readonly property color glassTint:              Qt.rgba(1, 1, 1, 0.08)
        readonly property color glassTintPressed:       Qt.rgba(1, 1, 1, 0.18)
        readonly property color glassFallback:          Qt.rgba(0.11, 0.114, 0.118, 0.86)
        readonly property color glassEdge:              Qt.rgba(1, 1, 1, 0.16)
        // Glass that carries text — search, results — needs a heavier veil
        // than a button does, or the map competes with the words.
        readonly property color glassDense:             Qt.rgba(0.043, 0.047, 0.047, 0.82)
        readonly property color glassDensePressed:      Qt.rgba(0.08, 0.085, 0.085, 0.88)
        // A visible edge for glass that must read on a low-contrast panel,
        // where the frosting itself barely shows.
        readonly property color glassOutline:           Qt.rgba(1, 1, 1, 0.22)
        // The dashboard panel: a dark veil over the map, and the translucent
        // cards that sit on it.
        readonly property color panelGlass:             Qt.rgba(0.043, 0.047, 0.047, 0.62)
        readonly property color panelCard:              Qt.alpha(root._base.surface, 0.72)
        // The reference dims the less-significant digits of a number.
        readonly property color numeralDim:             root._base.textMuted
        readonly property color m3shadow:               "#000000"
        readonly property color m3scrim:                "#000000"
    }

    // Colours that belong to the world rather than to the theme. A speed-limit
    // sign is white with a red ring whatever the accent is, and pins sit on map
    // tiles, not on our surfaces — so these are deliberately NOT derived from
    // the palette. Named here so a rebrand can see them and leave them alone.
    readonly property QtObject map: QtObject {
        readonly property color markerOutline:   "#FFFFFF"   // pins, POI markers, location marker
        readonly property color markerShadow:    "#40000000"
        readonly property color pin:             "#D32F2F"   // a dropped pin
        readonly property color signFace:        "#FFFFFF"   // regulatory speed-limit sign
        readonly property color signRing:        "#D32F2F"
        readonly property color signText:        "#111111"
        readonly property color cameraFace:      "#222222"   // speed cameras: amber on black
        readonly property color cameraAccent:    "#FFC107"
        readonly property color cameraText:      "#FFFFFF"
        readonly property color attribution:     "#FFFFFF"
        readonly property color attributionHalo: "#000000"
        readonly property color route:           "#F8F8F8"   // active route, white on a dark casing
        readonly property color routeCasing:     "#99000000"
        readonly property color puck:            "#8C9A9E98"   // frosted location disc
        readonly property color puckEdge:        "#59FFFFFF"
        readonly property color puckRange:       "#14FFFFFF"   // inside the dashed range ring
        readonly property color poiDisc:         "#E6E8E6"     // POI marker: light disc,
        readonly property color poiGlyph:        "#1C1D1E"     // dark glyph,
        readonly property color poiRing:         "#40E6E8E6"   // soft ring around it
    }
}
