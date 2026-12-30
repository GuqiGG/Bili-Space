"""频道、分区、专栏、直播、精选几个页面的自动测试，用本机的假 B站。要有 ffmpeg。
用法：python tests/pages.py [exe] [channel、zone、opus、live、reel 或 deeds]。不写哪一段就每次三段一起跑。不出声。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'pages-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, bv, play, posts, trouble
if not part:
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(3) as pool: runs = list(pool.map(lambda k: subprocess.run([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT), ('channel', 'live', 'reel', 'zone', 'opus', 'deeds')))
    print('\n'.join(r.stdout.decode('utf-8', 'replace').strip() for r in runs)); sys.exit(any(r.returncode for r in runs))
fake.films(); fake.spacing = True; fake.plays = [[('in', '1001')]] * 9

size, login = {'size': [1178, 806], 'wait': 1000}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 500}]
click = lambda name, wait=600: {'click': name, 'wait': wait}
key = lambda code, wait=300: {'key': code, 'wait': wait}
move = lambda x, y, wait=250: {'move': [x, y], 'wait': wait}
call = lambda name, arg=None, wait=700: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg})}
pref = lambda k, v: call('setPref', [k, v], 200)
state = lambda name: {'call': name + 'State', 'print': True}
page, video, back = {'call': 'report', 'print': True}, {'call': 'videoState', 'print': True}, click('goBack', 900)
DOWN, UP, SPACE, ESC = 0x01000015, 0x01000013, 0x20, 0x01000000
run = lambda name, steps: play(name, [size] + steps)[0]
sent = lambda path: [f for p, f in posts if path in p]

# ---- 频道：顶栏分区进来、各块内容、猜你喜欢往下加、追番、时间表、索引筛选和翻页、出错
if part == 'channel':
    look, go = state('channel'), lambda wait=1500, **k: call('channelTo', k, wait)
    top, low, after, chased, week, index, sift, sorted_, paged, returned, movie, bad = run('channel', login + [call('categoryTo', '番剧', 1800), look, call('channelScroll', 99999, 900), call('channelScroll', 99999, 900), look,
        call('channelScroll', 0, 500), click('rail0Next', 700), click('rail0-5', 2500), video, back, click('bannerFollow', 700), look, click('pill-新番时间表', 900), look, click('part-index', 1200), look, click('sift-style_id-原创', 800), look,
        click('order-4', 800), look, call('channelScroll', 99999, 500), click('page-3', 900), look, back, look, go(name='movie'), look, go(name='variety'), look])
    assert top['route'] == 'channel' and top['banner'] == 7 and [b['title'] for b in top['blocks']] == ['正在热播', '热门排行榜', '新热推荐'], top
    assert top['pills'][:3] == ['全部番剧', '最多追番', '最新更新'] and '热血' in top['blocks'][1]['tabs'] and len(top['days']) == 13, top
    assert low['feed'] > top['feed'], ('往下滚要接着加', top['feed'], low['feed'])
    assert after['cinema'] if 'cinema' in after else after['title'], after
    assert chased['route'] == 'channel' and sent('/pgc/web/follow/')[-1]['season_id'] in chased['follows'], (chased['follows'], sent('/pgc/web/follow/'))
    assert week['what'] == dict(name='anime', part='week') and index['what']['part'] == 'index', (week['what'], index['what'])
    assert sift['what'].get('style_id') == '10010' and sorted_['what'].get('order') == '4' and paged['what'].get('page') == 3 and 'page' not in returned['what'], (sift['what'], sorted_['what'], paged['what'], returned['what'])
    want = [q for q in asked if 'index' in q]; assert want[-2]['page'] == '3' and want[-2]['style_id'] == '10010' and want[-2]['order'] == '4' and want[-2]['area'] == '-1', want[-2:]
    assert [b['kind'] for b in movie['blocks']] == ['rank', 'land', 'wide', 'tall'] and movie['done'], movie['blocks']
    assert bad['wrong'] and bad['ready'], bad
    print('频道通过：六个频道、时间表、索引、追番')

# ---- 分区：顶栏分区进来、换分区、排行榜、往下加、稍后再看、后退回到原来的地方
if part == 'zone':
    look = state('zone')
    top, low, watched, returned, rank, bad, tagged = run('zone', login + [call('categoryTo', '游戏', 1500), look, call('zoneScroll', 1200, 900), look, click('film-18', 2000), video, back, look, call('zoneScroll', 0, 400), click('zone-rank', 1300), look, click('zone-1007', 1000), look,
        call('watch', dict(bvid=bv(1), aid=10001, cid=20001, title='x'), 2500), call('videoScroll', -200, 400), click('videoTag-0', 1500), page])
    assert top['title'] == '游戏' and top['films'] >= 15 and top['banner'] == 2, top
    assert low['films'] > top['films'] and returned['route'] == 'zone' and abs(returned['y'] - low['y']) < 5 and returned['films'] >= low['films'], ('后退要回到原来的地方', low['y'], returned['y'])
    assert watched['bvid'].startswith('BV1'), watched['bvid']
    assert rank['title'] == '排行榜' and rank['films'] == 100 and rank['done'] and bad['wrong'], (rank['films'], bad['wrong'])
    assert tagged['route'] == 'search', ('点视频的标签要去搜索', tagged['route'])
    print('分区通过：换分区、排行榜、往下加、后退、视频标签')

# ---- 专栏：各种段落、老编号、赞收藏投币关注、目录、评论、图文、删掉的
if part == 'opus':
    look, go, link = state('opus'), lambda wait=1500, **k: call('opusTo', k, wait), lambda u, wait=1500: call('outsideTo', u, wait)
    top, did, talk, draw, gone = run('opus', login + [link('https://www.bilibili.com/read/cv53918931?from=search'), look, click('opus-like'), click('opus-favorite'), click('opusBond'), click('opus-coin', 900), click('coinGive', 900), look,
        click('opus-comment', 1200), look, link('//www.bilibili.com/opus/2000000000000000001'), look, go(cv='404'), look])
    assert top['route'] == 'opus' and top['cv'] == '53918931' and top['author'] == '写专栏的人' and top['paras'] == [1, 8, 1, 2, 1, 3, 4, 5, 8, 6, 7, 2, 1, 2, 1], top
    assert top['heads'] == ['第一章', '第二节'] and top['pictures'] == 7 and top['high'] > 5000, (top['heads'], top['pictures'], top['high'])
    assert did['mine']['like'] and did['mine']['favorite'] and did['friend'] and did['count']['like'] == 2913, did
    assert sent('/x/article/favorites/add')[-1]['id'] == '53918931' and sent('/x/relation/modify')[-1]['fid'] == '77', posts[-6:]
    assert did['mine']['coin'] and sent('/x/web-interface/coin/add')[-1]['avtype'] == '2', (did['mine'], sent('/x/web-interface/coin/add'))
    assert talk['y'] > 3000, talk['y']
    assert draw['id'] == '2000000000000000001' and not draw['cv'] and draw['pictures'] == 3 and gone['wrong'], (draw, gone['wrong'])
    print('专栏通过：十五种段落、赞收藏投币关注、评论、图文')

# ---- 直播：首页分区、进房间、弹幕、发弹幕、清晰度、线路、网页全屏、没开播、离开就停
if part == 'live':
    look, go = state('live'), lambda wait=1500, **k: call('liveTo', k, wait)
    home, area, kind, room, spoke, sharp, web, normal, off, gone, follow, left = run('live', login + [call('categoryTo', '直播', 1500), look, click('liveArea-2', 1100), look, click('liveKind-11', 900), look, call('outsideTo', 'https://live.bilibili.com/6?x=1', 4200), look,
        click('liveInput', 200), {'type': '我说一句', 'wait': 200}, click('liveSend', 700), click('liveBond', 500), look, {'shot': 'emotes.png'}, move(400, 300), {'move': 'liveQuality', 'wait': 400}, click('qn-250', 2500), look, call('liveAsk', 'web', 900), look, key(ESC, 700), look,
        go(room=7), look, go(room=404), look, go(area=-1), look, go(1800, room=6), call('go', 'home', 900), look])
    assert home['areas'] == 4 and home['cards'] >= 30 and area['area'] == 2 and kind['what'] == dict(area=2, kind=11), (home['areas'], home['cards'], kind['what'])
    assert [q for q in asked if 'live' in q][-1]['area_id'] in ('11', '0'), asked[-3:]
    assert room['room'] == '6' and room['living'] and room['ready'] and room['host'] == '主播甲' and room['crowd'] == 4321 and room['watched'] == '1.2万人看过', room
    said = room['chat']; assert 'say|老观众|之前发的' in said and any('第 5 条直播弹幕' in c for c in said) and 'gift|送礼的|投喂 小花花 x5' in said and 'super|有钱人|醒目留言的内容 <b>' in said and 'enter|刚进来的|进入直播间' in said, said[:8]
    # 弹幕里的小表情：不用先打开表情面板就认得，图只下一次
    assert spoke['words'] == 1 and fake.seen.count('/pic/cover-dog.png') >= 1, (spoke['words'], [s for s in fake.seen if 'dog' in s])
    assert room['showing'] > 5, ('弹幕要飘在画面上', room['showing'])
    assert sent('/msg/send')[-1]['msg'] == '我说一句' and spoke['friend'], sent('/msg/send')
    assert sharp['quality'] == 250 and sharp['ready'] and web['mode'] == 'web' and web['ready'] and normal['mode'] == 'normal', (sharp['quality'], web['mode'], normal['mode'])
    assert not off['living'] and not off['ready'] and gone['wrong'] and follow['cards'] == 3, (off['living'], gone['wrong'], follow['cards'])
    assert left['route'] == 'home' and not left['ready'] and not left['room'], ('离开直播间要停', left)
    hello = [a for a in asked if 'chat' in a]; assert hello and hello[0]['roomid'] == 60006 and hello[0]['uid'] == 1001, hello
    print('直播通过：分区、弹幕、发弹幕、清晰度、全屏、没开播、离开就停')

# ---- 精选：滑动、提前准备、接着上次、赞、简介、评论、清屏、顶栏收起、播完下一个、离开就停、省流
if part == 'reel':
    look = state('reel')
    first, second, again, did, talk, shut, clean, header, wheeled, ended, left, returned, saver = run('reel', login + [call('go', 'swipe', 5000), look, key(DOWN, 2000), look, key(UP, 1500), look, move(500, 300), click('reel-like'), click('reelFollow'), click('reelMore', 600), look,
        click('reel-talk', 1800), look, key(ESC, 700), look, move(500, 300), click('reel-clean', 600), look, click('reel-clean', 300), move(500, 2, 700), look, move(500, 400, 900), {'wheel': -120, 'wait': 1500}, look,
        {'click': [1150, 800], 'wait': 3500}, look, call('go', 'home', 600), look, call('go', 'swipe', 900), look, pref('swipeDataSaver', True), key(DOWN, 1800), look])
    assert first['ready'] and not first['paused'] and first['tucked'] and first['headerY'] < 0 and first['waiting'] and first['waitReady'] and first['waitPaused'], first
    assert second['at'] == 1 and second['bvid'] == first['waiting'] and second['position'] > .5, (second, first['waiting'])
    assert again['at'] == 0 and again['position'] > first['position'], ('滑回来要接着看', first['position'], again['position'])
    assert did['mine']['like'] and did['mine']['follow'] and did['wide'] and did['desc'], did
    assert talk['talking'] and not shut['talking'] and clean['clean'], (talk['talking'], clean['clean'])
    assert not header['tucked'] and header['headerY'] == 0 and wheeled['tucked'] and wheeled['at'] == 1, ('顶栏', header['headerY'], wheeled['headerY'], wheeled['at'])
    assert ended['at'] >= 2 or ended['position'] > 38, ('播完要到下一个', ended['at'], ended['position'])
    assert left['route'] == 'home' and left['paused'] and not returned['paused'] and returned['at'] == left['at'], (left['paused'], returned['paused'])
    assert not saver['waiting'], ('省流时不提前准备', saver['waiting'])
    print('精选通过：滑动、提前准备、接着看、评论、清屏、顶栏、播完下一个、省流')
assert not trouble, sorted(set(trouble))

# ---- 精选里的动作：屏蔽名单、数字跟着变、投币三连、按住快进、全屏、最小化就停、回车写弹幕
if part == 'deeds':
    look, RIGHT, ENTER = state('reel'), 0x01000014, 0x01000004
    base, liked, unliked, triple, fast, slow, typing, full, normal, away, back_, filtered = run('deeds', login + [call('go', 'swipe', 4500), look, move(500, 300), click('reel-like', 500), look, {'shot': 'like.png'}, click('reel-like', 500), look,
        {'press': 'reel-like', 'wait': 1750}, {'shot': 'triple.png'}, {'release': 'reel-like', 'wait': 900}, look, call('reelFocus', wait=200), {'down': RIGHT, 'wait': 60}, *[{'again': RIGHT, 'wait': 40}] * 5, {'wait': 300}, look, {'up': RIGHT, 'wait': 300}, look,
        key(ENTER, 400), {'type': '写一条', 'wait': 200}, look, key(ENTER, 500), call('reelFocus', wait=200), key(ord('F'), 1200), look, key(ord('F'), 1200), look, call('minimizeNow', True, 900), look, call('minimizeNow', False, 1200), look,
        pref('feedBlockUps', [f'UP 主 {n}' for n in range(0, 40, 2)]), pref('feedBlockWords', ['第5个']), call('reelReload', wait=3500), call('reelList', wait=100) | {'print': True}])
    n = base['stat']['like']; assert liked['stat']['like'] == n + 1 and liked['mine']['like'] and unliked['stat']['like'] == n and not unliked['mine']['like'], (base['stat'], liked['stat'], unliked['stat'])
    assert triple['mine'] == dict(triple['mine'], like=True, coin=2, favorite=True) and triple['stat']['like'] == n + 1 and triple['stat']['coin'] == base['stat']['coin'] + 2 and triple['stat']['favorite'] == base['stat']['favorite'] + 1, triple
    assert fast['speed'] == 2 and slow['speed'] == 1, (fast['speed'], slow['speed'])
    assert typing['typing'] == '写一条' and [f['msg'] for f in sent('/x/v2/dm/post')] == ['写一条'], (typing, sent('/x/v2/dm/post'))
    assert full['full'] and not normal['full'] and away['paused'] and not back_['paused'], (full['full'], normal['full'], away['paused'], back_['paused'])
    assert filtered and not any(c['name'] in {f'UP 主 {n}' for n in range(0, 40, 2)} or '第5个' in c['title'] for c in filtered), filtered
    print('精选动作通过：点赞数字、三连、按住快进、回车发弹幕、全屏、最小化就停、屏蔽名单')
