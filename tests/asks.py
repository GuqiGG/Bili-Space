"""用户在群里提的那些。用法：python tests/asks.py [exe] [player mail feed live boot still]。不写哪一段就几段一起跑（still 要占显卡，单独排在后面）。"""
import json, os, subprocess, sys, winreg
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'asks-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import asked, bv, play, posts, work
if not part:
    start = lambda k: subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    bad = 0
    for group in (('player', 'mail', 'feed', 'live', 'boot'), ('still',)):
        for r in [start(k) for k in group]: print(r.communicate()[0].decode('utf-8', 'replace').strip()); bad |= r.returncode
    sys.exit(bad)
fake.plays[:] = [[('in', '1001')]] * 9
size = {'size': [1178, 806], 'wait': 1000}; login = [{'click': 'account', 'wait': 3600}]
call = lambda name, arg=None, wait=300, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
pref = lambda k, v, wait=300: call('setPref', [k, v], wait)
click = lambda name, wait=400: {'click': name, 'wait': wait}
key = lambda code, wait=300: {'key': code, 'wait': wait}
open_ = lambda n, wait=300: call('outsideTo', 'https://www.bilibili.com/video/' + bv(n), wait)
ready = call('videoState', until={'ready': True}, limit=150, wait=100)
LEFT, ESC = 0x01000012, 0x01000000
only = lambda got, k: [g for g in got if isinstance(g, dict) and k in g]
sent = lambda path: [f for p, f in posts if p == path]

# ---- 全屏发完弹幕键盘要还给播放器；底栏左右不撞；在看人数；按 C 出评论；视频页的稍后再看
if part == 'player':
    fake.films(); look, video = call('extraState', print=True), call('videoState', print=True)
    spot = lambda *names: [{'where': n} for n in names]
    got, spots = play('player', [size, *login, open_(1), ready, click('videoLater', 500), look, click('videoLater', 500), look, {'move': [300, 300], 'wait': 200}, key(ord('C'), 900), look, key(ord('C'), 900), look,
        call('askMode', 'web', 900), {'move': [500, 400], 'wait': 200}, {'move': [505, 400], 'wait': 400}, *spot('bigDmBox', 'stageTail', 'bigOnline'), {'shot': 'big.png'}, call('videoSeek', 20, 700),
        click('bigDmInput', 300), {'type': '你好', 'wait': 200}, video, key(0x01000004, 700), video, key(LEFT, 500), video,
        {'move': [500, 400], 'wait': 200}, key(ord('C'), 1300), look, {'shot': 'beside.png'}, key(ESC, 900), look, video, key(ESC, 900), video])
    add, drop, down, up, beside, closed = only(got, 'extra'); typing, done, back, web, normal = only(got, 'facts')
    assert add['queued'] and not drop['queued'] and len(sent('/x/v2/history/toview/add')) == 1 == len(sent('/x/v2/history/toview/del')), (add['queued'], drop['queued'], posts[-4:])
    assert down['scroll'] > 200 and up['scroll'] < 5, ('按 C 要滚到评论，再按滚回来', down['scroll'], up['scroll'])
    box, tail = spots['bigDmBox'], spots['stageTail']; assert box[0] + box[2] <= tail[0], ('发送按钮压在超分上', box, tail)
    assert beside['online'], '没有在看人数'
    assert typing['writing'] and not done['writing'] and len(sent('/x/v2/dm/post')) == 1, ('发完弹幕光标还在', typing['writing'], done['writing'])
    assert back['position'] < done['position'] - 3, ('发完以后左键要能后退', done['position'], back['position'])
    assert beside['beside'] and beside['room'] > 300 and beside['wide'] < 900 and beside['remarks'] > 0, beside
    assert not closed['beside'] and web['mode'] == 'web' and normal['mode'] == 'normal', ('Esc 先收评论再退出全屏', closed['beside'], web['mode'], normal['mode'])
    print('播放器通过：稍后再看、按 C、底栏不撞、在看人数、发完弹幕还键盘')

# ---- 全部已读
if part == 'mail':
    fake.films(); fake.spacing = True
    got, _ = play('mail', [size, *login, call('inboxTo', {'tab': 'config'}, 900), {'shot': 'mail.png'}, click('inboxReadAll', 2600), call('inboxState', print=True)])
    acks = sent('/session_svr/v1/session_svr/update_ack')
    seen = fake.seen; assert all(seen.count('/x/msgfeed/' + k) == 1 for k in ('reply', 'at', 'like')) and seen.count('/x/sys-msg/update_cursor') == 1, [s for s in seen if 'msg' in s]
    assert len(acks) > 3 and len({(a['talker_id'], a['session_type']) for a in acks}) == len(acks) and all(a['ack_seqno'] != '0' for a in acks), acks
    print('全部已读通过：私信报了', len(acks), '个')

