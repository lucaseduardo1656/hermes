#!/usr/bin/env python3
"""Generate elise's icon set (src/elise/icons/*.svg) from Hugeicons.

The UI names icons by what they mean ("close", "wifi-low"); this table maps
each name to a Hugeicons Stroke Rounded glyph, the set the rebrand reference
uses (docs/elise/design-reference-vexto.md). Swapping a glyph is a one-line
change here, never a call-site edit.

Glyphs come from the @iconify-json/hugeicons npm package (MIT), pinned by
version and sha256 so a rerun is reproducible. The few glyphs the free set
lacks are drawn in the same style under tools/icons/custom/.

SVGs keep `currentColor`: IconProvider (src/elise/core/IconProvider.cpp)
substitutes the requested colour and rasterises at the requested size.

Usage:
    tools/icons/build_icons.py            # writes src/elise/icons + icons.cmake
    tools/icons/build_icons.py --check    # exit 1 if the output is stale
"""
import argparse, hashlib, json, os, sys, urllib.request

PACKAGE = "@iconify-json/hugeicons"
VERSION = "1.2.35"
SHA256 = "f0f661fcaf7e8e272e206385e5ef1872452ff7edb6b6be595860f46a227a81f8"
URL = f"https://cdn.jsdelivr.net/npm/{PACKAGE}@{VERSION}/icons.json"

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "src", "elise", "icons")
CUSTOM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "custom")
CACHE = os.path.join(ROOT, "build", "icons", f"hugeicons-{VERSION}.json")

ICONS = {
    # ── Chrome ────────────────────────────────────────────────────────────
    "close": "cancel-01",
    "search": "search-01",
    "settings": "settings-01",
    "chevron-right": "arrow-right-01",
    "chevron-left": "arrow-left-01",
    "chevron-down": "arrow-down-01",
    "chevron-up": "arrow-up-01",
    "back": "arrow-left-02",
    "open": "arrow-up-right-01",      # the reference's "opens detail" arrow
    "plus": "plus-sign",
    "minus": "minus-sign",
    "check": "tick-02",
    "copy": "copy-01",
    "error": "alert-circle",
    "warning": "alert-02",
    "notification": "bell-ring",
    "lock": "square-lock-02",
    "eye": "view",
    "eye-off": "view-off",
    "loading": "loading-03",
    "refresh": "refresh",
    "download": "download-01",
    "folder": "folder-01",
    "package": "package",
    "update": "system-update-01",
    "power": "power-service",
    "sparkles": "sparkles",
    "layers": "layout-04",
    "sliders": "sliders-horizontal",
    "info": "information-circle",
    "monitor": "computer",
    "user": "user",
    "accounts": "user-multiple",
    "waving-hand": "waving-hand-01",
    "chat": "message-01",
    # ── Map & navigation ─────────────────────────────────────────────────
    "home": "home-01",
    "work": "briefcase-01",
    "star": "star",
    "clock": "clock-01",
    "place": "location-01",
    "navigation": "navigation-03",
    "route": "route-01",
    "turn-left": "arrow-move-up-left",
    "turn-right": "arrow-move-up-right",
    "straight": "arrow-up-02",
    "locate": "locate-fixed",
    "compass": "compass",
    "gps": "live-streaming-02",       # the reference's "((•)) GPS"
    "speedometer": "dashboard-speed-01",
    "speed-camera": "cctv-camera",
    "car": "car-01",
    "phone": "call",
    "globe": "internet",
    # ── Connectivity & devices ───────────────────────────────────────────
    "wifi": "wifi-01",
    "wifi-full": "wifi-full-signal",
    "wifi-medium": "wifi-medium-signal",
    "wifi-low": "wifi-low-signal",
    "wifi-none": "wifi-no-signal",
    "wifi-lock": "wifi-lock",
    "wifi-off": "wifi-off-01",
    "wifi-find": "wifi-location",
    "bluetooth": "bluetooth",
    "bluetooth-off": "bluetooth-off",
    "bluetooth-searching": "bluetooth-searching",
    "devices": "laptop-phone-sync",
    "headphones": "headphones",
    "speaker": "speaker-01",
    "smartphone": "smart-phone-01",
    "mouse": "mouse-01",
    "keyboard": "keyboard",
    "mic": "mic-01",
    "volume": "volume-high",
    "volume-off": "volume-off",
    # ── Media ─────────────────────────────────────────────────────────────
    "play": "play",
    "pause": "pause",
    "skip-back": "previous",
    "skip-forward": "next",
    "heart": "favourite",
    "music-note": "music-note-01",
    # ── Places (Poi.qml categories) ───────────────────────────────────────
    "fuel": "fuel-station",
    "charging": "ev-charging",
    "food": "restaurant-01",
    "supermarket": "shopping-cart-01",
    "shopping": "shopping-bag-01",
    "bank": "bank",
    "atm": "atm-01",
    "hospital": "hospital-01",
    "pharmacy": "medicine-02",
    "lodging": "bed",
    "church": "church",
    "mosque": "mosque-01",
    "park": "tree-06",
    "playground": "ferris-wheel",
    "museum": "building-03",
    "stadium": "football-pitch",
    "school": "school",
    "attraction": "camera-01",
    "beauty": "flower",
    "gym": "dumbbell-01",
    # ── Weather (WeatherController::icon) ─────────────────────────────────
    "weather-sun": "sun-03",
    "weather-moon": "moon-02",
    "weather-sun-cloud": "sun-cloud-02",
    "weather-moon-cloud": "moon-cloud",
    "weather-cloud": "cloud",
    "weather-fog": "cloud-fog",
    "weather-drizzle": "cloud-little-rain",
    "weather-rain": "cloud-big-rain",
    "weather-snow": "cloud-little-snow",
    "weather-storm": "cloud-angled-zap",
}


