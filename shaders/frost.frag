#version 440
// 磨砂卡片：壁纸已经缩得很小了，再取十三个点抹匀，上面盖一层带强调色的底色
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 size;
    vec4 area; // 这一块在壁纸上的位置：左上角和宽高，0 到 1
    vec4 tint;
};
layout(binding = 1) uniform sampler2D paper;
void main() {
    vec2 uv = area.xy + qt_TexCoord0 * area.zw;
    vec3 sum = texture(paper, uv).rgb * 2.;
    float all = 2.;
    for (int i = 0; i < 12; ++i) {
        float turn = float(i) * 2.399963, far = sqrt((float(i) + .5) / 12.) * .022;
        sum += texture(paper, uv + vec2(cos(turn), sin(turn) * 1.7) * far).rgb;
        all += 1.;
    }
    sum /= all;
    float gray = dot(sum, vec3(.299, .587, .114));
    vec3 color = mix(mix(vec3(gray), sum, 1.2), tint.rgb, tint.a);
    vec2 p = abs(qt_TexCoord0 * size - size * .5) - (size * .5 - radius);
    float away = length(max(p, vec2(0.))) + min(max(p.x, p.y), 0.) - radius;
    float inside = clamp(.5 - away / max(fwidth(qt_TexCoord0.x * size.x), .0001), 0., 1.);
    fragColor = vec4(clamp(color, 0., 1.), 1.) * inside * qt_Opacity;
}
