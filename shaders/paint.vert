#version 440
// 色块、阴影、图标合成一批画：每个的样子都写在顶点里，不用一个一个换参数
layout(location = 0) in vec2 at;
layout(location = 1) in vec2 local;   // 离中心多远；图标时是在大图里的位置
layout(location = 2) in vec2 half_;
layout(location = 3) in vec4 radii;
layout(location = 4) in vec4 fill;
layout(location = 5) in vec4 stroke;
layout(location = 6) in vec4 more;    // 哪一种、边框宽或者模糊、圆角的指数、从上到下淡入
layout(location = 0) out vec2 v_local;
layout(location = 1) out vec2 v_half;
layout(location = 2) out vec4 v_radii;
layout(location = 3) out vec4 v_fill;
layout(location = 4) out vec4 v_stroke;
layout(location = 5) out vec4 v_more;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; };
void main() {
    v_local = local; v_half = half_; v_radii = radii; v_fill = fill; v_stroke = stroke; v_more = more;
    gl_Position = qt_Matrix * vec4(at, 0., 1.);
}
