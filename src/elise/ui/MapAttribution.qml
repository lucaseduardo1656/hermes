import QtQuick
import Elise

// Map data attribution, as the OpenStreetMap licence requires — and the relief
// source's, on the style that draws it.
Text {
    text: Settings.appearance.mapStyle === "map-elise"
          ? "© OpenStreetMap · Relevo: Mapzen / AWS Terrain Tiles"
          : "© OpenStreetMap"
    color: Colours.map.attribution
    opacity: 0.7
    font.pixelSize: Tokens.fontSize.tiny
    style: Text.Outline
    styleColor: Colours.map.attributionHalo
}
