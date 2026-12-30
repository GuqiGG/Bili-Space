"""单文件版的自动测试。用法：python tests/onefile.py 单文件.exe。PATH 清空，解到临时文件夹，接本机假 B站，不碰这台电脑上的数据。"""
import json, os, pathlib, shutil, subprocess, sys, time
one = pathlib.Path(sys.argv[1]).resolve()
import fake
from fake import env, work

home = work / 'local'; app = home / 'Bili-Space/app'; shutil.rmtree(home, ignore_errors=True); home.mkdir()
clean = {k: v for k, v in env.items() if not k.upper().startswith(('QT_PLUGIN', 'QML', 'QT_QPA', 'BILI_QT', 'BILI_MPV'))}; clean.update(PATH=r'C:\Windows\System32;C:\Windows', BILI_ONEFILE_DIR=str(home))
fake.films()


def go(exe=one, name='one', wait=600, more=()):
    steps = work / f'{name}.json'; steps.write_text(json.dumps([{'size': [1178, 806], 'wait': wait}, *more, {'call': 'report', 'print': True}])); began = time.time()
    done = subprocess.run([exe, '--probe', steps], env=clean, capture_output=True, timeout=100); text = (done.stdout + done.stderr).decode('utf-8', 'replace')
    return done.returncode, text, time.time() - began


# 程序刚退出时杀毒软件还占着文件，等它放手
def patient(act):
    for i in range(50):
        try: return act()
        except OSError:
            if i == 49: raise
            time.sleep(.2)


# 第一次：解开、打开、放一个视频，用到的 DLL 都在自己文件夹里
code, text, first = go(more=[{'call': 'outsideTo', 'arg': 'https://www.bilibili.com/video/' + fake.bv(1), 'wait': 500}, {'call': 'videoState', 'until': {'ready': True}, 'limit': 150, 'wait': 600}, {'call': 'videoState', 'print': True}])
assert code == 0 and '"route":"video"' in text and '"ready":true' in text, (code, text[-1500:])
assert (app / 'Bili-Space.exe').exists() and not (home / 'Bili-Space/app.new').exists() and not list(app.rglob('*vc_redist*')) and not (app / '.appdata').exists()
code, text, second = go(); assert code == 0 and 'route' in text and second < first, (code, first, second)
# 坏了一个字节就不解；原来能用的不受影响
bad = work / 'bad.exe'; body = bytearray(one.read_bytes()); body[len(body) // 2] ^= 1; bad.write_bytes(body); spare = dict(clean); shutil.rmtree(home); home.mkdir()
code, text, _ = go(bad); assert code == 1 and not app.exists(), (code, text[-300:]); patient(lambda: bad.write_bytes(bytes(body[:-1000]))); assert go(bad)[0] == 1; patient(bad.unlink)
# 两个一起点开
steps = work / 'both.json'; steps.write_text(json.dumps([{'size': [1178, 806], 'wait': 500}, {'call': 'report', 'print': True}]))
both = [subprocess.Popen([one, '--probe', steps], env=clean, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for _ in range(2)]
for p in both: out = p.communicate(timeout=100)[0].decode('utf-8', 'replace'); assert p.returncode == 0 and 'route' in out, out[-600:]
# 解出来的那份自己更新过、比这个新：不许退回旧的；比这个旧的：换掉
info = app / 'assets/app-info.json'; (app / 'onefile.id').write_bytes(b'other'); info.write_text('{"name": "Bili-Space", "version": "9.0.0"}'); assert go()[0] == 0 and '9.0.0' in info.read_text(), '把更新过的退回去了'
info.write_text('{"version": "1.9.9"}'); (app / 'stale.txt').write_text('x'); assert go()[0] == 0 and '1.9.9' not in info.read_text() and not (app / 'stale.txt').exists() and not (home / 'Bili-Space/app.old').exists(), '旧的没换掉'
# 旧的还开着（多半是缩在托盘里）：关掉它，换上新的；会听话的几下就退，不会听话的旧版也关得掉；别处的同名程序不能动
steps = work / 'busy.json'; steps.write_text(json.dumps([{'size': [1178, 806], 'wait': 30000}])); other = home / 'elsewhere'; shutil.copytree(app, other)
bystander = subprocess.Popen([other / 'Bili-Space.exe', '--probe', steps], env=clean, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
info.write_text('{"version": "1.9.9"}'); (app / 'onefile.id').write_bytes(b'other'); busy = subprocess.Popen([app / 'Bili-Space.exe', '--probe', steps], env=clean, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(2)
code, text, _ = go(); assert code == 0 and 'route' in text and '1.9.9' not in info.read_text(), ('旧的开着时没有换成新的', code, text[-300:]); assert busy.wait(3) is not None and bystander.poll() is None, '关错了程序'
bystander.kill(); bystander.wait(); time.sleep(.5)
shutil.rmtree(home)
print(f'单文件版通过：{one.stat().st_size / 1048576:.1f} MB，第一次 {first:.1f} 秒（含放视频），之后 {second:.1f} 秒；坏文件不解、两个一起开、不退回旧版、旧的开着就关掉换新的')
