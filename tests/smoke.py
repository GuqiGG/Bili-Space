"""把顶栏、菜单和每一页设置都操作一遍，核对状态、崩溃和界面报错。
用法：python tests/smoke.py [exe] [次数]。窗口待在最底层，不抢焦点，也不碰系统的鼠标键盘。"""
import json, os, pathlib, shutil, subprocess, sys, tempfile
root = pathlib.Path(__file__).resolve().parents[1]
exe = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'dist/Bili-Space.exe'
# 连本机的假 B站，不去真的站上搜东西
args, sys.argv = sys.argv, sys.argv[:2]
import fake
sys.argv, env = args, fake.env
# 假装是旧版留下的设置：一项正常，一项超出范围，一项重制版不认识
schema = json.loads((root / 'assets/settings.json').read_text('utf-8'))
plain = next(r['key'] for p in schema['pages'] if p['id'] == 'play' for g in p.get('groups', [p]) for r in g['rows'] if isinstance(schema['defaults'].get(r.get('key')), bool))
old = json.dumps({'config': {plain: not schema['defaults'][plain], 'progressHeight': 99999, 'nobodyKnows': 1}, 'searchHistory': ['x']})
for turn in range(int(sys.argv[2]) if len(sys.argv) > 2 else 1):
    work = pathlib.Path(os.environ.get('BILI_SMOKE_DIR') or tempfile.mkdtemp()); work.mkdir(exist_ok=True); (work / 'prefs.json').unlink(missing_ok=True)
    shutil.copy(root / 'tests/smoke.json', work / 'smoke.json'); (work / 'web.json').write_text(old, 'utf-8')
    for _ in range(3):
        run = subprocess.run([str(exe), '--probe', str(work / 'smoke.json')], env=env, capture_output=True, timeout=90)
        lines = (run.stdout + run.stderr).decode('utf-8', 'replace').splitlines()
        # 桌面美化 WacOS 往程序里塞的模块偶尔会在启动时崩，不是我们的问题，重来一次
        if run.returncode == 0 or not any('WacOS' in l for l in lines): break
        (work / 'prefs.json').unlink(missing_ok=True); print('（WacOS 的模块崩了一次，重跑）')
    assert run.returncode == 0, (hex(run.returncode & 0xffffffff), lines[-30:])
    trouble = [l for l in lines if any(w in l for w in ('qrc:', 'Error', '找不到', '调用失败', '崩溃'))]
    assert not trouble, sorted(set(trouble))
    assert '全部走完' in lines, lines[-5:]
    got = [json.loads(l.split(' ', 1)[1])['r'] for l in lines if l.startswith(('report ', 'setPref '))]
    states, values = [g for g in got if isinstance(g, dict)], [g for g in got if not isinstance(g, dict)]
    assert [s['categories'] for s in states[:2]] == [True, False]
    assert states[2]['route'] == 'history' and states[3]['route'] == 'search'
    assert states[4]['search'] > 238, '拖搜索框没有变宽'
    assert values[-5:] == ['light', 'light', 147, 147, '#00a1d6'], values
    assert states[5]['settings'] is False
    for s in states: assert s['ui'] == int(min(1.28, max(1, 1 + .2 * (1240 / s['width']) ** 2)) * 50 + .5) / 50, s
    assert states[6]['width'] == 760
    assert states[8]['maximized'] and states[8]['width'] > 1178, states[8]
    assert not states[9]['maximized'] and (states[9]['width'], states[9]['height']) == (1178, 806), states[9]
    assert states[10]['settings'] and states[10]['page'] == 'developer', states[10]
    saved = json.loads((work / 'prefs.json').read_text('utf-8'))
    assert saved['theme'] == 'light' and saved['settingsZoom'] == 147, saved
    assert saved[plain] is not schema['defaults'][plain], '旧版的设置没有带过来'
    assert saved.get('progressHeight', schema['defaults']['progressHeight']) == schema['defaults']['progressHeight'] and 'nobodyKnows' not in saved, saved
    assert (work / 'web.json').read_text('utf-8') == old, '旧版的设置文件被改了'
    # 换页曾经因为缺字卡过 1 秒，见 main.cpp 的 warmFonts
    slowest = {l.split(' ')[0]: float(l.split('最慢 ')[1].split('ms')[0]) for l in lines if 'fps' in l}
    assert slowest['设置换页'] < 500, slowest
    print('通过', turn + 1); print('\n'.join('  ' + l for l in lines if 'fps' in l))
