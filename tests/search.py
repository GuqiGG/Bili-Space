"""搜索的自动测试，用本机的假 B站。用法：python tests/search.py [exe] [box 或 page]。不写哪一段就两段同时跑。"""
import os, subprocess, sys, time
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'search-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, play, posts, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('box', 'page', 'more')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.plays = [[('in', '1001')]] * 9

look, size = {'call': 'searchState', 'print': True}, {'size': [1178, 806], 'wait': 1300}
find = lambda term, wait=900: {'call': 'searchFor', 'arg': term, 'wait': wait}
click = lambda name, wait=900: {'click': name, 'wait': wait}
key = lambda code, wait=120: {'key': code, 'wait': wait}
scroll = lambda y, wait=500: {'call': 'searchScroll', 'arg': y, 'wait': wait}
UP, DOWN, ENTER, ESC, BACK, END = 0x01000013, 0x01000015, 0x01000004, 0x01000000, 0x01000003, 0x01000011
# 假 B站收到的搜索，去掉每次都一样的
def sent(): return [{k: v for k, v in q.items() if k in ('keyword', 'search_type', 'page', 'order', 'duration', 'pubtime_begin_s', 'pubtime_end_s', 'dynamic_offset', 'category_id', 'order_sort', 'user_type')} for q in asked if 'keyword' in q]


def run(name, steps):
    got, spots = play(name, steps); return [g for g in got if 'hints' in g], spots


# ---- 搜索框：历史、联想、键盘
if part == 'box':
    (empty, typed, chosen, past, again, none, broken, many, few), _ = run('box1', [size, click('searchInput', 400), look, {'type': '原神', 'wait': 700}, look, key(DOWN), key(DOWN), key(ENTER, 900), look,
        click('searchInput', 300), key(END), *[key(BACK, 40)] * 4, {'wait': 300}, look, click('past-0', 800), look,
        click('searchInput', 200), key(END), *[key(BACK, 40)] * 4, {'type': '没有的', 'wait': 600}, look, *[key(BACK, 40)] * 3, {'type': '坏的', 'wait': 600}, look, key(ESC, 300),
        *[find(f'词 {n}', 250) for n in range(8)], find('C++ & 50%?=#', 700), click('searchInput', 200), key(END), *[key(BACK, 30)] * 12, {'wait': 300}, {'shot': 'past.png'}, click('pastMore', 300), look, click('pastDrop-1', 300), look])
    assert empty['panel'] and empty['history'] == [] and empty['hints'] == [], empty
    assert typed['hints'] == ['原神' + x for x in ('', '报告', '音乐', '大结局', '女角色', '七', '八', '九')], typed['hints']
    assert chosen['term'] == '原神报告' and chosen['box'] == '原神报告' and chosen['history'] == ['原神报告'] and not chosen['panel'] and chosen['route'] == 'search', chosen
    assert past['panel'] and past['box'] == '' and past['hints'] == [] and again['term'] == '原神报告' and again['history'] == ['原神报告'], (past, again['history'])
    assert none['note'] == '暂无建议' and broken['note'] == '暂时无法获取建议', (none['note'], broken['note'])
    assert many['history'][:3] == ['C++ & 50%?=#', '词 7', '词 6'] and few['history'][:2] == ['C++ & 50%?=#', '词 6'], (many['history'], few['history'])
    assert sent()[-1]['keyword'] == 'C++ & 50%?=#', sent()[-1]
    # 边打字边问，不能每个字都问一次
    words = [q['term'] for q in asked if 'term' in q]; assert words.count('原神') == 1 and len(words) <= 8, words
    (kept, wiped), _ = run('box2', [size, click('searchInput', 400), look, click('pastClear', 300), look])
    assert kept['history'] == few['history'] and wiped['history'] == [] and wiped['panel'], ('关掉再开，历史要还在', kept['history'], wiped['history'])

