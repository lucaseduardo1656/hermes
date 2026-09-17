# Desktop dev loop

Run the UI process on a workstation, with no Pi in the loop. Intended for
reworking the interface: a QML edit costs a restart (~1 s) instead of a relink
(~8 s) plus a deploy.

```bash
./scripts/dev.sh            # build, then run once
./scripts/dev.sh --watch    # ... and restart on every QML edit
./scripts/dev.sh --no-build # skip the C++ build (QML-only iteration)
```

Logs land in `src/elise/build/dev.log`. Stop a session with
`kill $(cat src/elise/build/.dev.pid)`.

## How QML is served from the source tree

`qt_add_qml_module` emits a real module directory at `src/elise/build/Elise`,
but its `qmldir` begins with `prefer :/qt/qml/Elise/`, which routes every type
back to the resource compiled into the binary. The overlay `dev.sh` builds at
`src/elise/build/dev-qml` is that same `qmldir` with the `prefer` line removed
and `ui/` symlinked to `src/elise/ui`, so the module resolves from disk.

Pointing `QML_IMPORT_PATH` at the overlay does **not** work, and the reason is
worth recording. `QQmlTypeLoader`'s constructor
(`qtdeclarative/src/qml/qml/qqmltypeloader.cpp`) registers paths in this order,
and every `addImportPath` *prepends*:

```
QLibraryInfo::QmlImportsPath → $QML_IMPORT_PATH → $QML2_IMPORT_PATH
  → qrc:/qt/qml → qrc:/qt-project.org/imports → applicationDirPath()
```

so the resulting search order puts `qrc:/qt/qml` **ahead** of both environment
variables. The resource always wins. `main.cpp` therefore calls
`engine.addImportPath()` explicitly — prepending once more — which is what the
`ELISE_DEV_QML` hook does.

## Environment hooks

All of these are unset in the systemd unit, so the device behaves exactly as
before.

| Variable | Default (device) | Dev value |
|---|---|---|
| `ELISE_DEV_QML` | unset → QML from the resource | the overlay dir; also keeps the mouse cursor visible |
| `ELISE_FONTS_DIR` | `/usr/share/fonts` | `board/hermes-pi5/rootfs-overlay/usr/share/fonts` — the faces the image ships (Outfit), current even before an image rebuild |
| `ELISE_MAP_CACHE_DIR` | `/var/cache/elise-maplibre` | `~/.cache/elise-maplibre` (`/var/cache` is not writable unprivileged) |
| `ELISE_ROADDATA_DIR` | `/var/lib/hermes` | `~/.cache/elise-roaddata`, seeded once from the overlay's `roaddata.sqlite` — speed limits, cameras and POIs on the desk |

`QT_FORCE_STDERR_LOGGING=1` is **not optional**. Qt on Arch is built with
journald support, so when stderr is not a tty every warning goes to the journal
instead and the app looks silent while it is in fact reporting errors. Two real
defects were invisible for exactly this reason until `dev.sh` started forcing
it.

## Window geometry

A tiling compositor will hand the window whatever the layout says — 1904x1036
here — which hides every layout bug that matters. `dev.sh` pins it to the
panel's real 1024x600 through `niri msg` (floating + explicit size) after the
window appears. On another compositor, resize it yourself; override with
`PANEL_W` / `PANEL_H`.

## What does not work on the desktop, and why

| Area | Symptom | Cause |
|---|---|---|
| Map | black, `QGeoServiceProvider::NotSupportedError` | the `maplibre` geoservices plugin is not in the host Qt. `sudo pacman -S maplibre-native-qt` installs the same engine the image uses |
| System info | `org.hermes.System1 ... ServiceUnknown` | the D-Bus services only run on the image |
| Network / Bluetooth | `AccessDenied` | NetworkManager/BlueZ policy — the desktop user is not authorized for these calls |
| Compass | `no QMC5883L on /dev/i2c-1` | no hardware; falls back to GPS course |

None of these are fatal — the app runs and the whole interface is exercisable.
They do retry on a timer, so the log is chatty; filter with
`grep -v 'NetworkController\|SystemInfoController' src/elise/build/dev.log`
when hunting for QML warnings.

## Shipping to the Pi

The desktop loop does not replace the device path — it precedes it.

```bash
./scripts/deploy.sh        # cross-build → ship → restart (survives reboot)
./scripts/image.sh         # elise-rebuild + reassemble hermes-pi5.img
```

`deploy.sh` only writes `/usr/bin/elise`, which a reflash overwrites. The image
must be regenerated separately or the SD card silently reverts the work.
