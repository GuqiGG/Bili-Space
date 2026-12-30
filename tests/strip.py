"""顶栏分区展开、收回。用法：python tests/strip.py [exe]。每隔几十毫秒看一眼：停下来看不到的字，动的时候也不许露；两排字不许叠在一起。"""
import fake
from fake import play
look = {'call': 'stripState', 'print': True, 'wait': 25}; to = lambda on: {'call': 'stripTo', 'arg': on, 'wait': 10}
picked = lambda ids: {'call': 'setPref', 'arg': ['categorySelection', ids], 'wait': 300}
for name, ids, size in (('user', [0, 1, 2, 3, 4, 13, 14, 16], [1280, 820]), ('all', list(range(18)), [1178, 806]), ('few', [0, 1, 3], [1178, 806])):
    got, _ = play(name, [{'size': size, 'wait': 800}, picked(ids), to(True), *[look] * 30, {'wait': 1500}, look, {'shot': f'{name}.png'}, to(False), *[look] * 24, {'wait': 700}, look, to(True), {'wait': 120}, to(False), *[look] * 10, {'wait': 900}, look])
    rest, wide = got[30], got[30]['wide']; shown = {w['text'] for w in rest['words'] if w['rest'] < wide - 21}; assert not rest['busy'] and rest['nav'] == 0 and len(shown) >= min(3, len(ids)), rest
    if name == 'user': assert len(shown) == 8 and max(w['right'] for w in rest['words']) <= wide, ('八个应该挤一挤就放得下', rest)
    for s in got[:30] + got[31:55]:
        late = {w['text'] for w in s['words']} - shown; assert not s['busy'] or not late, ('动的时候露出了停下来看不到的字', late, s)
        assert s['nav'] < .35 or all(w['o'] < .35 or w['x'] + 20 < 0 for w in s['words']), ('两排字叠在一起', s)
    assert not got[55]['busy'] and got[55]['nav'] == 1 and not got[-1]['open'] and got[-1]['nav'] == 1, (got[55], got[-1])
print('分区展开收回通过：八个挤得下、十八个、三个；不闪现、不叠字、来回快点也收得住')
