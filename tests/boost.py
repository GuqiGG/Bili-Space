"""超分和补帧的自动测试，用本机的假 B站，画面是 ffmpeg 生成的动图。要有 ffmpeg 和 PIL，补帧要有独立显卡。
用法：python tests/boost.py [exe] [哪一段]。不出声。不写哪一段就几段各用一个文件夹，一段一段跑（都要占显卡，一起跑量不准）。"""
import json, os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'boost-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
from PIL import Image, ImageChops
import fake
from fake import bv, play, work

look = {'call': 'videoState', 'print': True}
pref = lambda k, v, wait=300: {'call': 'setPref', 'arg': [k, v], 'wait': wait}
watch = lambda n, wait=2200: {'call': 'watch', 'arg': dict(bvid=bv(n), aid=10000 + n, cid=20000 + n, title='先显示的标题'), 'wait': wait}
if not part:
    bad = 0
    for k in ('super', 'small', 'fill', 'modes'):
        r = subprocess.run([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        print(r.stdout.decode('utf-8', 'replace').strip()); bad |= r.returncode
    sys.exit(bad)


SPACE, RIGHT = 0x20, 0x01000014
key = lambda code, wait=250: {'key': code, 'wait': wait}
away = {'move': [600, 300], 'wait': 300}
# 亮度跟着时间走的画面，暂停后看一眼颜色就知道屏幕上是第几秒：每秒从 16 亮到 216，再从头来
CLOCK = r"geq=lum='16+200*mod(T\,1)':cb=128:cr=128"
def film(name, size, rate, more='null'):
    to = work / f'{name}.m4s'
    if not to.exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'testsrc2=s={size}:r={rate}:d=30', '-vf', more, '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-crf', '18', '-g', '30', '-movflags', '+faststart', '-f', 'mp4', str(to)], check=True)
film('80', '960x540', 30)
if part == 'super': film('32', '640x360', 30)
if part == 'small': film('32', '1920x1080', 30, 'gblur=sigma=1.2')
if part == 'fill': film('32', '640x360', 30, CLOCK)
if part == 'modes': film('32', '640x360', 60, 'fps=20,fps=60')
fake.films()
run = lambda name, steps: [g for g in play(name, [{'size': [1178, 806], 'wait': 600}, pref('dmOn', False, 10)] + steps)[0] if 'facts' in g]
boost = lambda g: g['facts'].get('enhance') or {}
def gray(name, x=.3, y=.35):
    im = Image.open(work / name).convert('L'); return im.getpixel((round(im.width * x), round(im.height * y)))
# 画面中间一块（避开左上角的时间和下面的控制栏）的清晰度，还有两张图差多少
def crop(name, left=.15, right=.55):
    im = Image.open(work / name).convert('L'); w, h = im.size; return im.crop((round(w * left), round(h * .32), round(w * right), round(h * .55)))
def sharp(name, **k):
    im = crop(name, **k); w, h = im.size
    d = ImageChops.difference(im.crop((1, 0, w, h)), im.crop((0, 0, w - 1, h))); return sum(i * n for i, n in enumerate(d.histogram())) / (w * h)
def gap(a, b, **k):
    d = ImageChops.difference(crop(a, **k), crop(b, **k)); return sum(i * n for i, n in enumerate(d.histogram())) / (d.width * d.height)

# ---- 画面比片源小：不用放大，但是开了也要看得出来
if part == 'small':
    off, on, fine = run('small', [watch(0, 1800), key(SPACE, 400), away, {'wait': 2800}, look, {'shot': 'n-off.png'}, pref('srMode', 'auto', 1500), look, {'shot': 'n-on.png'}, pref('srMode', 'quality', 1500), look, {'shot': 'n-fine.png'}])
    assert not boost(off) and '只增强细节' in boost(on)['super'], (boost(off), boost(on))
    a, b, c = sharp('n-off.png'), sharp('n-on.png'), sharp('n-fine.png'); assert b > a * 1.08 and c > b, ('开了和没开一样', a, b, c)
    print('小画面也有效果通过：清晰度', round(a, 2), '→', round(b, 2), '→', round(c, 2))

