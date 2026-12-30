#version 440
layout(location = 0) in vec2 v_spot;
layout(location = 1) in vec2 v_half;
layout(location = 2) in vec4 v_radii;
layout(location = 3) in vec4 v_crop;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; };
layout(binding = 1) uniform sampler2D source;

float away(vec2 p, vec2 h, float r) {
    vec2 q = abs(p) - (h - r);
    if (r < .01 || q.x <= 0. || q.y <= 0.) return max(q.x, q.y) - r;
    if (v_crop.z < 2.01) return length(q) - r;
    vec2 k = max(q / r, vec2(1e-4));
    float n = v_crop.z, sum = pow(k.x, n) + pow(k.y, n), f = pow(sum, 1. / n);
    vec2 grad = pow(sum, 1. / n - 1.) * pow(k, vec2(n - 1.));
    return (f - 1.) * r / max(length(grad), .0001);
}

void main() {
    vec2 p = v_spot;
    float px = max(fwidth(p.x), .0001);
    float r = p.x < 0. ? (p.y < 0. ? v_radii.x : v_radii.w) : (p.y < 0. ? v_radii.y : v_radii.z);
    float edge = v_crop.z < .5 ? length(p) - min(v_half.x, v_half.y) : away(p, v_half, min(r, min(v_half.x, v_half.y)));
    fragColor = texture(source, v_crop.xy) * (clamp(.5 - edge / px, 0., 1.) * v_crop.w * qt_Opacity);
}
