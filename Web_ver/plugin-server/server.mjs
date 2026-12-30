// Bili-Space 插件市场服务端。零依赖，Node 18 以上。
//   node server.mjs            用环境变量配置，见 README.md
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { scan, syntaxError } from './scan.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const MAX_CODE = 512 * 1024, PAGE = 20, MAX_PER_OWNER = 30;
const bytes = (s) => Buffer.byteLength(s, 'utf8');
const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
const sameHash = (a, b) => a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));

class Refuse extends Error { constructor(status, message) { super(message); this.status = status; } }

// 数据：index.json 一份清单，files/<id>.js 每个插件一个文件。写清单先写临时文件再改名，断电不会写坏。
class Store {
  constructor(dir) {
    this.dir = dir; this.file = path.join(dir, 'index.json'); this.files = path.join(dir, 'files');
    fs.mkdirSync(this.files, { recursive: true });
    this.items = new Map(); this.dirty = false;
    if (fs.existsSync(this.file)) for (const item of JSON.parse(fs.readFileSync(this.file, 'utf8')).items) this.items.set(item.id, item);
  }
  save() {
    const tmp = this.file + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify({ items: [...this.items.values()] }, null, 1)); fs.renameSync(tmp, this.file); this.dirty = false;
  }
  code(id) { return fs.readFileSync(path.join(this.files, id + '.js'), 'utf8'); }
  put(item, code) {
    const file = path.join(this.files, item.id + '.js');
    fs.writeFileSync(file + '.tmp', code); fs.renameSync(file + '.tmp', file);
    this.items.set(item.id, item); this.save();
  }
  remove(id) { this.items.delete(id); this.save(); fs.rmSync(path.join(this.files, id + '.js'), { force: true }); }
}

function field(value, label, min, maxBytes) {
  if (typeof value !== 'string') throw new Refuse(400, `请填写${label}`);
  const text = value.replace(/[\u0000-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2066-\u2069]+/g, ' ').trim();
  if (!text) throw new Refuse(400, `请填写${label}`);
  if ([...text].length < min) throw new Refuse(400, `${label}太短了，至少 ${min} 个字`);
  if (bytes(text) > maxBytes) throw new Refuse(400, `${label}太长了，最多 ${Math.floor(maxBytes / 3)} 个汉字`);
  return text;
}
export function compareVersions(a, b) {
  const p = (v) => v.split(/[-+]/)[0].split('.').map(Number), x = p(a), y = p(b);
  for (let i = 0; i < 4; i++) if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) < (y[i] || 0) ? -1 : 1;
  return 0;
}
// 和客户端一样，看文件开头 60 行里的 // @grant native
// 重制版（C++ / Qt）的插件和旧版（网页）的不通用：上传时写明 for: 'remaster'，没写就是旧版的。
// 列表也分开给，旧客户端不带 for 参数，看不到装不了的插件。
const REMASTER = 'remaster', GRANTS = ['account', 'network', 'interface'];
const wantsNative = (code) => { const m = code.split('\n', 60).map((l) => /^\s*\/\/\s*@grant\s+(.+?)\s*$/.exec(l)).find(Boolean); return !!m && m[1] === 'native'; };

