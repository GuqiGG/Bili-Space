#version 440
// 连续曲线圆角：和网页版的 corner-shape: superellipse(1.5) 同一条曲线，指数 2^1.5。
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float border;
    vec2 size;
    vec4 radii; // 左上 右上 右下 左下
    vec4 fill;
    vec4 stroke;
    vec4 fill2;
    float split; // 0..1：从这里往右换成 fill2，不用时为 1
    float rise;  // 1：从上到下由透明变成全色
    float power; // 圆角的指数：2 是正圆弧，2.83 是客户端的连续曲线
};

float away(vec2 p, vec2 half_, float r) {
    vec2 q = abs(p) - (half_ - r);
    if (r < .01 || q.x <= 0. || q.y <= 0.) return max(q.x, q.y) - r;
    float n = power;
    vec2 k = q / r;
    float sum = pow(k.x, n) + pow(k.y, n);
    float f = pow(sum, 1. / n);
    vec2 grad = pow(sum, 1. / n - 1.) * pow(k, vec2(n - 1.));
    return (f - 1.) * r / max(length(grad), .0001);
}

void main() {
    vec2 p = qt_TexCoord0 * size - size * .5;
    float r = p.x < 0. ? (p.y < 0. ? radii.x : radii.w) : (p.y < 0. ? radii.y : radii.z);
    vec2 half_ = size * .5;
    r = min(r, min(half_.x, half_.y));
    float px = max(fwidth(p.x), .0001);
    float outer = clamp(.5 - away(p, half_, r) / px, 0., 1.);
    float inner = border > 0. ? clamp(.5 - away(p, half_ - border, max(r - border, 0.)) / px, 0., 1.) : outer;
    vec4 base = split < 1. ? mix(fill, fill2, clamp((qt_TexCoord0.x - split) * size.x / px + .5, 0., 1.)) : fill;
    vec4 color = vec4(base.rgb * base.a, base.a);
    vec4 edge = vec4(stroke.rgb * stroke.a, stroke.a);
    float ring = outer - inner;
    color = color * outer;
    color = edge * ring + color * (1. - edge.a * ring);
    fragColor = color * qt_Opacity * mix(1., qt_TexCoord0.y, rise);
}
