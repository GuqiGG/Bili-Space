#version 440
layout(location = 0) in vec2 v_local;
layout(location = 1) in vec2 v_half;
layout(location = 2) in vec4 v_radii;
layout(location = 3) in vec4 v_fill;
layout(location = 4) in vec4 v_stroke;
layout(location = 5) in vec4 v_more;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; };
layout(binding = 1) uniform sampler2D icons;

// 连续曲线圆角：和网页版的 corner-shape: superellipse(1.5) 同一条曲线，指数 2^1.5。指数是 2 时就是正圆弧
float away(vec2 p, vec2 h, float r) {
    vec2 q = abs(p) - (h - r);
    if (r < .01 || q.x <= 0. || q.y <= 0.) return max(q.x, q.y) - r;
    if (v_more.z < 2.01) return length(q) - r;
    vec2 k = max(q / r, vec2(1e-4));
    float n = v_more.z, sum = pow(k.x, n) + pow(k.y, n), f = pow(sum, 1. / n);
    vec2 grad = pow(sum, 1. / n - 1.) * pow(k, vec2(n - 1.));
    return (f - 1.) * r / max(length(grad), .0001);
}

void main() {
    vec4 ink = vec4(v_fill.rgb * v_fill.a, v_fill.a), edge = vec4(v_stroke.rgb * v_stroke.a, v_stroke.a);
    if (v_more.x > 1.5) {
        // 图标：红色通道是线条，绿色通道是里面
        vec2 mask = texture(icons, v_local).rg;
        fragColor = (ink * mask.r + edge * mask.g * (1. - ink.a * mask.r)) * qt_Opacity;
        return;
    }
    if (v_more.x > .5) {
        // 阴影：和 Qt 自带的 RectangularShadow 同一个公式
        float r = v_radii.x, d = length(max(abs(v_local) - v_half + r, vec2(0.))) - r;
        float a = 1. - smoothstep(0., v_more.y, d);
        fragColor = ink * (a * a * qt_Opacity);
        return;
    }
    float r = v_local.x < 0. ? (v_local.y < 0. ? v_radii.x : v_radii.w) : (v_local.y < 0. ? v_radii.y : v_radii.z);
    r = min(r, min(v_half.x, v_half.y));
    float px = max(fwidth(v_local.x), .0001), border = v_more.y;
    float outer = clamp(.5 - away(v_local, v_half, r) / px, 0., 1.);
    float inner = border > 0. ? clamp(.5 - away(v_local, v_half - border, max(r - border, 0.)) / px, 0., 1.) : outer;
    float ring = outer - inner;
    vec4 color = ink * outer;
    color = edge * ring + color * (1. - edge.a * ring);
    fragColor = color * (qt_Opacity * v_more.w);
}
