"""开放接口的自动测试：JS 插件和本机接口。用法：python tests/open.py [exe] [plugin|bend|fence|grant|door]，不写就全测。不联网，不碰真账号。"""
import http.client, json, shutil, socket, sys, threading, time
import fake, pathlib, re
VERSION = re.search(r'VERSION ([\d.]+)', (pathlib.Path(__file__).parents[1] / 'CMakeLists.txt').read_text('utf-8').split('project(BiliSpace')[1])[1]
from fake import bv, play, seen, trouble, work

fake.films(); fake.plays = [[('in', '1001')]]
start = {'size': [1178, 806], 'wait': 400}
call = lambda name, arg=None, wait=400, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
click = lambda to, wait=400: {'click': to, 'wait': wait}
listing, sheet, side = call('pluginList', wait=100, print=True), call('sheetState', wait=100, print=True), call('pluginSide', wait=100, print=True)
log = lambda id: call('pluginLog', id, 100, print=True)
shot = lambda name: {'shot': f'{name}.png'}
key = lambda k, wait=300: {'key': k, 'wait': wait}
watch = call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 1500)
ready = call('videoState', until={'ready': True}, wait=300)


def write(name, code):
    path = work / name; path.write_text(code, 'utf-8'); return path.resolve().as_uri()


GOOD = '''// @name 测试插件
// @version 1.2.0
// @description 按钮、面板、快捷键、设置都用一遍
api.settings.define([{ key: 'color', type: 'color', label: '强调色', default: '#00aeec' }, { key: 'loud', type: 'toggle', label: '说话', hint: '开了会提示', default: true }, { key: 'step', type: 'number', label: '跳几秒', default: 5 }, { key: 'mode', type: 'select', label: '模式', options: [['a', '甲'], ['b', '乙']], default: 'a' }]);
const paint = () => api.theme({ '--accent': api.settings.get('color') });
paint();
api.on('settings', s => { console.log('设置变了', s.key, s.value); paint() });
api.storage.set('times', (api.storage.get('times') || 0) + 1);
console.log('第几次运行', api.storage.get('times'), typeof require, typeof XMLHttpRequest, api.version, api.view);
api.on('video', v => console.log('视频', v.bvid, v.title.length > 0));
api.on('player', s => console.log('播放', s && s.paused));
let panel = null;
api.ui.button({ text: '测', title: '测试按钮', onClick: () => {
  panel = api.ui.panel({ title: '我的面板', width: 300, onClose: () => console.log('面板关了'), items: [{ type: 'title', text: '标题' }, { type: 'text', text: '一段文字' }, { type: 'button', text: '往后跳', primary: true, onClick: () => { api.player.skip(api.settings.get('step')); panel.set([{ type: 'text', text: '跳到 ' + Math.round(api.player.state().time) }]) } }, { type: 'input', placeholder: '写点什么', onClick: words => api.toast('你写了 ' + words) }] });
} });
api.hotkey('Ctrl+Shift+K', () => api.ui.dialog({ title: '问一下', text: '好不好', buttons: [{ text: '不好' }, { text: '好', primary: true, onClick: () => { api.toast('你说好'); api.player.pause() } }] }));
let n = 0; const stop = api.every(60, () => { if (++n === 3) { stop(); console.log('定时器停了') } });
setTimeout(() => console.log('一次的定时器'), 30);
api.after(50, () => api.flow(function* () { try { yield api.biliApi('/x/web-interface/nav') } catch (e) { console.log('没给账号', e.message) } try { yield api.http('https://example.com') } catch (e) { console.log('没给网络', e.message) } console.log('字幕', JSON.stringify(yield api.video.subtitles().catch(e => e.message))) }));
try { api.css('body{}') } catch (e) { console.log(e.message) }
api.files.write('记录.txt', '内容'); console.log(api.files.read('记录.txt'), api.files.read('../plugins.json'), api.files.write('../../x.txt', '1'), api.files.write('a/b', '1'), api.files.list().join());
api.on('destroy', () => api.storage.set('left', true));
'''


