#version 440
// 圆角图片：按 cover 裁切铺满，四个角和 squircle.frag 是同一条曲线；round 为 1 时是正圆
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float round_;
    vec2 size;
    vec4 radii; // 左上 右上 右下 左下
    vec2 crop;  // 显示出来的部分占原图宽高的比例
    float power;
};
layout(binding = 1) uniform sampler2D source;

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
    vec2 half_ = size * .5;
    float px = max(fwidth(p.x), .0001);
    float r = p.x < 0. ? (p.y < 0. ? radii.x : radii.w) : (p.y < 0. ? radii.y : radii.z);
    float edge = round_ > .5 ? length(p) - min(half_.x, half_.y) : away(p, half_, min(r, min(half_.x, half_.y)));
    fragColor = texture(source, (qt_TexCoord0 - .5) * crop + .5) * clamp(.5 - edge / px, 0., 1.) * qt_Opacity;
}
