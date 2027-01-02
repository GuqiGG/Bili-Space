"""把编好的程序整理成能给人的样子。
python tools/release.py stage [文件夹]   把 build 里新编的程序、更新程序、版本信息和许可放进 dist（或指定的文件夹）
python tools/release.py setup            由 dist 做安装包，放到 build/release，并给出更新清单要填的几项。只做文件，不上传
python tools/release.py manifest remaster|windows   做安装包，再写好更新清单；remaster 只推给重制版。要先改版本号和 assets/whats-new.json
python tools/release.py onefile [文件夹] [输出]   由 dist 做单文件版 Bili-Space-<版本>.exe，先编 build.ps1 -Target onefile"""
import ctypes, hashlib, json, os, pathlib, re, shutil, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

root = pathlib.Path(__file__).resolve().parents[1]
version = re.search(r'project\(BiliSpace VERSION ([\d.]+)', (root / 'CMakeLists.txt').read_text('utf-8'))[1]
iscc = root / 'Web_ver/.tools/inno-6.7.3/ISCC.exe'

# 放视频用的 ANGLE（把 OpenGL 翻成 D3D11）。取自 Electron 官方发布包 v43.10.1 的 win32-x64，BSD 协议
angle = pathlib.Path(os.environ.get('BILI_ANGLE') or r'D:\Dev\angle\electron-43.10.1-win32-x64')
angle_files = {'libEGL.dll': '293808c97f2b5482f876a55dc533c7f2fb5ff0a6462c59e50b880d0df3556d8c', 'libGLESv2.dll': 'be35bfef1e527ec3fda08f5c1fd8d88cdacfc5074c044742e7d70b5134581af8'}


# 微软的 C++ 运行库。不是每台电脑都有，网页版用不着它，所以从网页版更新过来的人很可能没有：没有就打不开，要自己带着
def runtime():
    vs = subprocess.run([os.path.expandvars(r'%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe'), '-latest', '-products', '*', '-property', 'installationPath'], capture_output=True, text=True).stdout.strip()
    found = sorted(p for p in pathlib.Path(vs, 'VC/Redist/MSVC').glob('*/x64/Microsoft.VC*.CRT') if 'debug' not in str(p).lower())
    assert found, '没找到 Visual Studio 的 VC/Redist'
    return sorted(found[-1].glob('*.dll'))


def stage(folder, built=root / 'build'):
    folder = pathlib.Path(folder); (folder / 'assets').mkdir(parents=True, exist_ok=True); (folder / 'licenses').mkdir(exist_ok=True)
    for name in ('Bili-Space.exe', 'Bili-Space-Update.exe'): shutil.copy2(built / name, folder / name)
    for name, sha in angle_files.items():
        assert hashlib.sha256((angle / name).read_bytes()).hexdigest() == sha, f'{name} 不是原来那个'
        shutil.copy2(angle / name, folder / name)
    for dll in runtime(): shutil.copy2(dll, folder / dll.name)
    (folder / 'vc_redist.x64.exe').unlink(missing_ok=True)
    # 更新程序和旧版的更新程序都靠它确认装上的是哪一版
    (folder / 'assets/app-info.json').write_text(json.dumps(dict(name='Bili-Space', version=version, author='GuqiGG'), indent=2), 'utf-8')
    shutil.copy2(root / 'assets/branding/bili-space.ico', folder / 'assets/bili-space.ico'); [shutil.copy2(root / name, folder / name) for name in ('LICENSE', 'LICENSE-NO-CLAUDE.md')]
    for source in (*(root / 'assets/ai/licenses').iterdir(), *(root / 'assets/licenses').iterdir()): shutil.copy2(source, folder / 'licenses' / source.name)


