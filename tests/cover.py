"""弹窗不能点穿：每个盖在页面上的菜单、面板都点一遍，下面的视频、按钮不能有反应。用本机的假 B站。
用法：python tests/cover.py [exe] [home 或 video]。不写哪一段就两段同时跑。"""
import os, pathlib, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'cover-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import bv, play, posts, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('home', 'video')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
# 直接用 TapHandler 就会点穿，见 src/tap.h
raw = [f.name for f in (pathlib.Path(__file__).parent.parent / 'qml').rglob('*.qml') if 'TapHandler' in f.read_text('utf-8')]; assert not raw, ('要用 Tap，不能用 TapHandler', raw)
fake.films()
fake.spacing = True
fake.plays = [[('in', '1001')]] * 9

page, film = {'call': 'report', 'print': True}, {'call': 'videoState', 'print': True}
size, login = {'size': [1178, 806], 'wait': 1500}, [{'click': 'account', 'wait': 3600}]
off = {'move': [500, 700], 'wait': 600}
at = lambda x, y, wait=350: {'click': [x, y], 'wait': wait}
rows = ['reply', 'at', 'love', 'system', 'whisper']
# 消息菜单：五行都点，各打开各的，看完退回来。点完菜单会收起来，鼠标移开再放回去
messages = [s for n in range(5) for s in (off, {'move': 'messages', 'wait': 500}, at(893, 84 + 38 * n, 700), {'call': 'inboxState', 'print': True}, {'click': 'goBack', 'wait': 700})]

if part == 'home':
    got, _ = play('cover-home', [size] + login + messages + [off, {'move': 'account', 'wait': 900}, {'shot': 'account.png'}, at(860, 100), page, at(860, 300), page, off,
        {'click': 'favorites', 'wait': 900}, {'shot': 'favorites.png'}, at(560, 85), page, at(700, 85), page, {'click': 'favoritesClose', 'wait': 500},
        {'click': 'filter', 'wait': 600}, {'shot': 'filter.png'}, at(200, 700), page, at(330, 560), page, at(500, 100), page,
        {'move': 'card-0', 'wait': 400}, {'move': 'dots', 'wait': 600}, {'shot': 'dots.png'}, {'click': 'reason-1', 'wait': 400}, page, off,
        {'click': 'gear', 'wait': 900}, {'shot': 'settings.png'}, at(589, 140), page, at(300, 640), page, at(40, 300, 600), page,
        {'click': 'searchInput', 'wait': 400}, {'type': '原神', 'wait': 700}, {'click': 'hint-6', 'wait': 900}, page])
    tabs = [(g['route'], g['tab']) for g in got if 'inbox' in g]; got = [g for g in got if 'inbox' not in g]
    assert tabs == [('inbox', n) for n in rows], ('消息菜单每一行都要打开对应的那一页', tabs)
    # 联想面板盖在视频上面，点了要去搜索，不能打开下面的视频
    assert got.pop()['route'] == 'search', '联想点穿了'
    where = ['账号'] * 2 + ['收藏夹'] * 2 + ['过滤'] * 2 + ['过滤外面', '不感兴趣', '设置', '设置', '设置外面']
    assert len(where) == len(got) and all(g['route'] == 'home' for g in got), ('点穿了，打开了下面的视频', [w for w, g in zip(where, got) if g['route'] != 'home'])
    assert [g['settings'] for g in got[-3:]] == [True, True, False], [g['settings'] for g in got[-3:]]
else:
    watch = {'call': 'watch', 'arg': dict(bvid=bv(1), aid=10001, cid=20001, title='先显示的标题'), 'wait': 2600}
    scroll = lambda n: {'call': 'videoScroll', 'arg': n, 'wait': 700}
    got, _ = play('cover-video', [size] + login + [watch, film] + messages + [film, off, {'move': 'account', 'wait': 900}, {'shot': 'account.png'}, at(860, 100), at(860, 300), film, off,
        {'move': 'share', 'wait': 500}, {'shot': 'share.png'}, {'click': 'shareCopy', 'wait': 300}, film, off, {'wait': 300},
        {'context': [400, 400], 'wait': 200}, {'click': 'context-keys', 'wait': 300}, at(400, 420), film, {'click': 'hotkeyClose', 'wait': 300},
        scroll(-90), {'click': 'mainBox', 'wait': 400}, {'click': 'talkEmote', 'wait': 900}, {'shot': 'emote.png'}, {'click': 'emote-3', 'wait': 300}, film, off])
    films, tabs = [g for g in got if 'facts' in g], [(g['route'], g['tab']) for g in got if 'inbox' in g]
    assert tabs == [('inbox', n) for n in rows], ('消息菜单每一行都要打开对应的那一页', tabs)
    first = films[0]
    for name, f in zip(('消息', '账号', '分享', '快捷键说明', '表情'), films[1:]):
        assert f['title'] == first['title'] and f['mine'] == first['mine'] and f['paused'] == first['paused'], ('点穿了：' + name, f['title'], f['mine'], f['paused'])
    acts = [p for p, _ in posts if any(w in p for w in ('like', 'coin', 'fav', 'relation', 'reply'))]; assert not acts, ('点穿了，动了下面的按钮', acts)

assert not trouble, sorted(set(trouble))
print('通过：' + dict(home='首页上的弹窗点不穿', video='视频页上的弹窗点不穿')[part])
