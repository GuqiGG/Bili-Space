// 恶意代码检测。原则：只拦「正常插件不可能这么写」的东西，拿不准的一律放行，不做打分，也不因为代码压缩过、
// 用了 eval、读了 cookie、会联网就拦人。检测是过滤，不是安全证明，真正的权限控制在客户端（完整权限要用户点同意）。
//
// rules.json 和客户端 src/plugin_native.hpp 里的 codeRules() 是同一份规则，tests/plugin-market.test.cjs 会核对，
// 否则会出现「市场放行、客户端拒绝运行」。
import fs from 'node:fs';
import vm from 'node:vm';

const shared = JSON.parse(fs.readFileSync(new URL('./rules.json', import.meta.url), 'utf8')).map(([p, why]) => [new RegExp(p, 'i'), why]);
// 只在服务端跑的规则（客户端那边是 std::regex，长距离匹配太慢）
const own = [
  // 把整个 document.cookie 发到 B 站以外的地址
  [/(?:sendbeacon|fetch|\.http)\s*\(\s*["'`](?:https?:)?\/\/(?![^/"'`]*(?:bilibili\.com|hdslb\.com|bilivideo\.com|biliapi\.net))[^;]{0,400}document\.cookie/i, '把登录 Cookie 发到别的网站'],
  [/new\s+image\s*\(\s*\)\s*\.src\s*=\s*["'`](?:https?:)?\/\/(?![^/"'`]*(?:bilibili\.com|hdslb\.com))[^;]{0,200}document\.cookie/i, '把登录 Cookie 发到别的网站'],
];

const isWord = (c) => /[A-Za-z0-9_$]/.test(c);
const KEYWORD = /^(return|typeof|case|in|of|delete|void|throw|new|else|do)$/;
// 去掉注释、压缩空白，把 '\x70ow' + 'ershell' 这种拆开或转义过的字符串还原成一整段
export function normalize(code) {
  const parts = [], n = code.length;
  let i = 0, last = '', word = '', stringAt = -1;   // last：上一个有效字符；word：它所在的单词；stringAt：上一个字符串在 parts 里的位置
  const regexAllowed = () => !last || (isWord(last) ? KEYWORD.test(word) : !')]}"'.includes(last));
  while (i < n) {
    const c = code[i], d = code[i + 1];
    if (c === '/' && d === '/') { const e = code.indexOf('\n', i); i = e < 0 ? n : e; continue; }
    if (c === '/' && d === '*') { const e = code.indexOf('*/', i + 2); i = e < 0 ? n : e + 2; parts.push(' '); continue; }
    if (/\s/.test(c)) { let k = i, line = false; while (k < n && /\s/.test(code[k])) { if (code[k] === '\n') line = true; k++; } parts.push(line ? '\n' : ' '); i = k; continue; }
    if (c === '/' && regexAllowed()) {
      let k = i + 1, inClass = false;
      while (k < n && code[k] !== '\n' && (inClass || code[k] !== '/')) { if (code[k] === '\\') k++; else if (code[k] === '[') inClass = true; else if (code[k] === ']') inClass = false; k++; }
      if (code[k] === '/') { parts.push(code.slice(i, k + 1)); i = k + 1; last = ')'; stringAt = -1; continue; }
    }
    if (c === '"' || c === "'" || c === '`') {
      let k = i + 1; const text = [];
      while (k < n && code[k] !== c) {
        if (code[k] !== '\\') { let e = k; while (e < n && code[e] !== c && code[e] !== '\\') e++; text.push(code.slice(k, e)); k = e; continue; }
        const e = code[k + 1]; let m;
        if (e === 'x' && (m = /^[0-9a-f]{2}/i.exec(code.slice(k + 2, k + 4)))) { text.push(String.fromCharCode(parseInt(m[0], 16))); k += 4; }
        else if (e === 'u' && (m = /^(?:\{([0-9a-f]{1,6})\}|([0-9a-f]{4}))/i.exec(code.slice(k + 2, k + 10)))) { const p = parseInt(m[1] || m[2], 16); if (p <= 0x10ffff) text.push(String.fromCodePoint(p)); k += 2 + m[0].length; }
        else { text.push({ n: '\n', r: '\n', t: '\t', '\n': '' }[e] ?? (e ?? '')); k += 2; }
      }
      if (stringAt >= 0 && last === '+') { parts.length = stringAt + 1; parts.push(...text, '"'); parts[stringAt] = ''; stringAt = parts.length - 1; }
      else { parts.push('"', ...text, '"'); stringAt = parts.length - 1; }
      last = '"'; i = k + 1; continue;
    }
    if (isWord(c)) { let k = i; while (k < n && isWord(code[k])) k++; word = code.slice(i, k); parts.push(word); last = word[word.length - 1]; stringAt = -1; i = k; continue; }
    if (c !== '+') stringAt = -1;
    parts.push(c); last = c; i++;
  }
  let out = parts.join('');
  // ['User Data','Default','Login Data'].join('\\')
  out = out.replace(/\[ ?("[^"\n]*"(?:[ \n]?,[ \n]?"[^"\n]*")*)[ \n]?\][ \n]?\.join\( ?"([^"\n]*)" ?\)/g, (_, items, sep) => '"' + [...items.matchAll(/"([^"\n]*)"/g)].map((m) => m[1]).join(sep) + '"');
  return out.replace(/String\.fromCharCode\( ?(\d{1,5}(?: ?, ?\d{1,5})*) ?\)/g, (_, list) => '"' + String.fromCharCode(...list.split(',').map(Number).slice(0, 5000)) + '"');
}
// atob("固定内容") 里藏的东西也看一眼
function decoded(text) {
  let all = '';
  for (const m of text.matchAll(/atob\( ?"([A-Za-z0-9+/=]{16,})" ?\)/g)) { try { all += '\n' + Buffer.from(m[1], 'base64').toString('latin1'); } catch { /* 不是 base64 */ } }
  return all;
}
// 返回 null（放行）或 { reason }
export function scan(code) {
  const text = normalize(code);
  for (const source of [code, text, decoded(text)]) {
    if (!source) continue;
    for (const [pattern, reason] of shared) if (pattern.test(source)) return { reason };
  }
  for (const [pattern, reason] of own) if (pattern.test(text)) return { reason };
  return null;
}
// 只编译，不运行。返回错误说明或 null
export function syntaxError(code) {
  try { new vm.Script('(function(api){' + code + '\n})', { filename: 'main.js' }); return null; } catch (e) {
    const line = /main\.js:(\d+)/.exec(String(e.stack || ''));
    return String(e.message || e).slice(0, 160) + (line ? `（第 ${line[1]} 行）` : '');
  }
}
