pragma Singleton
import QtQuick
import Elise

// Material 3 role palette for the ported Caelestia components. Upstream
// generates this from the wallpaper (Material You); we derive a proper TONAL
// layering from our System theme so the surface-container levels and the
// primary/secondary containers are visually distinct (a flat mapping made the
// UI look wrong vs Caelestia). Works for both light and dark System themes.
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
        readonly property color background:    dark ? "#0A0A0A" : "#F5F5F5"
        readonly property color surface:       dark ? "#1C1C1C" : "#FFFFFF"
        readonly property color surface2:      dark ? "#2A2A2A" : "#EBEBEB"
        readonly property color textPrimary:   dark ? "#EAEAEA" : "#111111"
        readonly property color textSecondary: dark ? "#909090" : "#555555"
        readonly property color textMuted:     dark ? "#555555" : "#999999"
        readonly property color border:        dark ? "#2E2E2E" : "#DDDDDD"
        readonly property color danger:        "#E5484D"
        readonly property color success:       "#3DB07F"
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

    // M3 contract: a *container* is a low tone (dark in dark mode) and its
    // *on* colour is a high tone (light in dark mode), so text is always legible.
    // `_container` keeps the surface base and only lightly tints toward accent;
    // `_onContainer` rides the text colour with a faint accent tint. This holds
    // the same contrast Caelestia gets from a generated scheme, with our static
    // accent.
    // The whole palette funnels through these two, so gating them here is what
    // turns the UI monochrome — every container and its on-colour follows,
    // without touching a single call site.
    //
    // Material tints every surface with the accent, which is what gives it the
    // familiar coloured-card look. The Nothing language does the opposite: the
    // surfaces are neutral greys and the accent is spent only where it means
    // something — a primary action, an alert. Colour stops being decoration
    // and becomes signal, which on a dashboard is worth more than it sounds.
    readonly property bool nothing: System.designKey === "nothing"

    function _container(tint) {
        return root.nothing ? root._mix(root._base.surface2, root._base.textPrimary, 0.06)
                            : root._mix(root._base.surface2, tint, root.light ? 0.42 : 0.22);
    }
    function _onContainer(tint) {
        return root.nothing ? root._base.textPrimary
                            : root._mix(root._base.textPrimary, tint, 0.30);
    }

    readonly property QtObject palette: QtObject {
        // Primary (accent)
        readonly property color m3primary:              root._base.accent
        readonly property color m3onPrimary:            root._mix(root._base.accent, "#000000", 0.78)
        readonly property color m3primaryContainer:     root._container(root._base.accent)
        readonly property color m3onPrimaryContainer:   root._onContainer(root._base.accent)
        readonly property color m3inversePrimary:       root._base.accentDim
        // Secondary (muted accent tonal — used for active nav item / containers)
        readonly property color m3secondary:            root.nothing
            ? root._mix(root._base.surface, root._base.textPrimary, 0.62)
            : root._mix(root._base.accent, root._base.textPrimary, 0.10)
        readonly property color m3onSecondary:          root._mix(root._base.accent, "#000000", 0.78)
        readonly property color m3secondaryContainer:   root._container(root._base.accent)
        readonly property color m3onSecondaryContainer: root._onContainer(root._base.accent)
        // Tertiary (reuse accent)
        readonly property color m3tertiary:             root.nothing
            ? root._mix(root._base.surface, root._base.textPrimary, 0.62)
            : root._base.accent
        readonly property color m3onTertiary:           root._mix(root._base.accent, "#000000", 0.78)
        readonly property color m3tertiaryContainer:    root._container(root._base.accent)
        readonly property color m3onTertiaryContainer:  root._onContainer(root._base.accent)
        // Surfaces — distinct elevation ladder
        readonly property color m3background:           root._base.background
        readonly property color m3onBackground:         root._base.textPrimary
        readonly property color m3surface:              root._base.surface
        readonly property color m3surfaceDim:           root._base.background
        readonly property color m3surfaceBright:        root._tone(0.12)
        readonly property color m3surfaceContainerLowest: root._base.background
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
    }
}