# 一个正常的插件，从导入到删除
def plugin():
    url = write('Good Plugin.js', GOOD)
    got, _ = play('plugin', [start, call('takePlugin', url, 600), listing, watch, ready, {'wait': 700}, click('plugin-good-plugin', 700), side, shot('panel'), click('pluginItem-2', 500), side, click('pluginSideClose', 500), side,
        call('pressHotkey', 'Ctrl+Shift+K', 600), sheet, shot('dialog'), click('sheet-1', 500), call('report', print=True), call('videoState', print=True), log('good-plugin'),
        call('openSettings', 'plugins', 900), shot('settings'), click('pluginSet-good-plugin-loud'), listing, click('pluginOn-good-plugin', 600), listing, click('pluginOn-good-plugin', 600), log('good-plugin'), click('pluginRemove-good-plugin', 500), sheet, click('sheet-1', 500), listing])
    fresh, opened, moved, shut, ask, said, video, diary, flipped, off, again, sure, gone = got
    one = fresh['plugins'][0]; assert one['on'] and one['running'] and one['name'] == '测试插件' and one['version'] == '1.2.0' and len(one['settings']) == 4 and not one['problem'], one
    assert opened['open'] and opened['title'] == '我的面板' and opened['items'] == 4 and moved['items'] == 1 and moved['texts'][0].startswith('跳到 ') and not shut['open'], (opened, moved, shut)
    assert ask['open'] and ask['title'] == '问一下' and ask['buttons'] == ['不好', '好'] and said['toast'] == '你说好' and video['paused'], (ask, said, video['paused'])
    text = diary['log']
    for want in ('第几次运行 1 undefined undefined ' + VERSION + ' native', f'视频 {bv(1)} true', '播放 false', '定时器停了', '一次的定时器', '没给账号 插件要先在开头写 // @grant account', '没给网络 插件要先在开头写 // @grant network', '重制版没有网页，用不了 api.css', '内容 null false false storage.json,记录.txt', '面板关了'): assert want in text, (want, text)
    assert '出错' not in text, text
    assert next(s for s in flipped['plugins'][0]['settings'] if s['key'] == 'loud')['value'] is False and not off['plugins'][0]['running'] and '第几次运行 2' in again['log'], (flipped, off, again)
    assert '删除' in sure['title'] and not gone['plugins'] and not (work / 'plugins/good-plugin').exists(), (sure, gone)
    print('插件通过：导入、按钮、面板、弹窗、快捷键、设置、事件、定时器、存东西、开关、删除')


# 坏插件只坏它自己：死循环、一直出错、语法错、想拿不该拿的
def fence():
    loop = write('loop.js', "// @id loop\napi.toast('进来了'); while (true) {}"); bad = write('bad.js', "// @id bad\napi.every(50, () => { null.x })"); typo = write('typo.js', '// @id typo\nlet a = ;'); late = write('late.js', "// @id late\napi.on('tick', () => { let s = 0; while (true) s++ })")
    odd = write('odd.js', "// @id odd\nfor (const f of [() => api.setPrefs({ openApi: true }), () => api.setPrefs({ nothing: 1 }), () => api.open('https://example.com/'), () => api.open('https://bilibili.com.evil.example/'), () => api.player.seek(3), () => api.go('nowhere')]) try { f(); console.log('过了') } catch (e) { console.log(e.message) }\napi.setPrefs({ playerSpeed: 150 }); console.log(api.prefs().playerSpeed, api.prefs().openApi)")
    want, id_ = write('native.js', '// @id native\n// @grant native\n1'), write('id.js', '// @id 大写A\n1'); shutil.copy(work / 'odd.js', work / 'odd.txt')
    take = lambda url: call('takePlugin', url, 200, print=True)
    began = time.time()
    got, _ = play('fence', [start, call('takePlugin', loop, 300), listing, call('takePlugin', bad, 2500), call('takePlugin', typo, 300), call('takePlugin', late, 3800), call('takePlugin', odd, 400), listing, log('odd'), take(want), take(id_), take((work / 'odd.txt').resolve().as_uri()), call('go', 'dynamic', 500), call('report', print=True)])
    first, later, odd_, native, name, kind, alive = got; by = {p['id']: p for p in later['plugins']}
    assert '超过两秒' in first['plugins'][0]['problem'], first
    assert '已停下' in by['bad']['problem'] and not by['bad']['running'] and by['typo']['problem'] and '超过两秒' in by['late']['problem'] and by['odd']['running'], by
    lines = odd_['log'].splitlines(); assert '过了' not in lines and '没有这个设置：openApi' in lines and sum('只能打开 B站的地址' in l for l in lines) == 2 and '没有正在放的视频' in lines and '150 undefined' in lines, lines
    assert '不给插件这种权限' in native['error'] and 'id 只能用' in name['error'] and '请选一个 .js' in kind['error'] and alive['route'] == 'dynamic', (native, name, kind)
    print('隔离通过：死循环两秒打断、一直出错自动停、语法错、要不到的权限、软件照常用')


