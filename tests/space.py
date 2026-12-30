"""个人主页的自动测试，用本机的假 B站。用法：python tests/space.py [exe] [look、mine 或 ways]。不写哪一段就几段同时跑。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'space-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, play, posts, seen, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('look', 'mine', 'ways')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.spacing = True
fake.plays = [[('in', '1001')]] * 9

look, size, login = {'call': 'spaceState', 'print': True}, {'size': [1178, 806], 'wait': 1300}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 700}]
visit = lambda mid, tab='home', wait=1000: {'call': 'spaceTo', 'arg': [str(mid), tab], 'wait': wait}
click = lambda name, wait=800: {'click': name, 'wait': wait}
key = lambda code, wait=120: {'key': code, 'wait': wait}
scroll = lambda y, wait=600: {'call': 'spaceScroll', 'arg': y, 'wait': wait}
ENTER, BACK = 0x01000004, 0x01000003
back = {'click': 'goBack', 'wait': 700}


def run(name, steps):
    got, spots = play(name, steps); return [g for g in got if 'fame' in g], spots


# ---- 没登录看别人的主页
if part == 'look':
    (home, video, most, second, returned, opus, opus2, found, talk, listed, one, turned, played, again, fav, folder, moments, further, hidden, gate, none, lost, hasty), _ = run('look', [size, visit(7, wait=1400), look, click('tab-video'), look, click('order-click'), look, scroll(99999), click('pageNext'), look, back, look,
        click('side-opus'), look, scroll(99999, 900), look, click('spaceWord', 200), {'type': '找', 'wait': 100}, key(ENTER, 900), look, click('side-dynamic'), look,
        click('tab-lists'), look, click('openList-0'), look, click('listOrder'), look, click('playList', 1800), look, back, look,
        click('tab-fav'), look, click('fav-1'), look, visit(7, 'dynamic', 1200), look, scroll(99999, 900), look,
        visit(8, 'follow'), look, visit(403, wait=1500), look, visit(9), look, visit(404), look, visit(9, 'dynamic'), click('spaceRetry', 700), visit(799, 'video', 700), {'wait': 1700}, look])
    assert home['name'] == '空间主人 7' and home['tabs'] == ['home:0', 'dynamic:0', 'video:141', 'lists:2', 'fav:2', 'shows:0'] and home['fame']['follower'] == 20959963 and not home['mine'], home
    assert video['films'] == 40 and video['total'] == 95 and most['first'].startswith('第 200 个') and second['first'].startswith('第 240 个') and second['y'] < 200, (video['films'], most['first'], second['first'], second['y'])
    assert returned['first'].startswith('第 200 个') and returned['what'].get('page', 1) == 1, ('后退要回到第一页', returned['first'], returned['what'])
    assert opus['list'] == 20 and opus2['list'] > 20, (opus['list'], opus2['list'])
    assert found['tab'] == 'search' and found['total'] == 21 and found['first'] == '第 0 个找' and talk['what']['sub'] == 'dynamic', (found['tab'], found['total'], found['first'], talk['what'])
    assert listed['lists'] == 2 and one['films'] == 30 and one['first'].startswith('第 30 个') and turned['first'].startswith('第 59 个'), (listed['lists'], one['films'], one['first'], turned['first'])
    assert played['route'] == 'video' and played['queue'] == 30 and played['video'] == fake.bv(59) and again['route'] == 'space' and again['first'] == turned['first'], (played['route'], played['queue'], again['route'])
    assert fav['folder'] == '900' and fav['films'] == 40 and folder['folder'] == '901' and folder['films'] == 10, (fav['folder'], fav['films'], folder['films'])
    assert moments['tab'] == 'dynamic' and further['tall'] > moments['tall'] + 500, ('动态往下滚要接着来', moments['tall'], further['tall'])
    assert 'Ta关闭了展示关注列表' in hidden['wrong'], hidden['wrong']
    assert gate['name'] == '空间主人 403' and gate['gate'] and none['films'] == 0 and lost['problem'] == '这个用户不存在', (gate['name'], gate['gate'], none['films'], lost['problem'])
    assert fake.hasty and hasty['films'] == 40 and not hasty['wrong'], ('B站嫌太快，等一会儿要自己补上', hasty['films'], hasty['wrong'])

# ---- 登录后：自己的主页，和对别人能做的
if part == 'mine':
    (own, fav, word, later, made, people, group, dropped, fans, closed, setting, other, followed, gone, liked), _ = run('mine', [size, *login, visit(1001, wait=1400), look, click('tab-fav'), look, click('favWord', 200), {'type': '猫', 'wait': 100}, key(ENTER), look,
        {'move': 'favfilm-1', 'wait': 500}, click('filmLater', 500), look, click('newFav', 300), {'type': '新的', 'wait': 100}, click('newFavSure'), look,
        click('figure-follow'), look, click('group--10'), look, click('bond-6000', 600), look, click('figure-fans'), look, click('tab-setting'), click('privacy-fav_video', 400), click('privacy-disable_following', 400), look, visit(1001, 'setting'), look,
        visit(7, wait=1400), look, click('spaceFollow', 700), look, click('spaceFollow', 700), look, visit(7, 'dynamic', 1200), click('momentLike', 500), look])
    assert own['mine'] and own['tabs'][-1] == 'setting:0' and own['tabs'][4] == 'fav:2' and fav['films'] == 40 and word['films'] == 3 and '猫' in word['first'], (own['tabs'], fav['films'], word['films'])
    assert later['laters'] == {fake.bv(1): True} and made['folders'] == 2, (later['laters'], made['folders'])
    assert people['list'] == 9 and people['bonds']['6001'] == 2 and people['bonds']['6000'] == 1 and group['list'] == 1 and dropped['bonds']['6000'] == 0, (people['bonds'], group['list'], dropped['bonds'])
    assert fans['tab'] == 'fans' and fans['total'] == 100 and closed['tab'] == 'setting', (fans['tab'], fans['total'])
    assert other['bond'] == 0 and followed['bond'] == 1 and gone['bond'] == 0, (other['bond'], followed['bond'], gone['bond'])
    acts = [(p, {k: v for k, v in f.items() if k not in ('csrf', 'csrf_token')}) for p, f in posts if 'spi' not in p and 'login' not in p]
    want = [('/x/v2/history/toview/add', 'aid', '10001'), ('/x/v3/fav/folder/add', 'title', '新的'), ('/x/relation/modify', 'act', '2'), ('/x/space/privacy/modify', 'field', 'fav_video'), ('/x/space/privacy/modify', 'field', 'disable_following'), ('/x/relation/modify', 'act', '1'), ('/x/relation/modify', 'act', '2'), ('/x/dynamic/feed/dyn/thumb', 'dyn_id_str', '5000')]
    did = [(p, k, f.get(k)) for (p, f), (_, k, _v) in zip(acts, want)]; assert did == want and len(acts) == len(want), acts
    assert [f['value'] for p, f in acts if 'privacy' in p] == ['0', '1'], ('收藏从公开变不公开，关注列表从公开变不公开', acts)

# ---- 从各处走进来：右上角头像、账号卡片、首页卡片、视频作者、评论区、搜索、收藏面板
if part == 'ways':
    (face, card, star, up, person, all_, tail), _ = run('ways', [size, *login, click('account', 1000), look, {'move': 'account', 'wait': 900}, click('accountHome', 900), look, {'click': 'nav-home', 'wait': 900}, click('ownerName', 1000), look,
        {'call': 'watch', 'arg': dict(bvid=fake.bv(1), title='片'), 'wait': 1700}, click('upFace', 1000), look, {'call': 'searchFor', 'arg': '原神', 'wait': 1000}, click('find-user'), click('personFace', 900), look, {'click': 'favorites', 'wait': 900}, click('favoritesAll', 900), look, visit(7, 'video'), scroll(500), click('film-9', 1500), back, look])
    assert face['mine'] and face['tab'] == 'follow' and card['mine'] and card['tab'] == 'home', (face['tab'], card['tab'])
    assert star['route'] == up['route'] == person['route'] == 'space' and not star['mine'] and up['mid'] == '2' and person['mid'] == '5000', (star['mid'], up['mid'], person['mid'])
    assert all_['mine'] and all_['tab'] == 'fav' and tail['route'] == 'space' and tail['y'] == 500, (all_['tab'], tail['y'])

assert not trouble, sorted(set(trouble))
print('通过：' + dict(look='别人的主页：视频、图文、搜索、合集、收藏、动态、看不了的几种情况', mine='自己的主页：收藏、关注、粉丝、隐私设置、点赞', ways='从头像、名字走进主页，退回来停在原处')[part])
