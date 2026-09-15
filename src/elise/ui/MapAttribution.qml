import QtQuick
import Elise

// Map data attribution, as the OpenStreetMap licence requires.
Text {
    text: "© OpenStreetMap"
    color: Colours.map.attribution
    opacity: 0.7
    font.pixelSize: Tokens.fontSize.tiny
    style: Text.Outline
    styleColor: Colours.map.attributionHalo
}