# ---- 超分：暂停着切换，同一张画面比
if part == 'super':
    got = run('super', [pref('playerAuto', True, 10), watch(0, 1800), key(SPACE, 400), away, {'wait': 2800}, look, {'shot': 's-off.png'},
        pref('srMode', 'auto', 1500), look, {'shot': 's-auto.png'}, pref('srMode', 'quality', 10), pref('srModel', 'general', 1200), look, {'shot': 's-general.png'}, pref('srModel', 'anime', 1500), look, {'shot': 's-anime.png'},
        pref('srMode', 'nvidia', 900), {'move': 'superb', 'wait': 400}, {'click': 'super-compare', 'wait': 500}, away, {'wait': 2800}, look, {'shot': 's-half.png'}, {'move': 'superb', 'wait': 400}, {'click': 'super-toggle', 'wait': 900}, away, {'wait': 2800}, look, {'shot': 's-back.png'},
        key(SPACE, 700), look])
    off, auto, general, anime, half, back, last = got
    assert not boost(off) and off['paused'], off
    rtx = 'NVIDIA RTX' in boost(auto)['super']
    assert rtx or '通用' in boost(auto)['super'], boost(auto)
    assert '640×360 → ' in boost(auto)['super'] and boost(auto)['height'] > 420, boost(auto)
    assert '通用模型' in boost(general)['super'] and '动画模型' in boost(anime)['super'], (boost(general), boost(anime))
    for n in ('auto', 'general', 'anime'): assert gap('s-off.png', f's-{n}.png') > .1 and sharp(f's-{n}.png') > sharp('s-off.png') * .9, (n, '超分前后应该看得出差别', gap('s-off.png', f's-{n}.png'), sharp(f's-{n}.png'), sharp('s-off.png'))
    assert gap('s-off.png', 's-auto.png') < 12, ('还得是同一张画面', gap('s-off.png', 's-auto.png'))
    # 对比的时候线左边是原画面，右边是超分以后的
    assert gap('s-half.png', 's-auto.png', left=.36, right=.55) < .2 < gap('s-half.png', 's-auto.png', left=.1, right=.25), (gap('s-half.png', 's-auto.png', left=.36, right=.55), gap('s-half.png', 's-auto.png', left=.1, right=.25))
    assert not boost(back) and gap('s-off.png', 's-back.png') < .2, ('关掉以后应该和原来一样', gap('s-off.png', 's-back.png'))
    assert not last['paused'] and last['position'] > back['position'], (last['position'], back['position'])
    print('超分通过：', boost(auto)['super'], '｜', boost(general)['super'], '｜', boost(anime)['super'])

