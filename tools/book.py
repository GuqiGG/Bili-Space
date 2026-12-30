"""把 assets/i18n/语言-extra.txt（一行一句，中文=译文）变成程序读的 json。用法：python tools/book.py"""
import json, pathlib
for p in sorted((pathlib.Path(__file__).resolve().parents[1] / 'assets/i18n').glob('*-extra.txt')):
    book = {}
    for n, line in enumerate(p.read_text('utf-8').splitlines(), 1):
        if not line.strip(): continue
        a, sign, b = line.partition('='); assert sign and a and b, f'{p.name} 第 {n} 行没有等号'
        book[a.replace('\\n', '\n').strip() if len(a.strip()) > 1 else a] = b.replace('\\n', '\n')
    p.with_suffix('.json').write_text(json.dumps(book, ensure_ascii=False, indent=0), 'utf-8'); print(p.stem, len(book))
