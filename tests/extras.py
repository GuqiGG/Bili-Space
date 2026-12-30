"""设置里后来接上的那些。用法：python tests/extras.py [exe] [play …]"""
import subprocess, sys
import json
import fake
from fake import bv, films, play, posts, seen, work
films()
size = {'size': [1178, 806], 'wait': 700}; look = {'call': 'extraState', 'print': True}
call = lambda name, arg=None, wait=250, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
pref = lambda k, v, wait=300: call('setPref', [k, v], wait)
click = lambda name, wait=300: {'click': name, 'wait': wait}; move = lambda name, wait=350: {'move': name, 'wait': wait}
open_ = lambda n, wait=300: call('outsideTo', 'https://www.bilibili.com/video/' + bv(n), wait)
ready = call('videoState', until={'ready': True}, limit=150, wait=100)
seek = lambda to, wait=500: call('videoSeek', to, wait)
extra = lambda got: [g for g in got if isinstance(g, dict) and g.get('extra')]


# 字幕、前方高能、一直显示控制条
def watch():
    fake.captioned = True
    fake.scary[:] = [(1, '高能预警系统上线')] + [(17 + i / 10, '前方高能') for i in range(4)] + [(21.5 + i / 10, '吓死我了') for i in range(5)] + [(9 + i, f'普通弹幕 {i}') for i in range(20)] + [(30, '有高能吗？')] * 5
    got, _ = play('watch', [size, open_(1), ready, seek(2), look, {'move': [400, 400], 'wait': 200}, click('cc'), look, {'shot': 'cc.png'}, move('cc'), click('cc-ai-en', 500), seek(2), look, pref('accessibleCc', True), {'shot': 'picker.png'}, move('cc'), click('cc-off'), look,
        {'move': [900, 700], 'wait': 100}, click('thrillSwitch', 1600), look, {'shot': 'hot.png'}, seek(16.8, 700), look, {'shot': 'warn.png'}, click('thrillSkip', 500), look, seek(3), seek(17, 600), click('thrillOk', 300), look, click('thrillSwitch'), look,
        {'move': [900, 740], 'wait': 3200}, look, pref('progressAlways', True, 500), look, {'shot': 'always.png'}])
    first, on, ai, off, found, warn, skipped, fine, shut, hidden, always = extra(got)
    assert first['tracks'] == ['中文', '英语（自动生成）'] and first['lan'] == '' and on['lan'] == 'zh-CN' and on['line'] == '第一句', (first, on)
    assert ai['lan'] == 'ai-en' and ai['line'] and any(p[0].endswith('ai/subtitle/search/stat') if isinstance(p, tuple) else 'ai/subtitle' in str(p) for p in seen) and off['lan'] == '' and off['line'] == '', (ai, off)
    assert len(found['points']) == 1 and 19 <= found['points'][0] <= 22 and '1 处高能' in found['hint'], found
    assert warn['warning'] == found['points'][0] and skipped['warning'] == -1 and skipped['position'] >= found['points'][0] + 4.9, (warn, skipped)
    assert fine['warning'] == -1 and fine['position'] < 19 and shut['points'] == [], (fine, shut)
    assert not hidden['barUp'] and always['barUp'] and not always['shown'], (hidden, always)
    print('字幕、前方高能、一直显示控制条通过')


# 弹幕样式：发出去的带样式，换视频还在；关掉「记住」就回到标准。小声的视频会拉大
def style():
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'sine=frequency=330:duration=40', '-af', 'volume=0.08', '-c:a', 'aac', '-f', 'mp4', str(work / 'a.m4s')], check=True); posts.clear(); fake.plays[:] = [[('in', '1001')]] * 3
    got, _ = play('style', [size, click('account', 3600), open_(1), ready, move('dmPen'), {'shot': 'pen.png'}, click('dmsize-18', 100), click('dmmode-5', 100), click('dmcolor-FE0302', 200), look, click('dmInput'), {'type': '红的'}, click('dmSend', 700), {'shot': 'sent.png'}, {'wait': 1500}, look,
        call('go', 'home'), open_(2), ready, look, pref('dmSendStyleOn', False), call('go', 'home'), open_(3), ready, look, pref('soundBalance', False, 400), look])
    picked, loud, kept, plain, _ = extra(got); did = [f for p, f in posts if p.endswith('dm/post')][-1]
    assert picked['style'] == [18, 5, '#FE0302'] and (did['color'], did['fontsize'], did['mode'], did['msg']) == ('16646914', '18', '5', '红的'), (picked, did)
    assert kept['style'] == picked['style'] and plain['style'] == [25, 1, '#FFFFFF'], (kept, plain)
    assert 4 < loud['balance'] <= 12, ('小声的该拉大', loud['balance'])
    print('弹幕样式、声音平衡通过：小声的视频加了', round(loud['balance'], 1), '分贝')


