"""软件更新的自动测试。用法：python tests/update.py [exe] [rules|exit|now|bad|must]，不写就全测。
清单和安装包由本机假服务器给；安装包是真的 Inno Setup 现做的，装进临时文件夹，不碰这台电脑上装着的软件。"""
import hashlib, json, os, pathlib, shutil, subprocess, sys, time
import fake
from fake import cuts, env, manifests, owned, play, ranges, setups, trouble, work

NEW = '9.9.9'
root = pathlib.Path(__file__).resolve().parents[1]
iscc = pathlib.Path(os.environ.get('BILI_ISCC') or r'D:\BiliSpace-Dev\_remote\Web_ver\.tools\inno-6.7.3\ISCC.exe')
home, box = work / 'home', work / 'updates'
for old in (home, box): shutil.rmtree(old, ignore_errors=True)
env['BILI_INSTALL_DIR'] = str(home)
look, sheet = {'call': 'updateState', 'print': True}, {'call': 'sheetState', 'print': True}
start = {'size': [1178, 806], 'wait': 400}
do = lambda what: {'call': 'updateDo', 'arg': what, 'wait': 100}
till = lambda stage: {'call': 'updateState', 'until': {'stage': stage}, 'limit': 200, 'print': True, 'wait': 400}
click = lambda to, wait=500: {'click': to, 'wait': wait}
shot = lambda name: {'shot': f'{name}.png'}


def notice(version=NEW, **more):
    body = setups.get(f'Bili-Space-{version}-Setup.exe', b'MZ')
    return dict(dict(schema=1, appId='bili-space', platform='windows-x64', version=version, minimumSupportedVersion='0.1.0', force=False, silent=False, changelog=['第一条改动', '第二条改动：' + '写得长一点看看怎么折行，' * 4],
        setupUrl=f'https://github.com/GuqiGG/Bili-Space/releases/download/v{version}/Bili-Space-{version}-Setup.exe', setupSha256=hashlib.sha256(body).hexdigest(), setupSize=len(body)), **more)


# 假装这里装着旧版；安装包里是新版
def prepare():
    source = work / 'source'; shutil.rmtree(source, ignore_errors=True); (source / 'assets').mkdir(parents=True); (home / 'assets').mkdir(parents=True)
    for folder in (source, home): shutil.copy(fake.exe.parent / 'Bili-Space-Update.exe', folder / 'Bili-Space.exe')
    (home / 'assets/app-info.json').write_text('{"version": "2.0.0"}'); (source / 'assets/app-info.json').write_text(json.dumps(dict(name='Bili-Space', version=NEW), indent=2)); (source / 'new.txt').write_text('new')
    run = subprocess.run([iscc, '/Qp', '/DTestInstall', f'/DAppVersion={NEW}', f'/DSourceDir={source}', f'/DOutputDir={work}', str(root / 'tools/installer/Bili-Space.iss')], capture_output=True)
    assert run.returncode == 0, run.stdout.decode('gbk', 'replace') + run.stderr.decode('gbk', 'replace')
    setups[f'Bili-Space-{NEW}-Setup.exe'] = (work / f'Bili-Space-{NEW}-Setup.exe').read_bytes()


def result():
    for _ in range(300):
        if (box / 'install-result.json').exists(): time.sleep(.4); return json.loads((box / 'install-result.json').read_text('utf-8'))
        time.sleep(.1)
    raise AssertionError('更新程序没有给结果\n' + (box / 'update.log').read_text('utf-8'))
version = lambda: json.loads((home / 'assets/app-info.json').read_text())['version']


