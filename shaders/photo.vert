#version 440
// 网上的图：裁切铺满、圆角。样子都写在顶点里，同一张贴图的几个能并成一批
layout(location = 0) in vec2 at;
layout(location = 1) in vec2 spot;
layout(location = 2) in vec2 half_;
layout(location = 3) in vec4 radii;
layout(location = 4) in vec4 crop;   // 在图里的位置，圆角的指数（0 是正圆），透明度
layout(location = 0) out vec2 v_spot;
layout(location = 1) out vec2 v_half;
layout(location = 2) out vec4 v_radii;
layout(location = 3) out vec4 v_crop;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; };
void main() {
    v_spot = spot; v_half = half_; v_radii = radii; v_crop = crop;
    gl_Position = qt_Matrix * vec4(at, 0., 1.);
}
