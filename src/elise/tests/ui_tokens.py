#!/usr/bin/env python3
"""Keeps the QML on the design tokens.

A rebrand is only a token change if every component actually goes through
the tokens. Each rule below is a way a call site used to step around them;
this fails the build's test run the moment one comes back.

    python3 tests/ui_tokens.py [ui-dir]
"""
import pathlib
import re
import sys

UI = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent / "ui"

RULES = [
    # System owns theme state only; its colour properties were a second colour
    # API beside Colours.palette and no longer exist.
    ("System colour property — use Colours.palette",
     re.compile(r"\bSystem\.(background|surface2?|accent(Dim)?|text(Primary|Secondary|Muted|Disabled)"
                r"|border|overlay|pressOverlay|danger|success|warning)\b"),
     set()),
    # Colours owns the palette; Poi's category colours are data, not chrome.
    ("hex colour literal — use a Colours role (or Colours.map for world colours)",
     re.compile(r'"#[0-9a-fA-F]{3,8}"'),
     {"Colours.qml", "Poi.qml"}),
    ("named colour literal — use a Colours role",
     re.compile(r'"(white|black)"', re.IGNORECASE),
     {"Colours.qml"}),
    ("numeric font.pixelSize — use Tokens.fontSize, a font token, or a named component constant",
     re.compile(r"font\.pixelSize\s*:\s*\d"),
     {"Tokens.qml"}),
]


def strip_comment(line: str) -> str:
    """Drop a trailing // comment, leaving // inside string literals alone."""
    quote = None
    i = 0
    while i < len(line):
        ch = line[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif line.startswith("//", i):
            return line[:i]
        i += 1
    return line


def main() -> int:
    failures = 0
    files = sorted(UI.glob("*.qml"))
    if not files:
        print(f"no QML files under {UI}", file=sys.stderr)
        return 2
    for path in files:
        for lineno, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            code = strip_comment(raw)
            for label, pattern, allowed in RULES:
                if path.name in allowed:
                    continue
                if pattern.search(code):
                    print(f"{path.name}:{lineno}: {label}\n    {raw.strip()}")
                    failures += 1
    if failures:
        print(f"FAIL — {failures} token bypass(es) in {len(files)} files")
        return 1
    print(f"PASS — {len(files)} QML files go through the tokens")
    return 0


if __name__ == "__main__":
    sys.exit(main())
