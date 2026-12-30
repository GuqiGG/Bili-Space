"""启动画面、视频加载的小电视、暂停图标。用法：python tests/marks.py [exe]"""
import threading, time
import fake
from fake import bv, nodes, play, saving, server, stock, work
fake.films(); base = f'http://127.0.0.1:{server.server_port}/node'
for n in ('80', 'a'): stock[n + '.mp4'] = (work / f'{n}.m4s').read_bytes()
one = lambda name: [f'{base}/slow/{name}.mp4']
saving['data'] = dict(quality=80, support_formats=[], dash=dict(video=[dict(id=80, codecs='avc1.64001F', codecid=7, bandwidth=1000, baseUrl=one('80')[0], backupUrl=[])], audio=[dict(id=30280, codecs='mp4a.40.2', bandwidth=100, baseUrl=one('a')[0], backupUrl=[])]))
nodes['slow'] = dict(delay=4)
load, splash = {'call': 'loadState', 'print': True}, {'call': 'splashState', 'print': True}
got, _ = play('marks', [{'size': [1178, 806], 'wait': 1500}, {'call': 'splashNow', 'wait': 450}, splash, {'shot': 'splash.png'}, {'click': [300, 500], 'wait': 1500}, splash, {'call': 'report', 'print': True},
    {'call': 'outsideTo', 'arg': 'https://www.bilibili.com/video/' + bv(1), 'wait': 1300}, load, {'shot': 'load.png'}, {'call': 'videoState', 'until': {'ready': True}, 'limit': 150, 'wait': 700}, load, {'call': 'askMode', 'arg': 'normal'}, {'key': 0x20, 'wait': 500}, {'shot': 'pause.png'}, load, {'key': 0x20, 'wait': 300}, {'shot': 'go.png'}])
on, off, page, wait, done, paused = got
assert on['on'] and not off['on'] and page['route'] == 'home', ('启动画面没自己走，或者点穿了', on, off, page['route'])
assert wait['shown'] and wait['face'] and not done['shown'] and not paused['on'], (wait, done, paused)
print('启动画面、加载小电视、暂停图标通过')
