"""点进视频的第一声：不管开没开超分、补帧，开头只能起播一次，不能刚出声又重新对。要有 ffmpeg。用法：python tests/first.py [exe]"""
import subprocess, sys
import fake
from fake import play, saving, server, stock, work

HOST = f'http://127.0.0.1:{server.server_port}'
for name, how in (('v.mp4', ['testsrc2=s=1280x720:r=30:d=12', '-c:v', 'libx264', '-preset', 'ultrafast', '-g', '60', '-pix_fmt', 'yuv420p']), ('a.mp4', ['sine=frequency=440:duration=12', '-c:a', 'aac'])):
    if not (work / name).exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', *how, '-movflags', '+frag_keyframe+empty_moov+default_base_moof', str(work / name)], check=True)
    stock[name] = (work / name).read_bytes()
url = lambda n: dict(baseUrl=f'{HOST}/node/one/{n}', backupUrl=[])
saving['data'] = dict(quality=80, dash=dict(duration=12, video=[dict(id=80, bandwidth=3000000, codecid=7, codecs='avc1.64001F', width=1280, height=720, **url('v.mp4'))], audio=[dict(id=30280, bandwidth=192000, codecs='mp4a.40.2', **url('a.mp4'))]), support_formats=[])
call = lambda name, arg=None, wait=300, **more: {'call': name, 'wait': wait, **({} if arg is None else {'arg': arg}), **more}
fake.env['BILI_MPV_LOG'] = '1'
for name, sets in (('plain', []), ('fill', [['fiMode', 'rife']]), ('super', [['srScale', 2], ['srModel', 'general'], ['srMode', 'performance']])):
    got, _ = play(name, [{'size': [1178, 806], 'wait': 700}, *[call('setPref', s, 80) for s in sets], call('outsideTo', 'https://www.bilibili.com/video/' + fake.bv(1), 50), call('videoState', until={'ready': True}, limit=150, wait=2500), {'call': 'videoState', 'print': True}, call('setPref', ['fiMode', 'off'], 1500), {'call': 'videoState', 'print': True}])
    # 最后把补帧关掉时会重新对一次，那是应该的
    log = (work / f'{name}.log').read_text('utf-8', 'replace'); starts = log.count('playback restart complete'); most = 2 if name == 'fill' else 1
    assert starts == most, (name, '起播了', starts, '次，应该是', most); assert got[-2]['position'] > 1.5 and got[-1]['position'] > got[-2]['position'], (name, [g['position'] for g in got])
    if name == 'fill': assert log.index('audio-delay=0.12') < log.index('starting audio playback'), '声音要在出声之前就推迟好'
print('点进视频的第一声通过：关着、补帧、超分都只起播一次')
