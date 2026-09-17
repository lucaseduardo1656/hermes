pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// The top card of a settings page: the state that page is about, at a glance —
// the network you are on, the device that is connected, the volume, the cache.
// Actions that belong to that state sit on the card itself instead of behind a
// menu. Children go in the trailing slot (buttons, a numeral, a spinner).
//
//   PageHero {
//       icon: "wifi"; active: true
//       title: "Casa"; subtitle: "Internet disponível · 192.168.0.12"
//       TextButton { text: "Desconectar"; onClicked: ... }
//   }
ConnectedRect {
    id: root

    property string icon
    property string title
    property string subtitle
    // Lights the badge in the accent: connected, playing, on.
    property bool   active: false
    // Extra content under the title row (a slider, a usage bar).
    property alias  below: _below.data
    default property alias trailing: _trailing.data

    first: true
    last: true
    Layout.fillWidth: true
    implicitHeight: _col.implicitHeight + Tokens.padding.large * 2

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: Tokens.padding.largeIncreased; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.large

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Tokens.control.large; implicitHeight: implicitWidth
                radius: width / 2
                color: root.active ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest
                Behavior on color { CAnim {} }
                Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: Tokens.icon.large
                    color: root.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2
                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    font: Tokens.font.title.medium
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                id: _trailing
                Layout.alignment: Qt.AlignVCenter
                spacing: Tokens.spacing.small
            }
        }

        ColumnLayout {
            id: _below
            Layout.fillWidth: true
            visible: children.length > 0
            spacing: Tokens.spacing.small
        }
    }
}