export function createServer(options = {}) {
  const {
    dataDir = path.join(here, 'data'), adminToken = '', trustProxy = false, notifyUrl = '', uploadsPerHour = 10, base = '/plugins',
    log = (...a) => console.log(new Date().toISOString(), ...a),
  } = options;
  const store = new Store(dataDir);
  const hits = new Map();   // 限流和安装数去重：谁、哪件事 -> 时间
  const limited = (kind, ip, max, ms) => {
    const key = kind + ' ' + ip, now = Date.now(), list = (hits.get(key) || []).filter((t) => now - t < ms);
    if (list.length >= max) { hits.set(key, list); return true; }
    list.push(now); hits.set(key, list); return false;
  };
  const clock = setInterval(() => {
    if (store.dirty) try { store.save(); } catch (e) { log('保存失败', e.message); }
    const now = Date.now(); for (const [k, l] of hits) if (!l.length || now - l[l.length - 1] > 24 * 3600e3) hits.delete(k);
  }, 30e3); clock.unref();

  const isAdmin = (req) => { const t = (req.headers.authorization || '').replace(/^Bearer /, ''); return !!adminToken && !!t && sameHash(sha256(t), sha256(adminToken)); };
  // 上传者的钥匙：客户端第一次上传时随机生成并加密存在本机，服务端只存它的哈希。更新、删除自己的插件靠它。
  const ownerOf = (req) => { const t = (req.headers.authorization || '').replace(/^Bearer /, ''); return /^[a-f0-9]{64}$/.test(t) ? sha256(t) : ''; };
  // 反向代理会把真实 IP 追加在最后，前面的部分是访客自己能伪造的
  const ipOf = (req) => (trustProxy && String(req.headers['x-forwarded-for'] || '').split(',').pop().trim()) || req.socket.remoteAddress || '';
  const shown = (p, owner) => ({ id: p.id, name: p.name, description: p.description, author: p.author, version: p.version, native: p.native, ...(p.for ? { for: p.for, grants: p.grants || [] } : {}), size: p.size, downloads: p.downloads, createdAt: p.createdAt, updatedAt: p.updatedAt, ...(owner && p.owner === owner ? { mine: true, ...(p.hidden ? { hidden: true } : {}) } : {}) });
  const notify = (title, text) => { if (notifyUrl) fetch(notifyUrl, { method: 'POST', body: `${title}\n${text}`, signal: AbortSignal.timeout(8000) }).catch((e) => log('通知没发出去', e.message)); };

  async function body(req, limit) {
    const chunks = []; let size = 0;
    for await (const c of req) { size += c.length; if (size > limit) throw new Refuse(413, '插件文件超过 512 KB'); chunks.push(c); }
    try { const v = JSON.parse(Buffer.concat(chunks).toString('utf8')); if (v && typeof v === 'object' && !Array.isArray(v)) return v; } catch { /* 下面统一报错 */ }
    throw new Refuse(400, '请求格式不对');
  }
  function list(url, req) {
    const q = (url.searchParams.get('q') || '').trim().toLowerCase().slice(0, 60), hot = url.searchParams.get('sort') === 'hot', owner = ownerOf(req);
    const mine = url.searchParams.get('mine') === '1', all = url.searchParams.get('all') === '1' && isAdmin(req);
    const want = url.searchParams.get('for') === REMASTER ? REMASTER : '';
    let items = [...store.items.values()].filter((p) => all || (p.for || '') === want).filter((p) => all || (mine ? !!owner && p.owner === owner : !p.hidden));
    if (q) items = items.filter((p) => (p.name + '\n' + p.description + '\n' + p.author + '\n' + p.id).toLowerCase().includes(q));
    items.sort((a, b) => (hot ? b.downloads - a.downloads : 0) || b.updatedAt.localeCompare(a.updatedAt));
    const pages = Math.max(1, Math.ceil(items.length / PAGE)), page = Math.min(pages, Math.max(1, Math.floor(Number(url.searchParams.get('page'))) || 1));
    return { items: items.slice((page - 1) * PAGE, page * PAGE).map((p) => (all ? { ...shown(p), hidden: !!p.hidden, reports: p.reports || [] } : shown(p, owner))), total: items.length, page, pages, supports: ['web', REMASTER] };
  }
  function upload(input, req) {
    const owner = ownerOf(req);
    if (!owner) throw new Refuse(401, '缺少上传者身份，请用客户端上传');
    const id = typeof input.id === 'string' ? input.id : '';
    if (!/^[a-z0-9][a-z0-9._-]{0,39}$/.test(id) || id.includes('..') || ['admin', 'healthz'].includes(id)) throw new Refuse(400, '插件 id 无效：只能用小写字母、数字和 . _ -，最长 40');
    const name = field(input.name, '名字', 2, 80), description = field(input.description, '简介', 5, 300);
    const author = typeof input.author === 'string' && input.author.trim() ? field(input.author, '作者名', 1, 60) : '';
    const version = typeof input.version === 'string' ? input.version.trim() : '';
    if (version.length > 32 || !/^\d{1,6}(\.\d{1,6}){0,3}([-+][A-Za-z0-9.]+)?$/.test(version)) throw new Refuse(400, '版本号要写成 1.0.0 这样');
    const code = input.code;
    if (typeof code !== 'string' || !code.trim()) throw new Refuse(400, '插件是空的');
    if (bytes(code) > MAX_CODE) throw new Refuse(413, '插件文件超过 512 KB');
    const made = input.for === REMASTER ? REMASTER : '';
    const grants = made ? [...new Set(Array.isArray(input.grants) ? input.grants : [])] : [];
    if (!grants.every((g) => GRANTS.includes(g))) throw new Refuse(400, '有不认识的权限');
    if (made && wantsNative(code)) throw new Refuse(400, '重制版不给插件 native 权限');
    const old = store.items.get(id);
    if (old && old.owner !== owner) throw new Refuse(409, `id「${id}」已经被别人用了，请换一个`);
    if (old && (old.for || '') !== made) throw new Refuse(409, `id「${id}」是${made ? '旧版' : '重制版'}的插件，给${made ? '重制版' : '旧版'}用的请换一个 id`);
    if (old && old.hidden) throw new Refuse(403, '这个插件已被下架，不能更新');
    if (old && compareVersions(version, old.version) <= 0) throw new Refuse(409, `版本号要比市场上的 ${old.version} 大`);
    if (!old && [...store.items.values()].filter((p) => p.owner === owner).length >= MAX_PER_OWNER) throw new Refuse(403, `每人最多上传 ${MAX_PER_OWNER} 个插件`);
    for (const p of store.items.values()) if (p.id !== id && !p.hidden && p.owner !== owner && p.name.toLowerCase() === name.toLowerCase()) throw new Refuse(409, '已经有同名插件了，请换个名字');
    const bad = syntaxError(code); if (bad) throw new Refuse(422, '插件有语法错误：' + bad);
    const risk = scan(code);
    if (risk) { log('拦截上传', id, risk.reason, ipOf(req)); throw new Refuse(422, `检测到恶意代码，不能上传（${risk.reason}）`); }
    const now = new Date().toISOString();
    const item = { id, name, description, author, version, native: wantsNative(code), ...(made ? { for: made, grants } : {}), size: bytes(code), sha256: sha256(code), downloads: old ? old.downloads : 0, createdAt: old ? old.createdAt : now, updatedAt: now, owner, reports: old ? old.reports || [] : [] };
    store.put(item, code);
    log(old ? '更新' : '上传', id, version, ipOf(req));
    notify(`插件市场${old ? '更新' : '新插件'}：${name} ${version}${made ? '（重制版）' : ''}${item.native ? '（要完整权限）' : ''}`, description);
    return { created: !old, item: shown(item, owner) };
  }

  async function route(req, res) {
    const url = new URL(req.url, 'http://x'), ip = ipOf(req);
    const send = (status, value, headers = {}) => {
      const text = typeof value === 'string' ? value : JSON.stringify(value);
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer', 'Content-Length': bytes(text), ...headers });
      res.end(req.method === 'HEAD' ? undefined : text);
    };
    const method = req.method === 'HEAD' ? 'GET' : req.method;
    if (url.pathname === '/healthz' || url.pathname === base + '/healthz') return send(200, { ok: true, plugins: store.items.size });
    if (url.pathname !== base && !url.pathname.startsWith(base + '/')) throw new Refuse(404, '没有这个地址');
    const [id, action, ...rest] = url.pathname.slice(base.length).split('/').filter(Boolean);
    if (rest.length) throw new Refuse(404, '没有这个地址');
    if (method === 'GET' && limited('get', ip, 240, 60e3)) throw new Refuse(429, '请求太频繁，请稍后再试');
    if (!id) {
      if (method === 'GET') return send(200, list(url, req));
      if (method !== 'POST') throw new Refuse(405, '不支持这个操作');
      if (limited('upload', ip, uploadsPerHour, 3600e3)) throw new Refuse(429, '上传得太频繁了，请过一小时再试');
      const done = upload(await body(req, MAX_CODE * 2 + 8192), req); return send(done.created ? 201 : 200, done.item);
    }
    if (id === 'admin' && !action && method === 'GET') return send(200, fs.readFileSync(path.join(here, 'admin.html'), 'utf8'), { 'Content-Type': 'text/html; charset=utf-8', 'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'" });
    const item = store.items.get(id), admin = isAdmin(req), mine = !!item && item.owner === ownerOf(req);
    if (!item || (item.hidden && !admin && !mine)) throw new Refuse(404, '这个插件不存在，或者已经下架');
    if (method === 'GET' && !action) return send(200, shown(item, ownerOf(req)));
    if (method === 'GET' && action === 'download') {
      if (item.hidden && !admin) throw new Refuse(404, '这个插件已经下架');
      if (!admin && req.method === 'GET' && !limited('count ' + id, ip, 1, 24 * 3600e3)) { item.downloads++; store.dirty = true; }
      return send(200, { ...shown(item), sha256: item.sha256, code: store.code(id) });
    }
    if (method === 'DELETE' && !action) {
      if (!admin && !mine) throw new Refuse(403, '只能删除自己上传的插件');
      store.remove(id); log('删除', id, admin ? '管理员' : '作者'); return send(200, { ok: true });
    }
    if (method === 'POST' && action === 'report') {
      if (limited('report', ip, 5, 3600e3)) throw new Refuse(429, '举报得太频繁了，请稍后再试');
      const reason = field((await body(req, 8192)).reason, '举报原因', 2, 600);
      item.reports = [...(item.reports || []), { at: new Date().toISOString(), reason }].slice(-20); store.save();
      notify(`插件被举报：${item.name}（${id}）`, reason); return send(200, { ok: true });
    }
    if (method === 'POST' && (action === 'hide' || action === 'show')) {
      if (!admin) throw new Refuse(403, '需要管理员口令');
      item.hidden = action === 'hide'; store.save(); log(action === 'hide' ? '下架' : '恢复', id); return send(200, { ok: true });
    }
    throw new Refuse(405, '不支持这个操作');
  }
  const server = http.createServer((req, res) => {
    route(req, res).catch((e) => {
      const known = e instanceof Refuse; if (!known) log('出错', req.method, req.url, e.stack || e);
      if (res.headersSent) return res.destroy();
      const text = JSON.stringify({ error: known ? e.message : '服务器出错了' });
      // 请求体没收完就拒绝时，回完就断开，不陪对方继续传
      res.writeHead(known ? e.status : 500, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...(req.complete ? {} : { Connection: 'close' }) }); res.end(text);
    });
  });
  server.requestTimeout = 60e3; server.headersTimeout = 15e3;
  server.flush = () => { clearInterval(clock); if (store.dirty) store.save(); };
  return server;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const env = process.env, port = Number(env.PORT) || 8787, host = env.HOST || '127.0.0.1';
  if (env.ADMIN_TOKEN && env.ADMIN_TOKEN.length < 16) { console.error('ADMIN_TOKEN 太短，至少 16 个字符'); process.exit(1); }
  const server = createServer({ dataDir: env.DATA_DIR || undefined, adminToken: env.ADMIN_TOKEN || '', trustProxy: env.TRUST_PROXY === '1', notifyUrl: env.NOTIFY_URL || '', uploadsPerHour: Number(env.UPLOADS_PER_HOUR) || 10 });
  server.listen(port, host, () => console.log(`插件市场已启动 http://${host}:${port}/plugins` + (env.ADMIN_TOKEN ? '' : '（没有设置 ADMIN_TOKEN，管理功能关闭）')));
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => { server.flush(); server.close(() => process.exit(0)); setTimeout(() => process.exit(0), 3000).unref(); });
}
