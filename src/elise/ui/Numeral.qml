import QtQuick
import Elise

// A number set the reference's way: the significant part in ink, the rest
// dimmed, a small unit on the baseline — "78.3 %", "142,580 today".
//
//   Numeral { major: "48"; unit: "km/h" }
//   Numeral { major: "78."; minor: "3"; unit: "%" }
Row {
    id: root

    property string major
    property string minor
    property string unit
    property font   font: Tokens.font.numeral.medium
    property color  color: Colours.palette.m3onSurface

    spacing: 0

    StyledText {
        id: _major
        text: root.major
        font: root.font
        color: root.color
    }
    StyledText {
        visible: root.minor !== ""
        text: root.minor
        font: root.font
        color: Colours.palette.numeralDim
    }
    StyledText {
        visible: root.unit !== ""
        // Sits on the numeral's baseline, not its box.
        anchors.baseline: _major.baseline
        leftPadding: Tokens.spacing.extraSmall
        text: root.unit
        font.family: Tokens.font.family
        font.pixelSize: Tokens.fontSize.small
        font.weight: Tokens.fontWeight.body
        color: Colours.palette.m3onSurfaceVariant
    }
}