# 红绿灯按钮、时间、复制链接、左下角、最大化时自动放大、剪贴板、悬浮面板
def window():
    frame = {'call': 'frameState', 'print': True}; got_ = lambda got: [g for g in got if isinstance(g, dict) and g.get('frame')]
    got, _ = play('window', [{'size': [1440, 806], 'wait': 700}, frame, {'shot': 'w0.png'}, pref('trafficLights', True), pref('showClock', True), pref('cornerAutoHide', False, 400), frame, {'shot': 'w1.png'}, open_(1), ready, frame, {'shot': 'w2.png'}, click('videoLink', 200), frame, {'shot': 'w3.png'}, pref('videoLinkCompact', True), {'shot': 'w4.png'},
        call('clipTo', '看这个 https://www.bilibili.com/video/BV1000000007/?spm=1&p=2&t=33 好看', 400), frame, {'shot': 'clip.png'}, click('clipNo', 400), call('clipTo', '看这个 https://www.bilibili.com/video/BV1000000007/?spm=1&p=2&t=33 好看', 300), frame, call('clipTo', '没有链接 xbilibili.com/video/BV1000000007'), frame, call('clipTo', 'BV1000000006', 300), click('clipGo', 600), call('whereNow', print=True),
        pref('clickGui', True), call('go', 'home'), click('gear', 900), frame, {'shot': 'panels.png'}, click('mod-cornerAutoHide', 400), {'context': 'mod-zoom', 'wait': 300}, {'context': 'floatTitle-header', 'wait': 200}, {'press': 'floatTitle-play'}, {'drag': [700, 500]}, {'release': True, 'wait': 300}, {'shot': 'panels2.png'}, frame, click('mod-fullscreenMotion', 400), frame, {'shot': 'motion.png'}, click('mod-fullscreenMotion', 200), click('floatClassic', 500), call('report', print=True), call('closeSettings'),
        pref('autoZoomTarget', 1100), call('maximizeNow', True, 700), frame, {'key': ord('-'), 'ctrl': True, 'wait': 400}, frame, {'shot': 'maxed.png'}, call('maximizeNow', False, 600), frame, pref('autoZoom', False), call('maximizeNow', True, 700), frame, call('maximizeNow', False, 500)])
    start, set_, video, copied, clip, again, none, panels, moved, asked, big, less, back, plain = got_(got); where = [g for g in got if isinstance(g, dict) and g.get('where')][0]; report = [g for g in got if isinstance(g, dict) and 'settings' in g and 'busy' in g][0]
    assert start['clock'] == '' and start['corner'] == .5 and len(set_['clock']) == 5 and set_['corner'] == 1, (start, set_)
    assert video['link'].endswith(bv(1)) and copied['copied'] == '已复制', (video, copied)
    assert clip['clip'].endswith('BV1000000007?p=2&t=33') and again['clip'] == '' and none['clip'] == '' and where['here'].get('bvid') == bv(6), (clip, again, none, where)
    assert panels['panels'] and '"folded":true' in moved['spots'] and '"play"' in moved['spots'] and moved['corner'] == .5, (panels, moved)
    assert not asked['sheet'] and not asked['motion'] and report['settings'], (asked, report['settings'])
    assert big['maximized'] and big['zoom'] > 1.3 and less['zoom'] < big['zoom'] and back['zoom'] == 1 and plain['zoom'] == 1, (big['zoom'], less['zoom'], back['zoom'], plain['zoom'])
    print('红绿灯、时间、复制链接、剪贴板、悬浮面板、自动放大通过：最大化时', round(big['zoom'], 2), '倍')


# UP 主更新：第一次只记下来，之后有新的才弹；全屏时攒着；点了就去看
def up():
    import time
    fake.plays[:] = [[('in', '1001')]] * 3; fake.fresh = []; now = int(time.time())
    first = [dict(bvid=bv(1), title='旧的', name='老 UP', ts=now - 900)]; fake.fresh.append(first); fake.fresh.append([dict(bvid=bv(2), title='刚发的新视频，标题长一点看看省略', name='某个 UP', ts=now - 60), dict(bvid=bv(3), title='第二个', name='另一个 UP', ts=now - 30)] + first)
    frame = {'call': 'frameState', 'print': True}
    got, _ = play('up', [size, click('account', 3600), call('upCheck', wait=600), frame, call('upCheck', wait=900), frame, call('upPhoto', str(work / 'up.png'), 400), call('upCheck', wait=600), frame])
    quiet, shown, still = [g['up'] for g in got if isinstance(g, dict) and g.get('frame')]
    assert not quiet['visible'] and shown['visible'] and shown['names'] == ['另一个 UP：第二个', '某个 UP：刚发的新视频，标题长一点看看省略'] and shown['slide'] == 1, (quiet, shown)
    assert len(still['names']) == 2 and all(w in ('冲冲冲！', '抢前排！', '走走走！') for w in still['words']), still
    print('UP 主更新通知通过')


# 往下滚，画面缩到右下角接着放；能暂停、拖动、改大小、全屏、关掉；滚回去就回到原来的地方
def mini():
    away, home = call('videoScroll', 1500, 900), call('videoScroll', -9999, 900); at = lambda x, y, wait=500: {'click': [x, y], 'wait': wait}
    got, _ = play('mini', [size, open_(1), ready, look, away, look, {'shot': 'mini.png'}, {'move': 'mini', 'wait': 500}, {'shot': 'over.png'}, at(1000, 720), look, at(1000, 720), look,
        {'press': [1000, 720], 'wait': 60}, {'drag': [900, 600], 'wait': 60}, {'drag': [700, 500], 'wait': 60}, {'release': [700, 500], 'wait': 300}, look, home, look, away, look, click('miniClose', 400), look, call('videoScroll', 300, 400), look, home, away, look,
        call('askMode', 'web', 700), look, call('askMode', 'normal', 700), look, click('miniBack', 1300), look, pref('miniPlayer', False), away, look, pref('miniPlayer', True, 400), look, call('go', 'home', 600), look])
    top, far, hit, again, moved, back, far2, shut, more, anew, web, normal, up, off, on, left = extra(got)
    assert top['mini'] == [] and far['mini'][2:] == [360, 203 if far['mini'][3] == 203 else 202] and not far['paused'] and far['position'] > top['position'], (top['mini'], far['mini'], far['paused'])
    assert hit['paused'] and not again['paused'], ('点一下暂停、再点接着放', hit['paused'], again['paused'])
    assert abs(moved['mini'][0] - far['mini'][0] + 300) < 12 and abs(moved['mini'][1] - far['mini'][1] + 220) < 12 and not moved['paused'], ('拖动', far['mini'], moved['mini'])
    assert back['mini'] == [] and far2['mini'] == moved['mini'] and shut['mini'] == [] and more['mini'] == [] and anew['mini'] == moved['mini'], ('记住位置；关了以后不再出来，回去过再出来', back['mini'], far2['mini'], shut['mini'], more['mini'], anew['mini'])
    assert web['mini'] == [] and normal['mini'] == moved['mini'] and up['mini'] == [] and off['mini'] == [] and on['mini'] and left['mini'] == [], (web['mini'], normal['mini'], up['mini'], off['mini'], on['mini'], left['mini'])
    print('右下角小窗通过')


