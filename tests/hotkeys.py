"""窗口的快捷键：切视频、关视频、回首页、缩放、托盘、老板键。用法：python tests/hotkeys.py [exe] [film|zoom|tray]"""
import sys
from fake import bv, films, play, work
W, T, R, F5, EQUAL, PLUS, MINUS, COMMA, LEFT, RIGHT = ord('W'), ord('T'), ord('R'), 0x01000034, ord('='), ord('+'), ord('-'), ord(','), 0x01000012, 0x01000014
films(); size = {'size': [1178, 806], 'wait': 700}; look = {'call': 'filmState', 'print': True}
ctrl = lambda key, wait=250, **more: {'key': key, 'ctrl': True, 'wait': wait, **more}
go = lambda name, wait=250: {'call': 'go', 'arg': name, 'wait': wait}
open_ = lambda n, wait=300: {'call': 'outsideTo', 'arg': 'https://www.bilibili.com/video/' + bv(n), 'wait': wait}
ready = {'call': 'filmState', 'until': {'ready': True}, 'limit': 150, 'wait': 100}
pref = lambda k, v, wait=400: {'call': 'setPref', 'arg': [k, v], 'wait': wait}


def film():
    got, _ = play('film', [size, ctrl(ord('2'), 150), look, open_(1), ready, {'call': 'videoSeek', 'arg': 12, 'wait': 900}, go('history'), open_(2), ready, go('home'), open_(3), ready, look,
        ctrl(ord('1')), ready, {'wait': 500}, look, open_(4), ready, look, ctrl(ord('3')), look, ctrl(W, 500), look, ctrl(T), look, ctrl(T), look, ctrl(T), look,
        ctrl(ord('1')), ready, look, ctrl(W, 400), ctrl(W, 400), look, open_(6), {'key': LEFT, 'alt': True, 'wait': 300}, look, {'key': RIGHT, 'alt': True, 'wait': 300}, look, ctrl(COMMA, 300), look])
    none, three, first, inside, third, closed, page, home, again, one, empty, back, forth, setup = got
    assert '第 2 个' in none['toast'] and none['route'] == 'home', none
    assert three['films'] == [bv(1), bv(2), bv(3)] and three['now'] == 3 and 11 <= three['at'][0] <= 15, three
    assert first['bvid'] == bv(1) and first['now'] == 1 and first['position'] >= 11 and not first['paused'], ('切回来没接着看', first)
    # 在视频页里点开的占原来的位置
    assert inside['films'] == [bv(4), bv(2), bv(3)] and inside['now'] == 1, inside
    assert third['bvid'] == bv(3) and third['now'] == 3, third
    assert closed['films'] == [bv(4), bv(2)] and closed['route'] == 'video' and closed['bvid'] == bv(4), closed
    assert page['route'] == 'home' and page['paused'] and home['route'] == 'home' and '主页' in again['toast'], (page, home, again)
    assert one['bvid'] == bv(4) and empty['films'] == [] and empty['route'] == 'home' and not empty['bvid'] and empty['shown'] and 'video' not in empty['past'], (one, empty)
    assert back['route'] == 'home' and forth['route'] == 'video' and forth['bvid'] == bv(6) and setup['settings'], (back, forth, setup)
    print('切视频、关视频、回首页、前进后退、打开设置通过')


def zoom():
    # 鼠标停在页面中间滚
    wheel = lambda by, wait=500: {'wheel': by, 'ctrl': True, 'wait': wait}
    got, _ = play('zoom', [size, {'move': [600, 400], 'wait': 100}, look, {'shot': 'z100.png'}, wheel(120), look, {'shot': 'z110.png'}, wheel(120, 0), wheel(120, 0), wheel(120, 500), look, ctrl(MINUS, 500), look, ctrl(ord('0'), 500), look,
        ctrl(EQUAL, 500), look, ctrl(PLUS, 500, shift=True), look, *[ctrl(EQUAL, 350)] * 5, look, {'shot': 'most.png'}, ctrl(ord('0'), 500), pref('zoom', 80, 600), look, {'shot': 'z80.png'}, pref('zoom', 100, 600), look,
        open_(1), ready, ctrl(EQUAL, 600), {'wait': 500}, look, {'shot': 'video110.png'}, {'call': 'report', 'print': True}])
    base, up, burst, down, zero, plus, plus2, most, small, back, video, report = got; dpr = base['dpr']
    near = lambda s, z: abs(s['zoom'] - z) < .002 and abs(s['dpr'] - dpr * z) < .01 and abs(s['width'] * z - base['width']) < 2.5 and abs(s['height'] * z - base['height']) < 2.5
    assert near(base, 1) and near(up, 1.1) and up['want'] == 110, (base, up)
    assert near(burst, 1.25), ('一下来很多格只该走一档', burst)
    assert near(down, 1.1) and near(zero, 1) and zero['want'] == 100 and near(plus, 1.1) and near(plus2, 1.25), (down, zero, plus, plus2)
    assert 1.45 < most['zoom'] < 1.56 and near(most, most['zoom']) and most['width'] >= 759, ('放大到放不下了', most)
    assert near(small, .8) and near(back, 1) and near(video, 1.1) and not video['paused'], (small, back, video)
    # 滑过去的时候一路只往一个方向走：不许先跳到头再跳回来
    play('glide', [size, {'track': True, 'wait': 10}, wheel(120), {'track': False, 'name': '滑', 'wait': 10}])
    way = [int(w.split('x')[0]) for l in (work / 'glide.log').read_text('utf-8', 'replace').splitlines() if l.startswith('滑 ') for w in l.split()[1:]]
    assert len(way) > 3 and way == sorted(way, reverse=True), ('缩放时来回跳', way)
    print('滚轮、加减号、归零、设置里改、放大到头通过')


def tray():
    close = {'call': 'closeNow', 'wait': 400}; boss = {'call': 'bossNow', 'wait': 400}
    got, _ = play('tray', [size, open_(1), ready, look, boss, look, boss, look, go('home'), ctrl(W, 400), look, boss, look, {'shot': 'back.png'}, close, look, boss, look])
    on, off, back, hidden, again, shut, last = got
    assert on['shown'] and not on['paused'] and not off['shown'] and off['tucked'] and off['paused'], (on, off)
    assert back['shown'] and not back['tucked'] and back['route'] == 'video' and hidden['tucked'] and not hidden['shown'] and again['shown'] and shut['tucked'] and last['shown'], (back, hidden, again, shut, last)
    # 选了「直接退出」，关窗口就真的退出，后面的步骤都不会走到
    got, _ = play('quit', [size, look, pref('closeAction', 'exit', 200), ctrl(W, 1500), look]); assert len(got) == 1, got
    print('老板键、缩进托盘、直接退出通过')


parts = dict(film=film, zoom=zoom, tray=tray)
for name in sys.argv[2:] or parts: parts[name]()