def setup():
    dist, out = root / 'dist', root / 'build/release'; out.mkdir(parents=True, exist_ok=True)
    source = out / 'source'; shutil.rmtree(source, ignore_errors=True)
    # 自己试用时留下的数据和旧程序不能进安装包
    shutil.copytree(dist, source, ignore=shutil.ignore_patterns('.appdata', 'Bili-Space.old*.exe', '*.log', '*.pdb'))
    assert (source / 'Bili-Space-Update.exe').exists() and json.loads((source / 'assets/app-info.json').read_text('utf-8'))['version'] == version, '先跑一次 stage'
    subprocess.run([iscc, '/Qp', f'/DAppVersion={version}', f'/DSourceDir={source}', f'/DOutputDir={out}', str(root / 'tools/installer/Bili-Space.iss')], check=True)
    # 免安装的压缩包。网页版的更新程序一定要清单里有它的地址、校验和大小，少了就整份不认
    portable = pathlib.Path(shutil.make_archive(str(out / f'Bili-Space-{version}-win64'), 'zip', source))
    shutil.rmtree(source); made = out / f'Bili-Space-{version}-Setup.exe'
    facts = dict(version=version, setupUrl=f'https://github.com/GuqiGG/Bili-Space/releases/download/v{version}/{made.name}', setupSha256=hashlib.sha256(made.read_bytes()).hexdigest(), setupSize=made.stat().st_size,
                 downloadUrl=f'https://bili.gvqi.top/releases/{portable.name}', sha256=hashlib.sha256(portable.read_bytes()).hexdigest(), size=portable.stat().st_size)
    print(json.dumps(facts, indent=2)); return facts


# 做好安装包，写好更新清单。remaster 只推给重制版，windows 是所有人（旧版也会更新过来）。只写在本地，提交推送以后才生效
def manifest(who):
    assert who in ('remaster', 'windows'), '要写推给谁：remaster 或 windows'
    news = json.loads((root / 'assets/whats-new.json').read_text('utf-8')); assert news['version'] == version, 'assets/whats-new.json 的版本号还没改'
    file = root / f'update-site/public/updates/{who}-x64.json'
    file.write_text(json.dumps(dict(schema=1, appId='bili-space', platform='windows-x64', **setup(), minimumSupportedVersion='0.1.0', force=False, silent=False, changelog=news['notes']), ensure_ascii=False, indent=2) + '\n', 'utf-8', newline='\n'); print('写好了', file)


# 用 Windows 自带的 LZMS 压，外壳也用它解，不用多带解压的库
def squeeze(data):
    api = ctypes.WinDLL('cabinet', use_last_error=True); engine = ctypes.c_void_p(); size = ctypes.c_size_t()
    api.Compress.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    assert api.CreateCompressor(5, None, ctypes.byref(engine)), ctypes.get_last_error()
    out = ctypes.create_string_buffer(len(data) + 65536)
    assert api.Compress(engine, data, len(data), out, len(out), ctypes.byref(size)), ctypes.get_last_error()
    api.CloseCompressor(engine); return out.raw[:size.value]


def onefile(folder=root / 'dist', out=None):
    folder = pathlib.Path(folder); out = pathlib.Path(out or root / f'build/release/Bili-Space-{version}.exe'); out.parent.mkdir(parents=True, exist_ok=True)
    assert json.loads((folder / 'assets/app-info.json').read_text('utf-8'))['version'] == version, '先跑一次 stage'
    # 自己试用留下的数据、旧程序、微软运行库的安装包都不要
    files = sorted((p for p in folder.rglob('*') if p.is_file() and not re.search(r'(^|/)\.appdata/|\.old\w*\.exe$|\.log$|vc_redist', p.relative_to(folder).as_posix())), key=lambda p: (p.suffix, p.name))
    whole = b''.join(struct.pack('<I', len(name)) + name + struct.pack('<Q', len(body)) + body for name, body in ((p.relative_to(folder).as_posix().encode(), p.read_bytes()) for p in files)) + struct.pack('<I', 0)
    # 切成几块，打开时能同时解
    step = max(1 << 24, (len(whole) + 5) // 6); parts = [whole[i:i + step] for i in range(0, len(whole), step)]
    with ThreadPoolExecutor(3) as pool: packed = list(pool.map(squeeze, parts))
    blob = b''.join(struct.pack('<QQ', len(a), len(b)) + b for a, b in zip(parts, packed)); shell = (root / 'build/onefile.exe').read_bytes()
    out.write_bytes(shell + blob + b'BILIPACK' + struct.pack('<QQ', len(shell), len(blob)) + hashlib.sha256(blob).digest() + struct.pack('<II', len(parts), 0))
    print(f'{out}  {out.stat().st_size / 1048576:.1f} MB，{len(files)} 个文件'); return out


if __name__ == '__main__':
    todo = sys.argv[1] if len(sys.argv) > 1 else ''
    if todo == 'stage': stage(sys.argv[2] if len(sys.argv) > 2 else root / 'dist')
    elif todo == 'setup': setup()
    elif todo == 'manifest': manifest(sys.argv[2] if len(sys.argv) > 2 else '')
    elif todo == 'onefile': onefile(*sys.argv[2:4])
    else: print(__doc__)
