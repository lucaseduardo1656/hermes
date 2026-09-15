#pragma once

// Geometry engine for the dotted "thinking orb" animations.
//
// A C++ port of thinking-orbs, transcribed from src/engine/ at the
// commit recorded in third_party/thinking-orbs/UPSTREAM_COMMIT. The look is not
// a shader effect: every frame is a list of plain circles (and, for
// `connecting`, line segments) that a 3D projection has already depth-shaded
// and z-sorted. This file is that list, and nothing else — no Qt, no drawing —
// so it can be checked number by number against upstream's golden vectors
// (tests/orbs_golden.cpp) instead of by eye.
//
// Transcription traps worth knowing before touching the math:
//   * JS Math.round is floor(x + 0.5); std::round differs at negative halves.
//   * JS Array.sort is stable, and `shaping` emits every dot at z = 0, so the
//     draw order is insertion order. std::sort would scramble it.
//   * `o.key ?? d` keeps an explicit 0 (composing's `spin: 0`), so Opts::get
//     returns a present zero rather than the fallback.
//   * Every index divided by a count is a floating division in JS.

#include <array>
#include <map>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace orbs {

struct Dot {
    double x = 0, y = 0, z = 0;
    double r = 0;
    // Ink on paper: 0 is the darkest ink. A dark substrate mirrors it.
    double white = 0;
    double a = 1;
};

struct Line {
    double x1 = 0, y1 = 0, x2 = 0, y2 = 0;
    double white = 0;
    double a = 1;
    double w = 0;
};

// One instant, final: dots already culled, radius-clamped and z-sorted into
// draw order; lines are drawn before the dots.
struct Frame {
    std::vector<Dot> dots;
    std::vector<Line> lines;
};

enum class State { Working, Searching, Solving, Listening, Connecting, Weaving, Composing, Breathing, Shaping };
enum class Mode { Orbits, Globe, Rubik, Wave, Web, Braid, Ribbon, Ring, Morph };

inline constexpr std::array<State, 9> kAllStates = {
    State::Working, State::Searching, State::Solving, State::Listening, State::Connecting,
    State::Weaving, State::Composing, State::Breathing, State::Shaping,
};

// The tunable knobs of a mode, keyed by upstream's own names so presets and
// golden data can be compared key for key.
class Opts {
public:
    double get(std::string_view key, double fallback) const;
    bool has(std::string_view key) const;
    // Truthiness as JS sees a number: present and non-zero.
    bool truthy(std::string_view key) const;
    void set(std::string_view key, double value);
    const std::map<std::string, double, std::less<>> &values() const { return m_values; }

private:
    std::map<std::string, double, std::less<>> m_values;
};

struct Resolved {
    Mode mode;
    double speed;  // multiplies the shared clock
    Opts opts;
};

Mode modeFor(State state);
std::string_view stateName(State state);
std::string_view modeName(Mode mode);
std::optional<State> stateFromName(std::string_view name);

// Upstream ships two tuned designs, 64 and 20 px — separate tunings, not a
// scale factor. Any other size resolves to the nearer of the two.
int presetSizeFor(double size);
Resolved resolvePreset(State state, int presetSize);

// Geometry for `mode` in a `size` x `size` px frame at time `t` (seconds of
// the already speed-scaled clock).
Frame frame(Mode mode, double size, double t, const Opts &opts);

} // namespace orbs
