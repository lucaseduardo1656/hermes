"""
Audio stream URL resolver using yt-dlp.
- ytmusic tracks: resolved by YouTube video ID directly.
- spotify tracks: searched on YouTube by "title artist" query (Spotube approach).
- soundcloud tracks: resolved by SC webpage URL directly.
- All sources: check local downloads first (offline fallback).
"""
import asyncio
import json
import time
from pathlib import Path

import yt_dlp

from config import settings, DATA_DIR

_COOKIES_FILE = DATA_DIR / "cookies.txt"
DOWNLOADS_DIR = DATA_DIR / "downloads"
DOWNLOADS_DIR.mkdir(exist_ok=True)

# Resolve cache, persisted across daemon restarts.
#   {track_id: {"url": str, "ext": str, "expires_at": float, "yt_id": str|None}}
# `url` is a stream URL and dies with the TTL (~1h). `yt_id` is the matched
# YouTube video for search-resolved tracks (the Spotify→YouTube match) and
# never expires — after a restart it lets us skip the ytsearch round-trip
# and resolve by video ID directly.
_CACHE_FILE = DATA_DIR / "resolve_cache.json"
_cache: dict[str, dict] = {}


def _load_cache() -> None:
    if not _CACHE_FILE.exists():
        return
    try:
        data = json.loads(_CACHE_FILE.read_text())
    except Exception:
        return
    now = time.time()
    for tid, entry in data.items():
        if not isinstance(entry, dict):
            continue
        # Keep entries with a live URL or a durable video-ID match.
        if entry.get("yt_id") or (entry.get("expires_at") or 0) > now:
            _cache[tid] = entry


def _save_cache() -> None:
    tmp = _CACHE_FILE.with_suffix(".json.tmp")
    try:
        tmp.write_text(json.dumps(_cache))
        tmp.replace(_CACHE_FILE)
    except Exception:
        pass


_load_cache()


def _ydl_opts(extra: dict | None = None) -> dict:
    opts: dict = {
        "quiet": True,
        "no_warnings": True,
        "skip_download": True,
        "format": settings.audio_format,
        "cachedir": str(DATA_DIR / "yt-dlp-cache"),
    }
    if _COOKIES_FILE.exists():
        opts["cookiefile"] = str(_COOKIES_FILE)
    # No firefox cookie fallback: this runs headless on the Pi where no
    # browser exists. If a track really needs login cookies, drop a
    # cookies.txt next to the daemon data dir.
    if extra:
        opts.update(extra)
    return opts


def local_path(track_id: str) -> Path | None:
    """Return path to downloaded file if it exists, else None."""
    safe = track_id.replace(":", "_").replace("/", "_")
    for ext in ("m4a", "opus", "mp3", "webm", "ogg"):
        p = DOWNLOADS_DIR / f"{safe}.{ext}"
        if p.exists():
            return p
    return None


async def resolve(track: dict) -> dict:
    """
    Returns {url, ext, local, expires_at} or raises ValueError.
    Checks local downloads first — works offline.
    """
    track_id = track["id"]

    # 1. Local download — always works offline
    local = local_path(track_id)
    if local:
        return {
            "url":        local.as_uri(),   # file:///path/to/file.m4a
            "ext":        local.suffix.lstrip("."),
            "local":      True,
            "expires_at": None,
            "cached":     False,
        }

    # 2. Cached stream URL (fresh) — or a durable video-ID match whose
    #    stream URL expired, which lets us re-resolve without searching.
    entry = _cache.get(track_id)
    yt_id_hint = None
    if entry:
        if time.time() < (entry.get("expires_at") or 0):
            return {"url": entry["url"], "ext": entry.get("ext", "m4a"),
                    "local": False, "cached": True}
        yt_id_hint = entry.get("yt_id")

    # 3. Resolve via yt-dlp (requires network)
    source = track.get("source", "")
    yt_id = None

    if source == "ytmusic" and track.get("_yt_id"):
        yt_id = track["_yt_id"]
        url, ext, _ = await _resolve_by_yt_id(yt_id)
    elif source == "soundcloud" and track.get("_sc_url"):
        url, ext, _ = await _resolve_by_url(track["_sc_url"])
    elif yt_id_hint:
        # Previously matched via search — go straight to the video.
        yt_id = yt_id_hint
        url, ext, _ = await _resolve_by_yt_id(yt_id)
    elif track.get("_search"):
        url, ext, yt_id = await _resolve_by_search(track["_search"])
    else:
        raise ValueError(f"Cannot resolve track: {track_id}")

    expires_at = time.time() + settings.stream_url_cache_ttl
    _cache[track_id] = {"url": url, "ext": ext,
                        "expires_at": expires_at, "yt_id": yt_id}
    _save_cache()

    return {
        "url":        url,
        "ext":        ext,
        "local":      False,
        "expires_at": expires_at,
        "cached":     False,
    }


# ── yt-dlp helpers ────────────────────────────────────────────────────────────

async def _resolve_by_yt_id(video_id: str) -> tuple[str, str, str | None]:
    return await _resolve_by_url(f"https://music.youtube.com/watch?v={video_id}")


async def _resolve_by_url(url: str) -> tuple[str, str, str | None]:
    def _extract():
        with yt_dlp.YoutubeDL(_ydl_opts()) as ydl:
            info = ydl.extract_info(url, download=False)
            if not info:
                raise ValueError(f"yt-dlp returned nothing for {url}")
            if "entries" in info:
                info = info["entries"][0]
            audio_url, ext = _best_audio_url(info)
            return audio_url, ext, info.get("id")

    return await asyncio.to_thread(_extract)


async def _resolve_by_search(query: str) -> tuple[str, str, str | None]:
    def _extract():
        with yt_dlp.YoutubeDL(_ydl_opts()) as ydl:
            info = ydl.extract_info(f"ytsearch1:{query} audio", download=False)
            if not info:
                raise ValueError(f"No results for: {query}")
            entry = info
            if "entries" in info:
                entries = list(info["entries"])
                if not entries:
                    raise ValueError(f"No entries for: {query}")
                entry = entries[0]
            audio_url, ext = _best_audio_url(entry)
            return audio_url, ext, entry.get("id")

    return await asyncio.to_thread(_extract)


def _best_audio_url(info: dict) -> tuple[str, str]:
    formats = info.get("formats") or []
    audio = [f for f in formats if f.get("vcodec") == "none" and f.get("url")]
    if audio:
        for f in reversed(audio):
            if f.get("ext") in ("m4a", "aac"):
                return f["url"], f.get("ext", "m4a")
        best = audio[-1]
        return best["url"], best.get("ext", "webm")
    url = info.get("url", "")
    if not url:
        raise ValueError("No audio URL found in yt-dlp info")
    return url, info.get("ext", "m4a")
