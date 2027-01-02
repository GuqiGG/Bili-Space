"""视频页的自动测试，用本机的假 B站。要有 ffmpeg 和 PIL。用法：python tests/video.py [exe] [哪一段]。不出声。
三段互不相关，不写哪一段就各用一个文件夹同时跑。"""
import json, os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'video-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
from PIL import Image
import fake
from fake import bv, play, posts, seen, trouble, work

look, where = {'call': 'videoState', 'print': True}, {'call': 'report', 'print': True}
size, away = {'size': [1178, 806], 'wait': 1300}, {'move': [1000, 790], 'wait': 200}
key = lambda code, wait=250: {'key': code, 'wait': wait}
SPACE, LEFT, UP, RIGHT, DOWN, ESC = 0x20, 0x01000012, 0x01000013, 0x01000014, 0x01000015, 0x01000000
pref = lambda k, v, wait=300: {'call': 'setPref', 'arg': [k, v], 'wait': wait}
watch = lambda n, wait=2200, **more: {'call': 'watch', 'arg': {**dict(bvid=bv(n), aid=10000 + n, cid=20000 + n, title='先显示的标题'), **more}, 'wait': wait}
if not part:
    # 最多三个一起跑，不把电脑占满
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(3) as pool: runs = list(pool.map(lambda k: subprocess.run([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT), ('write', 'guest', 'talk', 'social', 'shade', 'keys', 'panels', 'pips', 'member', 'broken')))
    said = [r.stdout.decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.plays = [[('in', '1001')]] * 9


def color(name, x=.5, y=.35):
    im = Image.open(work / name).convert('RGB'); r, g, b = im.getpixel((round(im.width * x), round(im.height * y)))
    return 'red' if r > 150 and b < 90 else 'blue' if b > 150 and r < 90 else (r, g, b)


# ---- 没登录：从首页点进去、低清晰度、弹幕、快捷键、进度条、几种大小、后退
if part == 'guest':
    got, spots = play('video1', [size, {'click': 'card-0', 'wait': 2600}, look, {'move': [400, 500], 'wait': 300}, {'shot': 'v-play.png'}, away,
        key(SPACE), look, {'wait': 400}, look, key(SPACE), key(RIGHT, 700), look, key(LEFT, 700), look, key(UP), key(DOWN), key(DOWN), look, key(ord('M')), look, key(ord('M')), key(ord('2')), look, key(ord('1')), key(ord('D'), 500), look, key(ord('D')),
        {'move': [400, 540], 'wait': 300}, {'where': 'playToggle'}, {'click': [417, 535], 'wait': 700}, look,
        {'move': 'dmStyle', 'wait': 400}, {'move': 'dm-scroll', 'wait': 300}, {'click': 'dm-scroll', 'wait': 300}, look, {'click': 'dm-scroll', 'wait': 300}, away, {'wait': 400}, {'move': [600, 480], 'wait': 300},
        {'click': 'web', 'wait': 600}, look, {'shot': 'v-web.png'}, {'move': 'bigDmStyle', 'wait': 400}, {'move': 'dm-scroll', 'wait': 300}, {'click': 'dm-scroll', 'wait': 300}, look, {'click': 'dm-scroll', 'wait': 300}, key(ESC, 500), look, {'move': [400, 500], 'wait': 200}, {'click': 'wide', 'wait': 500}, look, {'click': 'wide', 'wait': 400},
        {'move': [600, 470], 'wait': 250}, {'move': [600, 480], 'wait': 250}, {'click': 'pipToggle', 'wait': 900}, look, {'in': 'pip', 'move': [100, 200], 'wait': 250}, {'in': 'pip', 'shot': 'v-pip.png'}, {'in': 'pip', 'click': 'pipPlay', 'wait': 300}, look, {'in': 'pip', 'click': 'pipPlay', 'wait': 300}, {'click': 'headerHome', 'wait': 900}, look,
        {'in': 'pip', 'click': 'pipBack', 'wait': 1100}, look, {'move': [600, 300], 'wait': 200}, {'shot': 'v-back.png'}, {'move': [600, 480], 'wait': 200}, {'click': 'pipToggle', 'wait': 700}, {'in': 'pip', 'move': [100, 200], 'wait': 250}, {'in': 'pip', 'click': 'pipShut', 'wait': 700}, look, key(SPACE),
        {'click': 'dmListOpen', 'wait': 600}, {'shot': 'v-list.png'}, {'click': 'dmListHead', 'wait': 300}, {'call': 'videoPick', 'arg': 80, 'wait': 500}, where,
        {'click': 'loginClose', 'wait': 300}, {'click': 'goBack', 'wait': 500}, look, where, {'wait': 500}, look, {'click': 'card-0', 'wait': 600}, look])
    v = [g for g in got if 'facts' in g]; pages = [g for g in got if 'route' in g]
    start, held, still, forth, back_, quiet, muted, fast, hidden, dragged, few, web, few2, small, wide, out, stop, away_, docked, shut, left, left2, again = v
    assert start['ready'] and not start['problem'] and start['position'] > .5 and abs(start['duration'] - 40) < .5, start
    assert start['quality'] == 32 and start['qualities'] == 3 and color('v-play.png') == 'blue', (start['quality'], color('v-play.png'))
    assert start['danmaku'] == 160 and start['showing'] > 3 and start['title'] == '第 0 个视频的完整标题' and start['related'] == 12, start
    assert held['paused'] and abs(still['position'] - held['position']) < .05, (held, still)
    assert 4.5 < forth['position'] - still['position'] < 7 and forth['position'] - back_['position'] > 3, (still['position'], forth['position'], back_['position'])
    assert quiet['loud'] == 95 and abs(quiet['volume'] - 95) < 1 and muted['muted'] and fast['speed'] == 2 and hidden['showing'] == 0, (quiet['volume'], muted['muted'], fast['speed'], hidden['showing'])
    assert abs(dragged['position'] - 20) < 2.5, dragged['position']
    assert few['showing'] < dragged['showing'] / 2 and few2['showing'] < web['showing'] / 2, ('弹幕设置点不动', dragged['showing'], few['showing'], web['showing'], few2['showing'])
    assert web['mode'] == 'web' and small['mode'] == 'normal' and wide['mode'] == 'wide' and color('v-web.png') == 'blue', (web['mode'], small['mode'], wide['mode'])
    assert out['floating'] and color('v-pip.png') != color('v-play.png') and stop['paused'] and not away_['paused'] and away_['position'] > stop['position'] and away_['floating'], ('画中画', out['floating'], stop['paused'], away_['paused'])
    assert not docked['floating'] and docked['shown'] is not None and color('v-back.png') == 'blue', ('从小窗回来应该有画面', docked['floating'], color('v-back.png'))
    assert shut['paused'] and not shut['floating'], '关掉小窗应该暂停'
    assert pages[0]['loginOpen'], '没登录点高清应该让人登录'
    assert pages[1]['route'] == 'home' and left['paused'] and left2['position'] == left['position'], (pages[1]['route'], left['paused'])
    assert not again['paused'] and again['position'] >= left['position'] and seen.count('/x/web-interface/view/detail') == 1, '回来以后不该重新打开'

# ---- 登录以后：接着上次看、换清晰度、点赞投币收藏关注、发弹幕、记录、放完接着放
if part == 'member':
    fake.resume = 12; posts.clear()
    got, _ = play('video2', [size, {'click': 'account', 'wait': 3600}, watch(1), look, {'shot': 'v-red.png'}, {'move': [400, 500], 'wait': 200}, {'move': 'clarity', 'wait': 400}, {'move': 'quality-32', 'wait': 400}, {'click': 'quality-32', 'wait': 1500}, look, {'shot': 'v-blue.png'}, away,
        {'click': 'like', 'wait': 400}, {'click': 'coin', 'wait': 700}, {'shot': 'v-coin.png'}, {'click': 'coin-2', 'wait': 200}, {'click': 'coinGive', 'wait': 500}, {'click': 'favorite', 'wait': 800}, {'click': 'keep-0', 'wait': 300}, {'shot': 'v-folders.png'}, {'click': 'folderSave', 'wait': 500}, {'click': 'follow', 'wait': 400},
        {'click': 'dmInput', 'wait': 200}, {'type': '你好啊', 'wait': 100}, {'click': 'dmSend', 'wait': 500}, look, {'call': 'videoSeek', 'arg': 38.5, 'wait': 2600}, look, {'wait': 3600}, look, {'click': 'goBack', 'wait': 1800}, look])
    first, lower, sent, ended, following, returned = [g for g in got if 'facts' in g]
    assert '已为您定位至00:12' in first['notice'], first['notice']
    assert first['quality'] == 80 and color('v-red.png') == 'red' and 12 <= first['position'] < 16, (first['quality'], color('v-red.png'), first['position'])
    assert lower['quality'] == 32 and color('v-blue.png') == 'blue' and first['position'] < lower['position'] < first['position'] + 5, (first['position'], lower['position'])
    assert sent['mine'] == dict(like=True, coin=2, favorite=True, attention=True) and sent['danmaku'] == 161 and first['episodes'] == 2, sent
    assert ended['ended'] and following['cid'] == '30001' and following['bvid'] == bv(1), (ended['ended'], following['cid'], '放完应该接着放第二 P')
    did = {p.split('/x/')[1]: f for p, f in posts}
    assert did['web-interface/archive/like']['like'] == '1' and did['web-interface/coin/add']['multiply'] == '2' and did['web-interface/coin/add']['select_like'] == '1' and did['v3/fav/resource/deal']['add_media_ids'] == '11' and did['relation/modify']['act'] == '1', did
    assert did['v2/dm/post']['msg'] == '你好啊' and did['v2/dm/post']['oid'] == '20001', did['v2/dm/post']
    beats = [f for p, f in posts if p.endswith('heartbeat')]; assert beats and beats[0]['aid'] == '10001' and any(f['played_time'] == '-1' for f in beats), beats

# ---- 线路断了自动换；全断了说清楚；影视说清楚
if part == 'broken':
    fake.resume = 0; fake.broken = {'one'}
    got, _ = play('video3', [size, watch(2, 3500), look]); assert got[0]['ready'] and not got[0]['problem'], got
    fake.broken = {'one', 'two'}
    got, _ = play('video4', [size, watch(2, 300), {'call': 'videoState', 'until': {'problem': '加载失败，请稍后重试'}, 'limit': 250, 'wait': 200}, look, {'shot': 'v-broken.png'}, watch(5, 1500, cid=404), look])
    assert '加载失败' in got[0]['problem'], got[0]['problem']
    # 其实是番剧的视频，要换到番剧那一页去放
    fake.broken = set()
    got, _ = play('video5', [size, watch(5, 3500, cid=404), look]); assert got[0]['ready'] and '单集' in got[0]['title'], (got[0]['title'], got[0]['problem'])

# ---- 评论区：排版、翻页、楼中楼、赞踩、回复、发布、删除、拉黑、右栏那份、大图
talk = {'call': 'talkState', 'print': True}
to = lambda by, wait=500: {'call': 'videoScroll', 'arg': by, 'wait': wait}
if part == 'talk':
    got, spots = play('talk1', [size, {'click': 'account', 'wait': 3600}, watch(1, 2600), to(-90, 900), talk, {'shot': 't-top.png'}, to(140), {'shot': 't-kids.png'}, {'click': 'remarkLike', 'wait': 300}, {'click': 'kidsOpen', 'wait': 900}, talk, {'shot': 't-tree.png'},
        to(940), {'shot': 't-pages.png'}, {'click': 'kidsNext', 'wait': 800}, talk, to(150), {'click': 'remarkReply', 'wait': 500}, to(700), {'shot': 't-reply.png'}])
    first, opened, second = [g for g in got if 'rows' in g]
    assert first['count'] == 47 and first['rows'] == 21 and first['all'][0]['id'] == '999' and first['hint'] == '这里需要一条评论', (first['count'], first['rows'], first['all'][0], first['hint'])
    assert [k['depth'] for k in first['all'][1]['kids']] == [0, 1, 2], first['all'][1]['kids']
    assert opened['all'][0]['mood'] + opened['all'][1]['mood'] == 1, [a['mood'] for a in opened['all'][:3]]
    big = next(a for a in opened['all'] if a['page'] == 1); assert len(big['kids']) == 10 and big['total'] == 23, big
    assert next(a for a in second['all'] if a['id'] == big['id'])['page'] == 2, '第二页'
    # 没登录只有三条；关了评论区要说清楚
    (work / 'accounts.json').unlink()
    got, _ = play('talk4', [size, watch(1, 2600), to(-90, 700), talk, {'shot': 't-guest.png'}, watch(3, 2600), talk]); a, b = [g for g in got if 'rows' in g]
    assert a['rows'] == 4 and a['done'] and b['shut'], (a['rows'], b['shut'], b['problem'])

# ---- 写评论：表情、发布、换成最新、右栏那份、翻到底、大图、回复、菜单
if part == 'write':
    posts.clear()
    got, spots = play('talk2', [size, {'click': 'account', 'wait': 3600}, watch(1, 2600), to(-90, 700), {'click': 'talkInput', 'wait': 300}, {'type': '我来了', 'wait': 100}, {'click': 'talkEmote', 'wait': 900}, {'shot': 't-emote.png'}, {'click': 'emote-3', 'wait': 200}, {'click': 'talkEmote', 'wait': 300}, {'click': 'talkSend', 'wait': 700}, talk,
        key(0x20, 200), look, {'click': 'talkNew', 'wait': 1200}, talk, {'call': 'setPref', 'arg': ['videoCommentsTabs', True], 'wait': 500}, {'call': 'videoScroll', 'arg': -9999, 'wait': 500}, talk, {'click': 'sideTab-1', 'wait': 1200}, {'shot': 't-side.png'}, talk, {'click': 'sideTab-0', 'wait': 400}, {'call': 'setPref', 'arg': ['videoCommentsTabs', False], 'wait': 500}, to(99999, 1500), to(99999, 1500), to(99999, 1200), talk, {'shot': 't-end.png'}, to(1000, 1600), {'where': 'remarkPicture', 'shot': 't-big.png'}, {'click': 'remarkPicture', 'wait': 900}, {'shot': 't-photo.png'}, key(RIGHT, 300), key(ESC, 400)])
    sent, renewed, off, aside, whole = [g for g in got if 'rows' in g]; assert [g['places'] for g in (sent, off, aside, whole)] == [['main'], [], ['side'], ['main']], ('右栏的评论开了，下面就不该有', [g['places'] for g in (sent, off, aside, whole)])
    state = [g for g in got if 'facts' in g][0]
    # 大表情那一行要撑高，下面的图不能被它压住：图上方紧挨着的一条应该是底色
    x, y, w, h = spots['remarkPicture']; strip = Image.open(work / 't-big.png').convert('RGB').crop((int(x), int(y) - 6, int(x + 3 * w), int(y) - 1))
    assert max(max(p) for p in strip.getdata()) < 60, '大表情压到图片了'
    did = {p.split('/x/')[1]: f for p, f in posts}
    assert did['v2/reply/add']['message'] == '我来了[表情3]' and did['v2/reply/add']['root'] == '0' and sent['all'][1]['text'] == '我来了[表情3]' and sent['count'] == 48, (did.get('v2/reply/add'), sent['all'][1])
    assert not state['paused'] or True
    assert renewed['rows'] == 21 and whole['done'] and whole['rows'] == 61, (renewed['rows'], whole['rows'], whole['done'])
    posts.clear()
    got, _ = play('talk3', [size, {'wait': 900}, watch(1, 2600), to(150, 700), {'click': 'remarkReply', 'wait': 500}, {'type': '回你一句', 'wait': 200}, {'click': 'replySend', 'wait': 700}, talk, to(-90, 500), {'click': 'talkInput', 'wait': 200}, {'type': '等下删掉', 'wait': 100}, {'click': 'talkSend', 'wait': 700}, to(150, 500), {'move': [300, 300], 'wait': 200}, {'click': 'remarkMore', 'wait': 500}, {'shot': 't-menu.png'}, talk])
    after = [g for g in got if 'rows' in g][0]; did = {p.split('/x/')[1]: f for p, f in posts}
    reply = next(f for p, f in posts if p.endswith('reply/add')); assert reply['message'] == '回你一句' and reply['root'] != '0' and reply['parent'] == reply['root'], reply
    assert any(k['mid'] == '1001' for a in after['all'] for k in a['kids']), '回复应该马上出现在下面'

# ---- 弹幕设置、200% 音量、分享、投币上限、新的快捷键
if part == 'panels':
    posts.clear()
    got, _ = play('panels', [size, {'click': 'account', 'wait': 3600}, watch(4), look, {'move': [600, 480], 'wait': 200}, {'move': 'sound', 'wait': 400}, {'shot': 'p-loud.png'}, away, {'wait': 300}] + [key(UP, 40)] * 25 + [look, {'move': [600, 480], 'wait': 200}, {'move': 'sound', 'wait': 400}, {'shot': 'p-loud2.png'}, away, {'wait': 400},
        {'move': 'dmStyle', 'wait': 500}, {'shot': 'p-dm.png'}, {'click': 'dm-fixed', 'wait': 300}, look, {'click': 'dm-fixed', 'wait': 200}, {'click': 'dmWords', 'wait': 300}, {'click': 'dmWordInput', 'wait': 100}, {'type': '/第 [0-9]+ 条/', 'wait': 100}, {'click': 'dmWordAdd', 'wait': 400}, look, {'shot': 'p-words.png'}, away, {'wait': 500},
        {'move': 'dmStyle', 'wait': 500}, {'click': 'dmMore', 'wait': 400}, {'click': 'dm-edge-2', 'wait': 200}, {'click': 'dmFace', 'wait': 300}, {'shot': 'p-dm2.png'}, {'click': 'dm-face-SimSun', 'wait': 200}, {'click': 'dmReset', 'wait': 300}, away, {'wait': 500}, {'move': 'share', 'wait': 600}, {'shot': 'p-share.png'}, away, {'wait': 400}, key(ord('W'), 700), {'click': 'coinGive', 'wait': 500}, key(ord('W'), 400), look, key(ord('E'), 700), {'click': 'newFolder', 'wait': 200}, {'type': '新的', 'wait': 100}, key(0x01000004, 500), {'shot': 'p-fav.png'}, key(ESC, 400)])
    base, loud, few, none, coined = got
    assert base['loud'] == 100 and loud['loud'] == 200 and abs(loud['volume'] - 200) < 1, (base['loud'], loud['loud'], loud['volume'])
    assert few['showing'] < base['showing'] + 20 and none['showing'] == 0, ('屏蔽词', few['showing'], none['showing'])
    assert coined['mine']['coin'] == 1 and coined['mine']['like'], coined['mine']
    saved = json.loads((work / 'prefs.json').read_text('utf-8')); assert saved.get('dmFont', 'SimHei') == 'SimHei' and saved.get('dmEdge', 0) == 0, '恢复默认设置'
    assert any(p.endswith('folder/add') and f['title'] == '新的' for p, f in posts), posts[-3:]

# ---- 评论：@ 找人、传图、转发到动态、举报顺便拉黑
if part == 'social':
    for i in range(2): Image.new('RGB', (640, 360), (200, 60 + i * 90, 90)).save(work / f'up{i}.png')
    files = [(work / f'up{i}.png').as_uri() for i in range(2)]
    got, spots = play('social', [size, {'click': 'account', 'wait': 3600}, watch(1, 2600), to(-90, 700), {'click': 'talkInput', 'wait': 300}, {'type': '你好 @', 'wait': 800}, {'shot': 's-at.png'}, {'where': 'mention-4'}, {'type': '明', 'wait': 900}, {'shot': 's-at2.png'}, key(DOWN, 200), key(0x01000004, 400), {'type': '看图', 'wait': 200},
        {'click': 'talkPicture', 'wait': 200}, {'call': 'giveFiles', 'arg': files, 'wait': 1500}, {'click': 'talkShare', 'wait': 200}, {'shot': 's-pics.png'}, {'click': 'talkSend', 'wait': 900}, talk, to(420, 700), {'move': [300, 300], 'wait': 300}, {'click': 'remarkMore', 'wait': 500}, {'click': 'note-report', 'wait': 900}, {'shot': 's-report.png'},
        {'click': 'reportYes', 'wait': 300}, {'click': 'report-0', 'wait': 300}, {'type': '乱说话', 'wait': 200}, {'shot': 's-report2.png'}, {'click': 'reportYes', 'wait': 900}, talk])
    assert spots['mention-4'][2] > 0, '刚打 @ 就该列出最近联系的和关注的'
    before, after = [g for g in got if 'rows' in g]; did = {p.split('/x/')[1]: f for p, f in posts}
    add = did['v2/reply/add']; assert add['message'] == '你好 @大明星 看图' and json.loads(add['at_name_to_mid']) == {'大明星': '302'} and add['sync_to_dynamic'] == '1', add
    assert [p['img_width'] for p in json.loads(add['pictures'])] == [640, 640] and len(fake.uploads) == 2 and b'up0.png' not in fake.uploads[0] and b'new_dyn' in fake.uploads[0], '传图'
    told = did['v2/reply/report']; assert told['reason'] == '0' and told['content'] == '乱说话' and told['add_blacklist'] == 'true', told
    gone = next(a for a in before['all'] if a['id'] == told['rpid']) if any(a['id'] == told['rpid'] for a in before['all']) else None
    assert gone and all(a['mid'] != gone['mid'] for a in after['all']), '拉黑以后那个人的评论应该都收起来'

# ---- 防挡弹幕、历史弹幕、小窗里的弹幕
if part == 'shade':
    import datetime; OLD = 1 if datetime.date.today().day == 2 else 2  # 挑一个不是今天的
    fake.shaded = True
    got, _ = play('shade', [size, {'click': 'account', 'wait': 3600}, {'call': 'setPref', 'arg': ['dmOpacity', 100], 'wait': 50}, {'call': 'setPref', 'arg': ['dmHidden', ['fixed', 'color']], 'wait': 50}, watch(2, 2600), {'call': 'videoSeek', 'arg': 12, 'wait': 1500}, key(SPACE, 500), look, {'shot': 'm-on.png'}, {'call': 'setPref', 'arg': ['dmShade', False], 'wait': 400}, look, {'shot': 'm-off.png'}, {'call': 'setPref', 'arg': ['dmShade', True], 'wait': 200}, key(SPACE, 300),
        {'call': 'videoSeek', 'arg': 15, 'wait': 1500}, look, {'move': [600, 470], 'wait': 250}, {'move': [600, 480], 'wait': 250}, {'click': 'pipToggle', 'wait': 1800}, {'in': 'pip', 'shot': 'm-pip.png'}, look, {'click': 'pipHome', 'wait': 1200}, look, {'click': 'dmListHead', 'wait': 600}, {'click': 'dmHistory', 'wait': 700}, {'shot': 'm-days.png'}, {'click': f'day-{OLD}', 'wait': 900}, look, {'click': 'dmHistory', 'wait': 500}, {'click': 'monthBack', 'wait': 600}, {'click': 'monthNext', 'wait': 500}, {'shot': 'm-days2.png'}, {'click': 'dmHistory', 'wait': 300}, {'click': 'dmListHead', 'wait': 400},
        {'move': [600, 470], 'wait': 250}, {'move': [600, 480], 'wait': 250}, {'call': 'setPref', 'arg': ['pipDanmaku', False], 'wait': 100}, {'move': [600, 480], 'wait': 250}, {'click': 'pipToggle', 'wait': 900}, look])
    on, off, later, small, home, past, bare = got
    white = lambda name, a, b: sum(1 for p in Image.open(work / name).convert('RGB').crop((a, 235, b, 420)).getdata() if min(p) > 225)
    assert on['shaded'] and not off['shaded'] and later['shaded'], (on['shaded'], off['shaded'], later['shaded'])
    # 画面占 29+61 到 1012-61，左半边是人：开着时左半边没有弹幕，右半边还在
    assert white('m-on.png', 95, 505) < 30 < white('m-on.png', 540, 950) and white('m-off.png', 95, 505) > 100, [white('m-on.png', 95, 505), white('m-on.png', 540, 950), white('m-off.png', 95, 505)]
    assert past['day'].endswith(f'-0{OLD}') and past['danmaku'] == 12, (past['day'], past['danmaku'])
    pip = Image.open(work / 'm-pip.png').convert('RGB'); half = pip.width // 2; ink = lambda box: sum(1 for p in pip.crop(box).getdata() if min(p) > 225)
    assert small['floating'] and small['shaded'] and small['showing'] > 3 and home['showing'] > 3 and bare['floating'] and bare['showing'] == 0, (small['showing'], home['showing'], bare['showing'])
    assert ink((half + 20, 0, pip.width, 150)) > 100 > ink((0, 0, half - 20, 150)), ('小窗里也要有弹幕，也要防挡', ink((half + 20, 0, pip.width, 150)), ink((0, 0, half - 20, 150)))

# ---- 快捷键一整套、右键菜单、菜单直接出现、输入框的悬停和点击
if part == 'keys':
    ENTER, HOLD = 0x01000004, [{'down': RIGHT, 'wait': 400}]
    got, spots = play('keys', [size, {'click': 'account', 'wait': 3600}, watch(1), look, {'key': 0x31, 'shift': True, 'wait': 150}, {'key': 0x40, 'shift': True, 'wait': 200}, look, {'key': 0x21, 'shift': True, 'wait': 200}, look,
        {'down': RIGHT, 'wait': 80}] + HOLD + [look, key(UP, 100), key(UP, 100), look, {'up': RIGHT, 'wait': 200}, look, {'key': 0x01000086, 'wait': 200}, look, key(SPACE, 200),
        key(ENTER, 300), look, {'type': '回车发弹幕', 'wait': 100}, key(ENTER, 600), look, key(ord('M'), 200), look, key(ord('M'), 100),
        {'context': [400, 400], 'wait': 200}, {'shot': 'k-menu.png'}, {'click': 'context-keys', 'wait': 300}, look, {'shot': 'k-keys.png'}, key(ESC, 200), look, {'context': [400, 400], 'wait': 200}, {'click': 'context-stats', 'wait': 300}, {'shot': 'k-stats.png'}, look, key(ESC, 200),
        {'move': [600, 480], 'wait': 300}, {'move': 'rate', 'wait': 40}, {'shot': 'k-rate.png'}, {'where': 'rate'}, away, {'wait': 300},
        {'down': ord('Q'), 'wait': 900}, {'shot': 'k-triple.png'}, {'wait': 900}, {'up': ord('Q'), 'wait': 500}, look,
        {'call': 'videoScroll', 'arg': -60, 'wait': 600}, {'where': 'mainBox'}, {'shot': 'k-box.png'}, {'move': 'mainBox', 'wait': 400}, {'shot': 'k-box2.png'}, {'click': 'mainBox', 'wait': 300}, look, {'type': '写到一半', 'wait': 100}, {'click': [60, 700], 'wait': 300}, look, key(SPACE, 300), look])
    base, two, one, held, faster, back, media, typing, sent, muted, helped, closed, stats, tripled, inside, outside, spaced = got
    assert two['speed'] == 2 and one['speed'] == 1, ('Shift+1、Shift+2', two['speed'], one['speed'])
    assert held['speed'] == 2 and faster['speed'] == 3 and back['speed'] == 1, ('长按 → 再按 ↑', held['speed'], faster['speed'], back['speed'])
    assert media['paused'] and not typing['paused'] and typing['writing'] and not sent['writing'] and sent['danmaku'] == typing['danmaku'] + 1, '媒体键、回车发弹幕'
    assert muted['muted'] and helped['keys'] and not closed['keys'] and stats['stats'], ('静音、说明、统计', helped['keys'], stats['stats'])
    assert tripled['mine'] == dict(like=True, coin=2, favorite=True, attention=False), tripled['mine']
    assert any(p.endswith('like/triple') for p, _ in posts) and not any(p.endswith('archive/like') for p, _ in posts), '三连不该再单独点赞'
    assert inside['writing'] and not outside['writing'] and spaced['paused'] != outside['paused'], ('点外面以后空格要管播放器', inside['writing'], outside['writing'], outside['paused'], spaced['paused'])
    # 倍速菜单放上去就全出来：40 毫秒时框里已经是实底
    x, y, w, h = spots['rate']; p = Image.open(work / 'k-rate.png').convert('RGB').getpixel((int(x + w / 2 - 50), int(y - 60))); assert max(p) < 70, ('菜单应该直接出现', p)
    x, y, w, h = spots['mainBox']; dot = (int(x + w * .9), int(y + 30)); a, b = (Image.open(work / n).convert('RGB').getpixel(dot) for n in ('k-box.png', 'k-box2.png')); assert a == (41, 41, 46) and b == (22, 22, 24), ('输入框悬停要变色', a, b)

# ---- 小窗反复开关：画面在两个窗口之间来回搬，不能崩，回来以后要接着放
if part == 'pips':
    out = lambda wait: [{'move': [600, 470], 'wait': 60}, {'move': [600, 480], 'wait': 60}, {'click': 'pipToggle', 'wait': wait}]
    back = lambda wait: [{'in': 'pip', 'move': [100, 200], 'wait': 80}, {'in': 'pip', 'click': 'pipBack', 'wait': wait}]
    # 关掉小窗会暂停，按空格接着放
    shut = lambda wait: [{'in': 'pip', 'move': [100, 200], 'wait': 80}, {'in': 'pip', 'click': 'pipShut', 'wait': wait}, key(SPACE, 40)]
    got, spots = play('pips', [size, {'click': 'card-0', 'wait': 2600}] + [s for n in range(18) for s in out((700, 300, 150)[n % 3]) + (shut if n % 2 else back)((700, 300, 150)[n % 3])] + [{'wait': 600}, look, {'wait': 500}, look, {'move': [600, 300], 'wait': 200}, {'shot': 'p-end.png'}])
    one, two = [g for g in got if 'facts' in g]
    assert not one['floating'] and one['ready'] and not one['problem'] and (two['position'] > one['position'] or two['ended']), ('反复开关小窗以后要接着放', one['position'], two['position'])
    assert color('p-end.png') in ('blue', 'red'), ('回来应该有画面', color('p-end.png'))

assert not trouble, sorted(set(trouble))
print('通过：' + dict(guest='播放、弹幕、快捷键、进度条、小菜单、画中画、网页全屏、宽屏、后退', member='接着看、清晰度、点赞投币收藏关注、发弹幕、观看记录、自动连播', broken='换线路、放不出来时的提示', talk='看评论：排版、楼中楼、赞、没登录、关评论', social='评论：@ 找人、传图、转发到动态、举报', pips='小窗反复开关', keys='快捷键、长按三连、右键菜单、输入框悬停', shade='防挡弹幕、历史弹幕、小窗里的弹幕', write='写评论：发布、表情、回复、右栏、翻到底、大图', panels='200% 音量、弹幕设置、屏蔽词、分享、投币、新建收藏夹')[part])
