"""编好正式版以后打包给人用：文件夹、压缩包、单文件，各自在清空 PATH 的环境里试开一次。
先 `tools/build.ps1`（正式版）和 `tools/build.ps1 -Target onefile`，再 `python tools/pack.py 输出文件夹`。不上传。"""
import json, os, pathlib, re, shutil, subprocess, sys, tempfile, zipfile
root = pathlib.Path(__file__).resolve().parents[1]; out = pathlib.Path(sys.argv[1]).resolve(); me = [sys.executable, '-X', 'utf8']
version = re.search(r'project\(BiliSpace VERSION ([\d.]+)', (root / 'CMakeLists.txt').read_text('utf-8'))[1]
assert (out / 'Bili-Space-Remaster' / 'Qt6Core.dll').exists() or (root / 'dist/Qt6Core.dll').exists(), '缺 Qt 的 DLL，先 build.ps1 -Deploy'
run = lambda *a: subprocess.run([*me, *map(str, a)], check=True, cwd=root)
run(root / 'tools/release.py', 'stage', root / 'dist')
folder = out / 'Bili-Space-Remaster'
if not folder.exists(): shutil.copytree(root / 'dist', folder, ignore=shutil.ignore_patterns('.appdata', '*.pdb', '*.log'))
run(root / 'tools/release.py', 'stage', folder)
# 文件夹版：只留系统的 PATH，放在别的地方开，缺 DLL 就会露馅
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
    there = pathlib.Path(t) / 'app'; shutil.copytree(folder, there); (pathlib.Path(t) / 'p.json').write_text(json.dumps([{'size': [1178, 806], 'wait': 2500}, {'call': 'report', 'print': True, 'wait': 200}, {'shot': 'p.png'}]), 'utf-8')
    clean = {k: v for k, v in os.environ.items() if not k.upper().startswith(('QT', 'QML', 'BILI'))}; clean['PATH'] = r'C:\Windows\System32;C:\Windows'
    got = subprocess.run([str(there / 'Bili-Space.exe'), '--probe', str(pathlib.Path(t) / 'p.json')], env=clean, cwd=t, capture_output=True, timeout=60)
    assert got.returncode == 0 and (pathlib.Path(t) / 'p.png').stat().st_size > 9000, (hex(got.returncode & 0xffffffff), got.stderr[-500:])
    print('文件夹版：空 PATH 开得起来', flush=True)
one = root / 'build/one/Bili-Space.exe'; one.parent.mkdir(exist_ok=True); run(root / 'tools/release.py', 'onefile', root / 'dist', one); run(root / 'tests/onefile.py', one)
made = out / 'Bili-Space-Remaster.zip'; fresh = made.with_suffix('.new')
with zipfile.ZipFile(fresh, 'w', zipfile.ZIP_DEFLATED, compresslevel=5) as z:
    for f in sorted(folder.rglob('*')):
        if f.is_file(): z.write(f, f.relative_to(out))
with zipfile.ZipFile(fresh) as z: assert z.testzip() is None and any(n.endswith('libmpv-2.dll') for n in z.namelist())
os.replace(fresh, made); last = out / f'Bili-Space-{version}-单文件.exe'; shutil.copy2(one, last)
print('打包好了', made, last, last.stat().st_size >> 20, 'MB')
