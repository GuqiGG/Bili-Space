"""插件市场：用真的服务端代码（Web_ver/plugin-server）在本机开一个，不连外面的。要有 Node。用法：python tests/market.py [exe] [shop|send|old]"""
import http.server, json, pathlib, shutil, subprocess, sys, threading, urllib.error, urllib.request
import fake
from fake import play, work
root = pathlib.Path(__file__).resolve().parents[1]
OTHER = 'b' * 64; look = {'call': 'marketState', 'print': True}
call = lambda name, arg=None, wait=300, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
click = lambda name, wait=500: {'click': name, 'wait': wait}
open_ = [{'size': [1240, 860], 'wait': 600}, call('openSettings', 'plugins', 700)]
states = lambda got: [g for g in got if isinstance(g, dict) and g.get('market')]


class Shop:
    def __enter__(self):
        self.data = work / 'market-data'; shutil.rmtree(self.data, ignore_errors=True)
        code = f"import('{(root / 'Web_ver/plugin-server/server.mjs').as_uri()}').then(m=>{{const s=m.createServer({{dataDir:{json.dumps(str(self.data))},uploadsPerHour:100,log(){{}}}});s.listen(0,'127.0.0.1',()=>console.log(s.address().port))}})"
        self.run = subprocess.Popen(['node', '-e', code], stdout=subprocess.PIPE, text=True); self.base = f'http://127.0.0.1:{int(self.run.stdout.readline())}/plugins'
        fake.env['BILI_MARKET'] = self.base; [shutil.rmtree(work / d, ignore_errors=True) for d in ('plugins',)]; [(work / f).unlink(missing_ok=True) for f in ('plugins.json', 'market-key.bin')]; return self
    def __exit__(self, *_): self.run.kill(); self.run.wait()
    def ask(self, method='GET', path='', body=None, key=''):
        r = urllib.request.Request(self.base + path, json.dumps(body).encode() if body else None, {'Authorization': 'Bearer ' + key} if key else {}, method=method)
        try: return json.loads(urllib.request.urlopen(r, timeout=5).read())
        except urllib.error.HTTPError as e: return json.loads(e.read())
    def put(self, id, name, version='1.0.0', grants=(), code="api.log('你好');\n", web=False): r = self.ask('POST', '', dict(id=id, name=name, description=f'{name} 的简介，写得清楚一点', version=version, author='别人', code=code, **({} if web else dict(({'for': 'remaster'}), grants=list(grants)))), OTHER); assert 'error' not in r, r


# 看、搜、装、要权限的先问、更新、举报；旧版的插件不出现；自己导入的同名插件不会被换掉
def shop():
    with Shop() as s:
        s.put('web-one', '旧版插件', web=True); s.put('hello', '打招呼'); s.put('netty', '要连网的', grants=['network']); s.put('taken', '撞了编号的')
        (work / 'taken.js').write_text('// @id taken\n// @name 我自己的\n// @version 0.1\napi.log("我的");\n', 'utf-8')
        first, _ = play('shop', open_ + [call('takePlugin', (work / 'taken.js').as_uri(), 500), click('pluginTab-1', 1000), look, {'shot': 'shop.png'}, click('marketGet-hello', 900), look, click('marketGet-netty', 900), look, {'shot': 'grant.png'}, {'key': 0x01000000, 'wait': 300},
            click('marketWords', 200), {'type': '连网'}, {'wait': 900}, look, click('marketReport-netty', 200), click('marketWhy-netty', 100), {'type': '这个不好用'}, click('marketTell-netty', 700), look, click('marketGuide', 400), look, {'shot': 'guide.png'}])
        seen, had, asks, found, told, guide = states(first); ids = [i['id'] for i in seen['items']]
        assert sorted(ids) == ['hello', 'netty', 'taken'] and seen['ready'], ('旧版的不该出现', ids)
        assert 'hello:1.0.0:true:true' in had['plugins'] and '打招呼' in had['toast'] and next(i for i in had['items'] if i['id'] == 'hello')['downloads'] == 1, had
        assert '要连网的' in asks['sheet'] and 'netty:1.0.0:false:true' in asks['plugins'], asks
        assert [i['id'] for i in found['items']] == ['netty'] and told['toast'] == '已收到举报' and '怎么用' in guide['sheet'], (found, told, guide)
        assert 'taken:0.1:true:false' in guide['plugins'], guide['plugins']
        # 装着的有新版：「已安装」里出现更新；关着的更新完还关着
        s.put('hello', '打招呼', '1.10.0', code="api.log('新的');\n"); s.put('netty', '要连网的', '1.2.0', grants=['network'], code="api.log('也新了');\n")
        second, _ = play('update', open_ + [{'wait': 700}, look, {'shot': 'updates.png'}, click('pluginUpdate-hello', 900), look, click('pluginUpdate-netty', 900), look])
        fresh, done, still = states(second); assert fresh['updates'] == {'hello': '1.10.0', 'netty': '1.2.0'} and 'hello:1.10.0:true:true' in done['plugins'] and done['updates'] == {'netty': '1.2.0'}, (fresh, done)
        assert 'netty:1.2.0:false:true' in still['plugins'] and still['sheet'] == '' and still['updates'] == {}, still
        # 送来的代码和校验值对不上就不装
        file = s.data / 'files/hello.js'; s.put('broken', '传坏了的'); (s.data / 'files/broken.js').write_text('api.log("被人换过")', 'utf-8')
        third, _ = play('broken', open_ + [click('pluginTab-1', 900), click('marketGet-broken', 900), look]); bad = states(third)[0]; assert '不对' in bad['toast'] and not any(p.startswith('broken') for p in bad['plugins']), bad
    print('市场通过：只看得到重制版的、搜索、安装、要权限先问、更新、举报、校验、不换掉自己导入的')


