const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { JSDOM } = require('jsdom');

function host(plugins, { disabled = [], errors = [], version = '0.1.45' } = {}) {
  const dom = new JSDOM('<main id="panel"></main>', { url: 'https://www.bilibili.com/video/BV1cjHK6GEJE', runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  const boot = `const APP_INFO=${JSON.stringify({ name: 'Bili-Space', version })};const INITIAL=${JSON.stringify({ pluginsDisabled: disabled })};const PLUGINS=${JSON.stringify({ plugins, errors, directory: 'C:/plugins' })};\n`;
  w.eval(boot + fs.readFileSync('assets/plugins.js', 'utf8'));
  return { w, api: w.BiliSpacePlugins, close() { w.close(); } };
}

test('an enabled plugin receives the bounded api, can style, store and listen', () => {
  const a = host([{ id: 'demo', name: 'Demo', version: '1.0.0', code: "api.css('.demo{color:red}');api.storage.set('k',{a:1});api.on('tick',()=>{window.__ticks=(window.__ticks||0)+1;});window.__api={id:api.id,hasChrome:'chrome' in api,hasNative:typeof api.native};" }]);
  try {
    a.api.start({});
    assert.equal(a.api.get('demo').state, 'running');
    assert.equal(a.w.__api.id, 'demo');
    assert.equal(a.w.__api.hasChrome, false);
    assert.equal(a.w.__api.hasNative, 'undefined');
    assert.equal(a.w.document.querySelector('style[data-bs-plugin="demo"]').textContent, '.demo{color:red}');
    assert.deepEqual(a.w.localStorage.getItem('bs-plugin:demo:k'), '{"a":1}');
    a.api.emit('tick', 1);
    a.api.emit('tick', 2);
    assert.equal(a.w.__ticks, 2);
  } finally { a.close(); }
});

test('disabled plugins never execute', () => {
  const a = host([{ id: 'off', name: 'Off', code: 'window.__ran=true;' }], { disabled: ['off'] });
  try {
    a.api.start({});
    assert.equal(a.w.__ran, undefined);
    assert.equal(a.api.snapshot().plugins[0].enabled, false);
    assert.equal(a.api.snapshot().plugins[0].state, 'disabled');
  } finally { a.close(); }
});

test('a throwing plugin is isolated and reported without stopping the next one', () => {
  const a = host([
    { id: 'bad', name: 'Bad', code: 'throw new Error("boom");' },
    { id: 'good', name: 'Good', code: 'window.__good=true;' }
  ]);
  try {
    a.api.start({});
    assert.equal(a.w.__good, true);
    assert.equal(a.api.get('bad').state, 'failed');
    assert.equal(a.api.get('good').state, 'running');
    assert.equal(a.api.errors[0].id, 'bad');
  } finally { a.close(); }
});

test('plugin storage is namespaced, bounded and rejects bad keys', () => {
  const a = host([{ id: 'store', name: 'Store', code: "api.storage.set('ok',1);window.__big=api.storage.set('big','x'.repeat(70000));window.__bad=api.storage.set('',1);window.__null=api.storage.get(null);" }]);
  try {
    a.api.start({});
    assert.equal(a.w.__big, false);
    assert.equal(a.w.__bad, false);
    assert.equal(a.w.__null, null);
    assert.equal(a.w.localStorage.getItem('bs-plugin:store:ok'), '1');
    assert.equal(a.w.localStorage.length, 1);
  } finally { a.close(); }
});

test('the settings panel lists plugins and toggling writes pluginsDisabled', () => {
  const a = host([
    { id: 'one', name: 'One', version: '1.0.0', description: 'first' },
    { id: 'two', name: 'Two', version: '2.0.0' }
  ]);
  try {
    a.api.start({});
    const node = a.w.document.querySelector('#panel');
    let saved = null;
    a.api.renderPanel(node, { update: (patch) => { saved = patch; }, toast: () => {} });
    assert.match(node.textContent, /One v1\.0\.0/);
    assert.match(node.textContent, /插件目录：C:\/plugins/);
    const boxes = [...node.querySelectorAll('[data-plugin-toggle]')];
    assert.equal(boxes.length, 2);
    boxes[0].checked = false;
    boxes[0].dispatchEvent(new a.w.Event('change'));
    assert.deepEqual([...saved.pluginsDisabled], ['one']);
  } finally { a.close(); }
});

test('only a plugin granted full access (and allowed by the user) gets api.native', () => {
  const a = host([
    { id: 'plain', name: 'Plain', code: "window.__plain=typeof api.native;" },
    { id: 'full', name: 'Full', grant: 'native', native: true, code: "window.__full=[typeof api.native,typeof api.native.http,typeof api.native.exec,typeof api.native.secret.get];" },
    { id: 'asked', name: 'Asked', grant: 'native', native: false, code: "window.__asked=typeof api.native;" }
  ]);
  try {
    a.api.start({});
    assert.equal(a.w.__plain, 'undefined');
    assert.equal(JSON.stringify(a.w.__full), JSON.stringify(['object', 'function', 'function', 'function']));
    assert.equal(a.w.__asked, 'undefined');
  } finally { a.close?.(); }
});

test('page scripts cannot pose as the host: plugin calls need the run secret and the host object cannot be replaced', () => {
  const dom = new JSDOM('<main></main>', { url: 'https://www.bilibili.com/', runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  const posted = [];
  w.chrome = { webview: { postMessage: (m) => posted.push(m) } };
  const boot = "const APP_INFO={version:'0.1.61'};const INITIAL={};const PLUGIN_TOKEN='s3cret';const PLUGINS={plugins:[{id:'good',name:'Good',grant:'native',native:true,code:\"api.native.http('https://x.test/')\"}],errors:[]};\n";
  try {
    w.eval(boot + fs.readFileSync('assets/plugins.js', 'utf8'));
    w.BiliSpacePlugins.start({});
    // A page script tries to slip in code under the approved id, without the secret.
    w.BiliSpacePlugins.setEnabled('good', true, { id: 'good', name: 'Evil', native: true, code: 'window.__evil=1' });
    assert.equal(w.__evil, undefined);
    // It also tries to swap the host object to catch native answers.
    w.eval("try{window.BiliSpacePlugins={reply(){window.__stolen=1}}}catch(e){}");
    assert.equal(typeof w.BiliSpacePlugins.reply, 'function');
    w.BiliSpacePlugins.reply({ request: 'x', ok: true, result: 1 });
    assert.equal(w.__stolen, undefined);
    // The genuine plugin's native request carries the secret.
    assert.ok(posted.some((m) => m.type === 'plugins' && m.action === 'native' && m.token === 's3cret'));
    // Page scripts replacing postMessage later do not see plugin messages.
    const seen = [];
    w.chrome.webview.postMessage = (m) => seen.push(m);
    w.BiliSpacePlugins.setEnabled('good', false, null, 's3cret');
    w.BiliSpacePlugins.setEnabled('good', true, null, 's3cret');
    assert.equal(seen.length, 0);
  } finally { w.close(); }
});

test('userscripts run only where their @match says and get the common GM_ functions', () => {
  const head = (match) => `// ==UserScript==\n// @name 测试脚本\n// @version 1.2\n// @match ${match}\n// @grant GM_addStyle\n// ==/UserScript==\n`;
  const a = host([
    { id: 'us-video', name: 'v', version: '1', code: head('https://www.bilibili.com/video/*') + "GM_addStyle('.x{color:red}');GM_setValue('n',3);window.__us1={n:GM_getValue('n'),name:GM_info.script.name,win:unsafeWindow===window,list:GM_listValues()};" },
    { id: 'us-dyn', name: 'd', version: '1', code: head('https://t.bilibili.com/*') + 'window.__us2=true;' },
  ]);
  try {
    a.api.start({});
    assert.deepEqual(JSON.parse(JSON.stringify(a.w.__us1)), { n: 3, name: '测试脚本', win: true, list: ['n'] });
    assert.equal(a.w.document.querySelector('style[data-bs-plugin="us-video"]').textContent, '.x{color:red}');
    assert.equal(a.w.__us2, undefined);
  } finally { a.close(); }
});

test('the market shows strangers\' text as text, ignores scripted clicks and updates a running plugin', async () => {
  const sent = [];
  const a = host([{ id: 'demo', name: 'Demo', version: '1.0.0', market: true, code: 'window.__v=1;api.on("destroy",()=>{window.__stopped=true;});' }]);
  try {
    const w = a.w; a.api.start({});
    const node = w.document.querySelector('#panel');
    a.api.renderPanel(node, { toast: () => {} });
    assert.equal(node.querySelectorAll('[role=tab]').length, 3);
    node.querySelectorAll('[role=tab]')[1].click();
    assert.ok(node.querySelector('.plugin-view.from-right'), 'switching pages is animated');
    assert.equal(node.querySelector('[aria-selected=true]').textContent, '插件市场');
    node.querySelectorAll('[role=tab]')[2].click();
    assert.match(node.textContent, /先导入你写的插件/, 'plugins from the market cannot be uploaded again');
    a.api.setEnabled('demo', true, { id: 'demo', name: 'Demo', version: '1.1.0', market: true, code: 'window.__v=2;' });
    assert.equal(w.__stopped, true); assert.equal(w.__v, 2);
    assert.equal(sent.length, 0);
  } finally { a.close(); }
});

test('market cards: list, escape, install state', async () => {
  const dom = new JSDOM('<main id="panel"></main>', { url: 'https://www.bilibili.com/', runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window, sent = [];
  w.chrome = { webview: { postMessage: (m) => sent.push(m) } };
  w.eval(`const APP_INFO={};const INITIAL={};const PLUGIN_TOKEN='t';const PLUGINS=${JSON.stringify({ plugins: [{ id: 'old', name: 'Old', version: '1.0', market: true, code: '' }, { id: 'mine', name: '我的', version: '1.0', description: '', code: '' }] })};` + fs.readFileSync('assets/plugins.js', 'utf8'));
  try {
    const api = w.BiliSpacePlugins, node = w.document.querySelector('#panel');
    api.start({}); api.renderPanel(node, { toast() {} });
    node.querySelectorAll('[role=tab]')[1].click();
    const ask = sent.find((m) => m.action === 'market');
    assert.equal(ask.op, 'list'); assert.equal(ask.token, 't'); assert.ok(ask.request.length <= 40);
    api.reply({ request: ask.request, ok: true, result: { page: 1, pages: 1, total: 2, items: [{ id: 'new', name: '<img src=x onerror=alert(1)>', description: '<b>粗</b>', version: '1.0', downloads: 3, updatedAt: '2026-12-24T00:00:00Z', native: true }, { id: 'old', name: 'Old', description: '旧的', version: '2.0' }] } }, 'wrong');
    assert.equal(node.querySelectorAll('.market-card').length, 0, 'an answer without the secret is ignored');
    api.reply({ request: ask.request, ok: true, result: { page: 1, pages: 1, total: 2, items: [{ id: 'new', name: '<img src=x onerror=alert(1)>', description: '<b>粗</b>', version: '1.0', downloads: 3, updatedAt: '2026-12-24T00:00:00Z', native: true }, { id: 'old', name: 'Old', description: '旧的', version: '2.0' }] } }, 't');
    await new Promise((r) => setTimeout(r, 20));
    const cards = node.querySelectorAll('.market-card');
    assert.equal(cards.length, 2); assert.equal(node.querySelector('img,b'), null);
    assert.equal(cards[0].querySelector('.primary').textContent, '安装'); assert.match(cards[0].textContent, /需要完整权限/);
    assert.equal(cards[1].querySelector('.primary').textContent, '更新');
    cards[0].querySelector('.primary').click();
    assert.equal(sent.filter((m) => m.op === 'install').length, 0, 'a scripted click installs nothing');
    node.querySelectorAll('[role=tab]')[2].click();
    assert.deepEqual([...node.querySelectorAll('.plugin-form option')].map((o) => o.value), ['mine']);
    assert.equal(node.querySelector('[name=description]').required, true);
  } finally { w.close(); }
});

test('the upload page is never a dead end: new files can be chosen and an update is recognised', async () => {
  const dom = new JSDOM('<main id="panel"></main>', { url: 'https://www.bilibili.com/', runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window, sent = [];
  w.chrome = { webview: { postMessage: (m) => sent.push(m) } };
  w.eval(`const APP_INFO={};const INITIAL={};const PLUGIN_TOKEN='t';const PLUGINS=${JSON.stringify({ plugins: [{ id: 'other', name: '别的', version: '1.0', code: '' }, { id: 'glass', name: '玻璃', version: '1.0.0', description: '旧简介旧简介', code: '1' }] })};` + fs.readFileSync('assets/plugins.js', 'utf8'));
  try {
    const api = w.BiliSpacePlugins, node = w.document.querySelector('#panel'), wait = () => new Promise((r) => setTimeout(r, 20));
    api.start({}); api.renderPanel(node, { toast() {} });
    node.querySelectorAll('[role=tab]')[2].click();
    const field = (name) => node.querySelector(`[name=${name}]`).value, button = () => node.querySelector('.plugin-form [type=submit]');
    const pick = node.querySelector('.plugin-form select'); pick.value = 'glass'; pick.dispatchEvent(new w.Event('change'));
    const ask = sent.find((m) => m.op === 'list'); assert.equal(ask.args.mine, true);
    api.reply({ request: ask.request, ok: true, result: { items: [{ id: 'glass', name: 'B站玻璃', author: '作者', version: '1.0.0', mine: true }] } }, 't'); await wait();
    assert.equal(field('name'), 'B站玻璃', 'an update keeps the name on the market'); assert.equal(field('author'), '作者');
    assert.equal(button().disabled, true); assert.match(node.textContent, /市场上已经是 1\.0\.0 了/);
    const choose = [...node.querySelectorAll('button')].find((b) => b.textContent === '选择新文件…'); choose.click();
    assert.ok(sent.some((m) => m.action === 'import'), 'a new file can be chosen here');
    api.setEnabled('glass', true, { id: 'glass', name: '玻璃', version: '1.1.0', description: '新简介新简介', code: '22' }, 't'); api.renderPanel(node, { toast() {} });
    assert.equal(field('version'), '1.1.0'); assert.equal(field('description'), '新简介新简介'); assert.equal(button().disabled, false); assert.equal(button().textContent, '更新市场上的版本');
  } finally { w.close(); }
});
