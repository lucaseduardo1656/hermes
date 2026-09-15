import QtQuick
import QtQuick.Controls
import Elise

// Settings root surface — Caelestia-style: a search field over a scrollable
// list of icon cards on the left, the active page on the right.
//
// Internal router: `activePage` (string) drives the Loader. Pages are
// SettingsPage* QML files registered as Components.
Menu {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _sidebarW: 280   // left navigation width

    property string activePage: "interface"
    property string _query: ""

    // Sections grouped into blocks (each block is a contiguous grouped-rounded
    // list; blocks are separated by a gap). Single source of truth for the
    // sidebar layout + the search filter + the page header label.
    readonly property var _groups: [
        [ { key: "interface",     icon: "qrc:/icons/monitor.svg",   label: "Aparência",     sub: "Tema, mapa, layout" } ],
        [ { key: "conectividade", icon: "qrc:/icons/wifi.svg",      label: "Conectividade", sub: "Wi-Fi, ethernet" },
          { key: "bluetooth",     icon: "qrc:/icons/devices.svg",   label: "Connected devices", sub: "Bluetooth, pareamento" },
          { key: "som",           icon: "qrc:/icons/volume.svg",    label: "Áudio",         sub: "Volume, equalizador" } ],
        [ { key: "mapasOffline",  icon: "qrc:/icons/download.svg",  label: "Mapas offline", sub: "Download de regiões" },
          { key: "veiculo",       icon: "qrc:/icons/car.svg",       label: "Veículo",       sub: "Preferências do carro" } ],
        [ { key: "perfil",        icon: "qrc:/icons/user.svg",      label: "Perfil",        sub: "Conta, foto" },
          { key: "contas",        icon: "qrc:/icons/accounts.svg",  label: "Contas",        sub: "Serviços, login" },
          { key: "sistema",       icon: "qrc:/icons/info.svg",      label: "About",         sub: "Informações, créditos" } ]
    ]
    function _label(key) {
        for (let g = 0; g < _groups.length; ++g)
            for (let i = 0; i < _groups[g].length; ++i)
                if (_groups[g][i].key === key) return _groups[g][i].label
        return ""
    }
    function _matches(s) {
        if (_query === "") return true
        const q = _query.toLowerCase()
        return s.label.toLowerCase().indexOf(q) >= 0
            || s.sub.toLowerCase().indexOf(q) >= 0
    }

    readonly property bool _searching:
        Keyboard.active && Keyboard.title === "Buscar configuração"

    // ── Sidebar ──────────────────────────────────────────────────────────────
    Item {
        id: _sidebar
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left
                  topMargin: Tokens.spacing.extraLarge; bottomMargin: Tokens.spacing.large
                  leftMargin: Tokens.spacing.large }
        width: root._sidebarW

        // Search field
        Rectangle {
            id: _search
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: Tokens.control.large
            radius: Tokens.rounding.full
            color: Colours.palette.m3surfaceContainerLowest
            border.color: root._searching ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
            border.width: 1
            Behavior on border.color { CAnim {} }

            SvgIcon {
                id: _searchIcon
                anchors { left: parent.left; leftMargin: Tokens.spacing.large
                          verticalCenter: parent.verticalCenter }
                source: "qrc:/icons/search.svg"; color: Colours.palette.m3onSurfaceVariant; size: Tokens.icon.small
            }
            StyledText {
                anchors { left: _searchIcon.right; leftMargin: Tokens.spacing.medium
                          right: _clearS.left; rightMargin: Tokens.spacing.small
                          verticalCenter: parent.verticalCenter }
                text: root._query !== "" ? root._query : "Buscar configuração"
                color: root._query !== "" ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.large
                elide: Text.ElideRight
            }
            Rectangle {
                id: _clearS
                anchors { right: parent.right; rightMargin: Tokens.spacing.small
                          verticalCenter: parent.verticalCenter }
                visible: root._query !== ""
                width: Tokens.control.small; height: Tokens.control.small; radius: width / 2
                color: _csArea.pressed ? Colours.palette.pressedOverlay : "transparent"
                SvgIcon { anchors.centerIn: parent; source: "qrc:/icons/close.svg"
                          color: Colours.palette.m3onSurfaceVariant; size: Tokens.icon.extraSmall }
                MouseArea { id: _csArea; anchors.fill: parent
                            onClicked: root._query = "" }
            }
            MouseArea {
                anchors.fill: parent
                anchors.rightMargin: _clearS.visible ? Tokens.control.small + Tokens.spacing.small * 2 : 0
                onClicked: Keyboard.show({
                    title: "Buscar configuração", bare: true, initial: root._query,
                    onSubmit: function(t) { root._query = t }
                })
            }
            Connections {
                target: Keyboard
                function onBufferChanged() { if (root._searching) root._query = Keyboard.buffer }
            }
        }

        // Scrollable card list — Caelestia VerticalFadeFlickable (edge fade).
        VerticalFadeFlickable {
            id: _sidebarFlick
            anchors { top: _search.bottom; topMargin: Tokens.spacing.medium
                      left: parent.left; right: parent.right; bottom: parent.bottom
                      rightMargin: Tokens.spacing.small }
            contentHeight: _list.height
            clip: true
            topMargin: Tokens.padding.medium
            bottomMargin: Tokens.padding.large

            Column {
                id: _list
                width: parent.width
                spacing: Tokens.spacing.medium  // gap BETWEEN blocks

                Repeater {
                    model: root._groups
                    delegate: Column {
                        required property var modelData       // a group (array)
                        width: _list.width
                        spacing: Tokens.spacing.extraSmall    // tight WITHIN a block

                        Repeater {
                            model: parent.modelData
                            SettingsSidebarItem {
                                required property var modelData
                                required property int index
                                readonly property int _n: parent.modelData.length
                                visible:  root._matches(modelData)
                                height:   visible ? 64 : 0
                                icon:     modelData.icon
                                label:    modelData.label
                                description: modelData.sub
                                active:   root.activePage === modelData.key
                                first:    index === 0
                                last:     index === _n - 1
                                onClicked: { root.activePage = modelData.key
                                             if (Keyboard.active) Keyboard.dismiss() }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Right pane: header + active page ──────────────────────────────────────
    function _activeLabel() { return _label(activePage) }

    Item {
        id: _rightPane
        anchors { top: parent.top; bottom: parent.bottom
                  left: _sidebar.right; right: parent.right
                  leftMargin: Tokens.spacing.largeIncreased; topMargin: Tokens.spacing.extraLarge
                  rightMargin: Tokens.spacing.extraLarge; bottomMargin: Tokens.spacing.large }

        // Back arrow — shown only when the active page exposes a sub-view
        // (page.canGoBack). Uses SvgIcon: the Material Symbols glyph font does
        // not render on this Qt build (icon fonts fall back to plain text), so
        // we keep our reliable SVG pipeline for wired icons.
        Rectangle {
            id: _backBtn
            anchors { verticalCenter: _pageTitle.verticalCenter; left: parent.left }
            width: Tokens.control.medium; height: Tokens.control.medium; radius: width / 2
            visible: _pageLoader.item && _pageLoader.item.canGoBack === true
            color: _backArea.pressed ? Colours.palette.m3surfaceContainerHigh : "transparent"
            SvgIcon { anchors.centerIn: parent; source: "qrc:/icons/chevron-left.svg"
                      color: Colours.palette.m3onSurface; size: Tokens.icon.medium }
            MouseArea { id: _backArea; anchors.fill: parent
                        onClicked: if (_pageLoader.item) _pageLoader.item.goBack() }
        }

        Text {
            id: _pageTitle
            anchors { top: parent.top
                      left: _backBtn.visible ? _backBtn.right : parent.left
                      leftMargin: _backBtn.visible ? Tokens.spacing.medium : 0
                      right: _closeSpacer.left }
            // Page may override the header title for its sub-views (navTitle);
            // otherwise the section label is used.
            text: (_pageLoader.item && _pageLoader.item.navTitle)
                    ? _pageLoader.item.navTitle : root._activeLabel()
            color: Colours.palette.m3onSurface
            // Was Tokens.fontSize.title + 8 — arithmetic on a token defeats the
            // point of having one, and pinned this heading to the legacy scale.
            font: Qt.font({ family:    Tokens.font.title.large.family,
                            pointSize: Tokens.font.title.large.pointSize,
                            weight:    Font.Bold })
            elide: Text.ElideRight
        }
        Item { id: _closeSpacer; anchors.right: parent.right; width: Tokens.control.medium; height: 1 }

        Loader {
            id: _pageLoader
            anchors { top: _pageTitle.bottom; topMargin: Tokens.spacing.large
                      left: parent.left; right: parent.right; bottom: parent.bottom }
            sourceComponent: _pageFor(root.activePage)
        }
    }

    // (Close button removed — settings dismiss by swiping the panel down.)

    // ── Internal router ──────────────────────────────────────────────────────
    function _pageFor(name) {
        switch (name) {
            case "perfil":         return _perfilPage
            case "contas":         return _contasPage
            case "veiculo":        return _veiculoPage
            case "conectividade":  return _conectividadePage
            case "bluetooth":      return _bluetoothPage
            case "mapasOffline":   return _mapasOfflinePage
            case "interface":      return _interfacePage
            case "som":            return _somPage
            case "sistema":        return _sistemaPage
            default:               return _interfacePage
        }
    }

    Component { id: _perfilPage;        SettingsPagePerfil        {} }
    Component { id: _contasPage;        SettingsPageContas        {} }
    Component { id: _veiculoPage;       SettingsPageVeiculo       {} }
    Component { id: _conectividadePage; SettingsPageConectividade {} }
    Component { id: _bluetoothPage;     SettingsPageBluetooth     {} }
    Component { id: _mapasOfflinePage;  SettingsPageMapasOffline  {} }
    Component { id: _interfacePage;     SettingsPageInterface     {} }
    Component { id: _somPage;           SettingsPageSom           {} }
    Component { id: _sistemaPage;       SettingsPageSistema       {} }
}
