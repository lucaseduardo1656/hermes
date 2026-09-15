#version 440

// One oriented quad per mark. Every corner carries the mark's centre, its
// axis and half-extent; the quad is inflated here by one device pixel so the
// antialiasing ramp in orb.frag always has room, whatever the item's scale.

layout(location = 0) in vec2 center;
layout(location = 1) in vec2 axis;
layout(location = 2) in vec2 corner;    // (±1, ±1)
layout(location = 3) in vec2 halfSize;  // circle: (r, r); line: (length/2, width/2)
layout(location = 4) in float kind;     // 0 circle, 1 line
layout(location = 5) in vec4 color;     // premultiplied

layout(location = 0) out vec2 vLocal;   // device px, in the mark's own frame
layout(location = 1) out vec2 vHalf;    // device px
layout(location = 2) out float vKind;
layout(location = 3) out vec4 vColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pxPerUnit;  // device pixels per item unit
};

void main()
{
    float ppu = max(pxPerUnit, 1e-4);
    vec2 local = corner * (halfSize + vec2(1.0 / ppu));
    vec2 perp = vec2(-axis.y, axis.x);
    vec2 p = center + axis * local.x + perp * local.y;
    vLocal = local * ppu;
    vHalf = halfSize * ppu;
    vKind = kind;
    vColor = color;
    gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