def load_collection():
    if os.path.exists(CACHE):
        data = open(CACHE, "rb").read()
    else:
        print(f"fetching {URL}")
        data = urllib.request.urlopen(URL, timeout=120).read()
    digest = hashlib.sha256(data).hexdigest()
    if digest != SHA256:
        sys.exit(f"{PACKAGE}@{VERSION}: sha256 {digest} != pinned {SHA256}")
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    open(CACHE, "wb").write(data)
    return json.loads(data)


def render(collection):
    icons, aliases = collection["icons"], collection.get("aliases", {})
    size = collection.get("width", 24)
    out = {}
    for name, glyph in ICONS.items():
        parent = aliases.get(glyph, {}).get("parent", glyph)
        if parent not in icons:
            sys.exit(f"{name}: no glyph '{glyph}' in {PACKAGE}@{VERSION}")
        body = icons[parent]["body"]
        out[f"{name}.svg"] = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
            f'viewBox="0 0 {size} {size}">{body}</svg>\n')
    for fn in sorted(os.listdir(CUSTOM)):
        if fn.endswith(".svg"):
            if fn in out:
                sys.exit(f"custom/{fn} shadows a Hugeicons entry")
            out[fn] = open(os.path.join(CUSTOM, fn)).read()
    return out


def cmake_list(files):
    lines = ["# Generated by tools/icons/build_icons.py — do not edit.",
             "set(ELISE_ICON_FILES"]
    lines += [f"    icons/{fn}" for fn in sorted(files)]
    lines += [")", ""]
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    files = render(load_collection())
    wanted = dict(files)
    wanted_cmake = cmake_list(files)
    cmake_path = os.path.join(ROOT, "src", "elise", "icons.cmake")

    present = {fn for fn in os.listdir(OUT) if fn.endswith(".svg")} if os.path.isdir(OUT) else set()
    stale = [fn for fn, body in wanted.items()
             if fn not in present or open(os.path.join(OUT, fn)).read() != body]
    extra = sorted(present - set(wanted))
    cmake_stale = not os.path.exists(cmake_path) or open(cmake_path).read() != wanted_cmake

    if args.check:
        if stale or extra or cmake_stale:
            print("icons out of date:", stale[:5], extra[:5], "icons.cmake" if cmake_stale else "")
            sys.exit(1)
        print(f"{len(wanted)} icons up to date")
        return

    os.makedirs(OUT, exist_ok=True)
    for fn in extra:
        os.remove(os.path.join(OUT, fn))
    for fn in stale:
        open(os.path.join(OUT, fn), "w").write(wanted[fn])
    open(cmake_path, "w").write(wanted_cmake)
    print(f"{len(wanted)} icons ({len(stale)} written, {len(extra)} removed)")


if __name__ == "__main__":
    main()
