import QtQuick
import Elise

// The next turn-by-turn instruction, on glass over the map: an accent disc
// with the manoeuvre, the distance as a hero numeral, the instruction below.
// Visible whenever Nav.active is true.
Item {
    id: root

    // Component geometry, held here rather than in a shared design
    // singleton: these describe this component, not the design system.
    readonly property int _cardH: Tokens.px(84)   // minimum card height
    readonly property int _badge: Tokens.px(52)   // manoeuvre disc

    property GlassBackdrop backdrop: null
    property string instruction: Nav.instruction
    property string distance:    Nav.distance
    property string direction:   Nav.direction

    // "200 m" → "200" + "m", so the number can be the numeral.
    readonly property var _dist: {
        const m = /^([\d.,]+)\s*(.*)$/.exec(root.distance || "")
        return m ? { n: m[1], u: m[2] } : { n: root.distance, u: "" }
    }

    implicitHeight: Math.max(_cardH, _row.implicitHeight + Tokens.padding.medium * 2)

    Glass {
        anchors.fill: parent
        backdrop: root.backdrop
        radius: Tokens.rounding.extraLarge
    }

    Row {
        id: _row
        anchors {
            left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
            leftMargin: Tokens.padding.medium; rightMargin: Tokens.padding.large
        }
        spacing: Tokens.spacing.medium

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: root._badge; height: root._badge
            radius: width / 2
            color: Colours.palette.m3primary
            Icon {
                anchors.centerIn: parent
                name: root.direction === "left"  ? "turn-left"
                    : root.direction === "right" ? "turn-right"
                    :                              "straight"
                color: Colours.palette.m3onPrimary
                size: Tokens.icon.large
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - root._badge - parent.spacing
            spacing: 0

            Numeral {
                major: root._dist.n
                unit: root._dist.u
            }
            StyledText {
                width: parent.width
                text: root.instruction
                color: Colours.palette.m3onSurfaceVariant
                font.pixelSize: Tokens.fontSize.body
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
