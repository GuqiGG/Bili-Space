"""发布到 GitHub：先建草稿、传文件、逐个核对校验值，全对了才公开，最后把更新清单推到 master（老客户端从那儿读）。
先改好版本号、assets/whats-new.json、docs/releases/RELEASE-<版本>.md，编好正式版和单文件外壳，提交并推送。
用法：python tools/publish.py 准备 | 草稿 | 公开 | 清单。一步一步来，每步都能重跑；已经公开的文件绝不覆盖"""
import hashlib, json, pathlib, re, subprocess, sys
root = pathlib.Path(__file__).resolve().parents[1]; out = root / 'build/release'; repo = 'GuqiGG/Bili-Space'
version = re.search(r'project\(BiliSpace VERSION ([\d.]+)', (root / 'CMakeLists.txt').read_text('utf-8'))[1]; tag = 'v' + version
files = [out / f'Bili-Space-{version}-{n}' for n in ('Setup.exe', 'win64.zip', 'onefile.exe')]; sums = out / 'SHA256SUMS.txt'; notes = root / f'docs/releases/RELEASE-{version}.md'; plan = out / 'windows-x64.json'
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
def run(*a, **k): return subprocess.run([str(x) for x in a], check=True, cwd=k.pop('cwd', root), capture_output=True, text=True, encoding='utf-8', **k).stdout.strip()
def api(path, *a): return json.loads(run('gh', 'api', f'repos/{repo}/{path}', *a) or 'null')
def release(): return next((r for r in api('releases?per_page=30') if r['tag_name'] == tag), None)
def check(one):
    have = {a['name']: a for a in one['assets']}
    for p in [*files, sums]: assert have.get(p.name, {}).get('digest') == 'sha256:' + sha(p), ('对不上', p.name, have.get(p.name, {}).get('digest'))
step = sys.argv[1]
if step == '准备':
    import importlib.util
    spec = importlib.util.spec_from_file_location('release', root / 'tools/release.py'); tool = importlib.util.module_from_spec(spec); spec.loader.exec_module(tool)
    tool.stage(root / 'dist'); facts = tool.setup(); tool.onefile(root / 'dist', files[2])
    news = json.loads((root / 'assets/whats-new.json').read_text('utf-8')); assert news['version'] == version and notes.exists()
    plan.write_text(json.dumps(dict(schema=1, appId='bili-space', platform='windows-x64', **facts, minimumSupportedVersion='0.1.0', force=False, silent=False, changelog=news['notes']), ensure_ascii=False, indent=2) + '\n', 'utf-8', newline='\n')
    sums.write_text(''.join(f'{sha(p)}  {p.name}\n' for p in files), 'utf-8', newline='\n'); print(sums.read_text('utf-8'))
if step == '草稿':
    assert not run('git', 'status', '--porcelain'), '还有没提交的'; head = run('git', 'rev-parse', 'HEAD'); assert run('git', 'ls-remote', 'origin', 'refs/heads/remaster').split()[0] == head, '还没推上去'
    one = release(); assert not one or one['draft'], '已经公开了，不能再动'
    if not one: run('gh', 'release', 'create', tag, '-R', repo, '--draft', '--target', head, '--title', f'Bili-Space {version}', '--notes-file', notes)
    else: run('gh', 'release', 'edit', tag, '-R', repo, '--target', head, '--notes-file', notes)
    run('gh', 'release', 'upload', tag, '-R', repo, '--clobber', *files, sums); check(release()); print('草稿好了，校验值都对')
if step == '公开':
    one = release(); check(one); run('gh', 'release', 'edit', tag, '-R', repo, '--draft=false', '--latest'); one = release(); assert not one['draft']; check(one); print('公开了', one['html_url'])
if step == '清单':
    one = release(); assert one and not one['draft']; check(one); path = 'contents/update-site/public/updates/windows-x64.json'; import base64
    old = api(path + '?ref=master'); new = plan.read_text('utf-8'); assert json.loads(new)['setupSha256'] == sha(files[0])
    if base64.b64decode(old['content']).decode() != new: run('gh', 'api', f'repos/{repo}/{path}', '-X', 'PUT', '-f', f'message=Publish verified {version} in-app update manifest [skip ci]', '-f', 'branch=master', '-f', 'sha=' + old['sha'], '-f', 'content=' + base64.b64encode(new.encode()).decode())
    print('清单推上去了', json.loads(new)['version'])