# 上传、改版本号更新、从市场删掉
def send():
    with Shop() as s:
        mine = work / 'mine.js'; mine.write_text('// @id my-own\n// @name 我写的插件\n// @version 1.0.0\n// @description 一个用来测试上传的插件\n// @grant account\napi.log(1);\n', 'utf-8')
        got, _ = play('send', open_ + [call('takePlugin', mine.as_uri(), 400), {'key': 0x01000000, 'wait': 300}, call('openSettings', 'plugins', 500), click('pluginTab-1', 900), click('pluginTab-2', 900), {'shot': 'send.png'}, click('uploadSend', 1500), look, {'shot': 'mine.png'}])
        up = states(got)[0]; assert up['toast'] == '已上架' and up['mine'] == ['my-own'] and [(i['id'], i['mine']) for i in up['items']] == [('my-own', True)], up
        on = s.ask(path='/my-own'); assert on['for'] == 'remaster' and on['grants'] == ['account'] and s.ask()['total'] == 0, on
        assert b'BEGIN' not in (work / 'market-key.bin').read_bytes() and 'error' in s.ask(method='DELETE', path='/my-own', key=OTHER), '别人不能删'
        mine.write_text(mine.read_text('utf-8').replace('1.0.0', '1.1.0'), 'utf-8')
        got, _ = play('again', open_ + [click('pluginTab-1', 900), click('pluginTab-2', 900), {'shot': 'same.png'}, call('takePlugin', mine.as_uri(), 400), {'key': 0x01000000, 'wait': 300}, call('openSettings', 'plugins', 700), click('pluginTab-1', 700), click('pluginTab-2', 700), click('uploadSend', 1500), look,
            click('marketDrop-my-own', 200), look, click('marketDrop-my-own', 900), look])
        newer, sure, gone = states(got); assert newer['items'][0]['version'] == '1.1.0' and sure['items'] and gone['items'] == [] and gone['mine'] == [] and gone['toast'] == '已从市场删除' and s.ask(path='?for=remaster')['total'] == 0, (newer, sure, gone)
    print('上传通过：上架、带权限说明、更新、点两下才删、别人删不了')


# 服务器还是老的：旧版的插件不显示，也不让上传；连不上时说得出来
def old():
    posts = []
    class Old(http.server.BaseHTTPRequestHandler):
        def do_GET(self): b = json.dumps(dict(items=[dict(id='web-one', name='旧版插件', description='改网页的', author='', version='1.0.0', native=False, size=1, downloads=9, createdAt='', updatedAt='2026-12-01T00:00:00Z')], total=1, page=1, pages=1)).encode(); self.send_response(200); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)
        def do_POST(self): posts.append(1); self.send_response(200); self.end_headers()
        def log_message(self, *_): pass
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Old); threading.Thread(target=server.serve_forever, daemon=True).start()
    fake.env['BILI_MARKET'] = f'http://127.0.0.1:{server.server_port}/plugins'; mine = work / 'mine.js'; mine.write_text('// @id my-own\n// @name 我写的插件\n// @version 1.0.0\n// @description 一个用来测试上传的插件\napi.log(1);\n', 'utf-8')
    got, _ = play('old', open_ + [call('takePlugin', mine.as_uri(), 400), click('pluginTab-1', 900), look, {'shot': 'empty.png'}, click('pluginTab-2', 700), click('uploadSend', 700), {'shot': 'old.png'}, look]); a, b = states(got)
    assert a['items'] == [] and a['loaded'] and not a['ready'] and not posts, (a, posts)
    server.shutdown(); server.server_close()
    got, _ = play('down', open_ + [click('pluginTab-1', 5500), look]); assert '连不上' in states(got)[0]['error'], states(got)
    print('服务器没更新、连不上都通过')


parts = dict(shop=shop, send=send, old=old)
for name in sys.argv[2:] or parts: parts[name]()
