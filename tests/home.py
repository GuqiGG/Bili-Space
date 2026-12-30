"""首页的自动测试，用本机的假 B站。用法：python tests/home.py [exe]。
有 ffmpeg 时顺便测悬停预览。"""
import json, re, shutil, subprocess
from PIL import Image
import fake
from fake import bv, pages, play, posts, seen, trouble, work

look, cards = {'call': 'report', 'print': True}, {'call': 'homeCards', 'print': True}
size, idle = {'size': [1178, 806], 'wait': 700}, {'move': [30, 450], 'wait': 400}
pref = lambda key, value, wait=500: {'call': 'setPref', 'arg': [key, value], 'wait': wait}
if shutil.which('ffmpeg'): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'color=c=0x20c040:s=640x360:r=30:d=6', '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-movflags', '+faststart', str(fake.movie)], check=True)

# ---- 没登录：第一屏、大卡片的顺序、滚动加载、过滤
got, spots = play('home1', [size, pref('feedColumns', 5), {'wait': 900}, look, cards, {'shot': 'home.png'},
    {'move': 'card-0', 'wait': 2600}, {'where': 'card-0'}, {'shot': 'preview.png'}, {'click': 'later', 'wait': 300}, look, idle,
    {'move': [600, 500]}, *[{'wheel': -1200, 'wait': 260}] * 6, {'wait': 700}, look, cards, {'shot': 'scrolled.png'}, {'click': 'toTop', 'wait': 900}, look,
    pref('feedHideLive', True), cards, pref('feedHideLive', False), pref('feedBlockWords', ['短标题']), cards, pref('feedBlockWords', []), pref('feedMinPlay', 50000), cards, pref('feedMinPlay', 0), pref('feedMinFans', 1000, 900), cards, pref('feedMinFans', 0),
    pref('feedOnlyFollow', True, 900), look, pref('feedOnlyFollow', False, 900), {'size': [2560, 1300], 'wait': 900}, look, {'size': [780, 700], 'wait': 700}, look, {'shot': 'narrow.png'}, {'size': [1178, 806], 'wait': 700}, {'move': [600, 500]}, {'wheel': -1200, 'wait': 500}, look, {'size': [1700, 806], 'wait': 900}, look])
