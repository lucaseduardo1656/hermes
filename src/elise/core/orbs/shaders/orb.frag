#version 440

// Coverage for a filled circle or a butt-capped line, in device pixels.
//
// Circles paint exactly their area, πr², at every radius. The obvious choice —
// a one-pixel ramp across the edge — integrates to πr² + π/12: noise on a big
// dot, but +8% ink on a 1 px one, and these animations are mostly 0.6–2 px
// dots. At DPR 2 the "composing" logo measured 8% too heavy against Chromium's
// canvas with it. So wide dots recess the ramp by the curvature term, and
// sub-half-pixel dots are drawn at the half-pixel floor and faded to their true
// area instead of blooming or vanishing. (Upstream's React Native port found
// Chrome dropping r ≈ 0.35 outright; this keeps every dot the engine asked
// for, the same side Skia lands on.) Lines need no correction: a straight edge
// has no curvature, so their ramps already integrate to the exact width.
//
// tests/orbs_parity, 36 frozen frames (9 states × 4 instants, 64 px, DPR 2)
// against Chromium's 2D canvas: mean 0.82/255, worst 1.42/255 — the plain ramp
// measured 0.93 and 1.72.

layout(location = 0) in vec2 vLocal;
layout(location = 1) in vec2 vHalf;
layout(location = 2) in float vKind;
layout(location = 3) in vec4 vColor;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pxPerUnit;
};

void main()
{
    float r = vHalf.x;
    float d = length(vLocal);
    // r >= 0.5: a straight-edge ramp integrates to πr² + π/12; recessing it by
    // the curvature term 1/(24r) brings that back to πr².
    float wide = clamp(r + 0.5 - 1.0 / (24.0 * max(r, 0.5)) - d, 0.0, 1.0);
    // r < 0.5: the ramp at the half-pixel floor integrates to π/3, so 3r² makes
    // the painted area exactly πr².
    float narrow = clamp(1.0 - d, 0.0, 1.0) * 3.0 * r * r;
    float circle = mix(narrow, wide, step(0.5, r));

    float hw = vHalf.y;
    float hwe = max(hw, 0.5);
    float across = clamp(hwe + 0.5 - abs(vLocal.y), 0.0, 1.0) * min(1.0, hw / hwe);
    float along = clamp(vHalf.x + 0.5 - abs(vLocal.x), 0.0, 1.0);

    float coverage = mix(circle, across * along, vKind);
    fragColor = vColor * (coverage * qt_Opacity);
}
