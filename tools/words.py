"""找出界面上还没有译文的中文。用法：python tools/words.py [语言] > 清单.txt
词库是 assets/i18n/语言.json（旧版带来的）和 语言-extra.json（重制版加的）。每行一句，可以直接翻译。"""
import json, pathlib, re, sys
root = pathlib.Path(__file__).resolve().parents[1]; language = sys.argv[1] if len(sys.argv) > 1 else 'en'
book = {}
for name in (language, language + '-extra'):
    p = root / f'assets/i18n/{name}.json'
    if p.exists(): book |= {k: v for k, v in json.loads(p.read_text('utf-8')).items() if v and v != k}
han = lambda s: len(re.findall('[\u3400-\u9fff\uf900-\ufaff]', s))
pattern = re.compile('|'.join(map(re.escape, sorted(book, key=len, reverse=True))) or '(?!)')
def known(text): return text.strip() in book or sum(map(han, pattern.findall(text))) == han(text)
found = {}
def add(text, where):
    text = text.replace('\\n', '\n').replace('\\"', '"')
    if han(text) and not known(text): found.setdefault(text.strip(), where)
def walk(x):
    if isinstance(x, dict): [add(v, '设置') if isinstance(v, str) else walk(v) for v in x.values()]
    elif isinstance(x, list): [add(v, '设置') if isinstance(v, str) else walk(v) for v in x]
walk(json.loads((root / 'assets/settings.json').read_text('utf-8'))['pages'])
for p in sorted((root / 'qml').rglob('*.qml')):
    for line in p.read_text('utf-8').splitlines():
        line = re.sub(r'(^|\s)//.*', '', line)
        # 正则、测试入口、同义词表不算
        if 'synonyms' in line or 'function ' in line and 'State()' in line: continue
        for text in re.findall(r'"((?:[^"\\]|\\.)*)"', line): add(text, p.stem)
for p in sorted((root / 'src').rglob('*.cpp')):
    for line in p.read_text('utf-8').splitlines():
        if 'QStringLiteral' in line and 'printf' not in line: [add(t, p.stem) for t in re.findall(r'QStringLiteral\("((?:[^"\\]|\\.)*)"\)', line)]
if __name__ == '__main__':
    last = ''
    for text, where in found.items():
        if where != last: print('#', where); last = where
        print(json.dumps(text, ensure_ascii=False)[1:-1])
