"""软件里开的 B站网页（漫画、课堂这些），微信、QQ、微博登录，还有窗口位置。网页是真的 WebView2，站点是假的，不联网。
用法：python tests/site.py [exe] [page|third|window|toy]，不写就全测。"""
import sys
from PIL import Image
import fake
from fake import play, sited, work

look = {'call': 'siteState', 'print': True}; sign = {'call': 'loginState', 'print': True}; who = {'call': 'report', 'print': True}
start = {'size': [1178, 806], 'wait': 500}
click = lambda to, wait=300: {'click': to, 'wait': wait}
call = lambda name, arg=None, wait=300: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg})}
run = lambda js, wait=1200: call('siteRun', js, wait)
file = lambda name: str(work / f'{name}.png').replace('\\', '/')
OPEN = 3500


def page():
    del sited[:]
    got, _ = play('site', [start, call('siteTo', 'https://manga.bilibili.com/', OPEN), look, {'shot': 'site.png'}, call('sitePhoto', file('site-web'), 700),
        run("document.getElementById('next').click()"), look, click('siteBack', 1200), look,
        # 打开设置：网页让开，关掉再回来
        call('openSettings', 'header', 1200), look, {'shot': 'covered.png'}, call('closeSettings', wait=1200), look,
        run("document.getElementById('far').click()", 700), look, run("document.getElementById('film').click()", 1500), look, call('siteTo', 'https://www.bilibili.com/cheese/', OPEN), look, call('go', 'home', 800), look])
    first, second, back, under, again, far, film, lesson, gone = got
    assert first['route'] == 'site' and first['shown'] and first['title'] == '网页 manga.bilibili.com/' and not first['back'] and not first['covered'], first
    assert second['title'] == '网页 second' and second['back'] and back['title'].endswith('manga.bilibili.com/'), (second, back)
    assert under['covered'] and under['active'] and not again['covered'] and again['shown'], (under, again)
    assert far['route'] == 'site' and far['title'].endswith('manga.bilibili.com/'), ('不该在里面打开别的网站', far)
    assert film['route'] == 'video' and not film['active'], film
    assert lesson['route'] == 'site' and 'cheese' in lesson['title'] and gone['route'] == 'home' and not gone['active'], (lesson, gone)
    tone = lambda name, x, y: (lambda i: i.getpixel((int(i.width * x), int(i.height * y))))(Image.open(work / f'{name}.png').convert('RGB'))
    clear, dim = tone('site-web', .5, .7), tone('covered', .04, .6)
    assert clear == (207, 232, 255), ('网页没画出来', clear); assert dim[2] - dim[0] > 12 and dim[2] > 60, ('设置打开时后面应该还是那张网页', dim)
    print('网页通过：打开、后退、浮层让位、外站不进来、视频回软件、离开就关')


def third():
    steps = [start]
    for kind in ('google', 'wechat', 'qq', 'weibo'):
        steps += [click('account', 900), {'shot': f'login-{kind}.png'}, click('loginBy-' + kind, OPEN + 1500), sign, {'shot': f'third-{kind}.png'}, *([click('loginBack', 700), sign, {'key': 0x01000000, 'wait': 500}] if kind != 'weibo' else [call('loginRun', "document.getElementById('bad').click()", 700), sign, call('loginRun', "document.getElementById('go').click()", 3500), sign, who])]
    got, _ = play('third', steps); g, g2, a, a2, b, b2, c, still, done, me = got
    assert [x['other'] for x in (g, a, b, c)] == ['google', 'wechat', 'qq', 'weibo'] and all(x['checking'] and x['shown'] for x in (g, a, b, c, still)) and not g2['checking'], got
    assert not a2['checking'] and a2['open'] and not a2['busy'] and not b2['checking'], (a2, b2)
    assert not done['open'] and me['signedIn'] and me['name'] == '测试甲', (done, me)
    print('Google、微信、QQ、微博登录通过：直接到那一家、能返回、不跳到外面、登录成功')


# Toy：存档关掉软件也还在，登录资料不留；小游戏能全屏
def toy():
    import shutil; shutil.rmtree(work / 'site-web', ignore_errors=True); del sited[:]
    here = 'https://www.bilibili.com/btoy/square/'; fake.plays = [[86101]] * 5
    got, _ = play('toy', [start, call('siteTo', here, OPEN), look, run("localStorage.save='第三关';document.cookie='SESSDATA=x;max-age=99999;path=/';document.title", 1500), call('sitePress', "document.body.requestFullscreen()", 1500), look, {'call': 'placeState', 'print': True}, call('sitePhoto', file('toy-full'), 500), call('sitePress', "document.exitFullscreen()", 1500), look, {'call': 'placeState', 'print': True}, call('go', 'home', 2500)])
    first, full, big, back, small = got
    assert 'btoy' in first['title'] and not first['filling'] and full['filling'] and big['full'] and full['tall'] == big['height'], ('全屏没有铺满', full, big)
    assert not back['filling'] and not small['full'] and back['tall'] < full['tall'] and small['width'] == 1178, (back, small)
    play('toy2', [start, call('siteTo', here, OPEN), run("document.title='存档 '+localStorage.save+' '+document.cookie.includes('SESSDATA')", 900), look]); log = (work / 'toy2.log').read_text('utf-8', 'replace')
    assert '存档 第三关 false' in log, ('存档没了，或者登录资料留下来了', log[-600:])
    print('Toy 通过：存档还在、登录资料不留、全屏铺满再还原')


# 关掉再打开，窗口还在原来的地方、原来的大小；最大化、全屏时关也对
def window():
    fake.env['BILI_PLACE'] = '1'; keep = work / 'window.json'; keep.unlink(missing_ok=True); at = {'call': 'placeState', 'print': True}
    one = lambda name, steps: [g for g in play(name, [{'wait': 700}, at] + steps)[0] if isinstance(g, dict) and g.get('place')]
    spot = lambda s: (s['x'], s['y'], s['width'], s['height'])
    a = one('first', [call('placeTo', [90, 70, 1010, 640], 900), at]); assert (a[0]['width'], a[0]['height']) == (1280, 820) and spot(a[1]) == (90, 70, 1010, 640), a
    b = one('again', [call('placeBig', wait=900), at]); assert spot(b[0]) == (90, 70, 1010, 640) and not b[0]['maximized'] and b[1]['maximized'], b
    c = one('big', [call('placeBig', wait=900), at, call('setFull', True, 900), at]); assert c[0]['width'] > 1300 and b[1]['width'] == c[0]['width'], ('说是最大化，其实还是小的', c); assert c[0]['maximized'] and not c[1]['maximized'] and spot(c[1]) == (90, 70, 1010, 640) and c[2]['full'], c
    c2 = one('twice', [call('placeBig', wait=700), call('placeBig', wait=700), at]); assert spot(c2[1]) == (90, 70, 1010, 640), ('最大化再还原，窗口挪了位置', c2)
    d = one('full', []); assert spot(d[0]) == (90, 70, 1010, 640) and not d[0]['full'], d
    keep.write_text('{"rect":[90000,90000,91000,90700],"maximized":false}'); e = one('lost', []); assert e[0]['x'] < 20000 and e[0]['width'] == 1280, ('屏幕外面的位置不能用', e)
    keep.write_text('坏的'); f = one('broken', []); assert f[0]['width'] == 1280, f
    del fake.env['BILI_PLACE']; print('窗口位置通过：位置、大小、最大化都记得，全屏时关也对，屏幕没了就用默认的')


parts = dict(page=page, third=third, window=window, toy=toy)
for name in sys.argv[2:] or parts: parts[name]()
