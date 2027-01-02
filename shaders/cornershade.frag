#version 440
// 圆角外面、窗口方角里面那一块的阴影。系统按直角给窗口画阴影，只画在外面；我们把四个角擦成圆的以后，
// 擦掉的地方没有阴影，浅色背景上会露出一圈亮边。这里接着外面的深浅补上。数是在 Windows 11 上量的：紧挨着窗口外面那一圈有多黑
layout(location = 0) in vec2 from;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float radius;
};
void main() {
    const float n = 2.8284271;
    // 下面两个角的坐标多加了 1000
    bool low = from.y > 500.;
    vec2 at = max(low ? vec2(from.x, from.y - 1000.) : from, vec2(0.));
    vec2 k = max((radius - at) / radius, vec2(0.));
    float px = max(fwidth(from.x), .0001);
    float outside = 0.;
    if (k.x > 0. && k.y > 0.) {
        float sum = pow(k.x, n) + pow(k.y, n);
        vec2 grad = pow(sum, 1. / n - 1.) * pow(k, vec2(n - 1.));
        outside = 1. - clamp(.5 - (pow(sum, 1. / n) - 1.) * radius / max(length(grad), .0001) / px, 0., 1.);
    }
    float side = low ? mix(.124, .135, clamp(at.y / 16., 0., 1.)) : mix(.036, .05, clamp(at.y / 16., 0., 1.));
    float flat_ = low ? mix(.122, .146, clamp(at.x / 24., 0., 1.)) : mix(.036, .044, clamp(at.x / 16., 0., 1.));
    // 系统的阴影往窗口里伸了一个像素，最外面那一圈已经有了
    outside *= clamp(min(at.x, at.y) / px - .5, 0., 1.);
    fragColor = vec4(0., 0., 0., outside * mix(side, flat_, at.x / max(at.x + at.y, .001)));
}
