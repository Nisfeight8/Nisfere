#version 440
// Wraps a strip around a ring: the strip's width goes once round, from
// the bottom, so its middle is at the top; its bottom edge is the inside
// of the ring and its top edge the outside. Compiled to ring.frag.qsb:
//   /usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o ring.frag.qsb ring.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // The inside of the ring, as a part of its outside radius.
    float inner;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 p = qt_TexCoord0 * 2.0 - 1.0;
    float r = length(p);
    if (r < inner || r > 1.0) {
        fragColor = vec4(0.0);
        return;
    }
    // 0 at the top, going round either way to the bottom.
    float u = atan(p.x, -p.y) / 6.28318530718 + 0.5;
    float v = 1.0 - (r - inner) / (1.0 - inner);
    fragColor = texture(source, vec2(u, v)) * qt_Opacity;
}