# 要权限的插件：不点允许不跑；允许以后能读账号、能连网；代码一换重新问
def grant():
    port = fake.server.server_port
    code = f'''// @id asker
// @grant account network
api.flow(function* () {{ const me = yield api.biliApi('/x/web-interface/nav'); console.log('我是', me.uname); const r = yield api.http('http://127.0.0.1:{port}/updates/x.txt', {{ headers: {{ 'X-Test': '1' }} }}); console.log('网络', r.status, r.text); for (const p of ['/x/../a', 'https://evil.example/x/y', '/login']) yield api.biliApi(p).then(() => console.log('过了'), e => console.log(e.message)) }});'''
    fake.setups['x.txt'] = b'hello'; url = write('asker.js', code)
    login = [click('account', 900), {'wait': 1800}]
    got, _ = play('grant', [start, *login, call('takePlugin', url, 500), sheet, shot('grant'), listing, click('sheet-0', 400), listing, call('takePlugin', url, 500), click('sheet-1', 1500), listing, log('asker'), call('takePlugin', write('asker-2.js', code + '\n// 改过了'), 500), sheet, listing])
    ask, held, no, yes, diary, again, stopped = got
    assert ask['open'] and ask['lines'] == 2 and ask['buttons'] == ['不要', '允许'] and not held['plugins'][0]['running'] and not no['plugins'][0]['on'], (ask, held, no)
    assert yes['plugins'][0]['running'] and '我是 测试甲' in diary['log'] and '网络 200 hello' in diary['log'] and '过了' not in diary['log'] and diary['log'].count('只能读 api.bilibili.com') == 3, diary
    assert again['open'] and '运行吗' in again['title'] and not stopped['plugins'][0]['running'], (again, stopped)
    print('权限通过：先问再开、读账号、连网、不认的地址、代码换了重新问')


