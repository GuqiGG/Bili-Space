"""把 Anime4K（MIT，bloc97；WebGPU 移植 Anime4KWebBoost）里要用的几个网络转成 D3D11 计算着色器，写进 shaders/frame/anime。
只在换模型时重跑：python tools/frame/anime4k.py"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / 'Web_ver/assets/ai/anime4k-webgpu.js').read_text(encoding='utf-8')
OUT = ROOT / 'shaders/frame/anime'
MODELS = {'upscale-m': 'Anime4K-v3.2-Upscale-CNN-x2-(M)', 'upscale-vl': 'Anime4K-v3.2-Upscale-CNN-x2-(VL)',
          'restore-m': 'Anime4K-v4.0-Restore-CNN-(M)', 'restore-vl': 'Anime4K-v4.0-Restore-CNN-(VL)'}
HEAD = '// 由 tools/frame/anime4k.py 生成，不要手改。{layer}\n// Anime4K，MIT，Copyright (c) 2019-2021 bloc97；WebGPU 移植 Anime4KWebBoost（MIT）\n'

layers = []
for m in re.finditer(r'const n="(// Layer: (?:[^"\\]|\\.)*)"', SOURCE):
    text = m.group(1).encode().decode('unicode_escape').replace('\r', '')
    layers.append((dict(re.findall(r'^// (Layer|Name|Output): (.*)$', text, re.M)), text))

def numbers(text): return [float(x) for x in text.split(',')]
def vec(v): return 'float4(' + ','.join('%.9g' % x for x in v) + ')'

for short, name in MODELS.items():
    mine = [(info, text) for info, text in layers if info['Layer'].startswith(name + '-Conv')]
    def order(item):
        out = item[0]['Output']
        step = 99 if out in ('output',) or 'last' in out else int((re.match(r'conv2d_(\d+)_', out) or [0, 0])[1])
        return step, int(re.search(r'tf(\d*)$', out)[1] or 0) if out != 'output' else 0
    mine.sort(key=order)
    steps = {}
    for item in mine: steps.setdefault(order(item)[0], []).append(item)
    for index, step in enumerate(sorted(steps)):
        parts, inputs, taps, bodies = steps[step], [], {}, []
        for lane, (info, text) in enumerate(parts):
            inputs = re.findall(r'var (\w+): texture_2d<f32>', text)
            reads = {m[1]: (m[3], bool(m[2])) for m in re.finditer(r'fn (go?_\d+)\([^)]*\) -> vec4f \{\n  return (?:max4\()?(-?)textureLoad\((\w+),', text)}
            clip = 'max4(' in text
            body = []
            for w, fn, x, y in re.findall(r'result \+= mat4x4<f32>\(([^)]*)\) \* (go?_\d+)\(pixel\.xy(?:, (-?\d), (-?\d))?\);', text):
                source, negative = reads[fn]
                key = (inputs.index(source), int(x or 0), int(y or 0))
                tap = taps.setdefault(key, f'v{len(taps)}')
                w = numbers(w)
                value = f'max({"-" if negative else ""}{tap},0)' if clip else tap
                body.append(f' r{lane}+=mul({value},float4x4({",".join(vec(w[i:i+4]) for i in range(0, 16, 4))}));')
            bias = numbers(re.search(r'result \+= vec4f\(([^)]*)\);', text)[1])
            bodies.append((body, bias))
        last = step == 99
        code = HEAD.format(layer=parts[0][0]['Layer'])
        restore = last and short.startswith('restore')
        for i in range(len(inputs)): code += f'Texture2D<float4> t{i}:register(t{i});\n'
        if restore: code += 'Texture2D<float4> whole:register(t31);\n'
        for i in range(len(parts)): code += f'RWTexture2D<float4> o{i}:register(u{i});\n'
        code += '[numthreads(8,8,1)] void main(uint3 id:SV_DispatchThreadID){\n uint w,h;o0.GetDimensions(w,h);if(id.x>=w||id.y>=h)return;int2 p=int2(id.xy),e=int2(w,h)-1;\n'
        for (tex, x, y), tap in taps.items():
            where = 'p' if not (x or y) else f'clamp(p+int2({x},{y}),0,e)'
            code += f' const float4 {tap}=t{tex}.Load(int3({where},0));\n'
        for lane, (body, bias) in enumerate(bodies): code += f' float4 r{lane}={vec(bias)};\n' + '\n'.join(body) + '\n'
        for lane in range(len(parts)): code += f' o{lane}[id.xy]=' + ('float4(saturate(r0.rgb+whole.Load(int3(p,0)).rgb),1)' if restore else f'r{lane}') + ';\n'
        (OUT / f'{short}-{index}.hlsl').write_text(code + '}\n', encoding='utf-8')
    print(short, len(steps), '层')
