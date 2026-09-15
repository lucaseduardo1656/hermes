pragma ComponentBehavior: Bound
import QtQuick
import Elise

// The grab handle on draggable sheets. Menu and PlayerCard each drew this by
// hand with identical numbers pulled from a shared singleton — which is the
// shape of duplication that a component removes and a token only hides: the
// dimensions were never the point, the affordance was.
Rectangle {
    width:  36
    height: 4
    radius: 2
    color:  Colours.palette.m3outlineVariant
}