# 本机接口：外面的程序来连
def door():
    port, notes, wrong = 47222, {}, []
    def talk(method, path, body=None, heads=None, key=None):
        link = http.client.HTTPConnection('127.0.0.1', port, timeout=6); head = {'Authorization': f'Bearer {key or notes["key"]}'}; head.update(heads or {})
        link.request(method, path, json.dumps(body) if isinstance(body, dict) else body, head); back = link.getresponse(); data = back.read(); link.close(); return back.status, json.loads(data)
    def outside():
        try:
            # 钥匙是测试从软件里读出来写到日志的，软件跑着的时候读不到，所以从存盘的加密文件解开
            for _ in range(100):
                if (work / 'key.txt').exists(): break
                time.sleep(.1)
            notes['key'] = fake.unseal((work / 'open.key').read_bytes()).decode(); check = lambda got, status, what: wrong.append((what, got)) if got[0] != status else None
            heard = []; ear = socket.create_connection(('127.0.0.1', port)); ear.sendall(f'GET /v1/events HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nAuthorization: Bearer {notes["key"]}\r\n\r\n'.encode()); ear.settimeout(8)
            def listen():
                try:
                    while (part := ear.recv(65536)): heard.append(part.decode('utf-8', 'replace'))
                except OSError: pass
            threading.Thread(target=listen, daemon=True).start()
            check(talk('GET', '/v1/app.info', key='x' * 43), 401, '错钥匙'); check(talk('GET', '/v1/app.info', heads={'Origin': 'https://evil.example'}), 403, '网页'); check(talk('GET', '/v1/app.info', heads={'Host': 'evil.example'}), 403, '假域名')
            check(talk('GET', '/v1/player.play'), 405, 'GET 不能动'); check(talk('GET', '/v1/nothing'), 404, '没有的命令'); check(talk('GET', '/v1/bili.get'), 404, '账号命令'); check(talk('POST', '/v1/app.toast', 'x'), 400, '坏 JSON'); check(talk('POST', '/v1/app.toast', 'x' * 70000), 413, '太长'); check(talk('PUT', '/v1/app.info'), 405, 'PUT'); check(talk('GET', '/other'), 404, '别的地址')
            check(talk('POST', '/v1/prefs.set', {'openApi': False}), 400, '改自己的开关')
            notes['all'] = talk('GET', '/v1')[1]['data']; notes['info'] = talk('GET', '/v1/app.info')[1]; notes['none'] = talk('GET', '/v1/player.state')[1]
            check(talk('POST', '/v1/app.open', {'bvid': bv(1)}), 200, '打开视频')
            for _ in range(60):
                notes['state'] = talk('GET', '/v1/player.state')[1]['data']
                if notes['state']: break
                time.sleep(.1)
            check(talk('POST', '/v1/player.seek', {'to': 20}), 200, '跳'); check(talk('POST', '/v1/player.rate', {'value': 1.5}), 200, '倍速'); check(talk('POST', '/v1/player.volume', {'value': .4}), 200, '音量'); check(talk('POST', '/v1/player.pause'), 200, '暂停'); check(talk('POST', '/v1/player.seek', {}), 400, '缺参数'); time.sleep(.8)
            notes['after'] = talk('GET', '/v1/player.state')[1]['data']; notes['video'] = talk('GET', '/v1/video.info')[1]['data']; notes['dm'] = talk('GET', '/v1/video.danmaku')[1]['data']; check(talk('POST', '/v1/app.toast', {'text': '外面来的话'}), 200, '提示'); time.sleep(.5); notes['heard'] = ''.join(heard)
            # 同时来很多个也不能乱
            jobs = [threading.Thread(target=lambda: notes.setdefault('many', []).append(talk('GET', '/v1/app.info')[0])) for _ in range(10)]; [j.start() for j in jobs]; [j.join() for j in jobs]
        except Exception as error: wrong.append(repr(error))
        notes['done'] = True; (work / 'done.txt').write_text('1')
    for old in ('key.txt', 'done.txt', 'open.key'): (work / old).unlink(missing_ok=True)
    side_ = threading.Thread(target=outside); side_.start()
    got, _ = play('door', [start, call('doorState', print=True), call('setPref', ['openApiPort', port], 100), call('setPref', ['openApi', True], 300), call('doorState', print=True), shot('key'), call('markFile', 'key.txt', 100), call('fileThere', 'done.txt', until={'there': True}, limit=220), call('report', print=True), shot('toast'),
        call('openSettings', 'plugins', 900), shot('settings'), call('actNow', 'open-help', 600), shot('help'), sheet, click('modalClose'), call('actNow', 'open-renew', 300), call('doorState', print=True), call('setPref', ['openApi', False], 300), call('doorState', print=True)])
    side_.join(); shut, opened, said, help_, renewed, closed = got
    assert not wrong, wrong
    assert not shut['open'] and opened['open'] and opened['address'] == f'http://127.0.0.1:{port}/v1' and len(opened['key']) == 43 and opened['key'] == notes['key'] and renewed['key'] != opened['key'] and not closed['open'], (shut, opened, renewed, closed)
    assert len(notes['all']) > 25 and all(c['about'] and not c['name'].startswith('bili') for c in notes['all']) and notes['info']['data']['name'] == 'Bili-Space' and notes['none']['data'] is None, notes['info']
    a = notes['after']; assert a['paused'] and 19 <= a['time'] <= 24 and a['rate'] == 1.5 and abs(a['volume'] - .4) < .02 and notes['video']['bvid'] == bv(1) and len(notes['dm']) > 100, (a, notes['video'], len(notes['dm']))
    assert all(w in notes['heard'] for w in ('event: route', 'event: video', 'event: player', bv(1))) and 'evil' not in notes['heard'], notes['heard'][:500]
    assert notes['many'] == [200] * 10 and said['toast'] == '外面来的话' and '/v1/player.seek' in help_['text'], (notes['many'], said['toast'])
    assert opened['key'].encode() not in (work / 'open.key').read_bytes(), '钥匙没有加密存'
    print('本机接口通过：默认关、钥匙、挡网页、命令、事件、并发、换钥匙、关掉')


