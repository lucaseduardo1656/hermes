import QtQuick
import Elise

// A row of a grouped settings card: the rows of a group stack into one
// charcoal card, rounded only at the group's outer corners and split by the
// page background showing through the gap between rows.
StyledRect {
    property bool first
    property bool last

    color: Colours.palette.m3surface
    topLeftRadius: first ? Tokens.rounding.largeIncreased : Tokens.rounding.extraSmall
    topRightRadius: first ? Tokens.rounding.largeIncreased : Tokens.rounding.extraSmall
    bottomLeftRadius: last ? Tokens.rounding.largeIncreased : Tokens.rounding.extraSmall
    bottomRightRadius: last ? Tokens.rounding.largeIncreased : Tokens.rounding.extraSmall
}
