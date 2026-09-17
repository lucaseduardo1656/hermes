import QtQuick
import Elise

// Renderer for the global `ActionSheet` singleton. Dim overlay + bottom
// sheet card with the items. Tap outside or pick an item to dismiss.
Item {
    id: root
    anchors.fill: parent
    visible: ActionSheet.active

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colours.palette.m3scrim, 0.5)
        MouseArea { anchors.fill: parent; onClicked: ActionSheet.dismiss() }
    }

    Rectangle {
        id: _sheet
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter:   parent.verticalCenter
        }
        width:  Math.min(parent.width - Tokens.spacing.extraLarge * 2, 480)
        height: _col.implicitHeight + Tokens.spacing.large * 2
        radius: Tokens.rounding.large
        color:  Colours.palette.m3surfaceContainer
        border.color: Colours.palette.m3outlineVariant
        border.width: Tokens.border.hairline

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            id: _col
            anchors {
                left: parent.left; right: parent.right; top: parent.top
                margins: Tokens.spacing.large
            }
            spacing: 0

            StyledText {
                text: ActionSheet.title
                color: Colours.palette.m3onSurfaceVariant
                // Was font.pixelSize over StyledText's `font:` group binding —
                // a sub-property write onto a group binding, which is fragile
                // and mixed the px Theme scale into the pt Tokens one. Take the
                // whole token instead, so it follows the design language.
                font: Tokens.font.label.medium
                visible: ActionSheet.title !== ""
                bottomPadding: Tokens.spacing.medium
            }

            Repeater {
                model: ActionSheet.items
                Rectangle {
                    width: parent.width
                    height: 56
                    color: _itemArea.pressed ? Colours.palette.pressedOverlay : "transparent"

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: Tokens.border.hairline
                        color:  Colours.palette.m3outlineVariant
                        visible: index > 0
                    }

                    StyledText {
                        anchors {
                            left: parent.left; leftMargin: Tokens.spacing.medium
                            right: parent.right; rightMargin: Tokens.spacing.medium
                            verticalCenter: parent.verticalCenter
                        }
                        text:  modelData.label
                        color: modelData.destructive ? Colours.palette.m3error : Colours.palette.m3onSurface
                        font: Qt.font({ family:    Tokens.font.body.medium.family,
                                        pixelSize: Tokens.font.body.medium.pixelSize,
                                        weight:    modelData.destructive ? Tokens.fontWeight.strong : Tokens.fontWeight.body })
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: _itemArea
                        anchors.fill: parent
                        onClicked: ActionSheet.pick(index)
                    }
                }
            }
        }
    }
}