# ---- 结果页：标签、排序、筛选、翻页、后退
if part == 'page':
    (first, video, sorted_, long_, week, paged, back, front, ranged, opened, returned), _ = run('page', [size, click('account', 3600), {'move': [500, 780], 'wait': 700}, find('原神', 1200), look, click('find-video'), look, click('order-click'), look, click('moreFilter', 400), click('long-2'), look, click('days-7'), look,
        scroll(99999), click('pageNext'), look, {'click': 'goBack', 'wait': 500}, look, {'click': 'goForth', 'wait': 500}, look,
        scroll(0), click('dayFrom', 400), {'shot': 'day.png'}, click('monthPrev', 200), click('pick-10', 150), click('pick-5', 150), click('daySure'), look,
        scroll(300), look, click('result-6', 1800), {'shot': 'video.png'}, {'click': 'goBack', 'wait': 600}, look])
    assert first['tab'] == 'all' and first['rows'] == 30 and first['pages'] == 34 and first['user'] == '用户 1' and first['events'] == 2 and first['follows'] == {'5001': False}, first
    assert first['counts'] == dict(video=1000, bangumi=0, pgc=1, live=58, article=1000, user=36) and first['first'].startswith('第 0 个原神结果 & <b>'), (first['counts'], first['first'])
    assert (video['tab'], video['rows']) == ('video', 30) and sorted_['order'] == 'click' and long_['duration'] == 2 and week['days'] == 7, (video['tab'], sorted_['order'], long_['duration'], week['days'])
    assert paged['page'] == 2 and paged['first'].startswith('第 30 个') and paged['y'] == 0, ('第二页要接着第一页', paged['page'], paged['first'])
    assert back['page'] == 1 and back['days'] == 7 and back['first'].startswith('第 0 个') and front['page'] == 2, (back['page'], front['page'])
    q = sent(); assert 'search_type' not in q[0] and q[1]['search_type'] == 'video' and q[2]['order'] == 'click' and q[3]['duration'] == '2', q[:4]
    assert int(q[4]['pubtime_end_s']) - int(q[4]['pubtime_begin_s']) == 7 * 86400 - 1 and q[5]['page'] == '2' and q[5]['dynamic_offset'] == '30', q[4:6]
    # 后退、前进用留着的结果，不再去要
    assert len(q) == 7 and int(q[6]['pubtime_end_s']) - int(q[6]['pubtime_begin_s']) == 6 * 86400 - 1 and time.localtime(int(q[6]['pubtime_begin_s'])).tm_mday == 5 and ranged['page'] == 1, ('日期倒着点也要对', len(q), q[-1])
    assert opened['y'] == 300 and returned['route'] == 'search' and returned['y'] == 300 and returned['days'] == -1, ('从视频退回来要停在原处', opened['y'], returned['y'])

# ---- 其余几类，和出错的时候
if part == 'more':
    (users, asc, followed, live, hosts, read, films, gate, wrong, empty, little, later), _ = run('more', [size, click('account', 3600), {'move': [500, 780], 'wait': 700}, find('原神', 1100), click('find-user'), look, click('order-fans-up'), look, click('follow-5003', 500), look,
        click('find-live'), look, click('moreHosts'), look, click('find-article'), click('moreFilter', 400), click('zone-1'), look, click('find-pgc'), click('pickPart', 500), {'shot': 'parts.png'}, click('part-1', 300), look,
        find('验证'), click('find-video'), look, {'where': 'searchWeb'}, find('出错'), look, find('没有这个'), look, find('少'), look, {'move': 'result-1', 'wait': 500}, click('searchLater', 500), look])
    assert users['rows'] == 36 and users['follows']['5002'] and not users['follows']['5003'] and asc['order'] == 'fans-up' and followed['follows']['5003'], (users['rows'], asc['order'])
    assert live['people'] == 6 and live['rows'] == 30 and hosts['kind'] == 'host' and hosts['people'] == 42, (live['people'], live['rows'], hosts['people'])
    assert read['zone'] == 1 and read['rows'] == 20 and films['rows'] == 12, (read['zone'], read['rows'], films['rows'])
    q = {(s.get('search_type'), s['keyword'], s.get('order')): s for s in sent()}
    assert q['bili_user', '原神', 'fans']['order_sort'] == '1' and any(s.get('category_id') == '1' for s in sent()) and ('live_user', '原神', 'online') in q, list(q)
    assert gate['gate'] and not gate['empty'] and wrong['problem'] == '哎呀！好像加载失败了>.<' and empty['empty'] and not empty['gate'], (gate, wrong['problem'], empty['empty'])
    assert little['rows'] == 7 and little['pages'] == 1 and later['laters'] == {fake.bv(1): True}, (little['rows'], little['pages'], later['laters'])
    acts = [(p, f.get('fid') or f.get('aid')) for p, f in posts if 'modify' in p or 'toview' in p]; assert acts == [('/x/relation/modify', '5003'), ('/x/v2/history/toview/add', '10001')], acts

assert not trouble, sorted(set(trouble))
print('通过：' + dict(box='搜索历史、联想、键盘选择', page='搜索结果：标签、排序、筛选、翻页、后退', more='用户、直播、专栏、影视、要验证、出错、没结果')[part])