# 代码弹幕：文字、按钮、图形，先后和同时的动画、父子、渐变、点按钮跳转、暂停和拖回去、写错的不影响别的
def code():
    fake.scripts[:] = [(5, 9, 0xFFFFFF, """
        def text a { content = "第一句" fontSize = 5% x = 0 y = 50% anchorY = .5 color = 0xff0000 alpha = 0 }   // 注释
        def text kid { parent = "a" content = "跟着走" fontSize = 2% x = 100% y = 100% }
        def button b { text = "跳到 30 秒" x = 70% y = 55% fontSize = 4% fillColor = 0x00a1d6 textColor = 0xffffff duration = 6s target = seek { time = 0m30s } }
        def path p { d = "M0 0H100V100H0Z" viewBox = "0 0 100 100" x = 10% y = 10% width = 10% fillColor = 0x00ff00 duration = 6s }
        { set a { x = 50% } 2s  set a { alpha = 1 } 1s, "ease-in" }
        then set a { content = "第二句" y = [10%, "ease-out"] } 1s500ms
        then set a {} 1s500ms"""), (6, 9, 0xFFFFFF, 'def text x { content = '), (6, 9, 0xFFFFFF, 'alert(1)'), (5.5, 9, 0xFFFFFF, 'def text s { content = "只有四秒" }'), (200, 9, 0xFFFFFF, 'def text z { content = "还早" }')]
    look = {'call': 'codeState', 'print': True}; to = lambda t: call('videoSeek', t, 700); stop = {'key': 0x20, 'wait': 400}
    got, _ = play('code', [size, pref('dmOn', True, 100), open_(1), ready, stop, to(4.5), look, to(6), look, {'shot': 'code.png'}, to(7.5), look, to(8.5), look, to(9.9), look, to(6), look, stop, {'wait': 700}, look, click('codeKnob', 900), {'call': 'extraState', 'print': True}, look, stop, to(6), pref('dmOn', False, 400), look])
    s = [g for g in got if isinstance(g, dict) and g.get('code')]; none, one, two, three, four, back, moving, gone, off = s; at = lambda r: {p['name']: p for p in r['parts']}
    assert none['plays'] == 3 and none['broken'] == 2 and none['live'] == 0, (none['plays'], none['broken'], none['live'])
    a1, a2, a3, a4 = (at(r)['a'] for r in (one, two, three, four)); w, h = one['wide'], one['tall']; near = lambda v, want, slack=4: abs(v - want) <= slack
    # 一秒：走了一半（两秒走到一半宽），透明度渐入刚走完
    assert near(a1['x'], w * .25) and a1['alpha'] == 1 and near(a1['y'] + a1['h'] / 2, h * .5) and a1['text'] == '第一句', (a1, w, h)
    # 两秒半：第二段开始了半秒，换了字，正往上走，先快后慢所以过了三分之一
    assert near(a2['x'], w * .5) and a2['text'] == '第二句' and h * .1 < a2['y'] + a2['h'] / 2 < h * .366, (a2, h)
    assert near(a3['y'] + a3['h'] / 2, h * .1) and near(a4['y'], a3['y']), (a3, a4)
    kid = at(one)['kid']; assert near(kid['at'][0], a1['x'] + a1['w']) and near(kid['at'][1], a1['y'] + a1['h']), (kid, a1)
    assert near(at(one)['p']['w'], w * .1) and near(at(one)['p']['h'], w * .1) and 's' in at(one) and 's' not in at(four), at(one)
    assert at(back)['a'] == a1 and at(moving)['a']['x'] > a1['x'] + 10, ('拖回去要和原来一样、放起来要接着走', at(back)['a'], at(moving)['a'])
    assert 29.5 < extra(got)[-1]['position'] < 33 and gone['live'] == 0 and off['live'] == 0, (extra(got)[-1]['position'], gone['live'], off['live'])
    from PIL import Image
    im = Image.open(work / 'code.png').convert('RGB'); assert any(p[1] > 170 and p[0] < 60 and p[2] < 90 for p in im.resize((im.width // 4, im.height // 4), 0).getdata()), '没画出绿的方块'
    fake.scripts.clear(); print('代码弹幕通过')


# 直播：礼物特效（透明的地方真的透明）、醒目留言的展示和发送、撤掉、没钱、上舰和充值
def show():
    from PIL import Image
    for old in [*work.rglob('live-fx.json'), *work.rglob('fx.mp4')]: old.unlink()
    fake.flash(); fake.plays[:] = [[('in', '1001')]] * 3; posts.clear(); look = {'call': 'giftState', 'print': True}; name = lambda n: {'track': False}
    gift = lambda i, **k: dict(cmd='SEND_GIFT', data=dict(uname='送礼的', uid=9, action='投喂', giftName='礼物', num=1, giftId=i, **k))
    # 33：没有特效的；34：说了不放；35：别的网站的，不收；36：真的；60：上舰的；70：撤掉一条留言
    fake.fireworks.update({33: gift(30006), 34: gift(30005, effect_block=1), 35: gift(30007), 48: gift(30005), 90: dict(cmd='USER_TOAST_MSG', data=dict(uid=9, effect_id=2)), 91: gift(30005), 110: dict(cmd='SUPER_CHAT_MESSAGE_DELETE', data=dict(ids=[78]))})
    got, _ = play('show', [{'size': [1440, 860], 'wait': 700}, pref('dmOn', False, 100), click('account', 3600), {'move': [300, 500], 'wait': 100}, call('liveTo', {'room': '6'}, 1500), look, {'shot': 'none.png'}, {'call': 'giftState', 'until': {'fx': True}, 'limit': 80, 'wait': 1100}, look, {'shot': 'fx.png'},
        click('note-0', 500), look, {'shot': 'note.png'}, click('noteClose', 300), {'call': 'giftState', 'until': {'fxPlayed': 3}, 'limit': 140, 'wait': 1500}, look,
        click('liveNote', 900), {'shot': 'send.png'}, click('tier-50', 200), click('noteWords'), {'type': '第一条醒目留言', 'wait': 100}, look, click('noteSend', 500), {'shot': 'sure.png'}, look, click('sheet-1', 900), look,
        click('liveNote', 900), click('tier-100', 200), click('noteWords'), {'type': '没钱了', 'wait': 100}, click('noteSend', 500), click('sheet-1', 900), look, {'key': 0x01000000, 'wait': 400}, {'move': [330, 480], 'wait': 400}, click('liveFx', 300), look])
    s = [g for g in got if isinstance(g, dict) and g.get('giftbar')]; quiet, flying, noted, after, typed, asked, paid, poor, off = s
    assert not quiet['fx'] and flying['fx'] and flying['fxPlayed'] == 0, (quiet['fx'], flying['fx'])
    im = Image.open(work / 'fx.png').convert('RGB'); w, h = im.size; k = w / 1440; stage = (0, 0)
    # 画面中间那块：左半边绿的，右半边还是直播的红
    pixels = im.crop((int(60 * k), int(200 * k), int(1000 * k), int(500 * k))); green = [x for x in range(0, pixels.width, 4) if pixels.getpixel((x, 100))[1] > 200 and pixels.getpixel((x, 100))[0] < 80]; assert green and .1 < len(green) * 4 / pixels.width < .3, (len(green), pixels.width)
    # 右半边有弹幕飘过，看大多数点
    right_ = [pixels.getpixel((x, y)) for x in range(max(green) + 12, min(pixels.width, max(green) + 140), 4) for y in range(0, pixels.height, 9)]; red = sum(p[0] > 150 and p[1] < 90 for p in right_) / len(right_); assert red > .6, ('透明的那半边没有透出直播画面', red)
    assert quiet['notes'][0] == '早就来了|50|进来之前就有的' and any(n.startswith('有钱人|30|') for n in quiet['notes']) and noted['noteShown'] == '进来之前就有的', (quiet['notes'], noted['noteShown'])
    assert after['fxPlayed'] == 3 and not after['fx'] and not any(n.startswith('有钱人') for n in after['notes']), (after['fxPlayed'], after['notes'])
    assert typed['tiers']['open'] and typed['tiers']['tiers'] == [30, 50, 100] and typed['tiers']['text'] == '第一条醒目留言' and asked['sheet'] == '发送醒目留言？' and not paid['tiers']['open'], (typed['tiers'], asked['sheet'], paid['tiers'])
    orders = [f for p, f in posts if p.endswith('createOrder')]; assert len(orders) == 2 and orders[0]['pay_gold'] == '50000' and orders[0]['goods_id'] == '12' and json.loads(orders[0]['biz_extra'])['msg'] == '第一条醒目留言' and json.loads(orders[0]['biz_extra'])['level'] == 2, orders
    assert '电池不够' in poor['tiers']['note'] and poor['tiers']['open'] and off['route'] == 'live', poor['tiers']
    print('礼物特效、醒目留言通过')


# 点「发送」以后键盘还给播放器；鼠标停在进度条上控制栏不能自己收；固定弹幕也只在显示区域里
def player():
    look = {'call': 'extraState', 'print': True}; still = [{'call': 'stillNow', 'arg': 40, 'print': True, 'wait': 100}]
    got, _ = play('player', [size, click('account', 3600), open_(1), ready, click('dmInput', 200), {'type': '发一条', 'wait': 100}, look, click('dmSend', 700), look, {'key': 0x20, 'wait': 300}, look, {'key': 0x20, 'wait': 300},
        {'move': [500, 400], 'wait': 200}, {'move': 'seekBar', 'wait': 30}, *[x for _ in range(12) for x in ({'wait': 280}, look)],
        pref('dmDensity', 0), pref('dmArea', 100, 400), *still, pref('dmArea', 25, 400), *still])
    s = [g for g in got if isinstance(g, dict) and g.get('extra')]; before, sent, space, hovering = s[0], s[1], s[2], s[3:]
    assert before['typing'] and not sent['typing'] and abs(space['position'] - sent['position']) < 2, (before['typing'], sent['typing'])
    assert len(hovering) == 12 and all(h['barUp'] for h in hovering), ('鼠标在进度条上，控制栏自己收了', [h['barUp'] for h in hovering])
    counts = [int(l.split('"r":')[1].rstrip('}')) for l in (work / 'player.log').read_text('utf-8', 'replace').splitlines() if l.startswith('stillNow ')]
    assert len(counts) == 2 and counts[0] < 40 and 1 <= counts[1] <= counts[0] * .32, ('固定弹幕没有按显示区域来', counts)
    print('发完弹幕退出输入、进度条不闪、固定弹幕按显示区域')


# 进出全屏只能一步到位：不能中间先变成小窗口；回来以后还是最大化、还原的位置没变；从托盘出来也不变大小
def steady():
    frame = {'call': 'placeState', 'print': True}; track = lambda name, *steps: [{'track': True, 'wait': 10}, *steps, {'track': False, 'name': name, 'wait': 10}]
    got, _ = play('steady', [size, call('placeTo', [120, 90, 1100, 700], 700), frame, call('maximizeNow', True, 900), frame, *track('进1', call('setFull', True, 900)), frame, *track('出1', call('setFull', False, 900)), frame, *track('再进', call('setFull', True, 900)), *track('再出', call('setFull', False, 900)), call('maximizeNow', False, 900), frame, *track('进2', call('setFull', True, 900)), frame, *track('出2', call('setFull', False, 900)), frame,
        *track('托盘', call('tuckNow', True, 500), call('tuckNow', False, 900)), frame, call('maximizeNow', True, 900), call('maximizeNow', False, 700), frame])
    start, big, full, back, small, full2, back2, tray, end = [g for g in got if isinstance(g, dict) and g.get('place')]
    ways = {l.split()[0]: [w.split('@')[0] for w in l.split()[1:]] for l in (work / 'steady.log').read_text('utf-8', 'replace').splitlines() if l[:2] in ('进1', '出1', '进2', '出2', '托盘', '再进', '再出')}; print(ways)
    spot = lambda s: (s['x'], s['y'], s['width'], s['height']); of = lambda s: f"{s['width']}x{s['height']}"
    assert big['maximized'] and full['full'] and not full['maximized'] and back['maximized'] and spot(back) == spot(big) and not back['full'], (big, full, back)
    assert spot(small) == spot(start) == spot(back2) == spot(end) and full2['full'] and spot(tray) == spot(start), (start, small, back2, tray, end)
    assert ways['进1'] == ways['再进'] == [of(full)] and ways['再出'] == [of(big)] and ways['出1'] == [of(big)] and ways['进2'] == [of(full2)] and ways['出2'] == [of(start)] and ways['托盘'] == [], ('切换时经过了别的大小', ways)
    # 窗口不在屏幕左上角时，换大小那一下要有贴纸盖着、底下是空的，不然旧画面会跳到左上角闪一帧
    raw = {l.split()[0]: l.split()[1:] for l in (work / 'steady.log').read_text('utf-8', 'replace').splitlines() if l[:2] in ('进1', '出1', '进2', '出2')}
    assert all(w.endswith('盖') for k in ('进2', '出2') for w in raw[k]) and not any(w.endswith('盖') for k in ('进1', '出1') for w in raw[k]), ('换大小时没盖住', raw)
    print('进出全屏、托盘弹出都一步到位')


# 简介里的网址、BV 号、@ 的人能点；多于四行先收着
def about():
    fake.wordy[:] = [f'{bv(4)} 是上一期，官网：www.example.com/a，邮箱 a@b.com\n第二行 https://exa喵mple.com/x?y=1&z=2。\n第三行 v1.2 readme.txt\n第四行\n第五行 ']
    look = {'call': 'aboutState', 'print': True}
    got, _ = play('about', [{'size': [1178, 880], 'wait': 700}, open_(1), ready, look, {'shot': 'about.png'}, click('descMore', 300), look, {'shot': 'open.png'}, {'press': ['description', 4, 62], 'wait': 60}, {'drag': ['description', 90, 62], 'wait': 60}, {'drag': ['description', 170, 62], 'wait': 60}, {'release': True, 'wait': 200}, look, {'shot': 'pick.png'}, {'click': ['description', 40, 12], 'wait': 900}, look]); fake.wordy.clear()
    shut, open__, pick, gone = [g for g in got if isinstance(g, dict) and g.get('about')]; print(pick['picked']); assert '第三行' in pick['picked'], ('简介选不了', pick)
    assert shut['links'] == ['https://www.bilibili.com/video/' + bv(4), 'https://www.example.com/a', 'https://example.com/x?y=1&amp;z=2', 'https://space.bilibili.com/77'], shut
    assert shut['rows'] == 6 and shut['more'] and shut['height'] == 4 * 24 + 42 and open__['height'] == 6 * 24 + 42 and gone['bvid'] == bv(4), (shut, open__, gone)
    print('简介里的链接都能点')


# 老版本搬过来的：第一次打开先选语言再走引导，插件市场提示，恢复默认要确认，全屏顶上的两个按钮，推荐列表里拉黑
def greet():
    look = {'call': 'greetState', 'print': True}; posts.clear()
    got, _ = play('greet', [{'size': [1178, 820], 'wait': 900}, call('greetNow', wait=600), look, {'shot': 'lang.png'}, click('lang-en', 500), look, click('lang-zh-CN', 400), click('langOk', 900), look, {'shot': 'tour0.png'}, click('tourNext', 700), {'shot': 'tour1.png'}, click('tour-theme-light', 500), {'shot': 'tour1b.png'}, click('tour-theme-dark', 300)]
        + [s for n in range(2, 17) for s in (click('tourNext', 450), {'shot': f'tour{n}.png'})] + [click('tourNext', 700), look, {'shot': 'tour17.png'}, click('tourDone', 900), look, call('tipNow', wait=600), look, {'shot': 'tip.png'}, click('marketTipGo', 900), look, call('closeSettings', wait=300), call('act', 'reset', 500), look, {'shot': 'reset.png'}])
    first, english, tour, last, done, tip, shop, reset = [g for g in got if isinstance(g, dict) and g.get('greet')]
    assert first['lang'] and not first['tour'] and english['language'] == 'en' and tour['tour'] and not tour['lang'] and tour['step'] == 0 and tour['language'] == 'zh-CN', (first, english, tour)
    assert last['step'] == last['pages'] - 1 and last['brow'] == '完成' and not done['tour'] and done['seen'] == [True, True, False], (last, done)
    assert tip['tip'] and not shop['tip'] and shop['settings'] and shop['page'] == 'plugins' and shop['seen'][2] and reset['sheet'] == '恢复默认设置？', (tip, shop, reset)
    print('语言、引导、市场提示、恢复默认确认通过')


def knock():
    look = {'call': 'greetState', 'print': True}; posts.clear()
    got, _ = play('knock', [size, click('account', 3600), {'move': [300, 500], 'wait': 100}, open_(1), ready, look, {'shot': 'side.png'}, click('relatedBlock-2', 900), look, call('askMode', 'full', 1300), {'move': [600, 8], 'wait': 500}, look, {'shot': 'bar.png'}, {'move': [600, 400], 'wait': 1300}, look, {'move': [600, 8], 'wait': 500}, click('full-shut', 1500), look])
    before, after, full, away, shut = [g for g in got if isinstance(g, dict) and g.get('greet')]; sent = [f for p, f in posts if p.endswith('/relation/modify')]
    assert before['related'].count('602') == 4 and '602' not in after['related'] and len(sent) == 1 and sent[0]['fid'] == '602' and sent[0]['act'] == '5', (before['related'], after['related'], sent)
    assert full['full'] == 'full' and full['bar'] and not away['bar'] and away['full'] == 'full' and shut['full'] == 'normal' and shut['film'] == '', (full, away, shut)
    print('推荐列表拉黑、全屏顶上的按钮通过')

# 番剧频道页：滚到「新热推荐」大图自动放一段，放完换下一部；临时多出来的「限时免费」一栏
def teaser():
    look = {'call': 'channelState', 'print': True}
    got, _ = play('teaser', [size, call('channelTo', dict(name='anime'), 2200), look, call('channelScroll', 1500, 2200), look, {'shot': 'hot.png'}, {'wait': 2600}, look, call('channelScroll', 0, 900), look])
    top, seen_, later, back = [g for g in got if isinstance(g, dict) and g.get('channel')]; print(top['extra'], top['teasing'], seen_['teasing'], later['teasing'], back['teasing'], (work / 'teaser.log').read_text('utf-8', 'replace').count('hotTeaser'))
    assert top['extra'] == '限时免费' and not top['teasing'] and seen_['teasing'] and later['teasing'] and later['teasing'] != seen_['teasing'] and not back['teasing'], (top, seen_, later, back)
    print('频道页预览、限时免费通过')


# 观看周报：放着才算，暂停不算；重开还在
def week():
    for old in work.rglob('watch-days.json'): old.unlink()
    look = {'call': 'weekState', 'print': True}
    got, _ = play('week', [size, look, open_(1), ready, {'wait': 4200}, look, {'key': 0x20, 'wait': 300}, look, {'wait': 2500}, look, call('openSettings', 'community', 900), {'shot': 'week.png'}])
    none, some, rest, still = [sum(d['seconds'] for d in g['week']) for g in got if isinstance(g, dict) and g.get('week')]
    got, _ = play('week2', [look]); again = [sum(d['seconds'] for d in g['week']) for g in got if isinstance(g, dict) and g.get('week')][0]
    assert none == 0 and 3 <= some <= 8 and still - rest < 1.1 and abs(again - still) < .01, (none, some, rest, still, again)
    print('观看周报通过')


# 精选里「不想看」的三种，直播间拉黑主播（要点两次、能撤销），搜索结果里拉黑
def nope():
    look = {'call': 'reelState', 'print': True}; mine = lambda: [f for p, f in posts if p.endswith('/relation/modify')]; posts.clear()
    got, _ = play('nope', [size, click('account', 3600), {'move': [300, 500], 'wait': 100}, call('go', 'swipe', 3000), look, click('reel-nope', 500), {'shot': 'nope.png'}, click('nope-video', 1600), look, click('reel-nope', 500), click('nope-up', 1600), look, click('reel-nope', 500), click('nope-block', 1800), look, {'call': 'reelList', 'print': True},
        call('liveTo', {'room': '6'}, 2200), click('liveBlock', 500), {'shot': 'live1.png'}, {'wait': 3200}, click('liveBlock', 300), click('liveBlock', 900), {'shot': 'live2.png'}, click('liveBlock', 900)])
    reel = [g for g in got if isinstance(g, dict) and g.get('reel')]; sent = mine(); print([(g['at'], g['bvid']) for g in reel], sent)
    assert [g['at'] for g in reel] == [0, 1, 2, 3] and len({g['bvid'] for g in reel}) == 4, reel
    assert [f['act'] for f in sent] == ['5', '5', '6'], ('拉黑主播要点两次', sent)
    posts.clear(); got, _ = play('nope2', [size, call('searchFor', '原神', 2200), call('searchScroll', 420, 600), {'shot': 'find.png'}, click('block', 1200), {'shot': 'find2.png'}]); assert len(mine()) == 1 and mine()[0]['act'] == '5', mine()
    print('不想看、拉黑主播、搜索里拉黑通过')


# 全屏时鼠标停在进度条附近，控制栏一直在，不能一闪一闪
def hoverbar():
    look = {'call': 'extraState', 'print': True}; rows = range(-6, 46, 6)
    got, _ = play('hover', [size, open_(1), ready, call('askMode', 'full', 1200)] + [s for dy in rows for s in ({'move': ['seekBar', 500, dy], 'wait': 260}, *[x for _ in range(9) for x in (look, {'wait': 90})])])
    ups = [g['barUp'] for g in got if isinstance(g, dict) and g.get('extra')]; assert len(ups) == len(rows) * 9 and all(ups), ('控制栏在闪', ''.join('1' if u else '0' for u in ups))
    print('鼠标停在进度条附近不闪')


# 改过窗口大小、整体放大以后，消息菜单还是对准消息按钮；菜单是磨砂的
def menus():
    at = lambda name: [{'move': [500, 400], 'wait': 400}, {'move': 'messages', 'wait': 700}, {'where': 'messages', 'wait': 10}, {'where': 'messagesMenu', 'wait': 10}, {'shot': name + '.png'}]
    play('menus', [{'size': [1000, 700], 'wait': 900}, *at('m1'), {'size': [1500, 860], 'wait': 700}, *at('m2'), pref('zoom', 130, 900), *at('m3'), pref('zoom', 100, 700), {'size': [1178, 806], 'wait': 700}, *at('m4')])
    spots = [[float(v) for v in l.split()[2:6]] for l in (work / 'menus.log').read_text('utf-8', 'replace').splitlines() if l.startswith('where ')]
    off = [round(m[0] + m[2] / 2 - b[0] - b[2] / 2, 1) for b, m in zip(spots[::2], spots[1::2])]; print(off)
    assert len(off) == 4 and all(abs(o) < 3 for o in off), ('菜单没对准按钮', off, spots)
    print('菜单都对准按钮')


# 鼠标形状：输入框上是工字，按钮和卡片上是手，中键滚动时是圆点加箭头，停了变回来
def cursor():
    at = lambda name, to: [{'move': to, 'wait': 150}, {'cursor': name, 'wait': 10}]
    got, _ = play('cursor', [size, *at('空白', [590, 6]), *at('首页', 'nav-home'), *at('搜索', 'searchInput'), *at('卡片', 'ownerName'), {'press': [600, 500], 'with': 'middle', 'wait': 60}, {'release': True, 'with': 'middle', 'wait': 100}, *at('滚', [600, 502]), {'shot': 'drift.png'}, *at('下滚', [600, 560]), {'key': 0x01000000, 'wait': 200}, *at('回来', 'nav-home'),
        call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 300), ready, *at('弹幕', 'dmInput'), *at('全屏', 'full')])
    seen_ = dict(l.split()[1:3] for l in (work / 'cursor.log').read_text('utf-8', 'replace').splitlines() if l.startswith('cursor ')); print(seen_)
    assert seen_ == {'空白': '0', '首页': '13', '搜索': '4', '卡片': '13', '滚': '24', '下滚': '24', '回来': '13', '弹幕': '4', '全屏': '13'}, seen_
    print('鼠标形状都对')


# 按住 → 倍速：暂停着也会放起来，松手接着放；提示直接出现直接消失；短按还是快进 5 秒；上下键换倍速才写几倍
def rush():
    state = {'call': 'rushState', 'print': True}; right = 0x01000014
    got, _ = play('rush', [size, open_(1), ready, call('videoSeek', 5, 400), {'key': 0x20, 'wait': 400}, state, {'shot': 'paused.png'}, {'down': right, 'wait': 150}, state, {'wait': 500}, state, {'shot': 'rush.png'}, {'wait': 170}, {'shot': 'rush2.png'}, {'key': 0x01000013, 'wait': 200}, state, {'up': right, 'wait': 20}, state, {'wait': 300}, state,
        {'key': 0x20, 'wait': 400}, call('videoSeek', 5, 500), {'key': right, 'wait': 700}, state])
    still, soon, fast, more_, up, on, jumped = [g for g in got if isinstance(g, dict) and g.get('rush')]
    assert still['paused'] and soon['paused'] and not soon['on'], (still, soon)
    assert fast['on'] and not fast['paused'] and fast['speed'] == 2 and not fast['rate'] and fast['at'] > 5.2, ('暂停时长按要直接放起来', fast)
    assert more_['speed'] == 2.5 and more_['rate'] == '2.5×' and not up['on'] and up['speed'] == 1 and not on['paused'], (more_, up, on)
    assert not jumped['on'] and 9.5 < jumped['at'] < 11.5, jumped
    from PIL import Image, ImageChops
    a, b = (Image.open(work / f'{n}.png').convert('L') for n in ('rush', 'rush2')); assert ImageChops.difference(a, b).getbbox(), '三角没有动'
    print('长按倍速通过')


# 放大动画：开始时窗口还在原处，缩回去的最后一刻和真的换回窗口对得上；网页全屏、宽屏、关掉动画、连按也对
def launch():
    from PIL import Image, ImageChops
    frame = {'call': 'frameState', 'print': True}; got_ = lambda got: [g for g in got if isinstance(g, dict) and g.get('frame')]
    shot = lambda name: {'shot': f'{name}.png'}; pick = lambda name: Image.open(work / f'{name}.png').convert('RGBA')
    got, _ = play('launch', [size, open_(1), ready, pref('dmOn', False, 300), call('videoSeek', 5, 300), {'key': 0x20, 'wait': 400}, {'move': [600, 790], 'wait': 3500}, shot('before'), frame, call('launchPace', 7), call('askMode', 'full', 500), frame, shot('start'), {'wait': 700}, shot('middle'), {'wait': 3000}, frame, shot('whole'),
        call('askMode', 'normal', 600), shot('back'), {'wait': 1300}, frame, shot('last'), {'wait': 1500}, frame, shot('after'), call('launchPace', 1), call('askMode', 'web', 170), frame, {'wait': 700}, frame, call('askMode', 'normal', 900), frame, call('askMode', 'wide', 900), frame, call('askMode', 'normal', 900),
        # 动到一半又按：马上到位，不能卡在中间
        call('askMode', 'full', 250), call('askMode', 'normal', 900), frame, pref('fullscreenMotion', False), call('askMode', 'full', 60), frame, call('askMode', 'normal', 700), frame])
    before, start, whole, last, after, web, web2, normal, wide, hasty, plain, home = got_(got)
    assert start['flying'] and start['lift'] < .4 and not whole['flying'] and whole['stage'][:2] == [0, 0], (start, whole)
    assert start['box'][2] < whole['width'] * .75 and last['lift'] > .9 and last['box'][2] < before['stage'][2] * 1.2, ('画面没有跟着动', start, last)
    assert last['flying'] and not after['flying'] and after['stage'] == before['stage'] and after['width'] == before['width'], (last, after)
    assert web['flying'] and not web2['flying'] and web2['stage'][2] > before['stage'][2] and normal['stage'] == before['stage'] and wide['stage'] != before['stage'], (web, web2, normal, wide)
    assert not hasty['flying'] and hasty['stage'] == before['stage'] and hasty['width'] == before['width'], ('连按以后没有回到原处', hasty)
    assert not plain['flying'] and plain['stage'][:2] == [0, 0] and home['stage'] == before['stage'], (plain, home)
    a, b = pick('before'), pick('after'); same = lambda x, y: sum(ImageChops.difference(x.convert('RGB').resize((200, 130)), y.convert('RGB').resize((200, 130))).convert('L').histogram()[24:]) / 26000
    assert same(a, b) < .02, ('退出全屏以后样子变了', same(a, b))
    print('放大动画通过：全屏、网页全屏、宽屏、连按、关掉动画')


# 全屏动画：换完大小从原来的位置长过去，最后停在该在的地方；首页预加载：停一会儿就备好，点开不用再问；省内存最多留三个
def more():
    frame = {'call': 'frameState', 'print': True}; state = {'call': 'videoState', 'print': True}; got_ = lambda got: [g for g in got if isinstance(g, dict) and g.get('frame')]
    from PIL import Image, ImageDraw
    im = Image.new('RGB', (1600, 900)); d = ImageDraw.Draw(im); [d.rectangle([x * 200, y * 180, x * 200 + 199, y * 180 + 179], fill=((x * 40) % 255, (y * 60) % 255, 160)) for x in range(8) for y in range(5)]; im.save(work / 'paper.png'); seen.clear()
    got, _ = play('more', [size, pref('homePreload', True), {'move': [460, 355], 'wait': 1500}, frame, {'shot': 'ahead.png'}, call('markTime', wait=1), {'click': [460, 355], 'wait': 0}, call('videoState', until={'ready': True}, limit=150, wait=20), call('tookTime', print=True), state,
        frame, call('askMode', 'full', 300), frame, {'shot': 'grow.png'}, {'wait': 1200}, frame, call('askMode', 'normal', 160), frame, {'shot': 'shrink.png'}, {'wait': 1200}, frame,
        call('go', 'home'), pref('memorySaver', True), open_(1), ready, call('go', 'home'), open_(2), ready, call('go', 'home'), open_(3), ready, call('go', 'home'), open_(4), ready, call('filmState', print=True), call('go', 'home'), pref('homePreload', False),
        pref('experimentalFrost', True, 500), {'shot': 'frost0.png'}, call('setWallpaper', (work / 'paper.png').as_uri(), 1500), {'shot': 'frost.png'}, call('homeScroll', 500, 700), {'shot': 'frost2.png'}])
    ahead, before, going, there, back, home = got_(got); film = [g for g in got if isinstance(g, dict) and 'films' in g][0]; now = [g for g in got if isinstance(g, dict) and 'facts' in g][0]
    assert ahead['ahead'] == 'ready' and ahead['aheadOf'] == now['bvid'], (ahead['ahead'], ahead['aheadOf'], now['bvid'])
    assert fake.played.count(now['bvid']) == 1, ('点开以后又问了一遍', fake.played)
    assert going['flying'] and not there['flying'] and there['stage'][:2] == [0, 0] and there['stage'][2] > before['stage'][2], (before['stage'], going['stage'], there['stage'])
    assert back['flying'] and not home['flying'] and [round(v) for v in home['stage']] == [round(v) for v in before['stage']], (before['stage'], back['stage'], home['stage'])
    assert film['films'] == [bv(2), bv(3), bv(4)], film['films']
    print('全屏动画、首页预加载、省内存、磨砂通过')


# 语言：换了马上生效，别人写的标题不动，数字换单位，换回来和原来一样
def language():
    words = ['首页', '设置', '显示时间', '12.3万', '1.2亿播放', '这个标题里有首页两个字', '进出全屏时，视频从原来的位置放大和缩回。还在测试，有时会闪一下', '弹幕列表']; say = call('sayAll', words, print=True)
    got, _ = play('language', [{'size': [1440, 806], 'wait': 900}, say, pref('language', 'en', 900), say, {'shot': 'en-home.png'}, call('openSettings', 'play', 500), {'shot': 'en-settings.png'}, call('closeSettings'), open_(1), ready, {'move': [500, 500], 'wait': 400}, {'shot': 'en-video.png'},
        pref('language', 'ja', 700), say, {'shot': 'ja.png'}, pref('language', 'zh-TW', 600), say, {'shot': 'tw.png'}, pref('language', 'ru', 600), say, call('go', 'home', 500), {'shot': 'ru.png'}, pref('language', 'lolcat', 600), say, pref('language', 'zh-CN', 600), say, {'shot': 'back.png'}])
    plain, en, ja, tw, ru, cat, back = [g['said'] for g in got if isinstance(g, dict) and 'said' in g]
    assert plain == words == back and en[0] == 'Home' and en[1] == 'Settings' and en[3] == '123K' and en[5] == words[5] and en[6].startswith('The video grows') and en[7] == 'Danmaku list', en
    assert ja[0] != '首页' and ja[3] == '12.3万' and ja[6].startswith('The video grows') and tw[0] != '首页' and '彈幕' in tw[7] and ru[0] != '首页' and cat[0] != 'Home', (ja, tw, ru, cat)
    print('语言通过')


# 直播：送礼（先看清一共多少再送、数目大的再问一次、余额不够会说）、包裹、粉丝牌、表情、点赞、观众、小窗
def live():
    fake.plays[:] = [[('in', '1001')]] * 3; posts.clear(); look = {'call': 'giftState', 'print': True}
    # 点进输入框要长高、按 Esc 收回来；鼠标放在礼物上按「投喂1个」只送一个
    room = {'call': 'liveState', 'print': True}; room_ = [room, click('liveInput', 600), room, {'key': 0x01000000, 'wait': 600}, room, {'move': 'gift-30001', 'wait': 400}, {'shot': 'hover.png'}, click('giftFeed-30001', 700)]
    got, _ = play('live', [{'size': [1440, 860], 'wait': 700}, click('account', 3600), call('liveTo', {'room': '6'}, 2200), look, {'shot': 'live.png'}, click('gift-30002', 300), click('giftCount-10', 200), look, {'shot': 'card.png'}, click('giftSend', 700), look,
        click('giftMore', 300), {'shot': 'all.png'}, click('all-30004', 200), click('giftCount-520', 200), look, click('giftSend', 400), look, {'shot': 'sure.png'}, {'key': 0x01000000, 'wait': 300}, click('giftMore', 200), click('giftBag', 600), click('bag-30001', 200), look, click('giftSend', 700), look, {'shot': 'bag.png'}, click('giftBag', 200),
        click('liveBond', 500), click('liveMedal', 700), look, {'shot': 'medal.png'}, click('medal-1', 900), look, click('liveMedal', 200), click('liveEmote', 700), look, {'shot': 'emote.png'}, click('emote-3', 200), click('liveSend', 400), click('emotePack-1', 300), click('emote-3', 300), click('emote-2', 400), {'key': 0x01000000, 'wait': 500}, click('liveLike', 60), click('liveLike', 60), click('liveLike', 1400), look, *room_,
        click('liveCrowdTab', 700), look, {'shot': 'crowd.png'}, click('liveCrowdTab', 300), {'move': [400, 300], 'wait': 200}, click('livePip', 900), look, call('go', 'home', 900), look, open_(1), ready, look])
    r = [g for g in got if isinstance(g, dict) and g.get('live')]; idle, typing, calm = r
    assert not idle['typing'] and idle['foot'] == 60 and '15.7 万点赞' in idle['heat'] and '1.2万人看过' in idle['heat'], (idle['foot'], idle['heat'])
    assert typing['typing'] and typing['foot'] == 80 and not calm['typing'] and calm['foot'] == 60, ('输入框没有长高或者没收回来', typing['foot'], calm['foot'])
    s = [g for g in got if isinstance(g, dict) and g.get('giftbar')]; start, card, sent, big, asked, sack_, unsacked, medals, worn_, emotes, end, crowd, pip, away, gone = s
    assert start['gifts'] == 30 and start['gold'] == 50000 and start['bag'] == ['礼物13'], start
    assert card['picked'] == '礼物2' and card['count'] == 10 and card['cost'] == 25000 and sent['gold'] == 25000 and sent['picked'] == '', (card, sent)
    gold = [f for p, f in posts if p.endswith('sendGoldMultiUser')]; bag = [f for p, f in posts if p.endswith('sendBagMultiUser')]
    assert len(gold) == 2 and (gold[1]['gift_id'], gold[1]['gift_num']) == ('30001', '1') and (gold[0]['gift_id'], gold[0]['gift_num'], gold[0]['price'], gold[0]['ruid'], gold[0]['coin_type'], gold[0]['csrf_token']) == ('30002', '10', '2500', '70', 'gold', gold[0]['csrf']), gold
    assert big['cost'] == 520 * 62500 and '投喂' in asked['sheet'], (big, asked)
    assert sack_['picked'] == '礼物1' and sack_['cost'] == 0 and bag[0]['bag_id'] == '9001' and unsacked['bag'] == ['礼物12'], (sack_, unsacked, bag)
    assert medals['medals'][0] == '牌111' and worn_['medals'][1].endswith('*') and emotes['emotes'] == ['小表情20', '房间表情8'], (medals, worn_, emotes)
    said = [f for p, f in posts if p.endswith('/msg/send')]; assert said[0]['msg'] == '[小3]' and 'dm_type' not in said[0] and [f['msg'] for f in said[1:]] == ['official_22'] and said[1]['dm_type'] == '1', said
    liked = [f for p, f in posts if p.endswith('likeReportV3')]; assert len(liked) == 1 and liked[0]['click_time'] == '3' and end['total'] == 3, (liked, end['total'])
    assert crowd['crowd'][:2] == ['榜上第 1', '榜上第 2'] and pip['floating'] and away['floating'] and away['ready'] and away['route'] == 'home' and not gone['floating'] and gone['room'] == '', (crowd['crowd'][:2], pip, away, gone)
    print('直播送礼、包裹、粉丝牌、表情、点赞、观众、小窗通过')


parts = dict(live=live, language=language, more=more, watch=watch, style=style, window=window, up=up, launch=launch, rush=rush, steady=steady, player=player, show=show, mini=mini, code=code, cursor=cursor, menus=menus, about=about, greet=greet, knock=knock, teaser=teaser, week=week, nope=nope, hoverbar=hoverbar)
for name in sys.argv[2:] or parts: parts[name]()
assert not fake.trouble, sorted(set(fake.trouble))
