#version 440
// 视频画面。普通视频原样画；HDR 视频进来的是 PQ、BT.2020，换成「扩展 sRGB」：
// 编码和普通界面一样，1.0 就是普通白，更亮的地方大于 1，BT.709 之外的颜色是负数。后面由 glow.frag 统一送上屏幕
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 matrix;
    float opacity;
    float mode;
    float white;
};
layout(binding = 1) uniform sampler2D source;
vec3 nits(vec3 e) {
    vec3 p = pow(clamp(e, 0., 1.), vec3(1. / 78.84375));
    return 10000. * pow(max(p - .8359375, 0.) / (18.8515625 - 18.6875 * p), vec3(1. / .1593017578125));
}
vec3 encode(vec3 v) {
    vec3 a = abs(v);
    return sign(v) * mix(a * 12.92, 1.055 * pow(a, vec3(1. / 2.4)) - .055, step(vec3(.0031308), a));
}
const mat3 narrow = mat3(1.6604910, -.1245505, -.0181508, -.5876411, 1.1328999, -.1005789, -.0728499, -.0083494, 1.1187297);
void main() {
    vec3 c = texture(source, uv).rgb;
    if (mode > .5) c = encode(narrow * nits(c) / white);
    fragColor = vec4(c, 1.) * opacity;
}