# ---- 补帧：帧数、音画对得上、暂停、跳进度、倍速、关掉
if part == 'fill':
    got = run('fill', [pref('fiMode', 'rife', 10), watch(0, 3800), look, key(SPACE, 400), away, look, {'shot': 'f-1.png'}, key(SPACE, 1200), look, {'call': 'videoSeek', 'arg': 15, 'wait': 1300}, look, key(SPACE, 400), look, {'shot': 'f-2.png'},
        {'call': 'videoSeek', 'arg': 8.25, 'wait': 700}, look, {'shot': 'f-3.png'}, key(SPACE, 300), key(ord('2'), 2600), look, key(SPACE, 400), look, {'shot': 'f-4.png'}, key(SPACE, 200), key(ord('1'), 300), pref('fiMode', 'flow', 3000), look, pref('fiMode', 'off', 1200), look])
    a, stop, on, moved, stop2, still, fast, stop3, flow, off = got
    screen, gpu = boost(a)['refresh'], 'AI 补帧' in boost(a)['fill']
    want = min(120, screen)
    assert boost(a)['rate'] > want * .8 and boost(a)['made'] > 60, ('补得不够', boost(a))
    assert '片源 30 帧' in boost(a)['fill'] and boost(a)['jitter'] < 2, boost(a)
    assert abs(a['clock'] - a['facts']['audio-pts']) < .13, ('声音和画面差太多', a['clock'], a['facts']['audio-pts'])
    def shown(name, state):
        # 屏幕上是哪一刻：颜色换算成秒，和播放器报的位置比
        d = ((gray(name) * 219 / 255 + 16 - 16) / 200 - state['position']) % 1; return min(d, 1 - d)
    offs = [round(shown(n, s), 3) for n, s in (('f-1.png', stop), ('f-2.png', stop2), ('f-3.png', still), ('f-4.png', stop3))]
    assert max(offs) < .09, ('屏幕上的画面和进度对不上', offs)
    assert stop['paused'] and not on['paused'] and on['position'] > stop['position'] + .5, (stop['position'], on['position'])
    assert 15.5 < moved['position'] < 17 and boost(moved)['rate'] > want * .5, (moved['position'], boost(moved))
    assert abs(still['position'] - 8.25) < .1, still['position']
    assert fast['speed'] == 2 and fast['position'] > still['position'] + 3.5 and '片源 60 帧' in boost(fast)['fill'], (fast['position'], boost(fast))
    assert '光流' in boost(flow)['fill'] and boost(flow)['rate'] > want * .8, boost(flow)
    assert not boost(off) and not off['paused'], boost(off)
    print('补帧通过：', boost(a)['fill'], '｜ 实际', round(boost(a)['rate']), '帧 ｜ 和进度差', offs, '秒 ｜', boost(flow)['fill'])

# ---- 按钮和菜单；60 帧文件里其实是 20 帧；一起开；小窗；原尺寸；换视频
if part == 'modes':
    got = run('modes', [watch(0, 1800), {'move': 'smooth', 'wait': 400}, {'click': 'smooth-toggle', 'wait': 2600}, look, {'click': 'smooth-60', 'wait': 1500}, look, {'click': 'smooth-120', 'wait': 200}, away, {'move': 'superb', 'wait': 400}, {'shot': 'm-menu.png'}, {'click': 'super-nvidia', 'wait': 1800}, look, {'shot': 'm-both.png'},
        {'click': 'pipToggle', 'wait': 1800}, look, {'in': 'pip', 'shot': 'm-pip.png'}, {'call': 'askMode', 'arg': 'web', 'wait': 200}, {'call': 'askMode', 'arg': 'normal', 'wait': 1500}, look, watch(1, 2600), look, {'call': 'askMode', 'arg': 'web', 'wait': 500}, {'move': 'superb', 'wait': 400}, {'click': 'super-pixels', 'wait': 900}, away, {'wait': 2600}, look, {'shot': 'm-pixels.png'},
        {'click': 'goBack', 'wait': 500}])
    fill, low, both, pip, back, second, pixels = got
    assert '片源 20 帧' in boost(fill)['fill'] and boost(fill)['repeats'] > 20, ('重复帧没认出来', boost(fill))
    assert boost(low)['rate'] < boost(fill)['rate'], (boost(low)['rate'], boost(fill)['rate'])
    assert boost(both)['fill'] and boost(both)['super'] and boost(both)['rate'] > 40, boost(both)
    assert pip['floating'] and boost(pip)['rate'] > 40, boost(pip)
    assert boost(second)['rate'] > 40 and second['bvid'] == bv(1), boost(second)
    assert not boost(pixels), boost(pixels)
    im = Image.open(work / 'm-pixels.png').convert('RGB'); w, h = im.size
    assert sum(im.getpixel((w // 2 - 330, h // 2))) < 30 and sum(im.getpixel((w // 2 - 310, h // 2))) > 60, ('原尺寸应该正好 640 宽', w, h)
    print('按钮和组合通过：', boost(fill)['fill'], '｜', boost(both)['super'])
assert not fake.trouble, fake.trouble
