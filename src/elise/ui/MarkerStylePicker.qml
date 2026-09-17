import QtQuick
import Elise

// Chooser for the location marker's look (dot, pulse, arrow).
Rectangle {
    id: root
    property int selectedStyle: 0
    signal styleChosen(int style)

    // The ●/◎/▲ glyphs are sized to their 52 px buttons.
    readonly property int _glyphPx: Tokens.px(22)

    width: 196; height: 64; radius: 32
    color: Colours.palette.m3surfaceContainerHigh
    opacity: 0.96
    border.color: Colours.palette.m3outlineVariant; border.width: 1

    Row {
        anchors.centerIn: parent; spacing: 8

        Repeater {
            model: ["●", "◎", "▲"]
            delegate: Rectangle {
                required property int    index
                required property string modelData
                width: 52; height: 52; radius: 26
                color: root.selectedStyle === index
                           ? Qt.rgba(Colours.palette.m3primary.r, Colours.palette.m3primary.g,
                                     Colours.palette.m3primary.b, 0.22)
                           : "transparent"
                border.color: root.selectedStyle === index ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                border.width: root.selectedStyle === index ? 2 : 1

                Text {
                    anchors.centerIn: parent
                    text: modelData
                    color: root.selectedStyle === index ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    font.pixelSize: root._glyphPx
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.styleChosen(index)
                }
            }
        }
    }
}