# ---- 动态里的稍后再看，和换排法的按钮
if part == 'feed':
    fake.films(); fake.spacing = True; look = call('momentsState', print=True)
    got, spots = play('feed', [size, *login, call('momentsTo', {}, 1400), look, {'where': 'momentFilm'}, {'shot': 'cards.png'}, {'move': 'momentFilm', 'wait': 500}, {'shot': 'hover.png'}, click('momentLater', 600), look, click('momentShape', 900), {'shot': 'plain.png'}, look, click('momentShape', 900), look])
    first, added, plain, again = only(got, 'columns')
    assert len(sent('/x/v2/history/toview/add')) == 1 and added['route'] == 'dynamic', (posts[-3:], added['route'])
    assert first['cards'] and not plain['cards'] and plain['columns'] == 1 and again['cards'], (first['cards'], plain['cards'], again['cards'])
    print('动态通过：封面上的稍后再看、一点就换排法')

# ---- 直播：两种编码能选的清晰度不一样时，原画也要列出来、选得上
if part == 'live':
    fake.films(); fake.split = True; look = call('liveState', print=True)
    got, _ = play('live', [size, *login, call('outsideTo', 'https://live.bilibili.com/6', 4200), look, {'move': [400, 300], 'wait': 300}, {'move': 'liveQuality', 'wait': 400}, {'shot': 'qn.png'}, click('qn-400', 2200), look, {'move': 'liveQuality', 'wait': 400}, click('qn-10000', 2200), look])
    a, b, c = only(got, 'live'); assert a['quality'] == 10000 and b['quality'] == 400 and c['quality'] == 10000 and c['ready'], (a['quality'], b['quality'], c['quality'])
    print('直播清晰度通过：原画在，来回都换得上')

# ---- 开机自动启动：测试时写在自己的注册表位置
if part == 'boot':
    place = r'Software\Bili-Space Test\Run'
    def line():
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, place) as k: return winreg.QueryValueEx(k, 'Bili-Space')[0]
        except OSError: return ''
    try:
        play('boot', [size, pref('autoStart', True, 600)]); on = line(); play('boot2', [size, pref('autoStart', True, 300), pref('autoStart', False, 600)]); off = line()
        assert on == f'"{os.path.abspath(fake.exe)}" --tray' and not off, (on, off)
    finally:
        for k in (place, r'Software\Bili-Space Test'):
            try: winreg.DeleteKey(winreg.HKEY_CURRENT_USER, k)
            except OSError: pass
    print('开机自动启动通过：打开写上、关掉拿走')

# ---- 补帧：背景不动、只有一小块在动，那一小块也要当成新画面；真的重复帧还是要认出来
if part == 'still':
    to = work / '32.m4s'
    move = "color=white:s=14x20:r=30:d=30[p];testsrc2=s=1280x720:r=30:d=30,trim=end_frame=1,loop=900:1,setpts=N/30/TB,gblur=sigma=1[b];[b][p]overlay=x='300+mod(t*160\\,600)':y=300:eval=frame"
    if not to.exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-filter_complex', move, '-t', '30', '-r', '30', '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-crf', '24', '-g', '120', '-movflags', '+faststart', '-f', 'mp4', str(to)], check=True)
    fake.films(); look = call('videoState', print=True)
    got, _ = play('still', [size, pref('dmOn', False, 10), pref('fiMode', 'rife', 10), call('watch', dict(bvid=bv(0), aid=10000, cid=20000, title='静态'), 5000), look, call('videoState', wait=3000), look])
    a, b = [(g['facts'].get('enhance') or {}) for g in only(got, 'facts')]
    # 3 秒里 90 张，丢掉的不能多
    assert b['repeats'] - a['repeats'] < 9, ('小东西在动，却当成重复帧丢了', b['repeats'] - a['repeats'], b['fill'])
    assert b['made'] - a['made'] > 60 and '片源 30 帧' in b['fill'], b
    print('静态背景补帧通过：3 秒丢掉', b['repeats'] - a['repeats'], '张，补了', b['made'] - a['made'], '张 ｜', b['fill'])
assert not fake.trouble, fake.trouble
