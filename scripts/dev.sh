#!/usr/bin/env bash
# Run the Elise UI on the desktop, driven straight from the source tree.
#
#   ./scripts/dev.sh              # build, then run once
#   ./scripts/dev.sh --watch      # ... and restart on any QML edit
#   ./scripts/dev.sh --no-build   # skip the C++ build (QML-only iteration)
#   ./scripts/dev.sh --replay=s.json  # drive it with scripted touch (tools/input-replay)
#
# The point is to iterate on the interface without a Pi in the loop. QML is read
# from src/elise/ui through an import-path overlay rather than from the compiled
# resource, so a QML edit costs a restart (~1s) instead of a relink (~8s). C++
# changes still need the build.
#
# Nothing here changes how the app behaves on the device: every hook is opt-in
# through an environment variable that is simply unset in the systemd unit.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DEV_QML="$HOST_BUILD/dev-qml"          # import-path overlay (module dir lives inside)
DEV_LOG="$HOST_BUILD/dev.log"
DEV_PID="$HOST_BUILD/.dev.pid"        # so a previous run can be stopped: kill $(cat …)
PANEL_W=${PANEL_W:-1024}               # WaveShare WS170120 — match it or layout lies
PANEL_H=${PANEL_H:-600}

do_build=1; do_watch=0; replay=""
for a in "$@"; do
  case "$a" in
    --watch)    do_watch=1 ;;
    --no-build) do_build=0 ;;
    --replay=*) replay="${a#--replay=}" ;;
    -h|--help)  sed -n '2,13p' "$0"; exit 0 ;;
    *)          die "unknown option: $a (see --help)" ;;
  esac
done

# ── QML overlay ──────────────────────────────────────────────────────────────
# qt_add_qml_module already emits a real module dir at $HOST_BUILD/Elise, but its
# qmldir carries `prefer :/qt/qml/Elise/`, which sends every type back to the
# compiled-in resource. Strip that one line and point `ui/` at the source tree
# and the same module resolves from disk instead.
make_overlay() {
  local src="$HOST_BUILD/Elise/qmldir"
  [ -f "$src" ] || die "no generated qmldir at $src — run a host build first"
  rm -rf "$DEV_QML"; mkdir -p "$DEV_QML/Elise"
  grep -v '^prefer ' "$src" > "$DEV_QML/Elise/qmldir"
  ln -sfn "$ELISE_SRC/ui" "$DEV_QML/Elise/ui"
  ln -sf "$HOST_BUILD/Elise/elise.qmltypes" "$DEV_QML/Elise/elise.qmltypes"
}

# ── Environment ──────────────────────────────────────────────────────────────
DEV_ENV=()
build_env() {
  # Qt on Arch is built with journald support, so with stderr not on a tty every
  # warning silently goes to the journal instead. Without this the app looks
  # clean while it is in fact reporting errors.
  DEV_ENV=(QT_FORCE_STDERR_LOGGING=1 "ELISE_DEV_QML=$DEV_QML")

  # Use the very fonts the image ships, so metrics match the panel. The board
  # overlay is where they come from, so it is current even before an image
  # rebuild copies a new font into output/target.
  local fonts="$PROJECT/board/hermes-pi5/rootfs-overlay/usr/share/fonts"
  [ -d "$fonts" ] || fonts=/usr/share/fonts
  DEV_ENV+=("ELISE_FONTS_DIR=$fonts")

  # /var/cache is not writable unprivileged; keep tiles in the user cache.
  DEV_ENV+=("ELISE_MAP_CACHE_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/elise-maplibre")

  # Road data (speed limits, cameras, POIs): /var/lib is not writable here, so
  # keep a copy in the user cache, seeded once from the overlay's bundle.
  local roaddata="${XDG_CACHE_HOME:-$HOME/.cache}/elise-roaddata"
  local seed="$PROJECT/board/hermes-pi5/rootfs-overlay/usr/share/hermes/roaddata.sqlite"
  mkdir -p "$roaddata"
  [ -f "$roaddata/roaddata.sqlite" ] || { [ -f "$seed" ] && cp "$seed" "$roaddata/roaddata.sqlite"; }
  DEV_ENV+=("ELISE_ROADDATA_DIR=$roaddata")

  # Map styles live in the board rootfs overlay, not on this machine.
  local styles="$PROJECT/board/hermes-pi5/rootfs-overlay/usr/share/hermes/styles"
  [ -d "$styles" ] && DEV_ENV+=("ELISE_STYLES_DIR=$styles")

  # Dictation model. The whisper-cpp package ships the engine but no weights, and
  # the image path (/usr/share/whisper.cpp) is not writable here. Grab one with:
  #   curl -fL -o ~/.cache/elise-whisper/ggml-base.bin \
  #     https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
  # Prefer the model the image actually ships, so what is tested here is what
  # runs in the car; fall back to any other model present.
  local models="${XDG_CACHE_HOME:-$HOME/.cache}/elise-whisper"
  local model="$models/ggml-base-q5_1.bin"
  [ -f "$model" ] || model=$(find "$models" -maxdepth 1 -name 'ggml-*.bin' 2>/dev/null | sort | head -1)
  [ -n "$model" ] && [ -f "$model" ] && DEV_ENV+=("ELISE_WHISPER_MODEL=$model")

  # Engine. A distro package (`pacman -S whisper-cpp`) is preferred and needs no
  # help; this only covers the case where one was built by hand into the cache,
  # so installing the package later silently takes over.
  if ! command -v whisper-cli >/dev/null 2>&1 && [ -x "$models/bin/whisper-cli" ]; then
    DEV_ENV+=("ELISE_WHISPER_BIN=$models/bin/whisper-cli")
  fi

  # Scripted input: a Qt generic plugin feeding touch through the window-system
  # queue, for reproducing input bugs without a panel (tools/input-replay).
  if [ -n "$replay" ]; then
    [ -f "$replay" ] || die "no replay script at $replay"
    DEV_ENV+=("QT_PLUGIN_PATH=$HOST_BUILD/plugins"
              "QT_QPA_GENERIC_PLUGINS=elise-replay:$(realpath "$replay")")
  fi
}

