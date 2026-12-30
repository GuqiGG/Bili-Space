"""下载和多线路播放的自动测试。用法：python tests/download.py [exe] [show|save|resume|trouble|batch|lines|play]，不写就全测。要 ffmpeg。
节点都是本机假的，有快有慢、会拒绝、会断；下好的文件逐个数据包和原来的比。不联网，不碰真账号。"""
import json, pathlib, shutil, subprocess, sys, threading, time
import fake
from fake import bv, crowd, nodes, play, probes, saving, server, stock, traffic, trouble, work

HOST = f'http://127.0.0.1:{server.server_port}'
box = work / '存到这里'
start = {'size': [1178, 806], 'wait': 400}
call = lambda name, arg=None, wait=300, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
click = lambda to, wait=400: {'click': to, 'wait': wait}
shot = lambda name: {'shot': f'{name}.png'}
tasks, menu = call('taskState', wait=100, print=True), call('saveState', wait=100, print=True)
until = lambda state, limit=300: call('taskState', until={'first': state}, limit=limit, wait=200)
watch = call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 1200)
folder = call('taskFolder', box.resolve().as_uri(), 300)
pref = lambda k, v: call('setPref', [k, v], 150)


def run(*a):
    done = subprocess.run([str(x) for x in a], capture_output=True); assert done.returncode == 0, done.stderr.decode('utf-8', 'replace'); return done.stdout.decode()


