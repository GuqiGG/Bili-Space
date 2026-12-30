"""动态页的自动测试，用本机的假 B站。用法：python tests/moments.py [exe] [look、write 或 deal]。不写哪一段就几段同时跑。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'moments-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, play, posts, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('look', 'write', 'deal')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.spacing = True
fake.plays = [[('in', '1001')]] * 9

look, size, login = {'call': 'momentsState', 'print': True}, {'size': [1178, 806], 'wait': 1300}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 600}]
go = lambda what={}, wait=1100: {'call': 'momentsTo', 'arg': what, 'wait': wait}
click = lambda name, wait=600: {'click': name, 'wait': wait}
key = lambda code, wait=150, **more: {'key': code, 'wait': wait, **more}
scroll = lambda y, wait=700: {'call': 'momentsScroll', 'arg': y, 'wait': wait}
show = lambda n: [{'call': 'momentsShow', 'arg': n, 'wait': 600}] * 2
back = {'click': 'goBack', 'wait': 700}
def run(name, steps):
    got, spots = play(name, steps); return [g for g in got if 'columns' in g], spots
def sent(part_): return [f for p, f in posts if part_ in p]


# ---- 没登录的热门；登录后的列表、分类、只看一个人、后退、单列
if part == 'look':
    (hot, home, far, video, up, returned, plain, wide), _ = run('look', [size, click('nav-dynamic', 1500), look, *login, go(), look, scroll(2600), scroll(99999, 900), scroll(99999, 900), look,
        scroll(0), click('momentTab-video', 900), look, back, click('up-1', 900), look, back, scroll(800), click('momentName', 900), back, look,
        {'call': 'setPref', 'arg': ['dynamicCards', False], 'wait': 900}, look, {'call': 'setPref', 'arg': ['dynamicCards', True], 'wait': 300}, {'size': [1800, 1000], 'wait': 1000}, look])
    assert hot['count'] == 12 and hot['ups'] == [] and hot['me'] == '', (hot['count'], hot['ups'])
    assert home['count'] == 12 and home['columns'] == 2 and home['me'] == '测试甲' and len(home['ups']) == 15 and home['lives'] == 2, home
    a, b = home['rows'][:2]; assert a['y'] == b['y'] and a['tall'] == b['tall'] == max(a['need'], b['need']) and b['x'] > a['x'], ('同一行一样高', a, b)
    assert far['count'] >= 32 and far['live'] < 14, ('往下滚要接着来，滚走的要拆掉', far['count'], far['live'])
    assert video['what'] == {'kind': 'video'} and video['count'] == 10 and up['what'] == {'up': '6001'} and up['count'] == 4 and {r['name'] for r in up['rows'] if r} == {'朋友 1'}, (video['what'], up['what'], up['count'])
    assert returned['route'] == 'dynamic' and returned['y'] == 800, ('从主页退回来要停在原处', returned['route'], returned['y'])
    assert plain['columns'] == 1 and plain['third'] and not plain['cards'] and wide['columns'] == 4, (plain['columns'], plain['third'], wide['columns'])

# ---- 发动态、转发、评论
if part == 'write':
    (asked_, done, news, shared, still, talked), _ = run('write', [size, *login, go(), click('publishTopic', 700), {'type': '猫', 'wait': 800}, click('topic-1', 500), click('publishTitle', 200), {'type': '标题', 'wait': 100},
        click('publishWords', 300), {'type': '你好 [doge] ', 'wait': 100}, {'type': '@', 'wait': 900}, key(0x01000004, 300), {'type': '在吗', 'wait': 200}, click('publishGear', 500), click('rangeWho', 400), click('rangeMe', 500),
        click('publishFire', 700), {'shot': 'rules.png'}, look, click('rulesYes', 400), {'wait': 300}, look, {'wait': 3200}, look,
        *show(0), click('momentShare', 700), {'type': '转一下', 'wait': 200}, click('forwardFire', 600), look, {'wait': 1800}, look, click('momentTalk', 1300), {'shot': 'talk.png'}, scroll(500), click('talkInput', 400), {'type': '好看', 'wait': 200}, click('talkSend', 800), look, {'shot': 'said.png'}])
    first, second = sent('create/dyn'); req = first['dyn_req']
    assert not [1 for p, f in posts if 'create' in p][2:] and req['scene'] == 2 and req['content']['title'] == '标题' and req['topic'] == dict(id=101, name='猫话题 1', from_source='dyn.web.list', from_topic_id=0) and req['option']['private_pub'] == 1, req
    words = req['content']['contents']; assert ''.join(w['raw_text'] for w in words).startswith('你好 [doge] @') and [w['type'] for w in words if w['type'] == 2] == [2] and all(w['biz_id'] for w in words if w['type'] == 2), words
    assert news['ids'][0] == '6666', ('发完要出现在最上面', news['ids'][:2])
    assert second['dyn_req']['scene'] == 4 and second['web_repost_src'] == {'dyn_id_str': shared['rows'][0]['id'] if shared['rows'][0] else '6666'} and second['dyn_req']['content']['contents'] == [dict(raw_text='转一下', type=1, biz_id='')], second
    assert still['y'] == shared['y'] and still['rows'][0]['shares'] == 2416 and still['rows'][0]['panel'] == '', ('转发完不能跳走', still['y'], still['rows'][0])
    reply = sent('/x/v2/reply/add'); assert len(reply) == 1 and reply[0]['message'] == '好看' and reply[0]['type'] == '17', reply
    assert any(q.get('type') == '17' and 'pagination_str' in q for q in asked), '动态的评论区要用自己的类型'

# ---- 点赞、三个点、举报、投票、预约、删除
if part == 'deal':
    (liked, dropped, voted, kept, gone), _ = run('deal', [size, *login, go(), scroll(300), click('momentLike'), look, click('momentDots', 500), {'shot': 'dots.png'}, click('dot-THREE_POINT_FOLLOWING', 700), look,
        click('momentDots', 500), click('dot-THREE_POINT_REPORT', 600), click('momentReason-4', 200), {'shot': 'report.png'}, click('momentReportYes', 700),
        *show(9), click('momentVote', 900), click('vote-1', 200), click('vote-3', 200), click('vote-2', 200), {'shot': 'vote.png'}, click('voteFire', 700), look, click('modalClose', 500), *show(11), click('momentExtra', 700), {'shot': 'kept.png'}, look,
        *show(9), {'call': 'momentsDots', 'arg': 9, 'wait': 600}, click('dot-THREE_POINT_DELETE', 600), {'shot': 'drop.png'}, click('askYes', 900), look])
    assert liked['rows'][0]['liked'] and liked['rows'][0]['likes'] == 231029 and sent('thumb') == [dict(dyn_id_str='5000', up=1, spmid='333.1365.0.0')], (liked['rows'][0], sent('thumb'))
    assert not dropped['rows'][0]['followed'] and sent('/x/relation/modify')[0]['act'] == '2' and sent('/x/relation/modify')[0]['fid'] == '6000', dropped['rows'][0]
    r = sent('dynamic_report')[0]; assert (r['accused_uid'], r['dynamic_id'], r['reason_type']) == ('6000', '5000', '4'), r
    v = sent('do_vote')[0]; assert v['vote_id'] == 77 and v['votes'] == [1, 3], ('最多选两项，第三下不算', v)
    k = sent('reserve/click')[0]; assert k['reserve_id'] == 88 and k['cur_btn_status'] == 1 and k['dynamic_id_str'] == '5011', k
    assert sent('operate/remove') == [dict(dyn_id_str='1', dyn_type=2, rid_str='1')] and '5009' in kept['ids'] and gone['shown'] == kept['shown'] - 1, (sent('operate/remove'), kept['shown'], gone['shown'])

assert not trouble, sorted(set(trouble))
print('通过：' + dict(look='动态列表：热门、分类、只看一个人、接着来、单列和宽窗口', write='发动态、转发、动态的评论', deal='点赞、取消关注、举报、投票、预约、删除')[part])
