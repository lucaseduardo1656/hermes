pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Mapas offline.
//
// The hero shows how much of the map cache is used against its limit, with
// Refresh and Clear on it. Saving the visible area is the primary action; saved
// regions list their zoom range with Download again and Forget on the row.
//
// Tiles — vector map and relief alike — live in MapLibre's HTTP cache
// (maplibre.cache.* in CarMap.qml); a saved region is its name and bounding
// box, which MapBridge.current.preloadRegion walks to fill the cache.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    // Mirrors maplibre.cache.size in CarMap.qml.
    readonly property real _cacheLimit: 536870912

    function _humanBytes(n) {
        if (n < 1024) return n + " B"
        if (n < 1024 * 1024) return (n / 1024).toFixed(0) + " KB"
        if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB"
        return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB"
    }
    function _saveVisible() {
        if (!MapBridge.current) return
        Keyboard.show({
            title: qsTr("Nome da região"),
            initial: "",
            onSubmit: function(name) {
                if (name.trim() === "") return
                const b = MapBridge.current.visibleBounds()
                const z = Math.round(b.zoom)
                Settings.offlineMaps.saveRegion(
                    name, b.north, b.south, b.east, b.west,
                    Math.max(1, z - 1), Math.min(19, z + 1))
                MapBridge.current.preloadRegion(
                    b.north, b.south, b.east, b.west,
                    Math.max(1, z - 1), Math.min(19, z + 1))
            }
        })
    }

    Component.onCompleted: Settings.offlineMaps.refresh()

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Cache ───────────────────────────────────────────────────────────
        PageHero {
            icon: "download"
            active: Settings.offlineMaps.regions.length > 0
            title: qsTr("%1 de %2").arg(root._humanBytes(Settings.offlineMaps.cacheBytes))
                                   .arg(root._humanBytes(root._cacheLimit))
            subtitle: qsTr("Mapa e relevo já vistos ou salvos funcionam sem internet.")

            IconButton {
                type: IconButton.Text
                icon: "refresh"
                onClicked: Settings.offlineMaps.refresh()
            }
            TextButton {
                type: TextButton.Tonal
                text: qsTr("Limpar")
                onClicked: ActionSheet.show({
                    title: qsTr("Apagar o cache do mapa?"),
                    items: [{
                        label: qsTr("Apagar tudo"), destructive: true,
                        onSelected: function() { Settings.offlineMaps.clearCache() }
                    }]
                })
            }

            below: Rectangle {
                Layout.fillWidth: true
                implicitHeight: Tokens.px(6)
                radius: height / 2
                color: Colours.palette.m3surfaceContainerHighest
                Rectangle {
                    width: parent.width * Math.min(1, Settings.offlineMaps.cacheBytes / root._cacheLimit)
                    height: parent.height
                    radius: parent.radius
                    color: Colours.palette.m3primary
                }
            }
        }

        // ── Regions ─────────────────────────────────────────────────────────
        SectionHeader { text: qsTr("Regiões salvas") }
        Repeater {
            model: Settings.offlineMaps.regions
            delegate: ConnectedRect {
                id: _region
                required property var modelData
                required property int index
                Layout.fillWidth: true
                first: index === 0
                last: index === Settings.offlineMaps.regions.length - 1
                implicitHeight: Tokens.px(64)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.small
                    spacing: Tokens.spacing.medium
                    Icon {
                        name: "place"
                        size: Tokens.icon.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            text: _region.modelData.name
                            font: Tokens.font.body.large
                            elide: Text.ElideRight
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: qsTr("Zoom %1–%2  ·  salva em %3")
                                    .arg(_region.modelData.minZoom).arg(_region.modelData.maxZoom)
                                    .arg(new Date(_region.modelData.savedAt * 1000)
                                         .toLocaleDateString(Qt.locale("pt_BR"), "d MMM yyyy"))
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.medium
                            elide: Text.ElideRight
                        }
                    }
                    IconButton {
                        type: IconButton.Text
                        icon: "download"
                        enabled: MapBridge.current !== null
                        onClicked: MapBridge.current.preloadRegion(
                            _region.modelData.north, _region.modelData.south,
                            _region.modelData.east,  _region.modelData.west,
                            _region.modelData.minZoom, _region.modelData.maxZoom)
                    }
                    IconButton {
                        type: IconButton.Text
                        icon: "close"
                        onClicked: ActionSheet.show({
                            title: qsTr("Esquecer “%1”?").arg(_region.modelData.name),
                            items: [{ label: qsTr("Esquecer região"), destructive: true,
                                      onSelected: function() { Settings.offlineMaps.deleteRegion(_region.modelData.name) } }]
                        })
                    }
                }
            }
        }
        ConnectedRect {
            Layout.fillWidth: true
            first: true; last: true
            visible: Settings.offlineMaps.regions.length === 0
            implicitHeight: _emptyText.implicitHeight + Tokens.padding.large * 2
            StyledText {
                id: _emptyText
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.largeIncreased }
                text: qsTr("Nenhuma região salva. Enquadre no mapa a área que você usa e salve para ter mapa e relevo sem internet.")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
                wrapMode: Text.WordWrap
            }
        }

        IconTextButton {
            Layout.topMargin: Tokens.spacing.large
            type: IconTextButton.Filled
            icon: "download"
            text: qsTr("Salvar área visível do mapa")
            enabled: MapBridge.current !== null
            onClicked: root._saveVisible()
        }
    }
}
