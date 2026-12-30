"""评论、动态、消息里的蓝字点了去哪：能在软件里开的一个都不许跑到浏览器。用法：python tests/links.py [exe]。不联网，不碰真账号。"""
import urllib.parse
import fake
from fake import bv, dead, movie, play, seen, shorts, trouble, work

fake.films()
fake.plays = [[('in', '1001')]]
where = {'call': 'whereNow', 'print': True}
word = urllib.parse.quote('罗技 鼠标')
shorts.update(film='https://www.bilibili.com/video/' + bv(6) + '?share_source=copy_web&t=8', shop='https://evil.example/', word=f'https://search.bilibili.com/all?keyword={word}')
V = 'https://www.bilibili.com/video/'
# 地址，该去哪一页，那一页的内容里该有什么
cases = [
    (f'https://search.bilibili.com/all?from_source=webcommentline_search&keyword={word}&seid=1', 'search', dict(term='罗技 鼠标', tab='all')), (f'//search.bilibili.com/video?keyword={word}', 'search', dict(tab='video')),
    (f'bilibili://search?keyword={word}', 'search', dict(term='罗技 鼠标')), ('https://search.bilibili.com/all?keyword=C%2B%2B', 'search', dict(term='C++')), (f'https://b23.tv/word', 'search', dict(term='罗技 鼠标')),
    (V + bv(2), 'video', dict(bvid=bv(2))), (f'//www.bilibili.com/video/{bv(3)}/?spm_id_from=333', 'video', dict(bvid=bv(3))), (f'https://m.bilibili.com/video/{bv(4)}', 'video', dict(bvid=bv(4))), (f'https://b23.tv/{bv(10)}', 'video', dict(bvid=bv(10))),
    ('https://b23.tv/film', 'video', dict(bvid=bv(6))), (V + 'av10007', 'video', dict(bvid=bv(7))), ('bilibili://video/10011', 'video', dict(bvid=bv(11))), (V + bv(2) + '?p=2', 'video', dict(bvid=bv(2), cid='20102')), (f'https://www.bilibili.com/{bv(8)}', 'video', dict(bvid=bv(8))),
    (f'https://www.bilibili.com/festival/2026bnj?bvid={bv(9)}', 'video', dict(bvid=bv(9))), ('https://space.bilibili.com/7?from=x', 'space', dict(mid='7')), ('mid:77', 'space', dict(mid='77')),
    ('https://www.bilibili.com/opus/2000000000000000001', 'opus', dict(id='2000000000000000001')), ('https://www.bilibili.com/bangumi/play/ep1001', 'video', dict(ep='1001')), ('https://live.bilibili.com/21', 'live', dict(room='21'))]
steps = [{'size': [1178, 806], 'wait': 400}, {'call': 'outsideTo', 'arg': V + bv(1), 'wait': 1500}, where]
for url, *_ in cases: steps += [{'call': 'talkFollow', 'arg': url, 'wait': 900}, where]
# 正在放的视频只跳时间，不重开；认不出的才用浏览器；短链接指到外面也不跟过去
steps += [{'call': 'talkFollow', 'arg': V + bv(1), 'wait': 2500}, where, {'call': 'talkFollow', 'arg': V + bv(1) + '?t=20', 'wait': 1200}, where, *[{'call': 'talkFollow', 'arg': u, 'wait': 700} for u in ('https://b23.tv/shop', 'https://example.com/a')], where, {'call': 'talkFollow', 'arg': 'https://www.bilibili.com/blackboard/x.html', 'wait': 900}, where,
    {'call': 'talkHtml', 'arg': dict(message='这个 罗技鼠标 和 https://b23.tv/abc 不错 ' + bv(3), jump_url={'罗技鼠标': dict(title='罗技鼠标', pc_url='', app_url_schema='bilibili://search?keyword=x'), 'https://b23.tv/abc': dict(title='一个视频的标题', pc_url='https://www.bilibili.com/video/' + bv(6))}), 'print': True}]
got, _ = play('links', steps)
for (url, route, inside), state in zip(cases, got[1:]):
    assert state['route'] == route and all(str(state['here'].get(k)) == v for k, v in inside.items()), (url, route, inside, state)
before, jumped, still, web, words = got[len(cases) + 1:]
assert before['here']['bvid'] == bv(1) and jumped['steps'] == before['steps'] and 19 <= jumped['at'] <= 24 and still['route'] == 'video', (before, jumped, still)
assert 'search.bilibili.com/all?keyword=%E7%BD%97' in words['html'] and '一个视频的标题' in words['html'] and words['html'].count(V + bv(6)) == 1 and words['html'].count(V + bv(3)) == 1, words
out = [l.split(' ', 1)[1] for l in (work / 'links.log').read_text('utf-8', 'replace').splitlines() if 'https://' in l and not l.startswith(('whereNow', 'talkHtml')) and l.split(' ', 1)[-1].startswith('https://')]
assert out == ['https://b23.tv/shop', 'https://example.com/a'] and web['route'] == 'site', out
assert not trouble, sorted(set(trouble))
print(f'蓝字通过：{len(cases)} 种地址都在软件里开，只有认不出的 {len(out)} 个用浏览器')
