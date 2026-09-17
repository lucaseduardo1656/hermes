#version 440
// Frosted glass over the map: a window into the shared blurred backdrop
// (GlassBackdrop), veiled with a neutral tint, cut to a rounded rectangle with
// a one-pixel analytic edge, and lit along its top-left rim — the reference's
// "Passenger Load" card. One pass per glass item; the blur itself is shared.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 uvRect;        // this item's rect inside the backdrop, in uv
    vec2 itemSize;      // px
    float radius;       // px
    vec3 tintColor;
    float tintAlpha;
    vec3 edgeColor;
    float edgeAlpha;
    float shade;        // multiplies the backdrop before the tint
};
layout(binding = 1) uniform sampler2D backdrop;

float roundedBox(vec2 p, vec2 halfSize, float r)
{
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main()
{
    vec2 uv = uvRect.xy + qt_TexCoord0 * uvRect.zw;
    vec3 col = texture(backdrop, uv).rgb * shade;
    col = mix(col, tintColor, tintAlpha);

    vec2 p = (qt_TexCoord0 - 0.5) * itemSize;
    float r = min(radius, 0.5 * min(itemSize.x, itemSize.y));
    float d = roundedBox(p, 0.5 * itemSize, r);
    float coverage = clamp(0.5 - d, 0.0, 1.0);

    // Rim: a 1 px band just inside the edge, brightest at the top-left.
    float rim = clamp(1.0 - abs(d + 1.0), 0.0, 1.0);
    float light = clamp(1.15 - (qt_TexCoord0.x + qt_TexCoord0.y) * 0.65, 0.25, 1.0);
    col = mix(col, edgeColor, rim * edgeAlpha * light);

    fragColor = vec4(col, 1.0) * coverage * qt_Opacity;
}
