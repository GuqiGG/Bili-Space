"""后来补的几样：专栏首页和视频笔记、发投票和预约和抽奖、主页的签名公告分组置顶、批量操作。用本机的假 B站，不发真的东西。
用法：python tests/mine.py [exe] [read|send|home|group|photo|more]，不写就全测。"""
import json, sys
import fake
from fake import noted, play, posts, tags, topped, trouble

fake.films(); fake.spacing = True; fake.plays = [[('in', '1001')]] * 9
size, login = {'size': [1240, 860], 'wait': 1200}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 600}]
click = lambda name, wait=500: {'click': name, 'wait': wait}
call = lambda name, arg=None, wait=900: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg})}
see = lambda name: {'call': name + 'State', 'print': True}
fill = lambda text: {'type': text, 'wait': 150}
shot = lambda name: {'shot': f'{name}.png'}
ESC, CLEAR = {'key': 0x01000000, 'wait': 400}, {'key': 0x41, 'ctrl': True, 'wait': 80}
sent = lambda part: [f for p, f in posts if p.endswith(part)]


def read():
    got, _ = play('read', [size, call('category', '专栏', 1500), see('read'), shot('read'), click('readKind-2', 1200), see('read'), click('readKind-4', 1200), see('read'), click('article-1', 1500), {'call': 'opusState', 'print': True}, click('goBack', 900), see('read'),
        # 没登录点笔记：先给看公开的
        call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 1800), call('videoScroll', -300, 500), click('videoNote', 1200), see('note'), shot('notes'), click('noteClose', 400), *login, click('videoNote', 1200), click('noteTab-0', 900), see('note'),
        click('noteWords', 200), fill('第一行'), click('noteStamp', 200), fill('这里'), shot('write'), click('noteSave', 900), see('note'), fill('没点保存'), click('noteClose', 900), click('videoNote', 900), see('note')])
    a, b, c, text, back, open_, mine, saved, again = got
    assert a['route'] == 'read' and a['kinds'] == ['动画1', '游戏0'] and len(a['titles']) >= 20 and a['titles'][0] == '专栏 0-1-0', a
    assert b['titles'][0].startswith('专栏 2-') and b['big'] == '动画' and c['titles'][0].startswith('专栏 4-') and c['big'] == '动画', (b, c)
    assert text['route'] == 'opus' and text['what'] == {'cv': '40101'} and back['route'] == 'read' and back['what'] == {'id': 4}, (text, back)
    assert open_['open'] and open_['at'] == 1 and open_['others'] == ['公开笔记 0', '公开笔记 1', '公开笔记 2'], open_
    assert mine['at'] == 0 and mine['loaded'] and not mine['text'], mine
    assert saved['text'].startswith('第一行00:') and saved['text'].endswith(' 这里') and saved['id'] == '777' and not saved['dirty'], saved
    first, second = sent('/x/note/add'); assert json.loads(first['content'])[0]['insert'].startswith('第一行00:') and 'note_id' not in first and 'publish' not in first and second['note_id'] == '777' and again['text'].endswith('没点保存'), (first, second, again)
    noted.update(id=777, content=json.dumps([dict(insert='字'), dict(insert=dict(imageUpload=dict(url='x')))]))
    got, _ = play('rich', [size, *login, call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 1800), call('videoScroll', -300, 500), click('videoNote', 1200), click('noteTab-0', 900), see('note'), click('noteClose', 900)])
    assert got[0]['rich'] and got[0]['text'] == '字[图片]' and len(sent('/x/note/add')) == 2, ('有图片的笔记不能被改掉', got)
    print('专栏首页和笔记通过：分区、打开、后退、公开笔记、写、存、关掉自动存、有图片的只给看')