# 清单的各种情况
def rules():
    setups['Bili-Space-9.9.9-Setup.exe'] = b'MZ' + b'x' * 3000
    good = notice(); old = notice('1.0.9')
    cases = [((None, None), 'error', '无法连接'), ((dict(good, appId='other'), old), 'latest', '最新'), ((old, None), 'latest', '最新'), ((dict(good, setupUrl='https://evil.example/Bili-Space-9.9.9-Setup.exe'), None), 'error', '安装包清单'),
        ((dict(good, version='9.9'), None), 'error', '版本号'), ((dict(good, changelog=[]), None), 'error', '更新日志'), ((dict(good, force='yes'), None), 'error', '校验失败')]
    manifests[:] = [c[0] for c in cases] + [(dict(good, silent=True), old)]
    steps = [start]
    for _, stage, _ in cases: steps += [do('check'), till(stage)]
    got, _ = play('rules', [*steps, {'call': 'setPref', 'arg': ['updateChannel', 'stable'], 'wait': 200}, do('check'), till('skipped'), {'call': 'openSettings', 'arg': 'about', 'wait': 900}, shot('skipped'), click('act-检查更新'), till('ready'), sheet])
    for (_, stage, words), state in zip(cases, got): assert state['stage'] == stage and words in state['message'], (stage, words, state)
    skipped, ready, quiet = got[len(cases):]
    assert skipped['stage'] == 'skipped' and '9.9.9' in skipped['message'] and ready['ready'] and not ready['asking'] and not quiet['open'], (skipped, ready, quiet)
    shutil.rmtree(box); print('清单规则通过：断网、认错、假地址、坏版本号、没日志、稳定版跳过小更新、手动下载、小更新不弹窗')


# 只推给重制版：旧版那份清单还是老版本，重制版专用的那份有新的，也要能更新；专用的没有、坏了都不影响
def own():
    prepare(); manifests[:] = [(notice('1.0.9'), notice('1.0.9'))]; owned[:] = [notice(silent=False)]
    got, _ = play('own', [start, do('check'), till('ready'), sheet]); assert got[0]['version'] == NEW and got[1]['open'], got
    for one in ([], [dict(schema=9)]):
        for old in (home, box): shutil.rmtree(old, ignore_errors=True)
        prepare(); manifests[:] = [(notice('1.0.9'), None)]; owned[:] = one
        got, _ = play('own-none', [start, do('check'), till('latest')]); assert got[-1]['stage'] == 'latest', got
    owned.clear(); print('重制版专用的更新清单通过')


