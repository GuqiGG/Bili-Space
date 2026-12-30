"""设置里要账号的几页：拉黑管理、我的评论、反馈。不联网。用法：python tests/desk.py [exe] [block|talks|feedback]"""
import json, sys
import fake
from fake import answers, bv, freed, notes, play, posts, server, trouble, work

fake.films()
fake.env['BILI_MEMO'] = f'http://127.0.0.1:{server.server_port}/feedback'
size = {'size': [1178, 806], 'wait': 700}; ESC = 0x01000000
call = lambda name, arg=None, wait=300, **k: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **k}
click = lambda name, wait=300: {'click': name, 'wait': wait}
page = {'call': 'personalState', 'print': True}; note = {'call': 'feedbackState', 'print': True}; where = {'call': 'report', 'print': True}
personal = lambda got, key: [g for g in got if isinstance(g, dict) and g.get(key)]


def block():
    got, _ = play('block', [size, call('openSettings', 'blocklist', 900), {'shot': 'guest.png'}, call('closeSettings', None, 300), click('account', 3600), call('openSettings', 'blocklist', 1200), page, {'shot': 'block.png'}, click('unblock-7002', 700), page,
        {'wheel': -9000, 'at': [700, 600], 'wait': 600}, click('blockNext', 900), page, {'shot': 'next.png'}])
    one, freed_, two = personal(got, 'block')
    assert one['total'] == 23 and len(one['names']) == 20 and one['names'][0] == '拉黑的人1', one
    assert freed == {'7002'} and freed_['total'] == 22 and '拉黑的人2' not in freed_['names'] and freed_['note'] == '已取消拉黑 拉黑的人2', (freed, freed_)
    assert two['at'] == 2 and two['names'][-1] == '拉黑的人23', two
    print('拉黑管理通过：列表、取消、翻页')


def talks():
    fake.spacing = True
    got, _ = play('talks', [size, click('account', 3600), call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 2500), call('sayTalk', '我刚发的评论', 900), call('openSettings', 'mycomments', 2600), page, {'shot': 'talks.png'},
        click('talkFind', 200), {'type': '刚发的', 'wait': 500}, page, click('talk-0', 1800), where, call('openSettings', 'mycomments', 1500), page])
    all_, some, again = personal(got, 'mine')
    assert all_['texts'][0] == '我刚发的评论' and all_['urls'][0].startswith('https://www.bilibili.com/video/') and '#reply' in all_['urls'][0] and all_['titles'][0], all_
    # 收到的赞带着原文和标题；回复里，被回复的那条、或者我的楼主评论
    assert any(t.startswith('被赞的东西5') for t in all_['texts']) and '评论所在的视频5' in all_['titles'] and any(t.startswith('被回复的那条评论') for t in all_['texts']) and '我写的评论2' in all_['texts'], all_['texts']
    # 点赞的是视频、回复里的弹幕和动态，都不是评论
    assert not any('被赞的东西6' in t or '我发的弹幕' in t or '我的动态' in t for t in all_['texts']) and not all_['busy'], all_['texts']
    assert some['texts'] == ['我刚发的评论'] and again['texts'] == all_['texts'], (some, len(again['texts']))
    assert [g for g in got if isinstance(g, dict) and 'route' in g and 'settings' in g][-1]['route'] == 'video'
    kept = json.loads(next(work.rglob('my-comments.json')).read_text('utf-8')); assert len(kept) == 1 and next(iter(kept.values()))['whole'], kept
    print('我的评论通过：发的当场记下、从赞和回复里找回、搜索、点了过去')


def feedback():
    answers[:] = [429, 500, 200]
    got, _ = play('feedback', [size, call('openSettings', 'feedback', 900), {'shot': 'page.png'}, click('act-feedback-open', 700), note, {'shot': 'open.png'}, click('feedback-idea'), click('feedbackWords'), {'type': '短', 'wait': 100}, click('feedbackYes', 400), note,
        {'type': '了一点，再写几个字', 'wait': 100}, click('feedbackMail'), {'type': '不是邮箱', 'wait': 100}, click('feedbackYes', 400), note, {'key': ESC, 'wait': 400}, note, call('openSettings', 'feedback', 700), click('act-feedback-open', 700), note,
        call('mailTo', 'a@b.cc', 100), click('feedbackYes', 700), note, click('feedbackYes', 700), note, {'shot': 'bad.png'}, click('feedbackYes', 900), note, where])
    first, short, bad, shut, back, busy, wrong, done = personal(got, 'feedback')
    assert first['open'] and first['kind'] == 'bug' and short['note'] == '再多写几个字吧。' and bad['note'].startswith('邮箱格式'), (first, short, bad)
    assert not shut['open'] and back['open'] and back['kind'] == 'idea' and back['text'] == '短了一点，再写几个字' and back['email'] == '不是邮箱', ('草稿要留着', back)
    assert '太快' in busy['note'] and '500' in wrong['note'] and wrong['text'] == back['text'] and not done['open'] and done['text'] == '', (busy, wrong, done)
    assert len(notes) == 3 and notes[2]['kind'] == 'idea' and notes[2]['email'] == 'a@b.cc' and notes[2]['platform'] == 'remaster-x64' and notes[2]['os'] and notes[2]['page'] == 'home', notes
    # 连不上：说清楚，内容不丢，能复制
    fake.env['BILI_MEMO'] = 'http://127.0.0.1:9/feedback'
    got, _ = play('offline', [size, call('feedbackTest', '连不上的时候写的'), note, click('feedbackYes', 6000), note, {'shot': 'offline.png'}])
    assert '连不上' in personal(got, 'feedback')[-1]['note'] and personal(got, 'feedback')[-1]['text'] == '连不上的时候写的', got
    print('反馈通过：类型、字数、邮箱、草稿、太快、出错、连不上')