def send():
    go = call('momentsTo', {}, 1100)
    got, _ = play('send', [size, *login, go, click('publishWords', 200), fill('来投票'), click('publishAddMore', 500), shot('menu'), click('add-vote', 600), click('addYes', 200), shot('vote-empty'), click('addTitle', 100), fill('吃什么'), click('addChoice-0', 100), fill('面'), click('addChoice-1', 100), fill('饭'),
        click('addMore', 300), click('addChoice-2', 100), fill('都行'), click('addWhen-72', 200), shot('vote'), click('addYes', 900), shot('voted'),
        click('publishAddMore', 500), click('add-live', 600), click('addTitle', 100), fill('今晚开播'), click('addLater', 100), shot('live'), click('addYes', 900),
        click('publishAddMore', 500), click('add-lottery', 700), click('addFollow-true', 100), click('prizeWhat-0', 100), fill('钥匙扣'), click('prizeCount-0', 100), fill('3'), click('prizePost-0-true', 100), click('addYes', 300), shot('lottery'),
        click('addAgree', 150), click('addYes', 900), shot('three'), click('publishFire', 700), click('rulesYes', 900), {'call': 'report', 'print': True}])
    vote, = sent('/x/vote/create'); v = vote['vote_info']; assert v['title'] == '吃什么' and [o['opt_desc'] for o in v['options']] == ['面', '饭', '都行'] and v['duration'] == 72 * 3600 and v['choice_cnt'] == 1 and v['vote_publisher'] == 1001, v
    live, = sent('/reserve/create'); assert live['type'] == '2' and live['title'] == '今晚开播' and abs(int(live['live_plan_start_time']) - fake.time.time() - 25 * 3600) < 60, live
    prize, = sent('/create_lottery'); assert prize['first_prize'] == '3' and prize['first_prize_cmt'] == '钥匙扣' and prize['need_post'] == '1' and prize['feed_limit'] == '1' and prize['business_type'] == '1', prize
    post, = sent('create/dyn'); post = post['dyn_req']; words = post['content']['contents']
    assert [(w['type'], w['biz_id']) for w in words] == [(3, '5566'), (1, ''), (1, ''), (4, '7788')] and post['attach_card'] == {'common_card': {'type': 14, 'biz_id': 3344, 'reserve_source': 0, 'reserve_lottery': 0}}, post
    print('发动态通过：投票、直播预约、抽奖，没填好有提示，没同意协议不能抽奖，一起挂上去')


def home():
    visit = lambda tab, wait=1300: call('spaceTo', ['1001', tab], wait)
    got, _ = play('home', [size, *login, visit('home'), click('spaceSign', 600), CLEAR, fill('新的签名'), shot('sign'), click('writeYes', 900), see('mine'), click('spaceNotice', 600), CLEAR, fill('新的公告'), click('writeYes', 900), see('mine'), shot('home'),
        visit('video'), {'move': 'film-2', 'wait': 500}, shot('dots'), click('filmDots', 500), shot('own'), click('own-top', 600), fill('最喜欢这个'), click('writeYes', 900), see('mine'), {'move': [600, 700], 'wait': 300}, {'move': 'film-4', 'wait': 500}, click('filmDots', 500), click('own-best', 900), see('mine'), visit('home'), shot('top')])
    sign, notice, top, best = got
    assert sign['sign'] == '新的签名' and sign['toast'] == '修改个性签名成功' and sent('/sign/update') == [dict(sent('/sign/update')[0], user_sign='新的签名')], sign
    assert notice['notice'] == '新的公告' and sent('/notice/set')[0]['notice'] == '新的公告', notice
    assert top['top'] == '置顶的视频' and sent('/top/arc/set')[0]['reason'] == '最喜欢这个' and topped and best['toast'] == '设置代表作成功' and len(sent('/masterpiece/add')) == 1, (top, best)
    print('主页通过：签名、公告、置顶视频、代表作')


def group():
    visit = lambda tab, wait=1300: call('spaceTo', ['1001', tab], wait)
    got, _ = play('group', [size, *login, visit('follow'), see('mine'), click('groupNew', 600), fill('朋友'), click('writeYes', 1000), see('mine'), {'move': 'group-502', 'wait': 300}, shot('group'), click('groupEdit-502', 600), CLEAR, fill('老朋友'), click('writeYes', 1000), see('mine'),
        click('pickStart', 300), click('pickAll', 200), see('mine'), click('pickAll', 200), {'click': 'pickMan-6000', 'wait': 150}, {'click': 'pickMan-6001', 'wait': 150}, shot('picking'), click('pick-group', 600), click('pickGroup-502', 150), shot('groups'), click('groupYes', 900), see('mine'),
        {'click': 'pickMan-6000', 'wait': 150}, {'click': 'pickMan-6001', 'wait': 150}, click('pick-drop', 500), shot('sure'), click('askYes', 900), see('mine'), click('pickStop', 200), {'move': 'group-502', 'wait': 300}, click('groupDrop-502', 500), click('askYes', 1000), see('mine'),
        visit('fav', 1600), click('pickStart', 300), {'click': 'pickFilm-0', 'wait': 150}, {'click': 'pickFilm-2', 'wait': 150}, shot('favs'), see('mine'), click('pick-drop', 500), click('askYes', 1200), see('mine')])
    a, made, named, all_, grouped, dropped, gone, chosen, over = got
    assert '501:画画的' in a['groups'] and '502:朋友' in made['groups'] and '502:老朋友' in named['groups'] and '502:老朋友' not in gone['groups'], (a, made, named, gone)
    assert all_['chosen'] == 9 or all_['chosen'] > 5, all_; assert sent('/tags/addUsers') == [dict(sent('/tags/addUsers')[0], fids='6000,6001', tagids='502')] and grouped['toast'] == '设置成功', (grouped, sent('/tags/addUsers'))
    assert [f['fid'] for f in sent('/x/relation/modify')] == ['6000', '6001'] and all(f['act'] == '2' for f in sent('/x/relation/modify')) and dropped['chosen'] == 0, dropped
    assert chosen['chosen'] == 2 and over['toast'] == '取消收藏成功' and sent('/batch-del')[0]['resources'].count(':2') == 2, (chosen, over, sent('/batch-del'))
    print('分组和批量通过：新建、改名、删除、给人分组、批量取消关注、批量取消收藏')


