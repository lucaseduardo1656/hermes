import QtQuick
import QtQuick.Layouts
import Elise

// Global on-screen keyboard, Tesla Model 3/Y style. Driven by the
// `Keyboard` singleton and mounted once in Main.qml.
//
// Layout: a light bottom tray holding a QWERTY block on the left and a
// permanent 3×3+0 number pad on the right (no digit toggle needed). The
// `?#&` key swaps the letter block for symbols; ⇧ shifts case. In normal
// (non-bare) mode a floating card above the tray shows the title, the live
// buffer with a blinking caret and Cancel/Confirm. In bare mode (map
// search) the card is hidden — the caller renders its own input surface.
Item {
    id: root
    anchors.fill: parent
    visible: Keyboard.active

    // ── State ───────────────────────────────────────────────────────────
    property bool _shift:   false
    property bool _symbols: false
    property bool _revealPwd: false

    // Keycap type sizes. Component geometry, like the key sizes themselves,
    // rather than a design token: they are set against the key, not the UI.
    readonly property int _keyFontPx:       Tokens.pt(23)
    readonly property int _actionKeyFontPx: Tokens.pt(18)

    Connections {
        target: Keyboard
        function onActiveChanged() {
            if (!Keyboard.active) {
                root._revealPwd = false; root._symbols = false; root._shift = false
                // Dropping the keyboard mid-phrase must not leave the mic open,
                // nor drop transcribed text into whatever opens next.
                Speech.cancel()
            }
        }
    }

    // ── Dictation ───────────────────────────────────────────────────────
    Connections {
        target: Speech
        function onTextRecognized(text) {
            if (!Keyboard.active) return
            // Space the phrase off whatever is already typed, the way a person
            // would, but never lead with one on an empty field.
            const buf = Keyboard.buffer
            const needsGap = buf.length > 0 && !buf.endsWith(" ")
            Keyboard.append(needsGap ? " " + text : text)
        }
        function onFailed(reason) {
            Notifs.notify(qsTr("Ditado"), reason, 1)
        }
    }

    // ── Layout data (ABNT2 / pt-BR) ─────────────────────────────────────
    // Each row: { indent (in key-units), keys: [...] }. Row 1 carries the
    // ç dedicated key like a physical ABNT2 board; accented vowels come from
    // long-pressing the base vowel (variant popup).
    readonly property var _letterRows: [
        { indent: 0.0, keys: ["q","w","e","r","t","y","u","i","o","p"] },
        { indent: 0.0, keys: ["a","s","d","f","g","h","j","k","l","ç"] },
        { indent: 0.0, keys: ["z","x","c","v","b","n","m","-",",","."] }
    ]
    readonly property var _symbolRows: [
        { indent: 0.0, keys: ["@","#","$","%","&","*","-","+","(",")"] },
        { indent: 0.0, keys: ["=","/","\\","'","\"",":",";","!","?","°"] },
        { indent: 0.0, keys: ["~","_","|","€","£","¢","§","ª","º","…"] }
    ]
    readonly property var _rows: _symbols ? _symbolRows : _letterRows
    function _cap(c) { return (_shift && !_symbols) ? c.toUpperCase() : c }

    // Accented variants offered on long-press (pt-BR).
    readonly property var _variantMap: ({
        "a": "áàâãä", "e": "éèêë", "i": "íìî", "o": "óòôõö",
        "u": "úùûü",  "c": "ç",    "n": "ñ"
    })
    function _variants(c) {
        const v = _variantMap[c.toLowerCase()]
        if (!v) return []
        const arr = v.split("")
        return (_shift && !_symbols) ? arr.map(function(x){ return x.toUpperCase() }) : arr
    }

    // ── Accent variant popup ────────────────────────────────────────────
    property var  _popupKeys: []
    property real _popupX: 0
    property real _popupY: 0
    property bool _popupOpen: false
    function _openVariants(keyItem, base) {
        const vs = _variants(base)
        if (vs.length === 0) return
        const p = keyItem.mapToItem(root, 0, 0)
        root._popupKeys = vs
        root._popupX = p.x + keyItem.width / 2
        root._popupY = p.y
        root._popupOpen = true
    }

    // ── Metrics / palette ───────────────────────────────────────────────
    // Key size is bounded by the 1024-px panel: QWERTY (10 + backspace) plus the
    // number pad must fit on one row, so ~58 px is the practical max here. Gaps
    // kept generous to cut mis-taps; theme-aware (was hardcoded light) + a
    // press-pop on each key for touch feedback.
    readonly property int   _keyW: Tokens.px(58)
    readonly property int   _keyH: Tokens.px(50)
    readonly property int   _gap:  Tokens.px(7)
    readonly property color _panelBg: Colours.palette.m3surfaceContainerLowest
    readonly property color _capDn:   Colours.palette.m3surfaceContainerHigh   // letter press feedback
    readonly property color _pill:    Colours.palette.m3surfaceContainerHighest // special-key fill
    readonly property color _pillDn:  Colours.palette.m3surfaceContainerHigh
    readonly property color _txt:     Colours.palette.m3onSurface
    readonly property color _txtMute: Colours.palette.m3outline
    readonly property color _accent:  Colours.palette.m3primary

    // One key. Flat (text only) by default; `pill` gives the gray fill used
    // by action keys; `active` highlights toggles (⇧, ?#&).
    component Key: Rectangle {
        id: key
        property string label:    ""
        property string icon:     ""
        property string baseChar: ""        // raw char, for accent variants
        property bool   pill:      false
        property bool   active:    false
        property real   cells:     1
        property real   fontPx:    root._keyFontPx
        property bool   enabledKey: true
        property bool   _held:     false
        signal tap()

        width:  cells * root._keyW + (cells - 1) * root._gap
        height: root._keyH
        radius: Tokens.rounding.large
        // No color animation — a fade on quick taps reads as flicker.
        color: active ? root._accent
             : !pill   ? (_a.pressed ? root._capDn : "transparent")
             :           (_a.pressed ? root._pillDn : root._pill)
        opacity: enabledKey ? 1 : 0.3

        // Press-pop feedback — the key briefly grows on touch (clear tactile
        // cue on a small touchscreen).
        scale: _a.pressed ? 1.12 : 1
        z: _a.pressed ? 2 : 0
        Behavior on scale { Anim { type: Anim.FastSpatial } }

        // Long-press affordance dot for keys with accent variants.
        Rectangle {
            visible: root._variants(key.baseChar).length > 1
            width: 5; height: 5; radius: 2.5
            color: root._txtMute
            anchors { top: parent.top; right: parent.right; margins: 5 }
        }

        Text {
            anchors.centerIn: parent
            visible: key.icon === ""
            text: key.label
            color: key.active ? Colours.palette.m3onPrimary : root._txt
            font.pixelSize: key.fontPx
            font.weight: Tokens.fontWeight.body
        }
        Icon {
            anchors.centerIn: parent
            visible: key.icon !== ""
            name: key.icon
            color:  key.active ? Colours.palette.m3onPrimary : root._txt
            size:   Tokens.icon.large
        }
        MouseArea {
            id: _a; anchors.fill: parent
            enabled: key.enabledKey
            pressAndHoldInterval: 320
            onPressAndHold: {
                if (root._variants(key.baseChar).length > 0) {
                    key._held = true
                    root._openVariants(key, key.baseChar)
                }
            }
            onClicked: {
                if (key._held) { key._held = false; return }
                key.tap()
            }
        }
    }

    // ── Dim layer (tap outside dismisses; hidden in bare mode) ───────────
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colours.palette.m3scrim, 0.5)
        visible: !Keyboard.bare
        MouseArea { anchors.fill: parent; onClicked: Keyboard.dismiss() }
    }

    // ── Floating input card (non-bare) — Caelestia dialog style ─────────
    Rectangle {
        id: _card
        visible: !Keyboard.bare
        x: (parent.width - width) / 2
        // Sit centred in the space above the tray, but never clip off the top
        // on the short 600-px panel.
        y: Math.max(Tokens.spacing.medium, (parent.height - _tray.height - height) / 2)
        width:  Math.min(parent.width - Tokens.spacing.extraLarge * 2, 400)
        height: _cardCol.implicitHeight + Tokens.padding.extraLarge * 2
        radius: Tokens.rounding.extraLarge
        color:  Colours.palette.m3surface
        border.color: Colours.palette.m3outlineVariant
        border.width: Tokens.border.hairline

        scale: Keyboard.active ? 1 : 0.7
        opacity: Keyboard.active ? 1 : 0
        Behavior on scale   { Anim {} }
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            id: _cardCol
            anchors {
                left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large
            }
            spacing: Tokens.spacing.medium

            // Lock glyph (password prompts).
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Keyboard.password
                name: "lock"
                size: Tokens.icon.extraLarge
                color: Colours.palette.m3onSurface
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Keyboard.title !== ""
                text:  Keyboard.title
                color: Colours.palette.m3onSurface
                font.pixelSize: Tokens.font.body.large.pixelSize
                font.weight: Tokens.fontWeight.body
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Keyboard.subtitle !== ""
                text:  Keyboard.subtitle
                color: Colours.palette.m3outline
                font: Tokens.font.body.small
            }

            // Input field — focus-style border, masked dots, reveal toggle.
            Rectangle {
                width: parent.width; height: 52
                anchors.topMargin: Tokens.spacing.large
                radius: Tokens.rounding.large
                color: Colours.palette.m3surfaceContainerHigh
                border.color: Colours.palette.m3primary
                border.width: 2

                Item {
                    anchors {
                        left: parent.left; leftMargin: Tokens.padding.large
                        right: _eye.left;  rightMargin: Tokens.spacing.small
                        verticalCenter: parent.verticalCenter
                    }
                    height: Tokens.fontSize.title + 4
                    clip: true

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Keyboard.buffer === ""
                        text: Keyboard.password ? "Senha" : "Texto"
                        color: Colours.palette.m3outline
                        font.pixelSize: Tokens.font.body.large.pixelSize
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Keyboard.buffer !== ""
                        readonly property bool _masked: Keyboard.password && !root._revealPwd
                        readonly property string _pre: _masked
                            ? "•".repeat(Keyboard.cursorPos)
                            : Keyboard.buffer.slice(0, Keyboard.cursorPos)
                        readonly property string _post: _masked
                            ? "•".repeat(Keyboard.buffer.length - Keyboard.cursorPos)
                            : Keyboard.buffer.slice(Keyboard.cursorPos)

                        StyledText {
                            text: parent._pre; color: Colours.palette.m3onSurface
                            font.pixelSize: Tokens.font.body.large.pixelSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            width: 2; height: Tokens.fontSize.title + 2; color: Colours.palette.m3primary
                            anchors.verticalCenter: parent.verticalCenter
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite; running: Keyboard.active
                                PauseAnimation  { duration: 550 }
                                NumberAnimation { to: 0; duration: 80 }
                                PauseAnimation  { duration: 280 }
                                NumberAnimation { to: 1; duration: 0 }
                            }
                        }
                        StyledText {
                            text: parent._post; color: Colours.palette.m3onSurface
                            font.pixelSize: Tokens.font.body.large.pixelSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                IconButton {
                    id: _eye
                    anchors { right: parent.right; rightMargin: Tokens.spacing.extraSmall
                              verticalCenter: parent.verticalCenter }
                    visible: Keyboard.password
                    isRound: true
                    type: IconButton.Text
                    icon: root._revealPwd ? "eye-off" : "eye"
                    onClicked: root._revealPwd = !root._revealPwd
                }
            }

            RowLayout {
                width: parent.width
                anchors.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.medium

                TextButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 48
                    type: TextButton.Tonal
                    inactiveColour: Colours.palette.m3secondaryContainer
                    inactiveOnColour: Colours.palette.m3onSecondaryContainer
                    text: "Cancelar"
                    onClicked: Keyboard.dismiss()
                }
                TextButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 48
                    type: TextButton.Filled
                    text: Keyboard.password ? "Conectar" : "Confirmar"
                    enabled: !Keyboard.password || Keyboard.buffer.length > 0
                    onClicked: Keyboard.submit()
                }
            }
        }
    }

    // ── Key tray ────────────────────────────────────────────────────────
    Rectangle {
        id: _tray
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: _trayRow.height + Tokens.spacing.large * 2
        onHeightChanged: Keyboard.trayHeight = height
        Component.onCompleted: Keyboard.trayHeight = height
        color: root._panelBg
        topLeftRadius: Tokens.rounding.extraLarge
        topRightRadius: Tokens.rounding.extraLarge

        MouseArea { anchors.fill: parent; onClicked: {} }   // block dim dismissal

        Row {
            id: _trayRow
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Tokens.spacing.large }
            spacing: Tokens.spacing.largeIncreased

            // ── QWERTY block ──────────────────────────────────────────────
            Column {
                spacing: root._gap

                // Letter rows + trailing action key (backspace / enter).
                Repeater {
                    model: root._rows
                    Row {
                        required property var modelData
                        required property int index
                        spacing: root._gap

                        Item { width: modelData.indent * (root._keyW + root._gap); height: 1 }

                        Repeater {
                            model: modelData.keys
                            Key {
                                required property string modelData
                                label:    root._cap(modelData)
                                baseChar: modelData
                                onTap: Keyboard.append(label)
                            }
                        }

                        // backspace on row 0, enter on row 1
                        Key {
                            visible: index === 0
                            icon: "backspace"
                            pill: true; cells: 1.6
                            onTap: Keyboard.backspace()
                        }
                        Key {
                            visible: index === 1
                            label: "Enter"; fontPx: root._actionKeyFontPx
                            pill: true; cells: 2.0
                            onTap: Keyboard.submit()
                        }
                    }
                }

                // Bottom row: shift · globe · mic · space · ?#& · ◀ · ▶
                Row {
                    spacing: root._gap

                    Key { icon: "shift"; pill: true; cells: 1.4
                          active: root._shift && !root._symbols
                          onTap: root._shift = !root._shift }
                    Key { icon: "globe"; pill: true; enabledKey: false }
                    // Dictation. Greyed out when there is no mic, no engine or no
                    // model — Speech.unavailableReason says which.
                    Key {
                        icon: "mic"; pill: true
                        enabledKey: Speech.available && !Speech.busy
                        active: Speech.listening || Speech.busy
                        onTap: Speech.toggle()

                        // Live input level. Without it there is no way to tell
                        // "listening and hearing you" from "listening to silence",
                        // which is the difference between waiting and giving up.
                        Rectangle {
                            anchors.centerIn: parent
                            visible: Speech.listening
                            z: -1
                            width: parent.width * (0.45 + 0.55 * Speech.level)
                            height: width
                            radius: width / 2
                            color: Colours.palette.m3onPrimary
                            opacity: 0.25
                            Behavior on width { Anim { type: Anim.FastSpatial } }
                        }
                    }
                    Key { label: ""; pill: true; cells: 4.6; onTap: Keyboard.append(" ") }
                    Key { label: "?#&"; fontPx: root._actionKeyFontPx; pill: true; cells: 1.4; active: root._symbols
                          onTap: root._symbols = !root._symbols }
                    Key { icon: "chevron-left";  pill: true; onTap: Keyboard.cursorLeft() }
                    Key { icon: "chevron-right"; pill: true; onTap: Keyboard.cursorRight() }
                }
            }

            // ── Number pad ────────────────────────────────────────────────
            Column {
                spacing: root._gap

                Repeater {
                    model: [["1","2","3"], ["4","5","6"], ["7","8","9"]]
                    Row {
                        required property var modelData
                        spacing: root._gap
                        Repeater {
                            model: modelData
                            Key {
                                required property string modelData
                                label: modelData
                                onTap: Keyboard.append(label)
                            }
                        }
                    }
                }
                Key { label: "0"; cells: 3; onTap: Keyboard.append("0") }
            }
        }
    }

    // ── Accent variant popup (long-press a vowel / c / n) ───────────────
    Item {
        anchors.fill: parent
        visible: root._popupOpen
        z: 50

        // Tap anywhere outside the strip closes without inserting.
        MouseArea { anchors.fill: parent; onClicked: root._popupOpen = false }

        Rectangle {
            x: Math.max(8, Math.min(root._popupX - width / 2, root.width - width - 8))
            y: root._popupY - height - 8
            width: _vRow.width + 12; height: root._keyH + 12
            radius: 12
            color: Colours.palette.m3surfaceContainerHighest
            border.color: root._pill; border.width: 1

            Row {
                id: _vRow
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: root._popupKeys
                    Rectangle {
                        required property string modelData
                        width: root._keyW; height: root._keyH; radius: 10
                        color: _vArea.pressed ? root._capDn : "transparent"
                        Text {
                            anchors.centerIn: parent; text: modelData
                            color: root._txt; font.pixelSize: root._keyFontPx; font.weight: Tokens.fontWeight.body
                        }
                        MouseArea {
                            id: _vArea; anchors.fill: parent
                            onClicked: { Keyboard.append(modelData); root._popupOpen = false }
                        }
                    }
                }
            }
        }
    }
}
