#version 440
// 窗口的圆角，和 squircle.frag 是同一条曲线。只输出透明度：里面是 1，外面是 0
layout(location = 0) in vec2 from;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float radius;
};
void main() {
    const float n = 2.8284271;
    vec2 k = max((radius - from) / radius, vec2(0.));
    float px = max(fwidth(from.x), .0001);
    float inside = 1.;
    if (k.x > 0. && k.y > 0.) {
        float sum = pow(k.x, n) + pow(k.y, n);
        vec2 grad = pow(sum, 1. / n - 1.) * pow(k, vec2(n - 1.));
        inside = clamp(.5 - (pow(sum, 1. / n) - 1.) * radius / max(length(grad), .0001) / px, 0., 1.);
    }
    fragColor = vec4(0., 0., 0., inside);
}
