#!/usr/bin/env python3
"""Generate the MapLibre styles from the OpenFreeMap `liberty` style: keep the
3D buildings, drop the basemap's own POI layers, and recolour every layer.

  map-light.json, map-dark.json — flat, minimal, Tesla-like.
  map-elise.json — the rebrand look (docs/elise/design-reference-vexto.md):
    near-black land with shaded relief, muted green vegetation, slate water,
    grey roads with an olive-amber motorway. The relief comes from a
    raster-dem source (AWS Terrain Tiles, Terrarium PNG); its tiles go through
    MapLibre's HTTP cache like the vector tiles, so an offline region saved
    in Settings keeps its relief too.

Input:  liberty.json  (fetched from tiles.openfreemap.org/styles/liberty)
Output: map-light.json, map-dark.json, map-elise.json next to this script;
        copy them to board/hermes-pi5/rootfs-overlay/usr/share/hermes/styles.
"""
import json, sys, os

LIGHT = {
    "bg": "#e8e9ec", "water": "#a8c5de", "green": "#cdddb8",
    "road": "#ffffff", "road_casing": "#d3d7dd",
    "hwy": "#fdeecb", "hwy_casing": "#e3c386",
    "building": "#dee1e6", "text": "#4c515a", "halo": "#ffffff",
    "boundary": "#c0c4cb",
}
DARK = {
    "bg": "#181b21", "water": "#16344a", "green": "#1e2b1c",
    "road": "#2b2f37", "road_casing": "#353a43",
    "hwy": "#3d434e", "hwy_casing": "#4b525e",
    "building": "#22262e", "text": "#9aa2ad", "halo": "#0c0e12",
    "boundary": "#2d313a",
}

ELISE = {
    "bg": "#171818", "water": "#1f3037", "green": "#24301f",
    "road": "#343638", "road_casing": "#0e0f0f",
    "hwy": "#5d5f61", "hwy_casing": "#0e0f0f",
    "building": "#1f2021", "text": "#9b9b9b", "halo": "#0c0d0d",
    "boundary": "#3a3b3c",
}
# Relief for the Elise style. Terrarium-encoded PNG, public (AWS Open Data),
# decoded by MapLibre itself — no WebP image plugin needed on the Pi.
TERRAIN_SOURCE = {
    "type": "raster-dem",
    "tiles": ["https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"],
    "tileSize": 256,
    "maxzoom": 15,
    "encoding": "terrarium",
    "attribution": "Relevo: Terrain Tiles (Mapzen, AWS)",
}
HILLSHADE = {
    "id": "hillshade",
    "type": "hillshade",
    "source": "terrain",
    "paint": {
        "hillshade-exaggeration": 0.8,
        "hillshade-illumination-direction": 315,
        "hillshade-shadow-color": "#030303",
        "hillshade-highlight-color": "#6a6c68",
        "hillshade-accent-color": "#0a0b0a",
    },
}


def recolor(layer, P):
    t   = layer.get("type", "")
    sl  = layer.get("source-layer", "")
    lid = layer.get("id", "").lower()
    paint = layer.setdefault("paint", {})

    # Tesla maps are flat — kill any fill texture (wetland grass, paved
    # pedestrian hatch…) and fall back to a solid colour.
    if "fill-pattern" in paint:
        del paint["fill-pattern"]
        paint["fill-color"] = P["road"] if "pedestrian" in lid or "road" in lid else P["green"]
        paint["fill-opacity"] = 1.0
        return layer

    if t == "background":
        paint["background-color"] = P["bg"]
    elif t == "fill-extrusion":                       # 3D buildings
        paint["fill-extrusion-color"]   = P["building"]
        paint["fill-extrusion-opacity"] = 0.9
    elif sl == "water" or sl == "ocean" or "water" in lid:
        if t == "fill": paint["fill-color"] = P["water"]
        if t == "line": paint["line-color"] = P["water"]
    elif sl in ("landcover", "landuse", "park") or any(
            k in lid for k in ("park", "wood", "green", "grass", "landcover", "landuse")):
        if t == "fill": paint["fill-color"] = P["green"]
    elif sl == "building":
        if t == "fill": paint["fill-color"] = P["building"]
    elif sl == "transportation" or any(
            k in lid for k in ("road", "highway", "bridge", "tunnel", "street", "motorway", "trunk")):
        if t == "line":
            casing = "casing" in lid or "outline" in lid
            hwy = any(k in lid for k in ("motorway", "trunk", "primary", "highway"))
            paint["line-color"] = (P["hwy_casing"] if hwy else P["road_casing"]) if casing \
                                  else (P["hwy"] if hwy else P["road"])
    elif t == "symbol":
        paint["text-color"]      = P["text"]
        paint["text-halo-color"] = P["halo"]
    elif sl == "boundary" or "boundary" in lid or "admin" in lid:
        if t == "line": paint["line-color"] = P["boundary"]
    return layer