# 右键哪张图都有菜单，动图存下来还是动图；大图以鼠标为中心放大
def photo():
    kept, moving = fake.work / 'kept.png', fake.work / 'kept.gif'; kept.unlink(missing_ok=True); moving.unlink(missing_ok=True)
    spot = [1051, 371]; film = [1051, 531]; art = see('art'); menu = lambda at: {'context': at, 'wait': 500}
    got, _ = play('photo', [size, call('category', '专栏', 1800), menu(spot), art, shot('menu'), click('image-save', 300), call('keepTo', kept.as_uri(), 900), art, menu(spot), click('image-copy', 700), art,
        {'move': film, 'wait': 1500}, shot('film-a'), {'wait': 130}, shot('film-b'), menu(film), click('image-look', 1500), art, {'wait': 250}, art, shot('big'), {'move': [400, 300], 'wait': 50}, {'wheel': 240, 'wait': 400}, art, shot('zoomed'),
        click('photoReset', 400), art, click([620, 430], 500), art, click([620, 430], 500), art, click('photoMore', 300), art, menu([620, 430]), art, click('image-save', 300), call('keepTo', moving.as_uri(), 900), art, click('photoReset', 400), click([30, 400], 500), art,
        # 空白的地方没有菜单；开着设置时，下面被盖住的图不算
        menu([20, 700]), art, call('openSettings', 'header', 900), menu(spot), art])
    m, saved, copied, a, b, z, back, one, two, more, inside, gone, shut, blank, under = got
    assert m['menu'] and m['address'].endswith('/pic/cover-r1.png') and '@' not in m['address'] and not m['open'], m
    assert saved['toast'] == '图片已保存' and kept.read_bytes()[:4] == b'\x89PNG' and copied['toast'] == '图片已复制', (saved, copied)
    from PIL import Image, ImageChops
    x, y = (Image.open(fake.work / f'film-{k}.png').convert('RGB') for k in 'ab'); assert ImageChops.difference(x, y).getbbox(), '鼠标放上去，动图没有动'
    assert a['open'] and a['moves'] and a['frames'] == 4 and a['frame'] != b['frame'], ('大图里没有动', a, b)
    assert abs(z['zoom'] - 1.44) < .02 and z['x'] > 60 and z['y'] > 30, ('要以鼠标为中心放大', z)
    assert back['zoom'] == 1 and back['x'] == 0 and one['zoom'] > 1 and two['zoom'] == 1 and two['open'] and more['zoom'] == 1.25, (back, one, two, more)
    assert inside['menu'] and inside['looking'] and gone['toast'] == '图片已保存' and not shut['open'], (inside, gone, shut)
    with Image.open(moving) as g: assert g.format == 'GIF' and g.n_frames == 4, '动图存成不动的了'
    assert not blank['menu'] and not under['menu'], (blank, under)
    print('图片通过：右键菜单、保存、复制、动图会动、存下来还会动、滚轮和按钮放大、盖住的不算')


# 充电打开 B站自己的充电页；单独存放的高级弹幕也画出来
def more():
    fake.powered[:] = [1]; fake.special[:] = [1]; go = call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 2200)
    got, _ = play('more', [size, go, {'call': 'rainList', 'print': True}, shot('power'), click('upPower', 3500), see('site')]); rain, page = got
    assert [7, '高级弹幕'] in [[c['mode'], c['text']] for c in rain['all'] if c['mode'] == 7] or any(c['mode'] == 7 for c in rain['all']), rain
    assert page['route'] == 'site' and 'upower-pay' in page['what']['url'], page
    fake.powered.clear(); fake.special.clear(); got, _ = play('none', [size, go, {'call': 'rainList', 'print': True}]); assert not any(c['mode'] == 7 for c in got[0]['all'])
    print('充电按钮、单独存放的高级弹幕通过')


parts = dict(read=read,more=more,  send=send, home=home, group=group, photo=photo)
for name in sys.argv[2:] or parts: posts.clear(); parts[name]()
assert not trouble, sorted(set(trouble))
