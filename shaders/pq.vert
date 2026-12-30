#version 440
layout(location = 0) in vec4 vertex;
layout(location = 1) in vec2 coord;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf {
    mat4 matrix;
    float opacity;
    float mode;  // 0 原样；1 是 PQ，要换成扩展 sRGB
    float white; // 普通白有多亮，尼特
};
void main() { uv = coord; gl_Position = matrix * vertex; }