# 改软件的逻辑：首页、推荐、评论、弹幕、打开、播放、搜索；还有直接加组件的
def bend():
    code = '''// @id bender
api.wrap('home', (original, cards) => original(cards).filter(c => !/第2个/.test(c.title || '')).map(c => Object.assign(c, { title: '改过 ' + (c.title || '') })));
api.wrap('related', (original, list) => original(list).slice(0, 2));
api.wrap('comments', (original, list) => original(list).filter(c => c.n % 2 === 0).map(c => Object.assign(c, { text: '插件写的' + c.n })));
api.wrap('danmaku', (original, list) => original(list).filter(d => d.time < 5).map(d => Object.assign(d, { text: d.text + '!' })));
api.wrap('open', (original, url) => /blocked/.test(url) ? null : original(url));
api.wrap('play', (original, card) => card.bvid === 'BANNED' ? null : original(card));
api.wrap('search', (original, words) => original(words) + ' 教程');
try { api.wrap('nothing', x => x) } catch (e) { console.log(e.message) }
try { api.ui.qml('import QtQuick; Item {}') } catch (e) { console.log(e.message) }'''.replace('BANNED', bv(3))
    slow = write('slow.js', "// @id slow\napi.wrap('search', () => { while (true) {} }); api.wrap('open', () => { null.x })")
    graft = write('graft.js', '''// @id graft
// @grant interface
api.on('message', m => console.log('收到', m.name, m.data));
api.ui.qml(`import QtQuick; import BiliSpace.Core
Rectangle { objectName: "graft"; x: 200; y: 300; width: 160; height: 60; radius: 12; color: "tomato"; Text { anchors.centerIn: parent; text: window.route }
MouseArea { anchors.fill: parent; onClicked: { window.hintOf("组件说话"); Plugins.send("graft", "点了", 7) } } }`);
api.ui.qml('import QtQuick; Itemm {}');''')
    home, state, talk = call('homeCards', print=True), call('whereNow', print=True), call('talkState', print=True)
    got, _ = play('bend', [start, {'wait': 900}, home, call('takePlugin', write('bender.js', code), 900), home, log('bender'), watch, ready, {'wait': 700}, call('videoState', print=True), talk, call('outsideTo', 'https://www.bilibili.com/video/' + bv(3), 600), state, call('outsideTo', 'https://example.com/blocked', 200), call('runSearch', '猫', 800), state,
        call('pluginOff', 'bender', 700), call('go', 'home', 700), home, call('takePlugin', slow, 300), call('runSearch', '狗', 1500), state, call('outsideTo', 'https://space.bilibili.com/7', 700), state,
        call('takePlugin', graft, 500), sheet, click('sheet-1', 700), shot('graft'), click('graft', 400), call('report', print=True), log('graft'), call('pluginOff', 'graft', 500), call('graftCount', print=True)])
    plain, bent, diary, movie, notes, still, found, back, dog, den, ask, said, talked, none = got
    titles = lambda s: [c.get('title', '') for c in s if c.get('title')]
    assert not any(t.startswith('改过') for t in titles(plain)) and titles(bent) and all(t.startswith('改过') and '第2个' not in t for t in titles(bent)) and any('第2个' in t for t in titles(plain)) and any('第2个' in t for t in titles(back)), (titles(plain)[:4], titles(bent)[:4], titles(back)[:4])
    assert '没有「nothing」这一步' in diary['log'] and '@grant interface' in diary['log'], diary
    assert 0 < movie['danmaku'] <= 20 and movie['related'] == 2, (movie.get('danmaku'), movie.get('related'))
    assert notes['all'] and still['here']['bvid'] == bv(1) and found['here']['term'] == '猫 教程', (still, found)
    assert dog['here']['term'] == '狗' and den['route'] == 'space', (dog, den)
    assert '任何事' in str(ask) or ask['lines'] == 1, ask
    assert said['toast'] == '组件说话' and '收到 点了 7' in talked['log'] and '第 1 行' in talked['log'] and none['grafts'] == 0, (said['toast'], talked, none)
    print('改逻辑通过：首页、推荐、评论、弹幕、打开、播放、搜索、太慢和出错用原来的、自己加组件')


parts = dict(bend=bend, plugin=plugin, fence=fence, grant=grant, door=door)
for name in sys.argv[2:] or parts:
    shutil.rmtree(work / 'plugins', ignore_errors=True); (work / 'plugins.json').unlink(missing_ok=True); parts[name]()
assert not trouble, sorted(set(trouble))