# 大更新：断线续传，弹窗选「稍后」，退出时装，不重新打开
def exit_():
    prepare(); size = len(setups[f'Bili-Space-{NEW}-Setup.exe']); manifests[:] = [(None, notice())]; cuts[:] = [size // 3, size // 2]
    got, _ = play('exit', [start, do('check'), till('ready'), sheet, shot('ask'), click('sheet-1'), look, sheet])
    ready, ask, later, closed = got
    assert ready['asking'] and ready['version'] == NEW and ask['open'] and ask['title'] == '新版本已下载好' and ask['buttons'] == ['忽略此版本', '稍后', '现在重启更新'] and ask['lines'] == 2, (ready, ask)
    assert not later['asking'] and '退出客户端时' in later['message'] and not closed['open'], (later, closed)
    assert ranges[0] == 0 and len(ranges) == 3 and 0 < ranges[1] < ranges[2] <= size // 2, ranges
    assert result() == dict(success=True, version=NEW, message='更新完成') and version() == NEW and (home / 'new.txt').exists()
    log = (box / 'update.log').read_text('utf-8'); assert 'reopened' not in log and 'installing on exit' in log, log
    assert not (box / f'Bili-Space-{NEW}-Setup.exe').exists(), '装完没删安装包'
    print('退出时更新通过：断线两次接着下、弹窗、稍后、退出后装好、不重新打开')


# 马上更新：软件退掉、装好、再打开；下次开起来说一声
def now():
    prepare(); manifests[:] = [(notice(), None)]
    got, _ = play('now', [start, do('check'), till('ready'), click('sheet-2', 3000), look]); assert len(got) == 1, '点了马上更新，软件没有退'
    assert result()['success'] and version() == NEW and 'reopened' in (box / 'update.log').read_text('utf-8')
    (report,), _ = play('after', [start, {'wait': 1800}, {'call': 'report', 'print': True}]); assert report['toast'] == '已更新到 9.9.9', report
    print('马上更新通过：退出、安装、重新打开、下次提示')


# 安装包不对：校验不过就删；下好以后被换掉，更新程序拒绝装，软件照常开着；忽略
def bad():
    prepare(); real = notice(); manifests[:] = [(dict(real, setupSha256='0' * 64), None), (real, None)]
    package = box / f'Bili-Space-{NEW}-Setup.exe'
    got, _ = play('bad', [start, do('check'), till('error'), do('check'), till('ready'), sheet, click('sheet-0'), look, sheet]); wrong, ready, ask, ignored, closed = got
    assert '校验失败' in wrong['message'] and ready['ready'] and ask['open'], (wrong, ready)
    assert ignored['stage'] == 'ignored' and not ignored['ready'] and not closed['open'] and not package.exists(), ignored
    assert version() == '2.0.0'
    # 直接叫更新程序装一个被改过的包
    package.write_bytes(setups[package.name] + b'!'); helper = box / 'Bili-Space-Update.exe'; shutil.copy(fake.exe.parent / 'Bili-Space-Update.exe', helper)
    run = lambda *a: subprocess.run([helper, '0', *a], timeout=60).returncode
    assert run(home, package, real['setupSha256'], NEW, '0', 'x') == 1 and '已改变' in result()['message'] and version() == '2.0.0'
    (box / 'install-result.json').unlink(); assert run('C:\\', package, real['setupSha256'], NEW, '0', 'x') == 1 and '目录无效' in result()['message']
    (box / 'install-result.json').unlink(); assert run(home, work / f'Bili-Space-{NEW}-Setup.exe', real['setupSha256'], NEW, '0', 'x') == 1 and '路径无效' in result()['message']
    (again,), _ = play('failed', [start, look]); assert '上次更新未完成' in again['message'], again
    print('坏安装包通过：校验不过就删、忽略、被改过的不装、奇怪的路径不装、失败会说明')


# 停用的版本：关不掉；断网重开也一样；换成不强制的就放行
def must():
    prepare(); manifests[:] = [(dict(notice(), minimumSupportedVersion='9.0.0', silent=True), notice())]
    got, _ = play('must', [start, do('check'), till('ready'), sheet, shot('must'), {'key': 0x01000000, 'wait': 600}, sheet, {'click': [100, 700], 'wait': 600}, sheet]); state, *asks = got
    assert state['required'] and not state['asking'] and all(a['open'] and a['locked'] and '安装并重启' in a['buttons'] for a in asks), got
    manifests[:] = [(None, None), (notice('1.0.9'), None)]
    got, _ = play('again', [start, look, do('check'), till('error'), sheet, do('check'), till('latest'), {'wait': 400}, sheet]); first, off, held, free, gone = got
    assert first['required'] and off['required'] and held['open'] and not free['required'] and not gone['open'], got
    # 打开的时候那份记录正被杀毒软件占着：放开以后还是要认
    manifests[:] = [(dict(notice(), minimumSupportedVersion='9.0.0', silent=True), notice())]; play('note', [start, do('check'), till('ready')])
    import ctypes, threading
    grab = ctypes.windll.kernel32.CreateFileW; grab.restype = ctypes.c_void_p; held = grab(str(box / 'required.json'), 0x80000000, 0, None, 3, 0, None); assert held not in (None, ctypes.c_void_p(-1).value), '占不住那个文件'
    threading.Timer(4, lambda: ctypes.windll.kernel32.CloseHandle(ctypes.c_void_p(held))).start(); manifests[:] = [(None, None)]
    got, _ = play('held', [start, look, {'wait': 4500}, do('check'), till('error'), sheet]); assert got[-2]['required'] and got[-1]['open'], ('记录被占过就忘了', got)
    print('停用的版本通过：弹窗关不掉、断网也记得、解除以后能用')


parts = dict(rules=rules, own=own, exit=exit_, now=now, bad=bad, must=must)
for name in sys.argv[2:] or parts:
    for old in (home, box): shutil.rmtree(old, ignore_errors=True)
    ranges.clear(); cuts.clear(); parts[name]()
assert not trouble, sorted(set(trouble))
