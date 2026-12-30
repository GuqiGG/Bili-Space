#version 440
// 智能防挡弹幕：遮罩里人所在的地方是透明的，弹幕画到那里就不显示
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float flip;  // 镜像画面
    vec4 area;   // 画面在播放器里的位置（左 上 宽 高，0 到 1），黑边不遮
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D mask;
void main() {
    vec2 at = (qt_TexCoord0 - area.xy) / area.zw;
    bool out_ = at.x < 0. || at.y < 0. || at.x > 1. || at.y > 1.;
    if (flip > .5) at.x = 1. - at.x;
    float keep = out_ ? 1. : texture(mask, at).a;
    fragColor = texture(source, qt_TexCoord0) * keep * qt_Opacity;
}
