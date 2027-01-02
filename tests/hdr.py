"""HDR 的自动测试：不管接的是什么显示器，把 HDR 那条路走一遍，截图量亮度。要有带 libx265 的 ffmpeg。
用法：python tests/hdr.py [exe] [pq|hlg|dolby|plain|boost|sound|swap|face]，不写就全测。"""
import subprocess, sys
import numpy as np
from PIL import Image
import fake
from fake import play, saving, server, stock, work

HOST = f'http://127.0.0.1:{server.server_port}'
WHITE, PEAK = 200, 1000          # 假装普通白是 200 尼特、屏幕最亮 1000 尼特
LEVELS = (0, 50, 100, 200, 400, 600, 800, 1000)
W, H = 1280, 720
size = {'size': [1440, 900], 'wait': 700}
call = lambda name, arg=None, wait=300, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
state = {'call': 'videoState', 'print': True}
shot = lambda name: {'shot': f'{name}.png'}


def pq(nits):
    y = (np.asarray(nits, float) / 10000) ** .1593017578125
    return ((.8359375 + 18.8515625 * y) / (1 + 18.6875 * y)) ** 78.84375


def hlg(nits):
    # 参考显示器 1000 尼特、伽马 1.2 的反变换；灰色三个通道一样
    e = (np.asarray(nits, float) / 1000) ** (1 / 1.2)
    a, b, c = .17883277, .28466892, .55991073
    return np.where(e <= 1 / 12, np.sqrt(3 * e), a * np.log(np.maximum(12 * e - b, 1e-9)) + c)


# 上半截八块灰，亮度已知；下半截是 BT.2020 的纯红、纯绿、纯蓝和 200 尼特的白
# 在每一帧后面插一段杜比数据（类型 62 的单元），再装回 MP4
def lace(path, slope):
    raw = work / 'lace.hevc'; go = lambda *a: subprocess.run(['ffmpeg', '-v', 'error', '-y', *map(str, a)], check=True)
    go('-i', path, '-c', 'copy', '-bsf:v', 'hevc_mp4toannexb', raw); data = raw.read_bytes(); body = rpu(slope)[4:]; safe = bytearray()
    for b in body:
        if b <= 3 and safe[-2:] == b'\0\0': safe.append(3)
        safe.append(b)
    unit = b'\0\0\0\1\x7c\x01' + bytes(safe); out = bytearray(); shown = False
    for part in data.split(b'\0\0\1')[1:]:
        part = part.rstrip(b'\0'); kind = part[0] >> 1 & 63
        # 一帧的第一片（那一位是 1）或者帧前面的参数，说明上一帧结束了
        if shown and (kind >= 32 and kind != 40 or part[2] & 0x80): out += unit; shown = False
        out += b'\0\0\0\1' + part; shown = shown or kind < 32
    raw.write_bytes(bytes(out) + unit); go('-f', 'hevc', '-framerate', 30, '-i', raw, '-c', 'copy', '-tag:v', 'hvc1', '-movflags', '+frag_keyframe+empty_moov+default_base_moof', path)


def film(name, curve, transfer, seconds=6, dolby=None):
    path = work / name
    if not path.exists():
        rgb = np.zeros((H, W, 3))
        for i, n in enumerate(LEVELS): rgb[:H // 2, i * W // 8:(i + 1) * W // 8] = n
        for i, c in enumerate(((200, 0, 0), (0, 200, 0), (0, 0, 200), (200, 200, 200))): rgb[H // 2:, i * W // 4:(i + 1) * W // 4] = c
        e = curve(rgb); y = e @ (.2627, .678, .0593); cb, cr = (e[..., 2] - y) / 1.8814, (e[..., 0] - y) / 1.4746
        planes = [np.round(64 + 876 * y), *(np.round(512 + 896 * c)[::2, ::2] for c in (cb, cr))]
        raw = b''.join(p.astype('<u2').tobytes() for p in planes)
        done = subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'yuv420p10le', '-s', f'{W}x{H}', '-r', '30',
            # 先说清楚送进去的是什么颜色，不然新的 ffmpeg 会当成 BT.601 自己转一遍
            '-color_primaries', 'bt2020', '-color_trc', transfer, '-colorspace', 'bt2020nc', '-color_range', 'tv', '-i', '-', '-c:v', 'libx265', '-preset', 'ultrafast', '-crf', '8', '-pix_fmt', 'yuv420p10le', '-tag:v', 'hvc1',
            '-color_primaries', 'bt2020', '-color_trc', transfer, '-colorspace', 'bt2020nc', '-color_range', 'tv', '-x265-params', f'log-level=error:keyint=30:colorprim=bt2020:transfer={transfer}:colormatrix=bt2020nc:range=limited' + (':hdr10=1:max-cll=1000,400:master-display=G(8500,39850)B(6550,2300)R(35400,14600)WP(15635,16450)L(10000000,50)' if transfer == 'smpte2084' else ''),
            '-movflags', '+frag_keyframe+empty_moov+default_base_moof', str(path)], input=raw * (30 * seconds), capture_output=True); assert done.returncode == 0, done.stderr.decode('utf-8', 'replace')
        if dolby: lace(path, dolby)
    stock[name] = path.read_bytes()


