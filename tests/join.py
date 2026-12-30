"""合并音视频的自动测试。用法：python tests/join.py [join-lab.exe]。要 ffmpeg。
自己做几种碎片式 MP4（和 B站给的一样），合起来以后逐个数据包和原文件比：内容、时间、关键帧都要一样；坏文件要说得出原因、不留垃圾。"""
import hashlib, os, pathlib, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
root = pathlib.Path(__file__).resolve().parents[1]
lab = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'build-fast/join-lab.exe'
work = pathlib.Path(os.environ.get('BILI_SMOKE_DIR') or tempfile.mkdtemp()); work.mkdir(exist_ok=True)
env = dict(os.environ); env['PATH'] = os.environ.get('BILI_QT', r'D:\Dev\Qt\6.12.1\msvc2022_64') + r'\bin;' + env['PATH']
run = lambda *a: subprocess.run([str(x) for x in a], capture_output=True, env=env)


def make(name, *codec, extra='', source='testsrc2=s=640x360:r=30:d=12'):
    path = work / name
    made = run('ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', source, *codec, '-movflags', '+frag_keyframe+empty_moov+default_base_moof+dash' + extra, '-frag_duration', '2000000', '-f', 'mp4', path)
    assert made.returncode == 0, made.stderr.decode()
    return path


def packets(path, kind):
    # 每个数据包：显示时间、解码时间、多大、是不是关键帧、内容的校验值
    out = run('ffprobe', '-v', 'error', '-select_streams', kind, '-show_entries', 'packet=pts_time,dts_time,size,flags,data_hash', '-show_data_hash', 'md5', '-of', 'csv=p=0', path)
    assert out.returncode == 0 and not out.stderr, out.stderr.decode()
    return [tuple(line.split(',')) for line in out.stdout.decode().split()]
# 新文件按原文件里写的起点对齐到零，所以前后差一个固定的数，每个包都得一样
near = lambda a, b, gap: abs(float(a) - float(b) - gap) < .0011


def check(name, video, audio):
    target = work / f'{name}.mp4'; done = run(lab, video, audio or '-', target); assert done.returncode == 0, (name, done.stdout.decode())
    for kind, source in (('v', video), ('a', audio)):
        if not source: continue
        old, new = packets(source, kind), packets(target, kind); assert len(old) == len(new) > 100, (name, kind, len(old), len(new))
        gap = float(old[0][0]) - float(new[0][0]); assert 0 <= gap < .1, (name, kind, gap)
        for a, b in zip(old, new): assert near(a[0], b[0], gap) and near(a[1], b[1], gap) and a[2:] == b[2:], (name, kind, a, b)
    # 从头到尾真的解一遍，一句抱怨都不许有
    play = run('ffmpeg', '-v', 'warning', '-i', target, '-f', 'null', '-'); assert play.returncode == 0 and not play.stderr, (name, play.stderr.decode())
    head = target.read_bytes()[:4096]; assert head[4:8] == b'ftyp' and b'moov' in head[:64], '说明没放在最前面'
    info = run('ffprobe', '-v', 'error', '-show_entries', 'format=duration,nb_streams', '-of', 'csv=p=0', target).stdout.decode().strip().split(',')
    assert int(info[0]) == (2 if audio else 1) and 11.9 < float(info[1]) < 12.2, (name, info)
    return name


sound = make('a.m4s', '-c:a', 'aac', '-b:a', '128k', source='sine=frequency=440:duration=12')
with ThreadPoolExecutor(4) as pool:
    # 写了起始点的那种（B站的就是）：延迟写 moov，里面会有 edts
    late = pool.submit(make, 'late.m4s', '-c:v', 'libx264', '-preset', 'veryfast', '-bf', '3', '-g', '60', '-pix_fmt', 'yuv420p', extra='+delay_moov')
    jobs = [pool.submit(make, 'avc.m4s', '-c:v', 'libx264', '-preset', 'veryfast', '-bf', '3', '-g', '60', '-pix_fmt', 'yuv420p'), pool.submit(make, 'hevc.m4s', '-c:v', 'libx265', '-preset', 'ultrafast', '-x265-params', 'log-level=error', '-g', '60', '-tag:v', 'hvc1', '-pix_fmt', 'yuv420p'),
        pool.submit(make, 'av1.m4s', '-c:v', 'libaom-av1', '-cpu-used', '8', '-row-mt', '1', '-g', '60', '-b:v', '600k', '-pix_fmt', 'yuv420p')]
    avc, hevc, av1 = [j.result() for j in jobs]
    names = list(pool.map(lambda a: check(*a), [('AVC', avc, sound), ('HEVC', hevc, sound), ('AV1', av1, sound), ('写了起点的 AVC', late.result(), sound), ('没有声音', avc, None)]))
# 坏文件
cut = work / 'cut.m4s'; cut.write_bytes(avc.read_bytes()[:-5000]); junk = work / 'junk.m4s'; junk.write_bytes(os.urandom(5000)); empty = work / 'empty.m4s'; empty.write_bytes(b'')
import random; random.seed(3); whole = avc.read_bytes()
for bad in (cut, junk, empty, work / 'nothing.m4s'):
    target = work / 'bad.mp4'; target.unlink(missing_ok=True); done = run(lab, bad, sound, target); assert done.returncode == 1 and done.stdout.strip() and not target.exists(), (bad, done.returncode, done.stdout.decode())
# 随便改坏开头的一些字节，只许好好地说不行（或者照样合出来），不许崩
def smash(i):
    dice = random.Random(i); body = bytearray(whole[:60000]); [body.__setitem__(dice.randrange(0, 1500), dice.randrange(256)) for _ in range(dice.randrange(1, 12))]
    path = work / f'smash{i}.m4s'; path.write_bytes(body); out = work / f'smash{i}.mp4'; code = run(lab, path, '-', out).returncode; path.unlink(); out.unlink(missing_ok=True); return code
with ThreadPoolExecutor(6) as pool: codes = list(pool.map(smash, range(120)))
assert set(codes) <= {0, 1}, sorted(set(codes))
print('合并通过：', '、'.join(names), '；坏文件说得出原因；改坏 120 次没崩')
