"""核对 AI 补帧的数值：用 numpy 按 IFNet_HDv3_v4_25_lite 的结构算一遍光流和遮罩，和显卡上算的逐个比。
用法：python tests/rife_reference.py build-fast/frame-lab.exe"""
import json, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
raw = np.fromfile(ROOT / 'assets/ai/rife-v4.25-lite.f16.bin', np.float16).astype(np.float32)
W = {m['name']: raw[m['offset']:m['offset'] + m['count']].reshape(m['shape']) for m in json.loads((ROOT / 'assets/ai/rife-v4.25-lite.json').read_text())}

def lrelu(x): return np.where(x > 0, x, .2 * x)
def conv(x, name, stride=1):
    w, b = W[name + '.weight'], W[name + '.bias']
    p = np.pad(x, ((0, 0), (1, 1), (1, 1)))
    v = np.lib.stride_tricks.sliding_window_view(p, (3, 3), (1, 2))[:, ::stride, ::stride]
    return np.einsum('ihwkl,oikl->ohw', v, w, optimize=True) + b[:, None, None]
def grow(x, name):
    w, b = W[name + '.weight'], W[name + '.bias']
    c, h, ww = x.shape
    out = np.zeros((w.shape[1], h * 2 + 2, ww * 2 + 2), np.float32)
    for ky in range(4):
        for kx in range(4): out[:, ky:ky + 2 * h:2, kx:kx + 2 * ww:2] += np.einsum('ihw,io->ohw', x, w[:, :, ky, kx])
    return out[:, 1:-1, 1:-1] + b[:, None, None]
def resize(x, h, w):
    H, WW = x.shape[1:]
    if (H, WW) == (h, w): return x
    sy, sx = (np.maximum((np.arange(n) + .5) * m / n - .5, 0) for n, m in ((h, H), (w, WW)))
    y0, x0 = np.minimum(sy.astype(int), H - 1), np.minimum(sx.astype(int), WW - 1)
    y1, x1 = np.minimum(y0 + 1, H - 1), np.minimum(x0 + 1, WW - 1)
    fy, fx = (sy - y0)[None, :, None], (sx - x0)[None, None, :]
    return ((x[:, y0][:, :, x0] * (1 - fx) + x[:, y0][:, :, x1] * fx) * (1 - fy) + (x[:, y1][:, :, x0] * (1 - fx) + x[:, y1][:, :, x1] * fx) * fy).astype(np.float32)
def warp(x, f):
    H, WW = x.shape[1:]
    gy, gx = np.mgrid[0:H, 0:WW]
    sx, sy = np.clip(gx + f[0], 0, WW - 1), np.clip(gy + f[1], 0, H - 1)
    x0, y0 = sx.astype(int), sy.astype(int)
    x1, y1 = np.minimum(x0 + 1, WW - 1), np.minimum(y0 + 1, H - 1)
    fx, fy = sx - x0, sy - y0
    return ((x[:, y0, x0] * (1 - fx) + x[:, y0, x1] * fx) * (1 - fy) + (x[:, y1, x0] * (1 - fx) + x[:, y1, x1] * fx) * fy).astype(np.float32)
def head(x): return grow(lrelu(conv(lrelu(conv(lrelu(conv(x, 'encode.cnn0', 2)), 'encode.cnn1')), 'encode.cnn2')), 'encode.cnn3')

def rife(a, b, t):
    H, WW = a.shape[1:]
    fa, fb, time = head(a), head(b), np.full((1, H, WW), t, np.float32)
    flow = mask = feat = None
    wa, wb = a, b
    for i, s in enumerate((32, 16, 8, 4, 1)):
        h, w = H // s, WW // s
        if i == 0: x = resize(np.concatenate([a, b, fa, fb, time]), h, w)
        else: x = np.concatenate([resize(np.concatenate([wa, wb, warp(fa, flow[:2]), warp(fb, flow[2:]), time, mask, feat]), h, w), resize(flow, h, w) / s])
        x = lrelu(conv(lrelu(conv(x, f'block{i}.conv0.0.0', 2)), f'block{i}.conv0.1.0', 2))
        for r in range(8): x = lrelu(conv(x, f'block{i}.convblock.{r}.conv') * W[f'block{i}.convblock.{r}.beta'][0] + x)
        x = grow(x, f'block{i}.lastconv.0')
        c, hh, ww = x.shape
        x = x.reshape(c // 4, 2, 2, hh, ww).transpose(0, 3, 1, 4, 2).reshape(c // 4, hh * 2, ww * 2)
        x = resize(x, H, WW)
        flow = x[:4] * s if flow is None else flow + x[:4] * s
        mask, feat = x[4:5], x[5:]
        wa, wb = warp(a, flow[:2]), warp(b, flow[2:])
    return flow, mask

def scene(dx, dy, w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    base = 120 + 60 * np.sin(x * .05) * np.cos(y * .07) + 40 * np.sin((x + y) * .021)
    X, Y = x - dx, y - dy
    hit = ((X - w * .4) ** 2 + (Y - h * .5) ** 2) < (h * .22) ** 2
    ball = 128 + 100 * np.sin(X * .3) * np.sin(Y * .3)
    g = np.where(hit, ball, base)
    return np.stack([g, np.where(hit, 255 - ball, base * .9), base * .7 + 30], -1).clip(0, 255).astype(np.uint8)

if __name__ == '__main__':
    lab, bad = str(Path(sys.argv[1]).resolve()), 0
    with tempfile.TemporaryDirectory() as box:
        for w, h, t in ((256, 128, .5), (640, 360, .3)):
            a, b = scene(0, 0, w, h), scene(14, 6, w, h)
            Image.fromarray(a).save(f'{box}/a.png'); Image.fromarray(b).save(f'{box}/b.png')
            print(subprocess.run([lab, 'flow', f'{box}/a.png', f'{box}/b.png', str(w), str(h), str(t), f'{box}/o'], capture_output=True, text=True).stdout.strip())
            H, WW = -(-h // 128) * 128, -(-w // 128) * 128
            pad = lambda p: np.pad(p.astype(np.float32).transpose(2, 0, 1) / 255, ((0, 0), (0, H - h), (0, WW - w)))
            flow, mask = rife(pad(a), pad(b), t)
            mine = np.fromfile(f'{box}/o.flow', np.float32).reshape(H, WW, 4).transpose(2, 0, 1)
            m2 = np.fromfile(f'{box}/o.mask', np.float32).reshape(H, WW)
            area = np.s_[:, :h, :w]
            gap, most = np.abs(mine - flow)[area].mean(), np.percentile(np.abs(mine - flow)[area], 99)
            share = np.abs(1 / (1 + np.exp(-m2)) - 1 / (1 + np.exp(-mask[0])))[:h, :w].mean()
            print(f'{w}x{h} t={t}：光流平均 {np.abs(flow[area]).mean():.2f} 像素，差 {gap:.4f}（99% 在 {most:.3f} 以内），遮罩差 {share:.4f}')
            bad += gap > .05 or share > .02
    print('不一致' if bad else '和参考实现一致')
    sys.exit(bad)
