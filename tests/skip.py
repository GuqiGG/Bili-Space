"""跳过恰饭、藏起精选按钮的自动测试，用本机的假 B站。用法：python tests/skip.py [exe]"""
import fake
from fake import asked, bv, play, trouble
fake.films()
fake.plays = [[('in', '1001')]] * 9
page, film = {'call': 'report', 'print': True}, {'call': 'videoState', 'print': True}
pref = lambda k, v: {'call': 'setPref', 'arg': [k, v], 'wait': 200}
watch = lambda n, wait: {'call': 'watch', 'arg': dict(bvid=bv(n), aid=10000 + n, cid=20000 + n, title=f'第 {n} 个'), 'wait': wait}
got, spots = play('skip', [{'size': [1178, 806], 'wait': 1500}, pref('playerAuto', True), watch(1, 4500), film, {'call': 'go', 'arg': 'home', 'wait': 500}, pref('sponsorCommunityLookup', True), watch(2, 300), watch(1, 4500), film, {'shot': 'skip.png'}, {'click': 'skipUndo', 'wait': 2500}, film,
    pref('sponsorSelfPromo', True), {'call': 'videoSeek', 'arg': 13.5, 'wait': 2500}, film, watch(2, 5000), film, {'call': 'go', 'arg': 'home', 'wait': 400}, {'call': 'headerState', 'print': True}, pref('headerSwipe', False), {'wait': 300}, {'call': 'headerState', 'print': True}, pref('headerSwipe', True),
    watch(1, 1200), {'click': 'nav-dynamic', 'wait': 1500}, {'call': 'headerLine', 'print': True}, {'call': 'go', 'arg': 'home', 'wait': 900}, {'call': 'headerLine', 'print': True}])
*got, line1, line2 = got
off, jumped, undone, own, other, bar, bare = got
assert line1['route'] == 'dynamic' and 0 <= line1['off'] < 1 and 0 <= line2['off'] < 1, ('从视频页出来，粉线要在当前那一项下面', line1, line2)
looks = [a for a in asked if 'skip' in a]
assert off['position'] < 6, ('没开的时候不能跳', off['position'])
assert jumped['position'] >= 9, ('要跳到 9 秒以后', jumped['position'])
assert 2 <= undone['position'] < 8.9, ('撤销要回到开头，而且不再跳', undone['position'])
assert own['position'] >= 19, ('自我推广也要跳', own['position'])
assert other['position'] < 7, ('没有广告的视频不能跳', other['position'])
assert looks and all(bv(1) not in a['skip'] for a in looks) and [a for a in looks if 'videoID' in a], looks
assert not any(a.get('videoID') for a in looks[:1]), '没开自我推广时不能把视频编号发出去'
assert '精选' in bar and '精选' not in bare and len(bare) == len(bar) - 1, (bar, bare)
assert not trouble, sorted(set(trouble))
print('通过：跳过恰饭、撤销、自我推广、藏起精选按钮、顶栏的粉线')
