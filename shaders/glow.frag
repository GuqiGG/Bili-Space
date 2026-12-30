#version 440
// 显示器开着 HDR 时，整个界面最后走这一步：界面里的颜色都是 sRGB 编码（视频可以大于 1），
// 换成线性的 scRGB。scRGB 的 1.0 是 80 尼特，普通白要乘上系统里设的亮度，不然界面会发暗
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float white; // 普通白有多亮，尼特
    float test;  // 自动测试用：大于 0 时不送 HDR，把 0 到 test 倍普通白压进 0 到 1，好截图量
};
layout(binding = 1) uniform sampler2D source;
vec3 decode(vec3 v) {
    vec3 a = abs(v);
    return sign(v) * mix(a / 12.92, pow((a + .055) / 1.055, vec3(2.4)), step(vec3(.04045), a));
}
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    if (c.a <= 0.) { fragColor = vec4(0.); return; }
    // 只比界面有没有变样的时候，原样给出去
    if (test > 0. && test < 1.01) { fragColor = c * qt_Opacity; return; }
    vec3 v = decode(c.rgb / c.a);
    fragColor = (test > 0. ? vec4(clamp(v / test, 0., 1.) * c.a, c.a) : vec4(v * white / 80. * c.a, c.a)) * qt_Opacity;
}