# 换头图：分三类、先看看再换；自己传的裁成一条，太小的不传
def skin():
    fake.spacing = True
    from PIL import Image
    big = Image.new('RGB', (2400, 1000), (200, 30, 30)); big.paste((30, 200, 30), (0, 500, 2400, 1000)); big.save(work / 'big.png'); Image.new('RGB', (800, 300)).save(work / 'small.png')
    look = {'call': 'skinState', 'print': True}
    got, _ = play('skin', [{'size': [1440, 860], 'wait': 700}, click('account', 3600), call('outsideTo', 'https://space.bilibili.com/1001', 2200), {'shot': 'head.png'}, click('spaceSkin', 1100), look, {'shot': 'skins.png'}, click('skin-2', 500), look, click('skinTab-2', 300), look, click('skinTab-1', 300), click('skinUse-2', 900), look,
        click('spaceSkin', 900), click('skinTab--1', 400), {'shot': 'custom.png'}, call('giveBanner', str(work / 'small.png').replace('\\', '/'), 700), click('skinSave', 700), look, call('giveBanner', str(work / 'big.png').replace('\\', '/'), 900), {'press': [700, 600], 'wait': 60}, {'drag': [700, 500], 'wait': 60}, {'drag': [700, 100], 'wait': 60}, {'release': [700, 100], 'wait': 200}, look, {'shot': 'mine.png'}, click('skinSave', 1500), look])
    open_, tried, spring, used, small, dragged, done = personal(got, 'skin')
    assert open_['open'] and len(open_['names']) == 9 and open_['preview'] == '' and tried['preview'].endswith('banner-2.png') and spring['names'] == ['头图3', '头图8', '头图13'] and spring['preview'] == '', (open_, tried, spring)
    assert not used['open'] and [f['id'] for p, f in posts if p.endswith('topphoto/set')] == ['2'] and small['open'] and dragged['at'] == 1 and not done['open'], (used, small, dragged, done)
    sent = [f for p, f in posts if p.endswith('topphoto/upload')]; assert len(sent) == 1
    import base64, io
    im = Image.open(io.BytesIO(base64.b64decode(sent[0]['topphoto']))); assert im.size == (2400, 250) and im.format == 'JPEG' and im.getpixel((100, 125))[1] > 150, ('拖到最下面，应该是绿的那半', im.size, im.getpixel((100, 125)))
    print('换头图通过')


# 投稿的网格和列表；音频：点了放、下一首、换页接着放、放不了的说一声、和视频只响一个、从网址点进来
def rows():
    fake.spacing = True
    look = {'call': 'spaceState', 'print': True}; tune = {'call': 'tuneState', 'print': True}
    got, spots = play('rows', [{'size': [1440, 860], 'wait': 700}, call('spaceTo', ['7', 'video'], 2200), {'where': 'film-1'}, click('way-list', 700), {'where': 'film-1'}, {'shot': 'list.png'}, click('way-grid', 500), {'where': 'film-1'},
        call('spaceSub', 'audio', 1500), {'shot': 'songs.png'}, click('song-0', 1800), tune, {'shot': 'tune.png'}, click('tuneNext', 1500), tune, call('go', 'home', 800), tune, click('tuneNext', 900), tune, click('tuneNext', 1500), tune, click('tunePlay', 300), tune, {'wait': 600}, tune, click('tunePlay', 600), tune,
        call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 2500), tune, click('tuneShut', 600), tune, call('outsideTo', 'https://www.bilibili.com/audio/au777?type=2', 1800), tune])
    tiles, lines, back = [[float(v) for v in l.split()[2:]] for l in (work / 'rows.log').read_text('utf-8', 'replace').splitlines() if l.startswith('where film-1 ')]
    assert back == tiles and lines[0] < tiles[0] and lines[2] > tiles[2] * 2, (tiles, lines, back)
    one, two, home, bad, again, stop, still, on, film, shut, link_ = personal(got, 'tune')
    assert one['on'] and one['title'] == '第 1 首歌' and one['ready'] and one['position'] > .3 and two['title'] == '第 2 首歌' and home['position'] > two['position'], (one, two, home)
    assert '放不了' in bad['wrong'] or bad['wrong'], bad
    assert again['title'] == '第 1 首歌' and again['ready'] and not stop['playing'] and abs(still['position'] - stop['position']) < .2 and on['playing'] and on['position'] > still['position'], (again, stop, still, on)
    assert not film['playing'] and film['on'] and not shut['on'] and link_['title'] == '网址点进来的歌' and link_['ready'], (film, shut, link_)
    print('列表样式、音频通过')


parts = dict(skin=skin, rows=rows, block=block, talks=talks, feedback=feedback)
for name in sys.argv[2:] or parts: parts[name]()
assert not trouble, sorted(set(trouble))
