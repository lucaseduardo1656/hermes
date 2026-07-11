import QtQuick
import Elise

// Text-tab row for the expanded PlayerCard browse area (Home / Buscar /
// Biblioteca / Letra). Same visual pattern as the old Streaming/USB tabs:
// active tab is bold onSurface, inactive tabs are dimmed.
Item {
    id: root

    property var tabs: []          // list of labels
    property int currentIndex: 0

    implicitHeight: Theme.tabH

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space3XL

        Repeater {
            model: root.tabs
            delegate: Item {
                required property string modelData
                required property int index
                readonly property bool isActive: root.currentIndex === index

                width: _tabLbl.width; height: Theme.tabH

                Text {
                    id: _tabLbl
                    anchors.centerIn: parent
                    text:  modelData
                    color: isActive ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                    font.pixelSize: Theme.fontLarge
                    font.weight:    isActive ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.currentIndex = index
                }
            }
        }
    }
}
