import QtQuick
import Elise

// A row of mutually exclusive choices in one pill, the selected one on a
// raised grey segment that slides between them.
//
//   SegmentedControl {
//       options: [ { key: "metric", label: "km" }, { key: "imperial", label: "mi" } ]
//       current: Settings.appearance.units
//       onSelected: (key) => Settings.appearance.setUnits(key)
//   }
Rectangle {
    id: root

    property var    options: []
    property var    current
    signal selected(var key)

    readonly property int _index: {
        for (let i = 0; i < options.length; ++i)
            if (options[i].key === current) return i
        return -1
    }
    readonly property real _segW: options.length > 0 ? (width - 8) / options.length : 0

    implicitHeight: Tokens.control.medium
    implicitWidth: options.length * Tokens.px(96)
    radius: height / 2
    color: Colours.palette.m3surfaceContainerLowest
    border.color: Colours.palette.m3outlineVariant
    border.width: Tokens.border.hairline

    Rectangle {
        visible: root._index >= 0
        x: 4 + root._index * root._segW
        y: 4
        width: root._segW
        height: parent.height - 8
        radius: height / 2
        color: Colours.palette.m3surfaceContainerHigh
        Behavior on x { Anim { type: Anim.FastSpatial } }
    }

    Row {
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: root.options
            delegate: Item {
                id: _seg
                required property var modelData
                required property int index
                width: root._segW
                height: root.height - 8
                StateLayer { radius: height / 2; onTapped: root.selected(_seg.modelData.key) }
                StyledText {
                    anchors.centerIn: parent
                    text: _seg.modelData.label
                    color: _seg.index === root._index ? Colours.palette.m3onSurface
                                                      : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                }
            }
        }
    }
}
