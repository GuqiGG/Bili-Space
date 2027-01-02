"""下载编译要用的 Qt 6.12.1：本体、着色器工具、图片格式。用法：python tools/getqt.py 文件夹
按官方清单来，清单核对 sha256，每个包核对 sha1。BILI_QT_MIRROR 可以换成离得近的镜像（校验值仍然取官方的）。
不用 aqtinstall：3.3.0 认不得 6.12 在服务器上的新摆法。装好以后把打印出来的文件夹交给 CMAKE_PREFIX_PATH"""
import concurrent.futures, hashlib, os, pathlib, shutil, subprocess, sys, urllib.request
import xml.etree.ElementTree as tree
home = 'https://download.qt.io/'; mirror = os.environ.get('BILI_QT_MIRROR', home).rstrip('/') + '/'
spot, kind, name = {'win32': ('windows_x86/desktop/qt6_6121/qt6_6121_msvc2022_64', 'win64_msvc2022_64', 'msvc2022_64'), 'linux': ('linux_x64/desktop/qt6_6121/qt6_6121', 'linux_gcc_64', 'gcc_64'), 'darwin': ('mac_x64/desktop/qt6_6121/qt6_6121', 'clang_64', 'macos')}[sys.platform]
base = 'online/qtsdkrepository/' + spot + '/'; out = pathlib.Path(sys.argv[1]).resolve() / '6.12.1' / name; keep = out.parent / ('.dl-' + name)
get = lambda url: urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'curl/8'}), timeout=120).read()
if (out / 'bin').exists(): print(out); sys.exit()
listing = get(home + base + 'Updates.xml'); assert hashlib.sha256(listing).hexdigest() == get(home + base + 'Updates.xml.sha256').decode().split()[0].lower(), '清单校验不对'
want = {f'qt.qt6.6121.{kind}', f'qt.qt6.6121.addons.qtshadertools.{kind}', f'qt.qt6.6121.addons.qtimageformats.{kind}'}
jobs = [(p.findtext('Name'), p.findtext('Version') + a.strip()) for p in tree.fromstring(listing).iter('PackageUpdate') if p.findtext('Name') in want for a in (p.findtext('DownloadableArchives') or '').split(',') if a.strip()]
jobs = [j for j in jobs if 'qtdoc' not in j[1]]; assert {j[0] for j in jobs} == want, jobs
keep.mkdir(parents=True, exist_ok=True); out.mkdir(parents=True, exist_ok=True)
def fetch(job):
    path = base + job[0] + '/' + job[1]; file = keep / job[1]; good = get(home + path + '.sha1').decode().split()[0].lower()
    for turn in range(4):
        try:
            if file.exists() and hashlib.sha1(file.read_bytes()).hexdigest() == good: return file
            file.write_bytes(get((mirror if turn < 3 else home) + path))
        except OSError as error: print('再试一次', job[1], error, file=sys.stderr)
    raise SystemExit('下载不对 ' + job[1])
with concurrent.futures.ThreadPoolExecutor(4) as pool: files = list(pool.map(fetch, jobs))
unpack = [r'C:\Windows\System32\tar.exe', '-xf'] if sys.platform == 'win32' else ['7z', 'x', '-y', '-bd', '-bso0'] if shutil.which('7z') else ['bsdtar' if shutil.which('bsdtar') else 'tar', '-xf']
for file in files: subprocess.run([*unpack, str(file)], cwd=out, check=True)
# 有的包里自己带了「6.12.1/平台」两层
inner = out / '6.12.1' / name
if inner.exists():
    shutil.copytree(inner, out, dirs_exist_ok=True, symlinks=True); shutil.rmtree(out / '6.12.1')
# Linux 的 ICU 那几个库直接放在最外面
for lib in list(out.glob('libicu*')): lib.replace(out / 'lib' / lib.name)
if (out / 'opengl32sw.dll').exists(): (out / 'opengl32sw.dll').replace(out / 'bin/opengl32sw.dll')
if not (out / 'bin/qt.conf').exists(): (out / 'bin/qt.conf').write_text('[Paths]\nPrefix=..\n')
shutil.rmtree(keep); print(out)
