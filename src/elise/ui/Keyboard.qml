pragma Singleton
import QtQuick

// Global keyboard controller. Any page can request input by calling:
//
//   Keyboard.show({
//       title:    "Senha de " + ssid,
//       password: true,
//       initial:  "",                       // optional pre-filled text
//       onSubmit: (text) => doSomething(text),
//       onCancel: () => {}                  // optional
//   })
//
// The actual UI (input bar + on-screen keyboard) lives at the top of
// Main.qml's z-stack so it covers settings sidebar, modals, anything else.
QtObject {
    id: root

    property bool   active:    false
    property string title:     ""
    property string subtitle:  ""      // e.g. the network name under the title
    property string buffer:    ""
    property int    cursorPos: 0
    property bool   password:  false
    // bare = no dim overlay and no floating modal card; only the
    // QWERTY tray docks at the bottom. The caller keeps showing its
    // own input surface, mirrored via the `buffer` property.
    property bool   bare:      false
    // Height of the docked key tray, set by SoftKeyboard, so a bare-mode caller
    // can size its own surface to end above the keys.
    property real   trayHeight: 0

    // Callbacks (functions). Stored as `var` so JS closures can be assigned.
    property var _onSubmit: null
    property var _onCancel: null

    function show(opts) {
        title     = opts.title    || ""
        subtitle  = opts.subtitle || ""
        password  = opts.password === true
        bare      = opts.bare === true
        buffer    = opts.initial  || ""
        cursorPos = buffer.length
        _onSubmit = opts.onSubmit || null
        _onCancel = opts.onCancel || null
        active    = true
    }

    function append(c) {
        buffer    = buffer.slice(0, cursorPos) + c + buffer.slice(cursorPos)
        cursorPos += c.length
    }
    function backspace() {
        if (cursorPos === 0) return
        buffer = buffer.slice(0, cursorPos - 1) + buffer.slice(cursorPos)
        cursorPos--
    }
    function cursorLeft()  { if (cursorPos > 0)             cursorPos-- }
    function cursorRight() { if (cursorPos < buffer.length) cursorPos++ }
    function clear() { buffer = ""; cursorPos = 0 }

    function submit() {
        const t = buffer
        const cb = _onSubmit
        _close()
        if (cb) cb(t)
    }
    function dismiss() {
        const cb = _onCancel
        _close()
        if (cb) cb()
    }

    function _close() {
        active    = false
        buffer    = ""
        cursorPos = 0
        title     = ""
        subtitle  = ""
        password  = false
        bare      = false
        _onSubmit = null
        _onCancel = null
    }
}