# 一段最简单的杜比视界元数据（profile 8.1）：亮度曲线是一条过原点的直线，斜率 slope，别的都不动
def rpu(slope):
    bits = []
    u = lambda n, v: bits.extend(v >> i & 1 for i in range(n - 1, -1, -1))
    def ue(v): v += 1; n = v.bit_length(); u(n - 1, 0); u(n, v)
    se = lambda v: ue(2 * v - 1 if v > 0 else -2 * v)
    u(6, 2); u(11, 18); u(4, 1); u(4, 0); u(1, 1); u(1, 0); u(2, 0); ue(23); u(2, 1); u(1, 0); ue(2); ue(2); ue(4); u(1, 0); u(3, 0); u(1, 0); u(1, 1); u(1, 1); u(1, 0)
    ue(0); ue(0); ue(0)
    for _ in range(3): ue(0); u(10, 0); u(10, 1023)
    ue(0); ue(0)
    for k in (slope, 1, 1): ue(0); ue(0); u(1, 0); se(0); u(23, 0); se(int(k)); u(23, round((k - int(k)) * (1 << 23)))
    ue(0); ue(0); ue(1)
    for v in (9574, 0, 13802, 9574, -1540, -5348, 9574, 17610, 0): u(16, v & 0xFFFF)
    for v in (16777216, 134217728, 134217728): u(32, v)
    for v in (7222, 8771, 390, 2654, 12430, 1300, 0, 422, 15962): u(16, v & 0xFFFF)
    u(16, 65535); u(16, 0); u(16, 0); u(32, 0); u(5, 12); u(2, 0); u(2, 0); u(2, 1); u(12, 7); u(12, 3079); u(10, 42); ue(0)
    while len(bits) % 8: bits.append(0)
    body = bytes(int(''.join(map(str, bits[i:i + 8])), 2) for i in range(0, len(bits), 8)); crc = 0xFFFFFFFF
    for b in body:
        crc ^= b << 24
        for _ in range(8): crc = (crc << 1 ^ 0x04C11DB7 if crc >> 31 else crc << 1) & 0xFFFFFFFF
    return b'\0\0\0\1\x19' + body + crc.to_bytes(4, 'big') + b'\x80'


def offer(name, quality=125, codec='hev1.2.4.L150.90'):
    url = f'{HOST}/node/one/{name}'; saving.clear()
    saving['data'] = dict(quality=quality, dash=dict(duration=6, video=[dict(id=quality, baseUrl=url, backupUrl=[], bandwidth=5000000, codecid=12, codecs=codec, width=W, height=H)], audio=[]), support_formats=[dict(quality=quality, new_description='HDR 真彩')])


def watch(name, more=(), hdr=True):
    fake.env.pop('BILI_HDR', None)
    if hdr: fake.env['BILI_HDR'] = f'{WHITE},{PEAK}'
    got, _ = play(name, [size, call('setPref', ['hdrVideo', True], 100), call('setPref', ['dmOn', False], 100), call('setPref', ['playerQuality', 127], 100), *more, call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 300),
        call('videoState', until={'ready': True}, limit=150, wait=900), call('askMode', 'web', 1200), {'move': [700, 80], 'wait': 3200}, state, {'call': 'hdrState', 'print': True}, shot(name)])
    return got, Image.open(work / f'{name}.png').convert('RGB')


# 画面在截图里的位置，按 16:9 居中算
def spots(picture, box):
    x, y, w, h = box; dpr = picture.width / 1440; vw = min(w, h * 16 / 9); vh = vw * 9 / 16; left, top = x + (w - vw) / 2, y + (h - vh) / 2
    at = lambda u, v: np.asarray(picture.crop([int((left + u * vw) * dpr) - 6, int((top + v * vh) * dpr) - 6, int((left + u * vw) * dpr) + 6, int((top + v * vh) * dpr) + 6])).reshape(-1, 3).mean(0)
    return at


def grey(picture, box, most=PEAK):
    at = spots(picture, box); return [round(float(at((i + .5) / 8, .3).mean()) / 255 * most) for i in range(8)]