def is_poi(l):
    sl = l.get("source-layer", "")
    return sl in ("poi", "mountain_peak") or l.get("id", "").lower().startswith("poi")


def build(src, palette, name):
    s = json.loads(json.dumps(src))            # deep copy
    s["name"] = name
    s["layers"] = [recolor(l, palette) for l in s["layers"] if not is_poi(l)]
    return s


def elise(src):
    """The dark palette, then the reference's finishing: relief under the
    water and roads, woods greener than grass, a warm motorway, the low-zoom
    shaded raster turned grey."""
    s = build(src, ELISE, "Elise")
    s["sources"]["terrain"] = TERRAIN_SOURCE
    layers = []
    for l in s["layers"]:
        lid, t, paint = l["id"], l["type"], l.setdefault("paint", {})
        if lid == "waterway_tunnel":                 # first water layer
            layers.append(HILLSHADE)
        if lid == "natural_earth":
            paint.update({"raster-saturation": -1, "raster-brightness-max": 0.3,
                          "raster-opacity": 0.8})
        elif lid == "landcover_wood":
            paint["fill-color"] = "#2b3a27"
            paint["fill-opacity"] = 0.85
        elif l.get("source-layer") in ("landcover", "landuse", "park") and t == "fill":
            paint["fill-opacity"] = 0.6
        elif t == "line" and "motorway" in lid and "casing" not in lid:
            paint["line-color"] = "#9a8a4a"
        elif t == "line" and ("trunk_primary" in lid or "secondary_tertiary" in lid) \
                and "casing" not in lid:
            paint["line-color"] = "#6b6d6f" if "trunk_primary" in lid else "#4a4c4e"
        elif t == "fill-extrusion":
            paint["fill-extrusion-opacity"] = 0.6
        if t == "symbol" and "text-color" in paint or (t == "symbol" and "water" in lid):
            # recolor() matches water layers before symbols, which left the
            # basemap's blue river names; every label takes the dim ink here.
            paint["text-color"] = ELISE["text"]
            paint["text-halo-color"] = ELISE["halo"]
        layers.append(l)
    if not any(l["id"] == "hillshade" for l in layers):
        sys.exit("no waterway_tunnel layer to put the relief under")
    s["layers"] = layers
    return s


def main():
    here = os.path.dirname(__file__) or "."
    src_path = sys.argv[1] if len(sys.argv) > 1 else "/tmp/liberty.json"
    src = json.load(open(src_path))
    for pal, fn, nm in [(LIGHT, "map-light.json", "Hermes Light"),
                        (DARK,  "map-dark.json",  "Hermes Dark")]:
        out = build(src, pal, nm)
        path = os.path.join(here, fn)
        json.dump(out, open(path, "w"), separators=(",", ":"))
        print(f"{fn}: {len(out['layers'])} layers, {os.path.getsize(path)} B")
    out = elise(src)
    path = os.path.join(here, "map-elise.json")
    json.dump(out, open(path, "w"), separators=(",", ":"))
    print(f"map-elise.json: {len(out['layers'])} layers, {os.path.getsize(path)} B")


if __name__ == "__main__":
    main()
