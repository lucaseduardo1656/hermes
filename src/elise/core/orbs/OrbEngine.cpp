#include "OrbEngine.h"

// Transcribed from thinking-orbs src/engine/{core,profiles,lattice,orbits,
// web,braid,ribbon,morph}.ts and src/presets.ts. Structure and names follow
// upstream file by file so a diff against a future upstream change stays
// readable; comments that explain the *design* are upstream's, condensed.

#include <algorithm>
#include <cmath>
#include <utility>

namespace orbs {

namespace {

constexpr double kPi = 3.141592653589793;  // Math.PI

// JS Math.round: halves go up, including negative ones.
double jsRound(double x) { return std::floor(x + 0.5); }

// ── core.ts ─────────────────────────────────────────────────────────────────

double lerp(double a, double b, double f) { return a + (b - a) * f; }
double frac(double x) { return x - std::floor(x); }

// Deterministic hash in [0, 1).
double hashD(double a, double b)
{
    const double h = std::sin(a * 12.9898 + b * 78.233) * 43758.5453;
    return h - std::floor(h);
}

// Value noise on a 2D lattice — smooth, deterministic, cheap.
double vnoise(double x, double y)
{
    const double xi = std::floor(x);
    const double yi = std::floor(y);
    double fx = x - xi;
    double fy = y - yi;
    fx = fx * fx * (3 - 2 * fx);
    fy = fy * fy * (3 - 2 * fy);
    const double a = hashD(xi, yi);
    const double b = hashD(xi + 1, yi);
    const double c = hashD(xi, yi + 1);
    const double d = hashD(xi + 1, yi + 1);
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
}

using Vec3 = std::array<double, 3>;

// Stable directions on a unit sphere (Fibonacci lattice).
Vec3 fibDir(double i, double n)
{
    const double golden = kPi * (3 - std::sqrt(5.0));
    const double y = 1 - (2 * (i + 0.5)) / n;
    const double rad = std::sqrt(1 - y * y);
    const double a = i * golden;
    return {rad * std::cos(a), y, rad * std::sin(a)};
}

// Shortest signed angular distance, wrapped to (-π, π].
double angleDelta(double a, double b) { return std::atan2(std::sin(a - b), std::cos(a - b)); }

// Shared spin + tilt + orthographic projection.
struct Proj {
    double st, ct, sy, cyw, cx, cy, scale;
    Proj(double yaw, double tilt, double cx_, double cy_, double scale_)
        : st(std::sin(tilt)), ct(std::cos(tilt)), sy(std::sin(yaw)), cyw(std::cos(yaw)),
          cx(cx_), cy(cy_), scale(scale_) {}
    Vec3 operator()(double x, double y, double z) const
    {
        const double x1 = x * cyw + z * sy;
        const double z1 = -x * sy + z * cyw;
        const double y1 = y * ct - z1 * st;
        const double z2 = y * st + z1 * ct;
        return {cx + x1 * scale, cy - y1 * scale, z2};
    }
};

// Radii were tuned for a 300pt frame; sub-linear scaling keeps small
// spinners legible.
double radiusScale(double size, double pow) { return std::pow(size / 300, pow); }

// Drop invisible marks, clamp radii to the mode floor, z-sort far → near.
// Stable: equal depths keep emission order, exactly as JS Array.sort does.
Frame finalizeFrame(std::vector<Dot> dots, std::vector<Line> lines, double rMin)
{
    Frame f;
    f.dots.reserve(dots.size());
    for (Dot &d : dots) {
        if (d.a < 0.02)
            continue;
        d.r = std::max(rMin, d.r);
        f.dots.push_back(d);
    }
    std::stable_sort(f.dots.begin(), f.dots.end(),
                     [](const Dot &a, const Dot &b) { return a.z < b.z; });
    f.lines.reserve(lines.size());
    for (const Line &l : lines)
        if (l.a >= 0.02)
            f.lines.push_back(l);
    return f;
}

// `finalizeFrame(dots, lines, o.rMin)` — an undefined rMin takes the 0.3 default.
double rMinOf(const Opts &o) { return o.get("rMin", 0.3); }

// ── lattice.ts ──────────────────────────────────────────────────────────────

struct Move {
    int axis;
    double lo, hi, ang;
};

struct SolveCycle {
    std::vector<double> amount;
    int active;
};

// Rapid eased moves scramble, then replay in reverse (palindrome) so
// everything clicks back to solved, rests, repeats.
SolveCycle solveCycle(double time, int count, double slotDur, double rest)
{
    const double cyc = 2 * count * slotDur + rest;
    const double tc = std::fmod(time, cyc);
    SolveCycle sc{std::vector<double>(std::size_t(count), 0.0), -1};
    if (tc < 2 * count * slotDur) {
        const int slot = int(std::floor(tc / slotDur));
        const double p = (tc - slot * slotDur) / slotDur;
        const double cl = std::min(1.0, p / 0.7);
        const double ep = 1 - std::pow(1 - cl, 3);  // machine ease-out
        if (slot < count) {
            for (int i = 0; i < slot; i++) sc.amount[i] = 1;
            sc.amount[slot] = ep;
            sc.active = slot;
        } else {
            const int u = 2 * count - 1 - slot;
            for (int i = 0; i < u; i++) sc.amount[i] = 1;
            sc.amount[u] = 1 - ep;
            sc.active = u;
        }
    }
    return sc;
}

std::vector<Move> makeMoves(int count)
{
    std::vector<Move> moves;
    moves.reserve(std::size_t(count));
    for (int i = 0; i < count; i++) {
        const int axis = int(std::min(2.0, std::floor(hashD(i, 2.3) * 3)));
        const double lo = -1.0 + 0.5 * std::min(3.0, std::floor(hashD(i, 5.9) * 4));
        const double dir = hashD(i, 7.7) < 0.5 ? 1 : -1;
        moves.push_back({axis, lo, lo + 0.5, (dir * kPi) / 2});
    }
    return moves;
}

// Returns the rotated point and whether it sits in the band being turned.
std::pair<Vec3, bool> applyMoves(Vec3 p, const std::vector<Move> &moves, const SolveCycle &sc)
{
    double x = p[0], y = p[1], z = p[2];
    bool inActive = false;
    for (std::size_t i = 0; i < moves.size(); i++) {
        if (sc.amount[i] <= 0)
            continue;
        const Move &mv = moves[i];
        const double coord = mv.axis == 0 ? x : mv.axis == 1 ? y : z;
        if (coord < mv.lo || coord >= mv.hi)
            continue;
        if (int(i) == sc.active)
            inActive = true;
        const double a = mv.ang * sc.amount[i];
        const double ca = std::cos(a);
        const double sa = std::sin(a);
        if (mv.axis == 0) {
            const double y2 = y * ca - z * sa;
            z = y * sa + z * ca;
            y = y2;
        } else if (mv.axis == 1) {
            const double x2 = x * ca + z * sa;
            z = -x * sa + z * ca;
            x = x2;
        } else {
            const double x2 = x * ca - y * sa;
            y = x * sa + y * ca;
            x = x2;
        }
    }
    return {{x, y, z}, inActive};
}

// Globe: lat/long field, a scan meridian sweeps — searching.
Frame frameGlobe(double size, double t, const Opts &o)
{
    const double spin = 0.5;
    const double cx = size / 2, cy = size / 2;
    const double radius = (size / 2) * 0.82;
    const double tilt = 0.4 + 0.06 * std::sin(t * 0.35);
    const Proj pt(t * spin, tilt, cx, cy, radius);
    // scan sweeps relative to the spin; scanMul scales that relative rate
    const double scan = t * (spin + (1.7 - spin) * o.get("scanMul", 1));
    const double rs = radiusScale(size, o.get("rsPow", 0.6));
    const double dimBase = o.get("dimBase", 1);
    const double rBase = o.get("rBase", 0.6), rDepth = o.get("rDepth", 1.7), rBoost = o.get("rBoost", 1);
    const double inkFar = o.get("inkFar", 0.62), inkSpan = o.get("inkSpan", 0.54);

    std::vector<Dot> dots;
    const double latRings = o.get("latRings", 17);
    const double lonDensity = o.get("lonDensity", 44);
    for (int li = 0; li <= latRings; li++) {
        const double lat = -kPi / 2 + (li / latRings) * kPi;
        const double cosLat = std::cos(lat), sinLat = std::sin(lat);
        const double lonCount = std::max(1.0, jsRound(std::abs(cosLat) * lonDensity));
        for (int lj = 0; lj < lonCount; lj++) {
            const double lon = (lj / lonCount) * 2 * kPi;
            const Vec3 p = pt(cosLat * std::cos(lon), sinLat, cosLat * std::sin(lon));
            const double z = p[2];
            const double depth = (z + 1) / 2;
            // the scan: a moving meridian read as a size ripple, not a shine
            const double d = angleDelta(lon + t * spin, scan);
            const double boost = std::exp(-(d * d) / 0.18) * std::max(0.0, z);
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = z;
            dot.r = (rBase + rDepth * depth + rBoost * boost) * rs;
            dot.white = inkFar - inkSpan * depth;
            // dimBase < 1 fades un-scanned dots so the meridian reads clearly
            dot.a = dimBase + (1 - dimBase) * std::min(1.0, boost);
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// Rubik: bands twist in quarter turns, scramble → solve — solving.
Frame frameRubik(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    const double R = (size / 2) * 0.82;
    const Proj pt(t * 0.55, 0.35 + 0.1 * std::sin(t * 0.9), cx, cy, R);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));
    const int moveCount = int(o.get("moveCount", 14));
    const std::vector<Move> moves = makeMoves(moveCount);
    const SolveCycle sc = solveCycle(t, moveCount, 0.42, 1.2);
    const double rBase = o.get("rBase", 0.6), rDepth = o.get("rDepth", 1.7), rActive = o.get("rActive", 0.3);
    const double inkFar = o.get("inkFar", 0.62), inkSpan = o.get("inkSpan", 0.54);

    std::vector<Dot> dots;
    const double latRings = o.get("latRings", 15);
    const double lonDensity = o.get("lonDensity", 40);
    for (int li = 0; li <= latRings; li++) {
        const double lat = -kPi / 2 + (li / latRings) * kPi;
        const double cosLat = std::cos(lat), sinLat = std::sin(lat);
        const double lonCount = std::max(1.0, jsRound(std::abs(cosLat) * lonDensity));
        for (int lj = 0; lj < lonCount; lj++) {
            const double lon = (lj / lonCount) * 2 * kPi;
            const auto [q, inActive] =
                applyMoves({cosLat * std::cos(lon), sinLat, cosLat * std::sin(lon)}, moves, sc);
            const Vec3 p = pt(q[0], q[1], q[2]);
            const double depth = (p[2] + 1) / 2;
            // the band being turned inks a touch darker — the "hand"
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = (rBase + rDepth * depth + (inActive ? rActive : 0)) * rs;
            dot.white = inkFar - inkSpan * depth - (inActive ? 0.14 : 0);
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// Wave: a waveform rolls through the rings — listening.
Frame frameWave(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    // 0.76 base × 1.15 — the undulation pulls the sphere inward, so the
    // radius is scaled up to match the other lattice modes
    const double R = (size / 2) * 0.874;
    const Proj pt(t * 0.18, 0.38, cx, cy, 1);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));
    const double rBase = o.get("rBase", 0.6), rDepth = o.get("rDepth", 1.7);

    std::vector<Dot> dots;
    const double rings = o.get("rings", 15);
    const double lonDensity = o.get("lonDensity", 40);
    for (int ri = 0; ri <= rings; ri++) {
        const double lat = -kPi / 2 + (ri / rings) * kPi;
        const double cosLat = std::cos(lat), sinLat = std::sin(lat);
        // two waves, different tempi — organic, never quite repeating
        const double w = 0.62 * std::sin(t * 2.1 - ri * 0.52) + 0.38 * std::sin(t * 1.27 + ri * 0.83);
        const double rr = R * (0.88 + 0.105 * w);
        const double lonCount = std::max(1.0, jsRound(std::abs(cosLat) * lonDensity));
        for (int lj = 0; lj < lonCount; lj++) {
            const double lon = (lj / lonCount) * 2 * kPi;
            const Vec3 p = pt(cosLat * std::cos(lon) * rr, sinLat * rr, cosLat * std::sin(lon) * rr);
            const double depth = (p[2] / R + 1) / 2;
            const double crest = std::max(0.0, w);
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = (rBase + rDepth * depth) * (1 + 0.4 * crest) * rs;
            dot.white = 0.66 - 0.56 * depth - 0.1 * crest;
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// ── orbits.ts ───────────────────────────────────────────────────────────────

// Particles on tilted orbits — working. Coreless: ghost paths + particles.
Frame frameOrbits(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    const double R = (size / 2) * 0.82;
    const Proj pt(t * 0.12, 0.3, cx, cy, 1);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));

    std::vector<Dot> dots;
    const double orbitN = o.get("orbitN", 12);
    const double ghostN = o.get("ghostN", 40);
    const double particles = o.get("particles", 3);
    const double ghostR = o.get("ghostR", 0.9), ghostA = o.get("ghostA", 0.5);
    const double partR = o.get("partR", 1.2), partRDepth = o.get("partRDepth", 1.6);

    for (int orb = 0; orb < orbitN; orb++) {
        const double h1 = hashD(orb, 1.7);
        const double h2 = hashD(orb, 5.2);
        const double h3 = hashD(orb, 8.9);
        const double ro = R * (0.45 + 0.52 * h1);
        const double th = h1 * 2 * kPi;
        const double phi = std::acos(2 * h2 - 1);
        // orbit plane basis (u, v ⟂ normal n)
        const double nx = std::sin(phi) * std::cos(th);
        const double ny = std::cos(phi);
        const double nz = std::sin(phi) * std::sin(th);
        double ux = -ny;
        double uy = nx;
        const double uz = 0;
        const double ul = std::max(1e-6, std::sqrt(ux * ux + uy * uy));
        ux /= ul;
        uy /= ul;
        const double vx = ny * uz - nz * uy;
        const double vy = nz * ux - nx * uz;
        const double vz = nx * uy - ny * ux;
        const double speed = (0.25 + 0.55 * h3) * (h3 > 0.5 ? 1 : -1);

        auto onOrbit = [&](double a) {
            return pt((ux * std::cos(a) + vx * std::sin(a)) * ro,
                      (uy * std::cos(a) + vy * std::sin(a)) * ro,
                      (uz * std::cos(a) + vz * std::sin(a)) * ro);
        };

        // ghost path
        for (int k = 0; k < ghostN; k++) {
            const Vec3 p = onOrbit((k / ghostN) * 2 * kPi);
            const double depth = (p[2] / ro + 1) / 2;
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = ghostR * rs;
            dot.white = 0.72;
            dot.a = ghostA * (0.4 + 0.6 * depth);
            dots.push_back(dot);
        }
        // the particles doing the work
        for (int m = 0; m < particles; m++) {
            const Vec3 p = onOrbit(t * speed + (m / particles) * 2 * kPi + h2 * 6);
            const double depth = (p[2] / ro + 1) / 2;
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = (partR + partRDepth * depth) * rs;
            dot.white = 0.3 - 0.22 * depth;
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// ── web.ts ──────────────────────────────────────────────────────────────────

// A constellation wires itself — connecting. Nodes drift under value noise;
// close pairs grow edges; packets run along re-picked node pairs.
Frame frameWeb(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    const double R = (size / 2) * 0.8 * o.get("spread", 1);
    // the projector carries the radius, so node vectors stay unit-length and
    // the distances below are in unit-sphere space
    const Proj pt(t * 0.12, 0.32, cx, cy, R);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));

    const int nodeN = int(o.get("nodeN", 30));
    const double thr = o.get("thr", 0.72);
    const double nodeR = o.get("nodeR", 1.4);
    const double nodeRDepth = o.get("nodeRDepth", 1.8);
    const double lineW = o.get("lineW", 0.8);

    std::vector<Vec3> nodes;
    nodes.reserve(std::size_t(nodeN));
    for (int i = 0; i < nodeN; i++) {
        const Vec3 d = fibDir(i, nodeN);
        const double x = d[0] + 0.3 * (vnoise(i * 0.31 + 9, t * 0.24) - 0.5) * 2;
        const double y = d[1] + 0.3 * (vnoise(i * 0.53 + 27, t * 0.21) - 0.5) * 2;
        const double z = d[2] + 0.3 * (vnoise(i * 0.77 + 55, t * 0.27) - 0.5) * 2;
        const double l = std::sqrt(x * x + y * y + z * z);
        nodes.push_back({x / l, y / l, z / l});
    }

    std::vector<Line> lines;
    std::vector<Dot> dots;

    // edges between close neighbours, alpha by proximity + depth
    for (int i = 0; i < nodeN; i++) {
        for (int j = i + 1; j < nodeN; j++) {
            const double dx = nodes[i][0] - nodes[j][0];
            const double dy = nodes[i][1] - nodes[j][1];
            const double dz = nodes[i][2] - nodes[j][2];
            const double dist = std::sqrt(dx * dx + dy * dy + dz * dz);
            if (dist >= thr)
                continue;
            const Vec3 p1 = pt(nodes[i][0], nodes[i][1], nodes[i][2]);
            const Vec3 p2 = pt(nodes[j][0], nodes[j][1], nodes[j][2]);
            const double depth = ((p1[2] + p2[2]) / 2 + 1) / 2;
            Line line;
            line.x1 = p1[0];
            line.y1 = p1[1];
            line.x2 = p2[0];
            line.y2 = p2[1];
            line.white = 0.42;
            line.a = (1 - dist / thr) * (0.3 + 0.55 * depth);
            line.w = std::max(0.6, lineW * rs);
            lines.push_back(line);
        }
    }

    for (int i = 0; i < nodeN; i++) {
        const Vec3 p = pt(nodes[i][0], nodes[i][1], nodes[i][2]);
        const double depth = (p[2] + 1) / 2;
        const double pulse = 1 + 0.25 * std::sin(t * 1.4 + i * 2.7);
        Dot dot;
        dot.x = p[0];
        dot.y = p[1];
        dot.z = p[2];
        dot.r = (nodeR + nodeRDepth * depth) * pulse * rs;
        dot.white = 0.55 - 0.45 * depth;
        dots.push_back(dot);
    }

    // signals: bright packets running between paired nodes
    const double signals = o.get("signals", 5);
    for (int s = 0; s < signals; s++) {
        const double seg = std::floor(t * 0.55 + s * 7.31);
        const int a = int(std::floor(hashD(seg, s * 3.1 + 1.7) * nodeN));
        const int b = int(std::floor(hashD(seg, s * 5.7 + 4.2) * nodeN));
        if (a == b)
            continue;
        const double f = frac(t * 0.55 + s * 7.31);
        const double x = lerp(nodes[a][0], nodes[b][0], f);
        const double y = lerp(nodes[a][1], nodes[b][1], f);
        const double z = lerp(nodes[a][2], nodes[b][2], f);
        const double l = std::max(1e-6, std::sqrt(x * x + y * y + z * z));
        const Vec3 p = pt(x / l, y / l, z / l);
        const double depth = (p[2] + 1) / 2;
        Dot dot;
        dot.x = p[0];
        dot.y = p[1];
        dot.z = p[2];
        dot.r = (nodeR * 1.5 + nodeRDepth * depth) * rs;
        dot.white = 0.05;
        dot.a = 0.5 + 0.5 * depth;
        dots.push_back(dot);
    }

    return finalizeFrame(std::move(dots), std::move(lines), rMinOf(o));
}

// ── braid.ts / ribbon.ts share a faint ghost sphere ─────────────────────────

void ghostSphere(std::vector<Dot> &dots, const Proj &pt, double R, double rs, double ghostN)
{
    for (int i = 0; i < ghostN; i++) {
        const Vec3 d = fibDir(i, ghostN);
        const Vec3 p = pt(d[0] * R, d[1] * R, d[2] * R);
        const double depth = (p[2] / R + 1) / 2;
        Dot dot;
        dot.x = p[0];
        dot.y = p[1];
        dot.z = p[2];
        dot.r = 0.8 * rs;
        dot.white = 0.78;
        dot.a = 0.1 + 0.22 * depth;
        dots.push_back(dot);
    }
}

// Braid: three strands plait around the sphere — weaving.
Frame frameBraid(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    const double R = (size / 2) * 0.76;
    const Proj pt(t * 0.4, 0.3, cx, cy, 1);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));

    std::vector<Dot> dots;
    ghostSphere(dots, pt, R, rs, o.get("ghostN", 150));

    const double strandN = o.get("strandN", 52);
    const double turns = o.get("turns", 3);
    const double rBase = o.get("rBase", 1.2), rDepth = o.get("rDepth", 1.8);
    for (int s = 0; s < 3; s++) {
        const double phase = (s / 3.0) * 2 * kPi;
        for (int i = 0; i < strandN; i++) {
            // u walks pole to pole; the frac() drift slides the whole strand along
            const double u = (frac(i / strandN + t * 0.045) * 2 - 1) * 0.96;
            const double surf = std::sqrt(std::max(0.0, 1 - u * u));
            const double endFade = std::min(1.0, (1 - std::abs(u)) / 0.1);
            const double a = u * kPi * turns + phase;
            // radial breathing: strands trade places — the over/under of a plait
            const double weave = 1 + 0.075 * std::sin(u * kPi * turns * 2 + phase * 2 + t * 0.8);
            const double rr = surf * R * weave;
            const Vec3 p = pt(std::cos(a) * rr, u * R * weave, std::sin(a) * rr);
            const double depth = (p[2] / R + 1) / 2;
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = (rBase + rDepth * depth) * rs;
            dot.white = 0.55 - 0.45 * depth;
            dot.a = endFade * (0.45 + 0.55 * depth);
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// Ribbon: an undulating sash of parallel strands on a great circle —
// composing. With `faceOn` the same painter is "breathing": a face-on ring
// whose radius, not its out-of-plane offset, undulates.
Frame frameRibbon(double size, double t, const Opts &o)
{
    const double cx = size / 2, cy = size / 2;
    const double R = (size / 2) * 0.78;
    // spin scales the 3D tumble; 0 freezes the band, leaving the undulation
    const double spin = o.get("spin", 1);
    const double camTilt = 0.3;
    const Proj pt(t * 0.1 * spin, camTilt, cx, cy, 1);
    const double rs = radiusScale(size, o.get("rsPow", 0.6));
    const bool faceOn = o.truthy("faceOn");

    std::vector<Dot> dots;
    ghostSphere(dots, pt, R, rs, o.get("ghostN", 150));

    // The band plane, precessing (frozen at spin 0). Face-on sets
    // ta = -camTilt so the projection's cos(ta + camTilt) squash is 1 and the
    // band reads as a true circle.
    const double ya = t * 0.24 * spin;
    const double ta = faceOn ? -camTilt : 0.55 + 0.3 * std::sin(t * 0.18) * spin;
    const double ux = std::cos(ya);
    const double uy = 0;
    const double uz = std::sin(ya);
    const double vx = -uz * std::sin(ta);
    const double vy = std::cos(ta);
    const double vz = ux * std::sin(ta);
    // plane normal n = u × v
    const double nx = uy * vz - uz * vy;
    const double ny = uz * vx - ux * vz;
    const double nz = ux * vy - uy * vx;

    // Radial lobes swell past R, so face-on pulls the base radius in by most
    // of the wobble amplitude and the silhouette stays inside the frame.
    const double wobMul = o.get("wobMul", 1);
    const double wobAmp = 0.23 * wobMul;
    const double baseR = faceOn ? R / (1 + 0.85 * wobAmp) : R;

    const double baseLanes = o.get("lanes", 5);
    const double segs = o.get("segs", 88);
    const double lanes = std::max(1.0, jsRound(baseLanes * o.get("bandMul", 1)));
    const double rBase = o.get("rBase", 1.1), rDepth = o.get("rDepth", 1.7);
    for (int w = 0; w < lanes; w++) {
        const double laneOff = (w - (lanes - 1) / 2) * 0.075;
        const double edge = std::abs(w - (lanes - 1) / 2) / std::max(1.0, (lanes - 1) / 2);
        for (int k = 0; k < segs; k++) {
            const double a = (k / segs) * 2 * kPi;
            // two traveling waves along the band; wobMul 0 is a clean band
            const double wob =
                (0.16 * std::sin(a * 3 - t * 1.7 + w * 0.22) + 0.07 * std::sin(a * 5 + t * 1.1)) * wobMul;
            // A normal-direction wobble is undone by the re-normalisation below,
            // so ribbon's sash can only pull inward; face-on modulates the
            // in-plane radius instead, so lobes genuinely swell and pinch.
            const double radial = faceOn ? 1 + wob : 1;
            const double off = faceOn ? laneOff : laneOff + wob;
            const double x = ux * std::cos(a) + vx * std::sin(a) + nx * off;
            const double y = uy * std::cos(a) + vy * std::sin(a) + ny * off;
            const double z = uz * std::cos(a) + vz * std::sin(a) + nz * off;
            const double l = std::sqrt(x * x + y * y + z * z);
            const double rr = baseR * radial;
            const Vec3 p = pt((x / l) * rr, (y / l) * rr, (z / l) * rr);
            const double depth = (p[2] / R + 1) / 2;
            Dot dot;
            dot.x = p[0];
            dot.y = p[1];
            dot.z = p[2];
            dot.r = (rBase + rDepth * depth) * (1 - 0.25 * edge) * rs;
            dot.white = 0.52 - 0.44 * depth + 0.18 * edge;
            dot.a = 0.4 + 0.6 * depth;
            dots.push_back(dot);
        }
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// ── morph.ts ────────────────────────────────────────────────────────────────

using Pt2 = std::array<double, 2>;

// A closed outline parameterised by arc length, starting top-centre,
// clockwise.
struct ShapePath {
    bool circle = false;
    std::vector<Pt2> verts;
    std::vector<double> lens;
    double total = 0;

    static ShapePath makeCircle()
    {
        ShapePath p;
        p.circle = true;
        return p;
    }
    static ShapePath makePoly(std::vector<Pt2> v)
    {
        ShapePath p;
        p.verts = std::move(v);
        const std::size_t V = p.verts.size();
        for (std::size_t i = 0; i < V; i++) {
            const Pt2 &a = p.verts[i];
            const Pt2 &b = p.verts[(i + 1) % V];
            const double l = std::hypot(b[0] - a[0], b[1] - a[1]);
            p.lens.push_back(l);
            p.total += l;
        }
        return p;
    }

    Pt2 at(double f) const
    {
        if (circle) {
            const double a = -kPi / 2 + f * 2 * kPi;
            return {std::cos(a) * 0.24, std::sin(a) * 0.24};
        }
        const std::size_t V = verts.size();
        double target = f * total;
        std::size_t i = 0;
        while (target > lens[i] && i < V - 1) {
            target -= lens[i];
            i++;
        }
        const Pt2 &a = verts[i];
        const Pt2 &b = verts[(i + 1) % V];
        const double ff = lens[i] != 0 ? std::min(1.0, target / lens[i]) : 0;
        return {a[0] + (b[0] - a[0]) * ff, a[1] + (b[1] - a[1]) * ff};
    }
};

const std::array<ShapePath, 3> &morphCycle()
{
    static const std::array<ShapePath, 3> cycle = {
        ShapePath::makeCircle(),
        ShapePath::makePoly({{0.0, -0.26}, {0.24, 0.16}, {-0.24, 0.16}}),
        // 5-vertex walk so the square also starts at top-centre
        ShapePath::makePoly({{0, -0.2}, {0.2, -0.2}, {0.2, 0.2}, {-0.2, 0.2}, {-0.2, -0.2}}),
    };
    return cycle;
}

double smoothE(double x) { return x * x * (3 - 2 * x); }

// low floor keeps sparse outlines possible while never degenerating
double morphN(double d) { return std::max(6.0, jsRound(34 * d)); }

constexpr double kMorphHold = 1.4;
constexpr double kMorphMorph = 0.9;
constexpr double kMorphSeg = kMorphHold + kMorphMorph;

// A dotted outline cycling circle → triangle → square — shaping. The two
// neighbouring paths are blended, then dots are laid EVENLY along the blended
// outline so spacing stays uniform at every instant.
Frame frameMorph(double size, double t, const Opts &o)
{
    const auto &cycle = morphCycle();
    const int K = int(cycle.size());
    const double tc = std::fmod(t, kMorphSeg * K);
    const int k = int(std::floor(tc / kMorphSeg));
    const double local = tc - k * kMorphSeg;
    const double m = local > kMorphHold ? smoothE((local - kMorphHold) / kMorphMorph) : 0;
    const double sprd = o.get("spread", 1);

    const ShapePath &pA = cycle[std::size_t(k)];
    const ShapePath &pB = cycle[std::size_t((k + 1) % K)];
    constexpr int M = 160;
    std::array<Pt2, M> pts;
    for (int i = 0; i < M; i++) {
        const double f = double(i) / M;
        const Pt2 a = pA.at(f);
        const Pt2 b = pB.at(f);
        pts[std::size_t(i)] = {(a[0] + (b[0] - a[0]) * m) * sprd, (a[1] + (b[1] - a[1]) * m) * sprd};
    }
    std::array<double, M> L;
    double total = 0;
    for (int i = 0; i < M; i++) {
        const Pt2 &a = pts[std::size_t(i)];
        const Pt2 &b = pts[std::size_t((i + 1) % M)];
        L[std::size_t(i)] = std::hypot(b[0] - a[0], b[1] - a[1]);
        total += L[std::size_t(i)];
    }

    // radius depends only on rDot; the count sets the gaps. Formed shapes
    // breathe a little.
    const double n = morphN(o.get("iconD", 1));
    const double re = o.get("rDot", 0.021) * 1.35 * sprd;
    const double pulse = 1 + 0.02 * std::sin(local * 3.1);

    std::vector<Dot> dots;
    const double c2 = size / 2;
    int seg = 0;
    double acc = 0;
    for (int k2 = 0; k2 < n; k2++) {
        const double target = (k2 / n) * total;
        while (acc + L[std::size_t(seg)] < target && seg < M - 1) {
            acc += L[std::size_t(seg)];
            seg++;
        }
        const Pt2 &a = pts[std::size_t(seg)];
        const Pt2 &b = pts[std::size_t((seg + 1) % M)];
        const double Ls = L[std::size_t(seg)];
        const double f = Ls != 0 ? std::min(1.0, (target - acc) / Ls) : 0;
        const double x = (a[0] + (b[0] - a[0]) * f) * pulse;
        const double y = (a[1] + (b[1] - a[1]) * f) * pulse;
        Dot dot;
        dot.x = c2 + x * size;
        dot.y = c2 + y * size;
        dot.z = 0;
        dot.r = std::max(0.35, re * size);
        dot.white = 0.1;
        dots.push_back(dot);
    }
    return finalizeFrame(std::move(dots), {}, rMinOf(o));
}

// ── profiles.ts ─────────────────────────────────────────────────────────────

using KV = std::initializer_list<std::pair<const char *, double>>;

Opts makeOpts(KV kv)
{
    Opts o;
    for (const auto &[k, v] : kv)
        o.set(k, v);
    return o;
}

// 2-D lattices come in pairs: each side takes √scale so the TOTAL count
// scales by `scale`.
const std::pair<const char *, const char *> kCountPairs[] = {
    {"latRings", "lonDensity"}, {"rings", "lonDensity"}, {"lanes", "segs"}};
const char *const kCountKeys[] = {"orbitN", "ghostN", "nodeN", "strandN", "signals"};
const char *const kIconDensityKeys[] = {"iconD"};
// Every key that sets a rendered radius, so near/far falloff survives scaling.
const char *const kRadiusKeys[] = {"rBase", "rDepth", "rActive", "rDot", "ghostR",
                                   "partR", "partRDepth", "nodeR", "nodeRDepth"};

Opts scaleCounts(Opts out, double scale)
{
    std::vector<std::string> done;
    auto isDone = [&](const char *k) { return std::find(done.begin(), done.end(), k) != done.end(); };
    const double rt = std::sqrt(scale);
    for (const auto &[a, b] : kCountPairs) {
        if (out.has(a) && out.has(b) && !isDone(a) && !isDone(b)) {
            out.set(a, std::max(2.0, jsRound(out.get(a, 0) * rt)));
            out.set(b, std::max(2.0, jsRound(out.get(b, 0) * rt)));
            done.emplace_back(a);
            done.emplace_back(b);
        }
    }
    for (const char *k : kCountKeys) {
        // 0 means the mode opted out of that layer (ring has no ghost sphere);
        // scaling must not resurrect it as a single stray dot
        if (out.has(k) && out.get(k, 0) != 0 && !isDone(k))
            out.set(k, std::max(1.0, jsRound(out.get(k, 0) * scale)));
    }
    for (const char *k : kIconDensityKeys)
        if (out.has(k))
            out.set(k, std::max(0.02, out.get(k, 0) * scale));
    return out;
}

Opts scaleRadii(Opts out, double scale)
{
    for (const char *k : kRadiusKeys)
        if (out.has(k))
            out.set(k, out.get(k, 0) * scale);
    // spacing-derived radii (the morph outline) use the multiplier itself
    out.set("rSizeMul", out.get("rSizeMul", 1) * scale);
    return out;
}

Opts baseProfile(Mode mode)
{
    switch (mode) {
    case Mode::Globe:
        return makeOpts({{"latRings", 17}, {"lonDensity", 44}, {"rBase", 0.6}, {"rDepth", 1.7}, {"rBoost", 1.0},
                         {"inkFar", 0.62}, {"inkSpan", 0.54}, {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Orbits:
        return makeOpts({{"orbitN", 12}, {"ghostN", 40}, {"ghostR", 0.9}, {"ghostA", 0.5}, {"particles", 3},
                         {"partR", 1.2}, {"partRDepth", 1.6}, {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Rubik:
        return makeOpts({{"latRings", 15}, {"lonDensity", 40}, {"moveCount", 14}, {"rBase", 0.6}, {"rDepth", 1.7},
                         {"rActive", 0.3}, {"inkFar", 0.62}, {"inkSpan", 0.54}, {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Wave:
        return makeOpts({{"rings", 15}, {"lonDensity", 40}, {"rBase", 0.6}, {"rDepth", 1.7}, {"rsPow", 0.6},
                         {"rMin", 0.3}});
    case Mode::Web:
        return makeOpts({{"nodeN", 30}, {"thr", 0.72}, {"signals", 5}, {"nodeR", 1.4}, {"nodeRDepth", 1.8},
                         {"lineW", 0.8}, {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Braid:
        return makeOpts({{"strandN", 52}, {"turns", 3.0}, {"ghostN", 150}, {"rBase", 1.2}, {"rDepth", 1.8},
                         {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Ribbon:
        return makeOpts({{"lanes", 5}, {"segs", 88}, {"ghostN", 150}, {"rBase", 1.1}, {"rDepth", 1.7},
                         {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Ring:
        return makeOpts({{"lanes", 5}, {"segs", 88}, {"ghostN", 0}, {"faceOn", 1}, {"rBase", 1.1},
                         {"rDepth", 1.7}, {"rsPow", 0.6}, {"rMin", 0.3}});
    case Mode::Morph:
        return makeOpts({{"rDot", 0.021}, {"iconD", 1}, {"rMin", 0.25}});
    }
    return {};
}

// ── presets.ts ──────────────────────────────────────────────────────────────

struct Preset {
    double speed, count, size;
    // A vector, not an initializer_list: these live in function-local statics,
    // and an initializer_list member would point at a backing array whose
    // lifetime is not something to lean on.
    std::vector<std::pair<const char *, double>> extra;
};

// The shipped tunings: nine states × two sizes, baked upstream.
const Preset &presetFor(Mode mode, int presetSize)
{
    const bool big = presetSize == 64;
    switch (mode) {
    case Mode::Orbits: {
        static const Preset p64{1.885, 1, 1, {}}, p20{3.9, 0.238, 2.4, {}};
        return big ? p64 : p20;
    }
    case Mode::Globe: {
        static const Preset p64{2.015, 0.42, 1.15, {{"scanMul", 4.08}, {"dimBase", 0.45}}},
                            p20{2.665, 0.105, 1.75, {{"scanMul", 4.335}, {"dimBase", 0.45}}};
        return big ? p64 : p20;
    }
    case Mode::Rubik: {
        static const Preset p64{1.82, 0.35, 1.05, {}}, p20{1.95, 0.088, 1.9, {}};
        return big ? p64 : p20;
    }
    case Mode::Wave: {
        static const Preset p64{4.388, 0.341, 1, {}}, p20{3.998, 0.105, 1.6, {}};
        return big ? p64 : p20;
    }
    case Mode::Web: {
        static const Preset p64{3.315, 1.35, 0.95, {}}, p20{6.63, 0.25, 1.52, {}};
        return big ? p64 : p20;
    }
    case Mode::Braid: {
        static const Preset p64{1.625, 0.5, 1, {}}, p20{2.75, 0.1125, 1.36, {}};
        return big ? p64 : p20;
    }
    case Mode::Ribbon: {
        static const Preset p64{2.34, 0.25, 0.85, {{"spin", 0}, {"bandMul", 3.9}, {"wobMul", 1}}},
                            p20{3.12, 0.051, 1.073, {{"spin", 0}, {"bandMul", 4.94}, {"wobMul", 1}}};
        return big ? p64 : p20;
    }
    case Mode::Ring: {
        static const Preset p64{3.24, 0.25, 0.956, {{"spin", 0}, {"bandMul", 3.627}, {"wobMul", 0.368}}},
                            p20{3.78, 0.028, 1.622, {{"spin", 0}, {"bandMul", 3.968}, {"wobMul", 0.565}}};
        return big ? p64 : p20;
    }
    case Mode::Morph: {
        static const Preset p64{2.405, 0.702, 0.395, {{"spread", 1.45}}},
                            p20{2.08, 0.53, 1.011, {{"spread", 1.45}}};
        return big ? p64 : p20;
    }
    }
    static const Preset fallback{1, 1, 1, {}};
    return fallback;
}

} // namespace

// ── Opts ────────────────────────────────────────────────────────────────────

double Opts::get(std::string_view key, double fallback) const
{
    const auto it = m_values.find(key);
    return it == m_values.end() ? fallback : it->second;
}

bool Opts::has(std::string_view key) const { return m_values.find(key) != m_values.end(); }

bool Opts::truthy(std::string_view key) const
{
    const auto it = m_values.find(key);
    return it != m_values.end() && it->second != 0 && !std::isnan(it->second);
}

void Opts::set(std::string_view key, double value)
{
    const auto it = m_values.find(key);
    if (it == m_values.end())
        m_values.emplace(std::string(key), value);
    else
        it->second = value;
}

// ── Public API ──────────────────────────────────────────────────────────────

Mode modeFor(State state)
{
    switch (state) {
    case State::Working:    return Mode::Orbits;
    case State::Searching:  return Mode::Globe;
    case State::Solving:    return Mode::Rubik;
    case State::Listening:  return Mode::Wave;
    case State::Connecting: return Mode::Web;
    case State::Weaving:    return Mode::Braid;
    case State::Composing:  return Mode::Ribbon;
    case State::Breathing:  return Mode::Ring;
    case State::Shaping:    return Mode::Morph;
    }
    return Mode::Orbits;
}

std::string_view stateName(State state)
{
    switch (state) {
    case State::Working:    return "working";
    case State::Searching:  return "searching";
    case State::Solving:    return "solving";
    case State::Listening:  return "listening";
    case State::Connecting: return "connecting";
    case State::Weaving:    return "weaving";
    case State::Composing:  return "composing";
    case State::Breathing:  return "breathing";
    case State::Shaping:    return "shaping";
    }
    return "working";
}

std::string_view modeName(Mode mode)
{
    switch (mode) {
    case Mode::Orbits: return "orbits";
    case Mode::Globe:  return "globe";
    case Mode::Rubik:  return "rubik";
    case Mode::Wave:   return "wave";
    case Mode::Web:    return "web";
    case Mode::Braid:  return "braid";
    case Mode::Ribbon: return "ribbon";
    case Mode::Ring:   return "ring";
    case Mode::Morph:  return "morph";
    }
    return "orbits";
}

std::optional<State> stateFromName(std::string_view name)
{
    for (State s : kAllStates)
        if (stateName(s) == name)
            return s;
    return std::nullopt;
}

int presetSizeFor(double size) { return size >= 42 ? 64 : 20; }

Resolved resolvePreset(State state, int presetSize)
{
    const Mode mode = modeFor(state);
    const Preset &preset = presetFor(mode, presetSize == 20 ? 20 : 64);
    Opts opts = baseProfile(mode);
    if (preset.count != 1)
        opts = scaleCounts(std::move(opts), preset.count);
    if (preset.size != 1)
        opts = scaleRadii(std::move(opts), preset.size);
    for (const auto &[k, v] : preset.extra)
        opts.set(k, v);
    return {mode, preset.speed, std::move(opts)};
}

Frame frame(Mode mode, double size, double t, const Opts &opts)
{
    switch (mode) {
    case Mode::Orbits: return frameOrbits(size, t, opts);
    case Mode::Globe:  return frameGlobe(size, t, opts);
    case Mode::Rubik:  return frameRubik(size, t, opts);
    case Mode::Wave:   return frameWave(size, t, opts);
    case Mode::Web:    return frameWeb(size, t, opts);
    case Mode::Braid:  return frameBraid(size, t, opts);
    // ring shares ribbon's geometry — the faceOn profile flag switches it
    case Mode::Ribbon:
    case Mode::Ring:   return frameRibbon(size, t, opts);
    case Mode::Morph:  return frameMorph(size, t, opts);
    }
    return {};
}

} // namespace orbs