def pq_():
    film('pq.mp4', pq, 'smpte2084'); offer('pq.mp4'); got, picture = watch('pq'); info = [g for g in got if isinstance(g, dict) and g.get('hdr')][0]
    levels = grey(picture, info['box']); print('PQ 量到', levels); at = spots(picture, info['box'])
    assert info['deep'] and info['live'], info
    for want, have in zip(LEVELS, levels): assert abs(have - want) <= max(6, want * .04), ('亮度不对', LEVELS, levels)
    # 软件自己的白字还是普通白，不能跟着变亮
    top = np.asarray(picture.crop((0, 0, picture.width, int(50 * picture.width / 1440)))).max(); assert abs(top - 255 * WHITE / PEAK) <= 3, ('界面的白不对', top)
    red, green, blue, white = (at((i + .5) / 4, .75) for i in range(4)); # 200 尼特的 BT.2020 纯色换到 BT.709：红 332、绿 227、蓝 224 尼特
    assert abs(red[0] - 85) < 8 and red[1] < 4 and abs(green[1] - 58) < 7 and abs(blue[2] - 57) < 7 and abs(white - 51).max() < 3, (red, green, blue, white)
    print('HDR10 通过')


def hlg_():
    film('hlg.mp4', hlg, 'arib-std-b67'); offer('hlg.mp4'); got, picture = watch('hlg'); info = [g for g in got if isinstance(g, dict) and g.get('hdr')][0]
    levels = grey(picture, info['box']); print('HLG 量到', levels); assert info['deep'], info
    for want, have in zip(LEVELS, levels): assert abs(have - want) <= max(10, want * .08), ('亮度不对', LEVELS, levels)
    print('HLG 通过')


# 杜比视界：元数据里说亮度要乘 0.9（在 PQ 编码上），画出来就要照着暗下去；没理它的话还是原来的亮度
def dolby():
    film('dolby.mp4', pq, 'smpte2084', dolby=.9); offer('dolby.mp4', 126, 'dvh1.08.04'); got, picture = watch('dolby'); info = [g for g in got if isinstance(g, dict) and g.get('hdr')][0]
    code = lambda n: (64 + 876 * pq(n)) / 1023 * .9
    def back(e): v = np.clip((e * 1023 - 64) / 876, 0, 1); p = v ** (1 / 78.84375); return 10000 * (max(p - .8359375, 0) / (18.8515625 - 18.6875 * p)) ** (1 / .1593017578125)
    want = [round(back(code(n))) for n in LEVELS]; levels = grey(picture, info['box']); print('杜比 应该是', want, '量到', levels, '不理它会是', list(LEVELS))
    assert info['deep'], info
    for a, b in list(zip(want, levels))[2:]: assert abs(a - b) <= max(10, a * .12), ('杜比那层没用上', want, levels)
    print('杜比视界通过')


# 没有 HDR 输出时：压成普通画面，亮的地方不能糊成一片，暗的不能发灰
def plain():
    film('pq.mp4', pq, 'smpte2084'); offer('pq.mp4'); got, picture = watch('plain', hdr=False); info = [g for g in got if isinstance(g, dict) and g.get('hdr')][0]
    levels = grey(picture, info['box'], 255); print('普通屏幕上', levels); assert not info['deep'] and not info['live'], info
    assert levels[0] <= 3 and all(b > a + 3 for a, b in zip(levels[:6], levels[1:7])) and levels[7] >= levels[6] and levels[7] > 235, levels
    print('普通屏幕上看 HDR 通过')


# 超分和补帧开着也要是同样的亮度
def boost():
    film('pq.mp4', pq, 'smpte2084'); offer('pq.mp4')
    for name, sets in (('general', [['srModel', 'general'], ['srScale', 2], ['srMode', 'performance']]), ('nvidia', [['srScale', 2], ['srMode', 'nvidia']]), ('smooth', [['srMode', 'off'], ['fiMode', 'rife']])):
        got, picture = watch(name, [call('setPref', s, 100) for s in sets]); info = [g for g in got if isinstance(g, dict) and g.get('hdr')][0]
        levels = grey(picture, info['box']); print(name, '量到', levels, info['note']); assert info['deep'] and info['boosted'], info
        for want, have in zip(LEVELS, levels): assert abs(have - want) <= max(8, want * .05), ('开了增强以后亮度不对', name, levels)
    print('增强开着的 HDR 通过')


