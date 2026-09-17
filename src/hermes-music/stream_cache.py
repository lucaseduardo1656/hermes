"""
Play cache: the audio a track needs, on disk, fetched once.

Why not stream the media URL straight to the player: YouTube's URLs (the
ANDROID_VR client is the only one yt-dlp still gets formats from without a PO
token) answer 403 to an open-ended range — which is what every player asks for
— and stop serving after about 1 MiB per URL, whatever the window size or
pacing. Streaming it would mean re-resolving every megabyte, and a handful of
those in a row earns a "Sign in to confirm you're not a bot".

So yt-dlp fetches the file once — it knows how to talk to YouTube — and the
daemon serves that file to the player, which then gets a normal seekable file
and works for the rest of the session even if the network drops.

Files live apart from the user's own downloads (those are a library the user
curates) and are pruned oldest-first past a size budget.
"""
import asyncio
import json
import logging
import time
from pathlib import Path

import yt_dlp

from config import DATA_DIR, settings
from resolver import _COOKIES_FILE, local_path

log = logging.getLogger("hermes-music")

CACHE_DIR = DATA_DIR / "playcache"
CACHE_DIR.mkdir(exist_ok=True)

# Budget for the cache. A track is ~3–5 MB, so this keeps a few hundred.
MAX_BYTES = 1_500_000_000

# One download per track at a time; a second play of the same track waits for
# the first instead of starting a second yt-dlp.
_locks: dict[str, asyncio.Lock] = {}


def _safe(track_id: str) -> str:
    return track_id.replace(":", "_").replace("/", "_")


def cached_path(track_id: str) -> Path | None:
    for p in CACHE_DIR.glob(_safe(track_id) + ".*"):
        if p.suffix != ".part" and p.stat().st_size > 0:
            return p
    return None


def _fetch_url(track: dict) -> str:
    source = track.get("source", "")
    if source == "ytmusic" and track.get("_yt_id"):
        return f"https://music.youtube.com/watch?v={track['_yt_id']}"
    if source == "soundcloud" and track.get("_sc_url"):
        return track["_sc_url"]
    if track.get("_search"):
        return f"ytsearch1:{track['_search']} audio"
    raise ValueError(f"cannot resolve track: {track.get('id')}")


def _download(track: dict) -> Path:
    stem = _safe(track["id"])
    opts = {
        "quiet": True,
        "no_warnings": True,
        "format": settings.audio_format,
        "outtmpl": str(CACHE_DIR / f"{stem}.%(ext)s"),
        # yt-dlp's own chunking is what keeps YouTube answering; left at its
        # default it asks for the whole file in one range and gets a 403.
        "http_chunk_size": 1048576,
        "retries": 3,
        "fragment_retries": 3,
        "noprogress": True,
        "cachedir": str(DATA_DIR / "yt-dlp-cache"),
    }
    if _COOKIES_FILE.exists():
        opts["cookiefile"] = str(_COOKIES_FILE)
    with yt_dlp.YoutubeDL(opts) as ydl:
        ydl.download([_fetch_url(track)])
    files = [p for p in CACHE_DIR.glob(stem + ".*") if p.suffix != ".part"]
    if not files:
        raise FileNotFoundError(f"download produced no file for {track['id']}")
    return files[0]


def _prune() -> None:
    files = sorted((p for p in CACHE_DIR.iterdir() if p.is_file()),
                   key=lambda p: p.stat().st_mtime)
    total = sum(p.stat().st_size for p in files)
    while total > MAX_BYTES and files:
        victim = files.pop(0)
        total -= victim.stat().st_size
        try:
            victim.unlink()
        except OSError:
            pass


async def ensure_file(track: dict) -> Path:
    """The local file for this track, downloading it on first play. A track the
    user downloaded on purpose is used as-is."""
    track_id = track["id"]

    own = local_path(track_id)
    if own:
        return own

    hit = cached_path(track_id)
    if hit:
        hit.touch()
        return hit

    lock = _locks.setdefault(track_id, asyncio.Lock())
    async with lock:
        hit = cached_path(track_id)          # filled while we waited
        if hit:
            return hit
        t0 = time.time()
        path = await asyncio.to_thread(_download, track)
        log.info("playcache: %s in %.1fs (%.1f MB)", track_id,
                 time.time() - t0, path.stat().st_size / 1e6)
        await asyncio.to_thread(_prune)
        return path
