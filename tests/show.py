"""番剧、电影播放页的自动测试，用本机的假 B站。要有 ffmpeg。用法：python tests/show.py [exe] [哪一段]。不出声。两段互不相关，不写哪一段就同时跑。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'show-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import play, posts, trouble
if not part:
    both = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('play', 'limits')]
    said = [p.communicate()[0].decode('utf-8', 'replace').strip() for p in both]
    print('\n'.join(said)); sys.exit(any(p.returncode for p in both))
fake.films(); fake.plays = [[('in', '1001')]] * 9; fake.spacing = True
if not fake.movie.exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'color=c=0x20c040:s=640x360:r=30:d=40', '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-g', '30', '-movflags', '+faststart', str(fake.movie)], check=True)
look = {'call': 'showState', 'print': True}
click = lambda n, wait=600: {'click': n, 'wait': wait}
go = lambda u, wait=2600: {'call': 'outsideTo', 'arg': 'https://www.bilibili.com/bangumi/' + u, 'wait': wait}
size, away = {'size': [1178, 806], 'wait': 1300}, {'move': [500, 790], 'wait': 400}
run = lambda name, steps: play(name, [size] + steps)[0]

if part == 'play':
    # 从链接进来接着上次看的那一话；换一话；追番；作品页的链接；普通视频其实是番剧
    first, second, chased, gone, media, single = run('play', [click('account', 3600), away, go('play/ss700', 4200), look, click('ep-5', 2600), look, click('showFollow', 900), look, {'call': 'videoScroll', 'arg': 0, 'wait': 200},
        go('play/ep700002', 2600), look, go('media/md9700', 3600), look, go('play/ss705'), look])
    assert first['title'] == '凡人的故事' and first['ep'] == '700003' and first['ready'] and not first['limit'] and not first['problem'], first
    assert first['list'] == [2, 60] and first['arcs']['70'][0].startswith('1-17') and first['kin'] == 12 and first['clips'] >= 1, first
    assert second['ep'] == '700005' and second['ready'] and second['position'] > .5 and '第5话' in second['heading'] and second['talk'] != first['talk'], second
    assert first['chase'] != chased['chase'], ('追番按钮没反应', first['chase'], chased['chase'])
    assert gone['ep'] == '700002' and gone['ready'], gone
    assert media['ss'] == '700', media
    assert single['title'] == '单集' and single['ready'] and single['list'] in (None, [0, 1]), single
    beats = [p for p in posts if 'heartbeat' in str(p)]
    assert beats and any('700' in str(p) for p in beats), '看番剧也要记进度'
    print('番剧播放页通过：接着上次看、换一话、追番、作品链接、单集')
if part == 'limits':
    # 看不了的几种：版权方不让这个地区看、要大会员、加密的；试看放完要说明
    area, pay, drm, trial, over = run('limits', [go('play/ss701'), look, go('play/ss703'), look, go('play/ss704'), look, go('play/ss702', 3200), look, {'call': 'videoSeek', 'arg': 39, 'wait': 3000}, look, {'shot': 'trial.png'}])
    assert area['limit']['kind'] == 'area' and '版权方' in area['limit']['title'] and not area['ready'], area
    assert pay['limit'] and not pay['ready'] and pay['limit']['kind'] != 'area', pay
    assert drm['limit']['kind'] == 'drm' and not drm['ready'], drm
    assert trial['trial'] and trial['ready'] and not trial['limit'], trial
    assert over['ended'], over
    print('番剧看不了的说明通过：地区、大会员、加密、试看')
assert not trouble, sorted(set(trouble))