# 杜比全景声的音轨（E-AC-3）：设置里打开才放它，关着放普通的；没开 HDR 时选了 HDR 视频会提醒怎么开
def sound():
    film('pq.mp4', pq, 'smpte2084')
    for name, codec in (('ec3.mp4', 'eac3'), ('aac.mp4', 'aac')):
        if not (work / name).exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=6', '-ac', '6' if codec == 'eac3' else '2', '-c:a', codec, '-movflags', '+frag_keyframe+delay_moov+default_base_moof', str(work / name)], check=True)
        stock[name] = (work / name).read_bytes()
    url = lambda n: dict(baseUrl=f'{HOST}/node/one/{n}', backupUrl=[])
    for on in (True, False):
        offer('pq.mp4'); d = saving['data']['dash']; d['audio'] = [dict(id=30280, bandwidth=192000, codecs='mp4a.40.2', **url('aac.mp4'))]; d['dolby'] = dict(type=2, audio=[dict(id=30250, bandwidth=448000, codecs='ec-3', **url('ec3.mp4'))]); fake.traffic.clear()
        got, _ = watch(f'sound{int(on)}', [call('setPref', ['dolbyAudio', on], 100)], hdr=False); v = [g for g in got if isinstance(g, dict) and 'facts' in g][0]; heard = str(fake.traffic) + str(fake.seen)
        assert v['ready'] and v['position'] > 1 and ('ec3.mp4' in heard) == on, (on, v['position'], heard[-300:]); fake.seen.clear()
    print('杜比音轨通过')


# 只有放 HDR 画质时才切过去：首页是普通的，选 HDR 切过去，换 1080P 切回来，来回几次、离开视频页都对；显示器不支持就没有这一档
def swap():
    film('pq.mp4', pq, 'smpte2084')
    if not (work / 'sdr.mp4').exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'color=c=0x808080:s={W}x{H}:r=30:d=6', '-c:v', 'libx264', '-preset', 'ultrafast', '-pix_fmt', 'yuv420p', '-g', '30', '-movflags', '+frag_keyframe+empty_moov+default_base_moof', str(work / 'sdr.mp4')], check=True)
    stock['sdr.mp4'] = (work / 'sdr.mp4').read_bytes(); offer('pq.mp4'); d = saving['data']; d['dash']['video'].append(dict(d['dash']['video'][0], id=80, codecid=7, codecs='avc1.64001F', baseUrl=f'{HOST}/node/one/sdr.mp4')); d['support_formats'].append(dict(quality=80, new_description='1080P 高清'))
    at = {'call': 'hdrState', 'print': True}; pick = lambda q: call('videoPick', q, 1500); go = call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 300); ready = call('videoState', until={'ready': True}, limit=150, wait=900)
    fake.env['BILI_HDR'] = f'{WHITE},{PEAK}'; first = [size, call('setPref', ['playerQuality', 80], 100), call('setPref', ['dmOn', False], 100), go, ready, at]
    got, _ = play('swap', first + [pick(125), at, shot('swap-a'), pick(80), at, pick(125), pick(80), pick(125), at, call('askMode', 'full', 1500), at, call('askMode', 'normal', 1500), at, {'size': [1200, 760], 'wait': 500}, at, call('go', 'home', 900), at, shot('swap-b')])
    g = [x for x in got if isinstance(x, dict) and x.get('hdr')]
    assert [x['live'] for x in g] == [False, True, False, True, True, True, True, False], [(x['live'], x['deep']) for x in g]
    assert [x['deep'] for x in g][:7] == [False, True, False, True, True, True, True] and g[1]['qualities'] == [125, 80], g
    assert np.asarray(Image.open(work / 'swap-b.png').convert('RGB')).std() > 10, '切回来以后画面没了'
    fake.env['BILI_HDR'] = 'no'; got, _ = play('swap-no', [size, call('setPref', ['playerQuality', 127], 100), go, ready, at]); none = [x for x in got if isinstance(x, dict) and x.get('hdr')][0]; fake.env.pop('BILI_HDR')
    assert none['qualities'] == [80] and none['quality'] == 80 and not none['live'], ('不支持的显示器不该有 HDR', none)
    print('HDR 来回切换通过')


# 界面多过了一层，字不能糊、颜色不能变：和平时的截图逐点比（换算回一样的亮度）。不开 HDR 时选了 HDR 视频会提醒一次
def face():
    shots = {}
    for name, env in (('usual', None), ('glow', f'{WHITE},{WHITE},on')):
        fake.env.pop('BILI_HDR', None)
        if env: fake.env['BILI_HDR'] = env
        play(name, [size, call('openSettings', 'header', 1200), shot(name)]); shots[name] = np.asarray(Image.open(work / f'{name}.png').convert('RGB')).astype(float)
    # 只比弹窗那块：后面的推荐每次打开都换一批
    gap = np.abs(shots['glow'] - shots['usual']).max(2); h, w = gap.shape; gap = gap[int(h * .16):int(h * .85), int(w * .19):int(w * .81)]; print('差得多的点', round(float((gap > 12).mean()) * 100, 3), '%'); assert (gap > 12).mean() < .002, '多过一层以后界面变样了'
    print('HDR 输出时界面不糊、不变色通过')


parts = dict(pq=pq_, hlg=hlg_, dolby=dolby, plain=plain, boost=boost, sound=sound, swap=swap, face=face)
for name in sys.argv[2:] or parts: parts[name]()
