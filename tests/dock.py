"""视频坞：什么时候出来、点击切换、三种关法、最大化时缩成细线、直播间、窗口外面那条。用法：python tests/dock.py [exe] [side|island|outside]"""
import sys
import fake
from fake import bv, films, play, work
films(); fake.spacing = False
size = {'size': [1178, 806], 'wait': 700}; look = {'call': 'dockState', 'print': True}; film = {'call': 'filmState', 'print': True}
call = lambda name, arg=None, wait=250: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg})}
open_ = lambda n, wait=350: call('outsideTo', 'https://www.bilibili.com/video/' + bv(n), wait)
ready = {'call': 'filmState', 'until': {'ready': True}, 'limit': 150, 'wait': 100}
three = [open_(1), ready, call('go', 'home'), open_(2), ready, call('go', 'home'), open_(3), ready, {'wait': 300}]
W, H, S = 1178, 806, max(.85, min(1.3, 806 / 860))
near = lambda a, b, by=3: abs(a - b) <= by


# 贴在窗口里的右边：竖着
def side():
    at = lambda i, home=True: [round(W - 12 * S - 30 * S), round(H / 2 - (16 + 52 * (home + 3) - 8) * S / 2 + (8 + 52 * (home + i) + 22) * S)]
    cross = [at(1)[0] + round(22 * S * 1.16), at(1)[1] - round(22 * S * 1.16)]
    got, _ = play('side', [size, look, call('dockPut', 'side')] + three + [look, film, {'wait': 1900}, look, call('dockPoint', at(1), 900), look, {'move': at(1), 'wait': 700}, look, {'shot': 'side.png'},
        {'click': at(0), 'wait': 200}, ready, {'wait': 300}, look, film, {'move': at(1), 'wait': 500}, {'click': cross, 'wait': 900}, look, film, {'shot': 'closed.png'}, call('dockPoint', [10, 10], 100), {'move': [300, 700], 'wait': 700}, look])
    none, added, one, hidden, back, over, first, now, dropped, after, gone = got
    assert none['off'] is False and not none['tiles'] and none['shown'] == 0, none
    assert added['shown'] > .9 and [t['active'] for t in added['tiles']] == [False, False, True] and all(t['title'] and t['cover'] for t in added['tiles']) and near(added['home'], 1, .02), added
    assert hidden['shown'] == 0 and not hidden['moving'] and back['shown'] == 1, ('没人碰该藏起来，鼠标靠近该出来', hidden, back)
    assert over['hovered'] == 1 and over['tip'] == over['tiles'][1]['title'] and near(over['tiles'][1]['grow'], 1.16, .02) and near(over['tiles'][0]['grow'], 1.03, .02) and near(over['tiles'][2]['grow'], 1.11, .02), over
    assert now['bvid'] == bv(1) and now['now'] == 1 and [t['active'] for t in first['tiles']] == [True, False, False], (first, now)
    # 点小叉关掉没在看的那个：正在看的不受影响
    assert after['films'] == [bv(1), bv(3)] and after['bvid'] == bv(1) and not after['paused'] and len(dropped['tiles']) == 2 and near(dropped['height'], (16 + 52 * 3 - 8) * S), (after, dropped)
    assert gone['shown'] == 0 and not gone['moving'], gone
    print('竖着的视频坞通过：露出和藏起、悬停放大和标题、点了切换、小叉关掉')


# 最大化时横在底边
def island():
    x = lambda i, n, home=True: round(W / 2 - (16 + 52 * (home + n) - 8) * S / 2 + (8 + 52 * (home + i) + 22) * S); y = round(H - 14 * S - 30 * S)
    alt = {'alt': True}
    got, _ = play('island', [size, call('dockPut', 'island')] + three + [call('dockPoint', [200, H - 10], 600), {'move': [x(1, 3), y], 'wait': 600}, look, {'shot': 'island.png'}, {'move': [x(1, 3) + 1, y], 'wait': 500, **alt}, look, {'shot': 'armed.png'},
        {'click': [x(1, 3), y], 'wait': 900, **alt}, film, {'click': [x(1, 2), y], 'with': 'middle', 'wait': 900}, film, look, {'move': [300, 300], 'wait': 3300}, look, {'shot': 'folded.png'}, {'move': [round(W / 2), y], 'wait': 700}, look,
        {'click': [x(-1, 1), y], 'wait': 600}, film, look, call('liveTo', {'room': '501'}, 1200), film, look, call('askMode', 'normal'), {'click': [x(0, 2), y], 'wait': 200}, ready, film, call('askMode', 'web', 500), look, call('askMode', 'normal', 400), {'key': ord('W'), 'ctrl': True, 'wait': 1200}, film,
        call('setPref', ['videoDock', False], 700), look])
    over, armed, alted, middled, two, folded, open__, home, homeDock, live, liveDock, video, web, last, none = got
    assert over['island'] and near(over['tiles'][1]['x'] + over['x'], x(1, 3)) and over['fold'] == 0, over
    assert near(armed['tiles'][1]['grow'], .86, .02), ('按着 Alt 该缩一点', armed)
    assert alted['films'] == [bv(1), bv(3)] and alted['bvid'] == bv(3), alted
    # 中键关掉正在看的：换到剩下那个
    assert middled['films'] == [bv(1)] and middled['bvid'] == bv(1) and middled['route'] == 'video' and two['tiles'][0]['active'], (middled, two)
    assert folded['fold'] == 1 and folded['shown'] == 1 and not folded['moving'] and open__['fold'] == 0, (folded, open__)
    assert home['route'] == 'home' and home['films'] == [bv(1)] and homeDock['home'] == 0, (home, homeDock)
    assert live['films'] == [bv(1), 'live501'] and live['now'] == 2 and liveDock['tiles'][1]['title'] and liveDock['tiles'][1]['active'], (live, liveDock)
    assert video['route'] == 'video' and video['bvid'] == bv(1) and web['off'] and web['shown'] == 0, (video, web)
    assert last['films'] == ['live501'] and last['route'] == 'live' and not last['bvid'], last
    assert not [t for t in none['tiles'] if not t['leaving']] and none['shown'] == 0, none
    print('横着的视频坞通过：Alt、中键关掉，缩成细线，回首页，直播间，网页全屏时藏起来，能关掉')


# 窗口外面那条是单独的窗口，不抢焦点；这里只能看它的大小和自己存出来的图
def outside():
    got, _ = play('outside', [size, call('dockPut', 'outside')] + three + [{'wait': 500}, look, call('dockPhoto', str(work / 'outside.png'), 400), {'wait': 1700}, look, call('dockPoint', [W + 40, H // 2], 700), look, call('bossNow', None, 500), look, call('bossNow', None, 500), look])
    added, hidden, back, off, again = got
    assert added['window'] and added['outside'] and near(added['height'], (16 + 52 * 4 - 8) * S) and added['windowHeight'] > added['height'] + 20, added
    assert not hidden['window'] and back['window'] and off['off'] and not off['window'] and not again['off'], (hidden, back, off, again)
    from PIL import Image
    im = Image.open(work / 'outside.png').convert('RGBA'); k = im.width / added['windowWidth']; mid = im.getpixel((round((12 + 30) * S * k), round((im.height / k / 2 - added['height'] / 2 + 3) * k)))
    assert im.getpixel((im.width - 2, 2))[3] == 0 and mid[3] > 200, ('外面该透明，底板该有颜色', mid)
    print('窗口外面的视频坞通过')


parts = dict(side=side, island=island, outside=outside)
for name in sys.argv[2:] or parts: parts[name]()