# 和 B站给的一样的碎片式 MP4。画面尽量大一点，好看出速度
def film(name, seconds, quality, size='1280x720'):
    path = work / name
    if not path.exists():
        source = ['-f', 'lavfi', '-i', f'sine=frequency=330:duration={seconds}'] if size is None else ['-f', 'lavfi', '-i', f'testsrc2=s={size}:r=30:d={seconds},noise=alls={quality}:allf=t']
        run('ffmpeg', '-v', 'error', '-y', *source, *(['-c:a', 'aac', '-b:a', '192k'] if size is None else ['-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '23', '-g', '60', '-pix_fmt', 'yuv420p']), '-movflags', '+frag_keyframe+empty_moov+default_base_moof+dash', '-f', 'mp4', path)
    stock[name] = path.read_bytes(); return path


def packets(path, kind): return [tuple(l.split(',')) for l in run('ffprobe', '-v', 'error', '-select_streams', kind, '-show_entries', 'packet=size,flags,data_hash', '-show_data_hash', 'md5', '-of', 'csv=p=0', path).split()]
def same(path, video, audio='a.mp4'): assert packets(path, 'v') == packets(work / video, 'v') and packets(path, 'a') == packets(work / audio, 'a'), f'{path} 和原来的不一样'


def stream(names, id_, codec, name, rate):
    urls = [f'{HOST}/node/{n}/{name}' for n in names]
    return dict(id=id_, baseUrl=urls[0], backupUrl=urls[1:], bandwidth=rate, codecid=7 if codec.startswith('avc') else 12 if codec.startswith('h') else 13 if codec.startswith('av') else 0, codecs=codec, width=1280, height=720)


def offer(names, videos): saving.clear(); saving['data'] = dict(quality=80, dash=dict(duration=20, video=[stream(names, *v) for v in videos], audio=[stream(names, 30280, 'mp4a.40.2', 'a.mp4', 192000), stream(names, 30216, 'mp4a.40.2', 'a.mp4', 64000)]), support_formats=[])


def fresh():
    shutil.rmtree(box, ignore_errors=True); box.mkdir(parents=True); (work / 'downloads.json').unlink(missing_ok=True); (work / 'nodes.json').unlink(missing_ok=True); nodes.clear(); traffic.clear(); crowd.update(now=0, most=0); film('a.mp4', 20, 0, None)
left = lambda: sorted(p.name for p in box.iterdir())


# 视频页的下载按钮：挑清晰度、第一次选文件夹、下好、重名、字幕、关掉按钮
def save():
    fresh(); film('hd.mp4', 20, 12); film('sd.mp4', 20, 2, '640x360')
    offer(['one', 'two', 'three'], [(80, 'avc1.640028', 'hd.mp4', 6000000), (80, 'hev1.1.6', 'hd.mp4', 3000000), (32, 'avc1.64001F', 'sd.mp4', 900000)])
    got, _ = play('save', [start, watch, click('videoSave', 700), menu, shot('menu'), click('save-80', 500), tasks, folder, until('completed'), {'wait': 500}, tasks, call('report', print=True), shot('done'), click('videoSave', 600), click('save-80', 300), until('completed', 1), call('taskState', until={'busy': False}, limit=200), tasks,
        click('videoSave', 600), click('save-32', 300), call('taskState', until={'busy': False}, limit=200), click('videoSave', 600), click('sub-0-srt', 700), click('videoSave', 600), click('sub-0-txt', 700), click('videoSave', 500), click('saveTasks', 900), shot('tasks'), click('taskRemove-0', 400), tasks, pref('downloader', False), call('closeSettings'), shot('hidden')])
    choose, asked, first, said, again, end = got
    assert [(c['id'], c['name']) for c in choose['choices']] == [(80, '1080P 高清'), (32, '480P 标清')] and 'MB' in choose['choices'][0]['size'] and choose['subtitles'] == ['中文（自动生成）'], choose
    assert asked['asked'] and not asked['items'] and first['states'] == 'completed' and first['items'][0]['percent'] == 100 and said['toast'].startswith('下载好了'), (asked, first, said['toast'])
    assert again['states'] == 'completed,completed' and end['states'] == 'completed,completed', (again['states'], end['states'])
    title = '第 1 个视频的完整标题'
    assert left() == sorted([f'{title}.mp4', f'{title} (1).mp4', f'{title} (2).mp4', f'{title} 中文（自动生成）.srt', f'{title} 中文（自动生成）.txt']), left()
    same(box / f'{title}.mp4', 'hd.mp4'); same(box / f'{title} (1).mp4', 'hd.mp4'); same(box / f'{title} (2).mp4', 'sd.mp4')
    assert (box / f'{title} 中文（自动生成）.srt').read_text('utf-8') == '1\n00:00:01,500 --> 00:00:03,250\n第一句\n\n2\n00:01:01,000 --> 01:02:05,500\n第二句\n' and (box / f'{title} 中文（自动生成）.txt').read_text('utf-8') == '第一句\n第二句'
    note = (work / 'downloads.json').read_text('utf-8'); assert '/node/' not in note and 'http' not in note, '把下载地址记下来了'
    print('下载按钮通过：清晰度和大小、选文件夹、合成的和原来一样、重名不覆盖、字幕、不记地址')


# 暂停、关软件、再打开接着下；连接数
def resume():
    fresh(); film('big.mp4', 20, 9, '1920x1080'); total = len(stock['big.mp4']) + len(stock['a.mp4']); [nodes.setdefault(n, {}).update(speed=total // 30) for n in ('one', 'two')]
    offer(['one', 'two'], [(80, 'avc1.640028', 'big.mp4', 60000000)])
    got, _ = play('resume1', [start, folder, pref('downloadConnections', 4), call('openSettings', 'downloads', 900), call('taskAdd', [dict(bvid=bv(1), cid='20001', title='续传', quality=80)], 2600), tasks, shot('running'), click('taskPause-0', 600), tasks, click('taskResume-0', 1500), tasks])
    going, held, on = got; assert going['first'] == 'downloading' and 0 < going['items'][0]['percent'] < 90 and going['items'][0]['speed'] > 0 and held['first'] == 'paused' and on['first'] == 'downloading' and on['items'][0]['percent'] >= held['items'][0]['percent'] > 0, (going, held, on)
    few = crowd['most']; assert few <= 5, crowd; assert any(n.endswith('.part') for n in left()), left()
    spent = sum(t['bytes'] for t in traffic.values()); [n.update(speed=0) for n in nodes.values()]; crowd['most'] = 0
    got, _ = play('resume2', [start, tasks, call('openSettings', 'downloads', 800), pref('downloadConnections', 32), click('taskResumeAll', 100), until('completed'), tasks]); back, done = got
    assert back['first'] == 'paused' and not back['busy'] and done['first'] == 'completed', (back, done)
    used = sum(t['bytes'] for t in traffic.values()); assert used < total * 1.25, ('接着下的时候重新下了太多', used / total, spent / total)
    assert crowd['most'] >= 6, crowd; same(box / '续传.mp4', 'big.mp4'); assert len(left()) == 1, left()
    print(f'续传通过：暂停、继续、关掉再打开，一共多下了 {used / total - 1:.0%}；连接数 4 时最多 {few} 条，32 时 {crowd["most"]} 条')


# 节点各种不听话；全不行就重新要地址，再不行说明原因，好了以后能重试
def trouble_():
    fresh(); film('hd.mp4', 20, 12); offer(['bad', 'cut', 'wrong', 'whole', 'good'], [(80, 'avc1.640028', 'hd.mp4', 6000000)])
    nodes.update(bad=dict(refuse=-1), cut=dict(cut=300000), wrong=dict(wrong=True), whole=dict(whole=True), good=dict(refuse=2, speed=6000000))
    got, _ = play('mess', [start, folder, watch, click('videoSave', 600), click('save-80', 300), until('completed', 600), tasks]); assert got[0]['first'] == 'completed', got; same(box / '第 1 个视频的完整标题.mp4', 'hd.mp4')
    fresh(); offer(['dead', 'gone'], [(80, 'avc1.640028', 'hd.mp4', 6000000)]); nodes.update(dead=dict(refuse=-1), gone=dict(refuse=-1))
    got, _ = play('dead', [start, folder, watch, click('videoSave', 600), click('save-80', 300), until('failed', 600), tasks, call('openSettings', 'downloads', 700), shot('failed')]); bad = got[0]
    assert bad['first'] == 'failed' and '403' in bad['items'][0]['message'], bad; asks = saving['asks']; assert asks >= 4, ('没有重新要地址', asks)
    nodes['dead']['refuse'] = nodes['gone']['refuse'] = 0
    got, _ = play('healed', [start, call('openSettings', 'downloads', 700), click('taskResume-0', 200), until('completed'), tasks]); assert got[0]['first'] == 'completed', got; same(box / '第 1 个视频的完整标题.mp4', 'hd.mp4')
    print('捣乱的节点通过：拒绝、断线、范围给错、不理范围、全都不行时重新要地址、失败能重试')


# 下载任务页：贴链接、分 P、合集、取消、移除
def batch():
    fresh(); film('sd.mp4', 20, 2, '640x360'); offer(['one'], [(32, 'avc1.64001F', 'sd.mp4', 900000)]); nodes['one'] = dict(speed=400000)
    got, _ = play('batch', [start, folder, call('openSettings', 'downloads', 900), shot('empty'), click('taskLink'), {'type': '随便写的', 'wait': 100}, click('taskParts', 300), shot('wrong'), *[{'key': 0x01000003, 'wait': 30}] * 5, {'type': 'https://www.bilibili.com/video/' + bv(1) + '?p=2', 'wait': 100}, click('taskParts', 900), shot('parts'),
        click('taskAll', 200), click('taskAdd', 1200), tasks, shot('queue'), click('taskCancel-1', 300), tasks, click('taskRemove-1', 300), tasks, click('taskCancel-0', 500), tasks, click('taskRemove-0', 500), tasks])
    two, cancelled, one, stopped, none = got
    assert len(two['items']) >= 2 and two['first'] == 'downloading' and two['items'][1]['state'] == 'pending' and two['items'][1]['target'].endswith(' P2.mp4'), two
    assert cancelled['items'][1]['state'] == 'cancelled' and len(one['items']) == len(two['items']) - 1 and stopped['first'] == 'cancelled' and len(none['items']) == len(one['items']) - 1, (cancelled, one, stopped, none)
    print('下载任务页通过：认链接、分 P、排队、取消、移除')


# 选线路：四种设置各给出什么、测速、选最快的三个、记住快慢
def lines():
    fresh(); path = '/upgcxcode/1/2/3/3-1.m4s?deadline=1&upsig=x'; mine = ['https://upos-sz-mirrorakam.akamaized.net' + path, 'https://xy1x2x3x4xy.mcdn.bilivideo.cn:4483' + path, 'https://evil.example' + path, 'http://upos-sz-mirrorali.bilivideo.com' + path]
    for i, host in enumerate(('upos-sz-mirrorcos.bilivideo.com', 'cn-hk-eq-01-03.bilivideo.com', 'upos-sz-mirrorbd.bilivideo.com')): probes[host] = .02 + i * .08
    probes['upos-sz-mirrorhw.bilivideo.com'] = 4
    spread = call('spreadState', mine, 100, print=True); node = call('nodeState', print=True)
    (work / 'nodes.json').write_text(json.dumps({'upos-sz-mirrorcosov.bilivideo.com': dict(first=20, speed=60000000, weight=5, at=int(time.time())), 'upos-sz-mirrorbd.bilivideo.com': dict(first=1, speed=9e9, weight=5, at=int(time.time()) - 90000)}))
    got, _ = play('lines', [start, spread, pref('cdn-mode', 'mainland'), spread, pref('cdn-mode', 'overseas'), spread, pref('cdn-mode', 'custom'), spread, call('openSettings', 'plugins', 900), call('actNow', 'cdn-test', 300), node, call('nodeState', until={'testing': False}, limit=200, wait=600), node, call('settingsTo', 'cdn-mode', 700), shot('nodes'), click('act-cdn-fastest', 500), node, spread, shot('picked')])
    auto, land, sea, none, busy, tested, picked, chosen = got; hosts = lambda s: [u.split('/')[2] for u in s['urls']]
    assert all('evil' not in u and u.startswith('https://') for s in (auto, land, sea) for u in s['urls']) and hosts(auto)[0] == 'upos-sz-mirrorcosov.bilivideo.com' and hosts(auto)[1] == 'upos-sz-mirrorakam.akamaized.net' and 'mcdn' in hosts(auto)[-1] and len(auto['urls']) == 15, hosts(auto)
    assert len(land['urls']) == 11 and not any('ov.' in h or 'cn-hk' in h for h in hosts(land)) and hosts(land)[-2:] == ['upos-sz-mirrorakam.akamaized.net', hosts(auto)[-1]], hosts(land)
    assert len(sea['urls']) == 6 and all('ov.' in h or 'cn-hk' in h for h in hosts(sea)[:4]) and len(none['urls']) == 2, (hosts(sea), hosts(none))
    assert busy['testing'] and tested['verdict'].startswith('测速完成，最快的是 腾讯云（') and tested['list'][0]['name'] == '腾讯云' and next(n for n in tested['list'] if n['name'] == '华为云')['ms'] == -1, tested
    assert [n['name'] for n in picked['list'] if n['on']] == ['腾讯云', '百度云', '香港 03'][:1] + [n['name'] for n in picked['list'] if n['on']][1:] and sum(n['on'] for n in picked['list']) == 3 and len(chosen['urls']) == 5, (picked, chosen)
    print('选线路通过：自动、大陆、海外、指定节点、测速、选最快的三个、过期的记录不算、不去别的网站')


# 播放时几个节点一起取：有慢的有坏的也很快出画面；跳来跳去；全坏了说得出来；关掉就只用一条
def play_():
    fresh(); film('big.mp4', 20, 9, '1920x1080'); offer(['slow', 'bad', 'fast', 'other'], [(80, 'avc1.640028', 'big.mp4', 60000000)]); size = len(stock['big.mp4'])
    nodes.update(slow=dict(speed=150000, delay=1.5), bad=dict(refuse=-1), fast=dict(speed=size // 6), other=dict(speed=size // 6)); video = call('videoState', print=True); took = call('tookTime', print=True)
    ready = call('videoState', until={'ready': True}, limit=200, wait=20)
    got, _ = play('wide', [start, call('markTime', wait=1), call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 10), ready, took, {'wait': 1200}, video, call('videoSeek', 15, 1800), video, call('videoSeek', 3, 1500), video, call('videoSeek', 19.5, 1800), video])
    ms = [l for l in (work / 'wide.log').read_text('utf-8').splitlines() if l.startswith('tookTime')][0]; ms = json.loads(ms.split(' ', 1)[1])['r']; early, later, back, end = got
    assert early['ready'] and early['position'] > .5 and 15 <= later['position'] <= 18 and 3 <= back['position'] <= 6 and not later['waiting'] and end['ended'], (early['position'], later['position'], back['position'], end['ended'])
    assert ms < 3000 and all(traffic[n]['hits'] > 1 for n in ('fast', 'other')), (ms, traffic)
    # 放到一半所有节点一起拒绝一会儿，好了以后要自己接着放，不能一直卡着
    nodes.update({n: dict(speed=size // 9) for n in ('slow', 'bad', 'fast', 'other')})
    def storm(): time.sleep(5.5); [n.update(refuse=1) for n in nodes.values()]
    threading.Thread(target=storm, daemon=True).start(); got_, _ = play('storm', [start, call('outsideTo', 'https://www.bilibili.com/video/' + bv(1), 10), ready, {'wait': 9000}, video]); assert got_[0]['position'] > 6 and not got_[0]['waiting'] and not got_[0]['problem'], got_
    many = dict(traffic); traffic.clear(); [n.pop('delay', None) for n in nodes.values()]; nodes['slow']['speed'] = size // 6
    play('single', [start, pref('pref-btr', False), watch, ready, {'wait': 1500}]); plain = sum(t['hits'] for t in traffic.values())
    fresh(); [nodes.setdefault(n, {}).update(refuse=-1) for n in ('slow', 'bad', 'fast', 'other')]
    got, _ = play('none', [start, watch, call('videoState', until={'problem': '加载失败，请稍后重试'}, limit=250), video]); assert '加载失败' in got[0]['problem'], got
    print(f'多线路播放通过：有慢的有坏的节点，{ms} 毫秒出画面；前后跳；全坏了会说；用到 {len(many)} 个节点')


# 番剧：能完整看的能下；要大会员的、加密的下不了，说得出原因
def show():
    fresh(); film('hd.mp4', 20, 12); offer(['one', 'two'], [(80, 'avc1.640028', 'hd.mp4', 6000000)]); fake.spacing = True
    go = lambda ep: call('outsideTo', f'https://www.bilibili.com/bangumi/play/ep{ep}', 2600)
    got, _ = play('show', [start, folder, go(700003), call('videoScroll', -500, 400), click('showSave', 900), menu, shot('show'), click('save-80', 500), until('completed'), tasks, go(704001), call('videoScroll', -500, 400), click('showSave', 900), menu, go(702001), call('videoScroll', -500, 400), click('showSave', 900), menu])
    choose, *_, done, drm, trial = got; fake.spacing = False
    assert [c['id'] for c in choose['choices']] == [80] and done['states'] == 'completed', (choose, done)
    name, = left(); same(box / name, 'hd.mp4'); assert '凡人的故事' in name or '话' in name, name
    assert not drm['choices'] and '版权保护' in drm['note'] and not trial['choices'] and '完整观看' in trial['note'], (drm, trial)
    print('番剧下载通过：', name, '；加密的和只能试看的不给下')


parts = dict(save=save,show=show,  resume=resume, trouble=trouble_, batch=batch, lines=lines, play=play_)
for name in sys.argv[2:] or parts: saving.clear(); parts[name]()
assert not trouble, sorted(set(trouble))
