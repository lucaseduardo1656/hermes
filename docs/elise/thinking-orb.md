# ThinkingOrb

The animated project mark, and a set of states for the future assistant. A
native port of [thinking-orbs](https://github.com/Jakubantalik/thinking-orbs)
— nine dotted 3D animations, each a verb an agent
can be doing.

```qml
ThinkingOrb {
    width: 96; height: 96
    state: ThinkingOrb.Composing   // the logo
    dark: System.darkTheme
}
```

| Property | Default | |
|---|---|---|
| `state` | `Composing` | `Working` `Searching` `Solving` `Listening` `Connecting` `Weaving` `Composing` `Breathing` `Shaping` |
| `preset` | `64` | which upstream design: `64` or `20`. They are separate tunings, not a scale — the item draws the chosen one scaled to its own box |
| `dark` | `true` | light ink for a dark substrate |
| `color` | white | multiplies the monochrome ink; white is upstream's look |
| `speed` | `1` | on top of the preset's own speed |
| `paused` | `false` | freezes on the current frame |
| `frozenTime` | `-1` | render this engine time instead of the clock (upstream's reduced-motion frame is `0.6`) |

The logo lives on Settings → Sistema, replacing the static `elise-logo.svg`
there.

## Why this ports cleanly

The look is not a shader trick. Every frame is a list of plain circles (and,
for `Connecting`, line segments) that a spin-and-tilt orthographic projection
has already depth-shaded — radius and ink carry depth — and z-sorted. So the
port splits along the same line upstream does:

- `core/orbs/OrbEngine.{h,cpp}` — the geometry, transcribed from upstream's
  `src/engine/` and `src/presets.ts`. Plain C++20, no Qt.
- `core/orbs/ThinkingOrb.{h,cpp}` + `shaders/orb.{vert,frag}` — one
  scene-graph node per orb: every mark an oriented quad, all of them in a
  single draw call, coverage computed in the fragment shader. No CPU
  rasterisation and no per-frame texture upload.

Every orb reads one shared clock, so orbs on screen stay in phase. An orb
requests frames from `QQuickWindow::afterAnimating` only while visible and
not paused, so a hidden page costs nothing.

## Verification

Two layers, both host-only CMake targets.

**Geometry — `orbs_golden`.** Upstream ships `spec/orbs-golden.json`, produced
by its own engine: every state × size at four instants chosen to straddle each
mode's hold and transition phases. The test resolves every preset and checks
each option, then every dot and line value, against it.

```
PASS — 72 cases, 11288 dots, 341 lines, 70300 values within 0.0001
```

It passed on the first run. The transcription traps it exists to catch:
JS `Math.round` is `floor(x + 0.5)` (not `std::round` on negative halves); JS
`Array.sort` is stable and `Shaping` emits every dot at `z = 0`, so draw order
*is* insertion order (`std::stable_sort`); `o.key ?? d` keeps an explicit `0`
such as composing's `spin: 0`; and every index over a count is a floating
division.

**Pixels — `orbs_parity`.** Renders the 36 frames (9 states × 4 instants, 64 px
design at DPR 2, dark) through the real item in a real `QQuickWindow` and
diffs them against Chromium's 2D canvas. The deployed demo does not ship
upstream's parity harness, so the references are upstream's `paint()` — rgba
fill plus arc per dot, 8-bit ink — run in qutebrowser's Chromium over the
golden dot lists: the same renderer over the same geometry.

| AA model | mean | worst | composing ink |
|---|---|---|---|
| plain 1 px edge ramp | 0.93/255 | 1.72/255 | +8.0% |
| area-exact (shipped) | **0.82/255** | **1.42/255** | **+3.7%** |

Upstream's own Skia port reports a worst mean of 1.4/255 by the same kind of
measurement. Centroids agree to under half a device pixel in every case, so
what remains is edge antialiasing, not position.

The plain ramp integrates to πr² + π/12, which is +8% ink on the 1 px dots these
animations are made of. The shipped shader recesses the ramp by the curvature
term 1/(24r) and fades sub-half-pixel dots to their true area. The residual —
`Breathing` about +12%, `Shaping` about −7% — follows Chromium's own
non-monotonic small-circle curve; upstream measured that curve and chose not
to fit it, and so does this port.

```bash
cmake --build src/elise/build --target orbs_golden orbs_parity
src/elise/build/orbs_golden
src/elise/build/orbs_parity <reference-pngs> <out-dir>   # writes montage.png
```

## Cost

Geometry per frame on the x86 dev machine, **Debug** build: `Composing` 64
(566 marks) 0.31 ms, the heaviest; most states well under 0.2 ms. The GPU
draws one buffer. The Pi 5 has not been measured yet — `orbs_golden` prints
the same table and is the thing to run there.

## Updating from upstream

See `src/elise/third_party/thinking-orbs/README.md`: swap the JSON, bump
`UPSTREAM_COMMIT`, run `orbs_golden`, fix what it names. `orbs_parity` needs
fresh references only if the paint contract changes.
