pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Full-width switch row on a ConnectedRect: a label (+ optional subtext) on the
// left and an M3 StyledSwitch on the right. Tapping anywhere on the row flips
// the switch. (Caelestia's upstream ToggleRow drives the label through
// Switch.contentItem with anchors, which this Qt build lays out at zero width,
// so the row is built explicitly here instead.)
ConnectedRect {
    id: root

    property string label
    property string description
    property bool checked
    property font labelFont: Tokens.font.body.medium
    signal toggled(checked: bool)

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight
                    + Tokens.padding.medium * 2

    // Only report the intent; never assign root.checked here. The call sites
    // bind it to backend state (Settings.network.wifiPowered, and friends), and
    // an imperative assignment destroys that binding — after the first tap the
    // switch would go optimistic and stop reflecting reality, so a backend that
    // refused the change would still read as applied on screen.
    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        spacing: Tokens.spacing.medium

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.label
                font: root.labelFont
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                color: Colours.palette.m3outline
                font: Tokens.font.label.small
                elide: Text.ElideRight
                wrapMode: Text.WordWrap
            }
        }

        // Indicator only. StyledSwitch is a Templates.Switch, so left to itself
        // it swallows the press and flips its own `checked` — which destroys the
        // binding below and never reaches the backend. The overlay takes the
        // press before the Switch sees it, so `checked` stays a live binding on
        // backend state and the row reports intent through a single path.
        StyledSwitch {
            Layout.alignment: Qt.AlignVCenter
            cLayer: 2
            checked: root.checked
            enabled: root.enabled

        }
    }

    // Declared last so it sits above the row: one input path for the whole
    // control, including the switch. Two competing MouseAreas — one here and
    // one over the switch — meant a tap landing on the thumb went to a
    // different handler than a tap beside it, and only one of them survived
    // the Flickable.
    StateLayer {
        anchors.fill: parent
        enabled: root.enabled
        onTapped: root.toggled(!root.checked)
    }
}