reports, lists = [g for g in got if 'route' in g], [g for g in got if isinstance(g, list)]
first, later, scrolled, top, follow, wide, narrow, rowed, wider = reports
base, more, nolive, noword, popular, fans = lists
assert first['columns'] == 5 and first['cards'] >= 20 and not first['problem'], first
assert [c['kind'] for c in base[:7]] == ['video'] * 6 + ['floor'], base[:8]
order = [c['type'] for c in more if c['kind'] == 'floor']
assert order[:9] == ['直播', '番剧', '国创', '综艺', '课堂', '电影', '电视剧', '纪录片', '漫画'], order
assert not [c for c in more if c['kind'] != 'floor' and c['title'] == '广告']
ids = [c['id'] for c in more if c['kind'] != 'floor']; assert len(ids) == len(set(ids)), '有重复的卡片'
assert '登录后' in later['toast'], later['toast']
assert scrolled['scroll'] > 1000 and len(more) > len(base) and top['scroll'] == 0, (scrolled, top)
dates = {c['id']: c['date'] for c in base}; assert dates.get(bv(0)) == '刚刚' and dates.get(bv(1)) == '1小时前', (dates, pages)
assert not [c for c in nolive if c['kind'] == 'live' or c.get('type') == '直播'] and [c for c in more if c['kind'] == 'live']
assert not [c for c in noword if (c['title'] or '').startswith('短标题')]
number = lambda c: int(c['id'][3:])
assert all(number(c) * 3000 + 724 >= 50000 or number(c) % 12 == 4 for c in popular if c['kind'] == 'video')
assert all((number(c) + 1) * 100 >= 1000 or number(c) % 12 == 4 for c in fans if c['kind'] == 'video')
assert '登录后才能只看关注' in follow['problem'], follow
# 窗口比屏幕大时系统会限制，按实际宽度算
assert wide['columns'] == max(5, min(10, wide['width'] // 280)) and narrow['columns'] == 5, (wide, narrow)
assert wide['scroll'] == 0 and narrow['scroll'] == 0, '改窗口大小以后没停在顶上'
assert abs(wider['scroll'] - rowed['scroll']) < 700 and wider['scroll'] > 300, (rowed['scroll'], wider['scroll'])
if fake.movie.exists():
    x, y, w, h = spots['card-0']; dot = Image.open(work / 'preview.png').convert('RGB').getpixel((round(x + w * .4), round(y + w * .28)))
    assert dot[1] > 150 and dot[0] < 80, ('预览没有画面', dot)

# ---- 中键滑动：点一下跟着鼠标滚，再点一下停；按住拖松手就停；设置里也能用
middle = lambda **step: dict(step, **{'with': 'middle'})
got, _ = play('drift', [size, {'wait': 1200}, middle(click=[600, 400], wait=150), {'shot': 'drift.png'}, {'move': [600, 620], 'wait': 700}, look, {'click': [600, 620], 'wait': 300}, look, {'wait': 300}, look,
    middle(press=[600, 600], wait=60), middle(drag=[600, 380], wait=450), look, middle(release=True, wait=250), look, {'wait': 300}, look,
    middle(click=[600, 400], wait=100), {'move': [600, 700], 'wait': 300}, {'key': 16777216, 'wait': 200}, look, {'wait': 200}, look, {'call': 'openSettings', 'arg': 'play', 'wait': 600}, middle(click=[700, 400], wait=100), {'move': [700, 600], 'wait': 600}, {'click': [700, 600], 'wait': 200}, look])
going, ended, still, held, freed, calm, escaped, calmer, inside = got
assert going['drifting'] and going['scroll'] > 200, going
assert not ended['drifting'] and ended['scroll'] == still['scroll'] and ended['toast'] == going['toast'], '再点一下没停，或者点到了下面的卡片'
assert held['drifting'] and held['scroll'] < still['scroll'] and not freed['drifting'] and freed['scroll'] == calm['scroll'], (still['scroll'], held, freed)
assert not escaped['drifting'] and inside['settingsAt'] > 50 and inside['settings'] and inside['scroll'] == calmer['scroll'], (escaped, inside)

# ---- 登录以后：换成自己的推荐、看过的、稍后再看、不感兴趣、拉黑、只看关注
got, _ = play('home2', [size, {'click': 'account', 'wait': 3600}, idle, {'wait': 800}, look, cards, {'shot': 'signed.png'},
    {'move': 'card-0', 'wait': 500}, {'click': 'later', 'wait': 500}, cards, {'move': 'card-0', 'wait': 400}, {'move': 'dots', 'wait': 600}, {'click': 'reason-1', 'wait': 600}, cards, {'shot': 'disliked.png'}, {'click': 'undo', 'wait': 500}, cards,
    {'click': 'block', 'wait': 1000}, look, cards, pref('feedHideWatched', True), cards, pref('feedHideWatched', False), pref('feedOnlyFollow', True, 1200), look, cards, {'shot': 'follow.png'}, pref('feedOnlyFollow', False, 900),
    {'call': 'setWallpaper', 'arg': (work / 'signed.png').as_uri(), 'wait': 900}, {'shot': 'wallpaper.png'}])
reports, lists = [g for g in got if 'route' in g], [g for g in got if isinstance(g, list)]
inside, blocked, follow = reports
mine, queued, angry, calm, after, unseen, followed = lists
assert inside['signedIn'] and inside['cards'] >= 20, inside
marks = {c['id'] for c in mine if c['seen']}; assert bv(2) not in marks, marks
assert queued[0]['later'] and angry[0]['disliked'] == 1 and not calm[0].get('disliked'), (queued[0], angry[0], calm[0])
gone = bv(int(posts[3][1]['fid']) - 1)
assert '加入黑名单' in blocked['toast'] and gone in [c['id'] for c in calm] and gone not in [c['id'] for c in after], (gone, blocked['toast'])
assert not [c for c in unseen if c['seen']]
assert followed and all(c['title'].startswith('关注的投稿') for c in followed) and followed[0]['date'] == '2小时前', followed[:2]
sent = [p.rsplit('/', 1)[1] for p, _ in posts]; assert sent == ['add', 'dislike', 'cancel', 'modify'], sent
assert posts[0][1]['aid'] == str(10000 + number(mine[0])) and posts[1][1]['reason_id'] == '1' and posts[3][1]['act'] == '5', posts

# ---- B站不给推荐：说清楚，能重试，不会一直问
fake.down = True; before = len(seen)
got, _ = play('home3', [size, {'wait': 1500}, look, {'shot': 'problem.png'}, {'click': 'homeRetry', 'wait': 1200}, look])
assert '过一会儿' in got[0]['problem'] and got[1]['problem'], got
assert seen[before:].count('/x/web-interface/index/top/feed/rcmd') <= 6, '失败以后还在一直问'
assert not trouble, sorted(set(trouble))
print('通过：第一屏、大卡片、滚动加载、过滤、预览、稍后再看、不感兴趣、拉黑、只看关注、壁纸、失败重试')
