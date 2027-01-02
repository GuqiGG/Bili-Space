"""公告的自动测试，不联网。用法：python tests/news.py [exe]"""
import datetime, json
import fake
from fake import play, server, told, work

fake.env['BILI_NEWS'] = f'http://127.0.0.1:{server.server_port}/news'; day = lambda n: (datetime.date.today() + datetime.timedelta(n)).isoformat()
look = {'call': 'newsState', 'print': True}; size = {'size': [1178, 806], 'wait': 1800}
click = lambda name, wait=900: {'click': name, 'wait': wait}
told[:] = [
    dict(id='first', title='第一条 <b>公告</b>', text='第一行\n第二行', link='https://example.com/group', until=day(3) + 'T23:59:00'),
    dict(id='second', title='第二条', text='带按钮', link=dict(url='https://example.com/a', label='打开官网'), platforms=['remaster'], minVersion='2.0', maxVersion='8'),
    dict(id='today', title='今天到期的还有效', until=day(0)),
    # 下面这些都不该出现
    dict(id='old', title='过期', until=day(-1)), dict(id='low', title='只给旧版', maxVersion='1.9.9'), dict(id='high', title='只给以后的', minVersion='9.0.1'), dict(id='mac', title='别的系统', platforms=['macos']),
    dict(id='坏 id', title='x'), dict(id='empty', title=' '), dict(id='long', title='长' * 40), dict(id='http', title='链接不是 https 的', link='http://example.com', until=day(1)), 'x', None]
got, _ = play('news', [size, look, {'shot': 'news.png'}, click('sheet-1'), look, click('sheet-0'), look, {'key': 0x01000000, 'wait': 900}, look, click('sheet-0'), look])
a, b, c, d, e = got
assert [i['id'] for i in a['items']] == ['first', 'second', 'today', 'http'] and a['items'][3]['link'] == '', a['items']
assert a['open'] and a['title'] == '第一条 <b>公告</b>' and a['brow'] == 'Bili-Space 公告' and a['buttons'] == ['查看详情', '知道了'] and a['seen'] == ['first'], a
assert b['title'] == '第二条' and b['buttons'] == ['打开官网', '知道了'] and c['title'] == '今天到期的还有效' and d['title'] == '链接不是 https 的' and d['buttons'] == ['知道了'] and not e['open'], (b, c, d, e)
opened = [l for l in (work / 'news.log').read_text('utf-8', 'replace').splitlines() if 'https://' in l and not l.startswith('newsState')]; assert len(opened) == 1 and opened[0].endswith('https://example.com/a'), opened
# 看过的不再弹；设置里能再看；新的只弹新的；要不到不出声
got, _ = play('again', [size, look, {'call': 'openSettings', 'arg': 'about', 'wait': 900}, {'shot': 'about.png'}, click('act-news-open', 1200), look]); assert not got[0]['open'] and got[1]['open'] and got[1]['title'].startswith('第一条'), got
told.insert(0, dict(id='new', title='新的一条')); got, _ = play('new', [size, look, click('sheet-0', 700), look]); assert got[0]['title'] == '新的一条' and got[0]['open'] and not got[1]['open'], got
fake.told = None; got, _ = play('down', [size, look]); assert not got[0]['open'] and not got[0]['toast'], got
print('公告通过：弹一次、一条接一条、版本平台日期、两种链接写法、设置里再看、要不到不出声')
