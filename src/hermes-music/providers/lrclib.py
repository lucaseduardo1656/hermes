"""
Synced lyrics via LRCLIB (https://lrclib.net) — public API, no key needed.
Exact match on track/artist/album/duration first, fuzzy /api/search fallback.
Results cached in memory forever (lyrics don't change).
"""
import re

import httpx

_BASE = "https://lrclib.net/api"
_TIMEOUT = 10.0

# {cache_key: lyrics dict} — no TTL, lyrics are immutable.
_cache: dict[str, dict] = {}

# [mm:ss.xx] leading timestamp of an LRC line.
_LRC_LINE = re.compile(r"^\[(\d+):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)$")


def _parse_lrc(synced: str) -> list[dict]:
    """'[01:23.45]text' lines → [{time_ms, text}, ...], sorted by time."""
    lines = []
    for raw in synced.splitlines():
        m = _LRC_LINE.match(raw.strip())
        if not m:
            continue
        mins, secs, frac, text = m.groups()
        frac_ms = int((frac or "0").ljust(3, "0"))
        lines.append({
            "time_ms": int(mins) * 60_000 + int(secs) * 1000 + frac_ms,
            "text":    text,
        })
    lines.sort(key=lambda l: l["time_ms"])
    return lines


def _to_result(record: dict | None) -> dict:
    if record:
        synced = record.get("syncedLyrics")
        if synced:
            lines = _parse_lrc(synced)
            if lines:
                return {"synced": True, "lines": lines,
                        "text": record.get("plainLyrics") or ""}
        plain = record.get("plainLyrics")
        if plain:
            return {"synced": False, "lines": [], "text": plain}
    return {"synced": False, "lines": [], "text": None}


async def get_lyrics(title: str, artist: str,
                     album: str = "", duration_ms: int = 0) -> dict:
    """
    Returns {"synced": bool, "lines": [{time_ms, text}, ...], "text": str|None}.
    Never raises — lyrics are cosmetic, failures return the empty result.
    """
    key = f"{title.lower()}|{artist.lower()}"
    if key in _cache:
        return _cache[key]

    result = _to_result(None)
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            # 1. Exact signature match.
            params = {"track_name": title, "artist_name": artist}
            if album:
                params["album_name"] = album
            if duration_ms:
                params["duration"] = str(round(duration_ms / 1000))
            r = await client.get(f"{_BASE}/get", params=params)
            if r.status_code == 200:
                result = _to_result(r.json())

            # 2. Fuzzy search fallback — first hit with synced lyrics wins,
            #    else first hit with plain lyrics.
            if result["text"] is None:
                r = await client.get(f"{_BASE}/search",
                                     params={"q": f"{title} {artist}"})
                if r.status_code == 200:
                    hits = r.json() or []
                    best = next((h for h in hits if h.get("syncedLyrics")),
                                next((h for h in hits if h.get("plainLyrics")),
                                     None))
                    result = _to_result(best)
    except Exception:
        return result   # network failure: return empty, don't cache

    _cache[key] = result
    return result
