"""历史和稍后再看的自动测试，用本机的假 B站。用法：python tests/shelf.py [exe] [past 或 later]。不写哪一段就两段同时跑。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'shelf-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, play, posts, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('past', 'later')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.spacing = True
fake.plays = [[('in', '1001')]] * 9

look = {'call': 'historyState' if part == 'past' else 'laterState', 'print': True}
size, login = {'size': [1178, 806], 'wait': 1300}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 600}]
go = lambda what={}, wait=900: {'call': 'shelfTo', 'arg': ['history' if part == 'past' else 'watchlater', what], 'wait': wait}
click = lambda name, wait=600: {'click': name, 'wait': wait}
key = lambda code, wait=600: {'key': code, 'wait': wait}
scroll = lambda y, wait=600: {'call': 'shelfScroll', 'arg': y, 'wait': wait}
back = {'click': 'goBack', 'wait': 700}
ENTER = 0x01000004
def run(name, steps):
    got, spots = play(name, steps); return [g for g in got if 'past' in g or 'later' in g], spots
def sent(path): return [{k: v for k, v in f.items() if k not in ('csrf', 'csrf_token')} for p, f in posts if p == path]


if part == 'past':
    (guest, home, live, returned, far, played, stopped, one, batch, less, sift, found, off, wiped), spots = run('past', [size, click('nav-history', 900), look, *login, go(), {'where': 'mark-0'}, {'where': 'mark-1'}, look, click('history-live', 800), look, back, look, scroll(99999, 900), scroll(99999, 900), scroll(99999, 900), look,
        scroll(0), click('past0-1', 1700), look, back, look, click('drop-past0-2', 700), look, click('historyManage', 300), click('past0-0', 200), click('past0-1', 200), look, click('historyDrop', 500), click('sureYes', 800), look,
        click('historySift', 500), click('length-1', 700), click('device-2', 700), look, go(), click('seekGo', 500), {'type': '历史 12', 'wait': 100}, key(ENTER, 900), look, go(), click('historyRecord', 500), click('sureYes', 500), look, click('historyWipe', 500), click('sureYes', 900), look])
    assert guest['guest'] and guest['route'] == 'history' and home['groups'][:2] == [5, 6] and sum(home['groups']) >= 20 and home['columns'] == 3 and home['recording'], (guest['guest'], home['groups'])
    assert home['first']['badge'] == '番剧' and home['first']['note'].startswith('今天') and home['first']['device'] == 'desktop' and home['first']['right'] == '00:30/01:40', home['first']
    assert spots['mark-0'][1] < spots['mark-1'][1] and spots['mark-1'][1] > 700, ('下一段的名字先挂在最下面', spots)
    assert live['what'] == {'type': 'live'} and live['first']['kind'] == 'live' and live['first']['grey'] and returned['what'] == {}, (live['what'], live['first'])
    assert sum(far['groups']) == 60 and far['done'] and far['groups'][4] > 0, ('滚到底要全部接上', far['groups'], far['done'])
    assert played['route'] == 'video' and played['video'] == fake.bv(1) and played['cid'] == '20001' and stopped['route'] == 'history', (played['route'], played['video'], played['cid'])
    assert sum(one['groups']) == sum(stopped['groups']) - 1 and batch['managing'] and batch['picked'] == 2 and sum(less['groups']) == sum(one['groups']) - 2 and not less['managing'], (stopped['groups'], one['groups'], batch['picked'], less['groups'])
    assert sent('/x/v2/history/delete') == [{'kid': 'archive_10002'}, {'kid': 'pgc_10000,archive_10001'}], sent('/x/v2/history/delete')
    q = [a for a in asked if 'device_type' in a]; assert sift['what'] == {'length': 1, 'device': 2} and any(a['arc_max_duration'] == '599' and a['device_type'] == '2' for a in q) and all(c['device'] == 'phone' for c in [sift['first']]), (sift['what'], q[-3:])
    assert found['what'] == {'word': '历史 12'} and sum(found['groups']) == 1 and q[-1]['keyword'] == '历史 12', (found['what'], found['groups'])
    assert not off['recording'] and sent('/x/v2/history/shadow/set') == [{'switch': 'true'}] and sent('/x/v2/history/clear') == [{'business': ''}] and sum(wiped['groups']) == 0, (off['recording'], sent('/x/v2/history/shadow/set'), wiped['groups'])

if part == 'later':
    (home, played, stopped, plain, unseen, sift, found, early, rows, far, one, batch, moved, whole, wiped), _ = run('later', [size, *login, click('watchlater', 1200), look, click('later-1', 1700), look, back, look, {'call': 'setPref', 'arg': ['watchlaterOpen', 'video'], 'wait': 100}, click('later-1', 1700), look, back,
        click('laterSeen-true', 800), look, go(), click('laterSift', 500), click('laterLength-2', 800), look, go(), click('seekGo', 500), {'type': '稍后 12', 'wait': 100}, key(ENTER, 900), look, go(), click('laterOrder', 500), click('laterOrder-1', 900), look, go(), click('laterMode', 600), look, click('laterMode', 500),
        scroll(99999, 900), scroll(99999, 900), look, scroll(0), click('drop-later-0', 700), look, click('laterManage', 300), click('later-0', 200), click('later-1', 200), look, click('laterMove', 800), click('into-1', 200), click('intoYes', 900), look, click('laterPlay', 1700), look, back, click('laterWipe', 500), click('sureYes', 800), look])
    assert home['cards'] == 20 and home['count'] == 45 and home['columns'] == 4 and home['first']['date'] and home['first']['right'] == '01:40', (home['cards'], home['count'])
    assert played['video'] == fake.bv(1) and played['queue'] == 44 and stopped['route'] == 'watchlater' and plain['video'] == fake.bv(1) and plain['queue'] == 0, ('右边的列表要是整份，去掉失效的', played['queue'], plain['queue'])
    assert unseen['what'] == {'unseen': True} and unseen['count'] < 45 and sift['what'] == {'length': 2} and sift['count'] == 3 and found['count'] == 1 and early['first']['key'] == '11044', (unseen['count'], sift['count'], found['count'], early['first']['key'])
    assert rows['listed'] and far['cards'] == 45 and far['done'], (rows['listed'], far['cards'])
    assert one['cards'] == 44 and batch['picked'] == 2 and moved['cards'] == 42 and moved['count'] == 42, (one['cards'], batch['picked'], moved['cards'], moved['count'])
    assert sent('/x/v2/history/toview/v2/dels') == [{'resources': '11000'}] and sent('/x/v2/history/toview/move') == [{'resources': '11001,11002', 'tar_media_id': '901'}] and sent('/x/v2/history/toview/clear') == [{'clean_type': '2'}], [p for p in posts if 'toview' in p[0]]
    assert whole['queue'] == 41 and wiped['route'] == 'watchlater', whole['queue']

assert not trouble, sorted(set(trouble))
print('通过：' + dict(past='历史：分段、分类、筛选、搜索、删除、停止记录、清空', later='稍后再看：列表、筛选、排序、整份播放、删除、移动、清除')[part])
