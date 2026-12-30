#version 440
// 礼物特效的视频：一半画面是颜色，一半是透明度（白的地方不透明），拼回一张带透明的图
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 paint; // 颜色那块在哪：x y 宽 高，占整个画面的几分之几
    vec4 clear; // 透明度那块在哪
};
layout(binding = 1) uniform sampler2D source;
void main() {
    float a = texture(source, clear.xy + qt_TexCoord0 * clear.zw).r;
    // 颜色已经乘过透明度，不能比透明度还亮，不然边上有一圈杂色
    vec3 c = min(texture(source, paint.xy + qt_TexCoord0 * paint.zw).rgb, vec3(1.));
    fragColor = vec4(c, max(a, 0.)) * qt_Opacity;
}
