"""首页的网页分区导航栏：每档宽度几列、悬停小菜单、点了去哪、开关。用法：python tests/channels.py [exe]"""
from fake import play
look, where = {'call': 'barState', 'print': True}, {'call': 'whereNow', 'print': True}
tap = lambda name, wait=350: {'click': 'bar-' + name, 'wait': wait}; back = {'call': 'go', 'arg': 'home', 'wait': 350}; size = lambda w, wait=700: {'size': [w, 806], 'wait': wait}
over = lambda name, wait=600: {'move': name, 'wait': wait}
got, _ = play('channels', [size(1444, 1200), look, {'shot': 'c1444.png'}, over('bar-更多'), look, {'shot': 'more.png'}, over('sub-健身', 400), look, {'click': 'sub-健身', 'wait': 400}, where, back, over('bar-番剧'), look, {'click': 'sub-新番时间表', 'wait': 500}, where, back,
    over('bar-直播'), look, {'shot': 'live.png'}, {'move': [700, 700], 'wait': 700}, look, tap('动态'), where, back, tap('热门'), where, back, tap('综艺'), where, back, tap('科技数码'), where, back, tap('直播'), where, back,
    size(1178), look, {'shot': 'c1178.png'}, size(800), look, {'shot': 'c800.png'}, {'call': 'setPref', 'arg': ['theme', 'light'], 'wait': 500}, {'shot': 'light.png'}, {'call': 'setPref', 'arg': ['showChannels', False], 'wait': 400}, look, {'shot': 'off.png'}])
bars, places = [g for g in got if g.get('bar')], [(g['route'], g['here']) for g in got if g.get('where')]
wide, more, still, anime, live, away, mid, small, off = bars
assert wide['shown'] and wide['height'] == 110 and wide['columns'] == 11 and wide['cells'][:6] == ['番剧', '电影', '国创', '电视剧', '综艺', '纪录片'] and len(wide['cells']) == 21, wide
assert more['open'] and more['items'][0] == '动物' and more['items'][-1] == '超高清' and more['lines'] == 4 and still['open'], (more, still)
assert anime['items'] == ['新番时间表', '番剧索引'] and live['items'][:2] == ['全部', '网游'] and len(live['items']) == 12 and not away['open'], (anime, live, away)
assert places == [('zone', {'id': 1017}), ('channel', {'name': 'anime', 'part': 'week'}), ('dynamic', places[2][1]), ('zone', {'id': 'hot'}), ('channel', {'name': 'variety'}), ('zone', {'id': 1012}), ('live', {})], places
assert mid['columns'] == 9 and mid['height'] == 100 and small['columns'] < 9 and small['cell'] >= 59 and not off['shown'], (mid, small, off)
print('分区导航栏通过')