# ── Window geometry ──────────────────────────────────────────────────────────
# A tiling compositor will happily hand the window 1904x1036, which hides every
# layout bug that matters. Pin it to the panel's real size. niri only — on any
# other compositor resize the window yourself.
shape_window() {
  command -v niri >/dev/null 2>&1 || return 0
  local pid="$1" id tries=0
  while [ $tries -lt 40 ]; do
    id=$(niri msg -j windows 2>/dev/null \
         | python3 -c "import json,sys
ws=[w['id'] for w in json.load(sys.stdin) if w.get('pid')==$pid]
print(ws[0] if ws else '')" 2>/dev/null)
    [ -n "$id" ] && break
    python3 -c 'import time;time.sleep(0.1)'; tries=$((tries+1))
  done
  [ -n "$id" ] || { err "window for pid $pid never appeared"; return 0; }
  niri msg action move-window-to-floating --id "$id" >/dev/null 2>&1 || true
  niri msg action set-window-width  --id "$id" "$PANEL_W" >/dev/null 2>&1 || true
  niri msg action set-window-height --id "$id" "$PANEL_H" >/dev/null 2>&1 || true
  ok "window ${PANEL_W}x${PANEL_H} (niri id $id)"
}

# One dev session at a time, or two copies of the UI fight over the same window
# rules and the same log.
if [ -f "$DEV_PID" ] && kill -0 "$(cat "$DEV_PID")" 2>/dev/null; then
  log "stopping previous dev session (pid $(cat "$DEV_PID"))"
  kill "$(cat "$DEV_PID")" 2>/dev/null || true
fi
echo $$ > "$DEV_PID"

ELISE_PID=""
stop_elise() {
  # Every step here is allowed to fail: the process may already be gone, and
  # `wait` on one we just killed reports 143, which under lib.sh's `set -e`
  # would take the whole script down mid-restart.
  if [ -n "$ELISE_PID" ]; then
    kill "$ELISE_PID" 2>/dev/null || true
    wait "$ELISE_PID" 2>/dev/null || true
  fi
  ELISE_PID=""
}
trap 'stop_elise; rm -f "$DEV_PID"; exit 0' INT TERM

start_elise() {
  : > "$DEV_LOG"
  env "${DEV_ENV[@]}" "$HOST_BUILD/elise" >>"$DEV_LOG" 2>&1 &
  ELISE_PID=$!
  log "elise running (pid $ELISE_PID) — log: $DEV_LOG"
  shape_window "$ELISE_PID"
}

# ── Go ───────────────────────────────────────────────────────────────────────
[ $do_build -eq 1 ] && { log "host build…"; cmake --build "$HOST_BUILD" -- -j"$(nproc)" >/dev/null; ok "built"; }
[ -x "$HOST_BUILD/elise" ] || die "no binary at $HOST_BUILD/elise — run without --no-build once"
make_overlay
build_env
start_elise

if [ $do_watch -eq 0 ]; then
  # Pass the app's exit status on: a replay script that ends in `quit` exits
  # non-zero when an expectation failed, and that has to reach the caller.
  status=0
  wait "$ELISE_PID" 2>/dev/null || status=$?
  ELISE_PID=""
  rm -f "$DEV_PID"
  exit $status
fi

ok "watching $ELISE_SRC/ui — edit any .qml and it restarts"
stamp="$HOST_BUILD/.dev-watch-stamp"; touch "$stamp"
while true; do
  python3 -c 'import time;time.sleep(0.5)'
  if [ -n "$(find "$ELISE_SRC/ui" -name '*.qml' -newer "$stamp" -print -quit)" ]; then
    touch "$stamp"
    log "QML changed — restarting"
    stop_elise
    start_elise
  elif [ -n "$ELISE_PID" ] && ! kill -0 "$ELISE_PID" 2>/dev/null; then
    err "elise exited — last lines:"; tail -15 "$DEV_LOG" >&2
    ELISE_PID=""
  fi
done
