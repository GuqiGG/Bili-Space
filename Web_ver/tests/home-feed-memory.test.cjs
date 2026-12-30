const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const {JSDOM} = require('jsdom');
const bridge = fs.readFileSync('assets/bridge.js', 'utf8');
const log = 'bs-feed-log';
const pos = 'bs-feed-pos';
const key = (page, type = '') => page + '|1|12|' + type + '|';
const endpoint = 'https://api.bilibili.com/x/web-interface/wbi/index/top/feed/rcmd';
const request = (page, type = '') => endpoint + '?fresh_idx=' + page + '&fetch_row=1&ps=12' + (type === '' ? '' : '&fresh_type=' + type);
const body = (page, extra = '') => JSON.stringify({code: 0, data: {item: [{id: page, extra}], source: page}});
const position = (at = Date.now()) => JSON.stringify({y: 1500, at});

function homepage(t, {nav = 'navigate', search = '', saved = {}, missingHtml = false} = {}) {
  const {window: w} = new JSDOM('<main></main>', {url: 'https://www.bilibili.com/' + search, runScripts: 'outside-only'});
  t.after(() => w.close());
  const store = w.sessionStorage;
  const reads = [], writes = [], network = [], scrolls = [];
  for (const [key, value] of Object.entries(saved)) store.setItem(key, value);
  const storage = w.Storage.prototype;
  const {getItem, setItem} = storage;
  storage.getItem = function(key) {
    if (this === store) reads.push(key);
    return getItem.call(this, key);
  };
  storage.setItem = function(key, value) {
    if (this === store) writes.push([key, value]);
    return setItem.call(this, key, value);
  };
  w.Response = Response;
  w.structuredClone = structuredClone;
  w.performance.getEntriesByType = () => [{type: nav}];
  w.fetch = async input => {
    network.push(input);
    const page = Number(new URL(input).searchParams.get('fresh_idx'));
    const response = new Response(body(page, 'x'.repeat(12000)));
    // Resolve the bridge's background capture before its client consumes the network response.
    response.clone = () => ({text: () => Promise.resolve(body(page, 'x'.repeat(12000)))});
    return response;
  };
  w.scrollTo = (x, y) => { scrolls.push([x, y]); w.scrollY = y; };
  const html = w.document.documentElement;
  Object.defineProperty(html, 'scrollHeight', {value: 3000});
  if (missingHtml) html.remove();
  w.eval('const GM_INITIAL = {};\n' + bridge);
  if (missingHtml) w.document.append(html);
  return {w, store, reads, writes, network, scrolls};
}

test('records individual feed pages and continues network pagination past the snapshot limit', async t => {
  const {w, store, writes, network} = homepage(t);
  for (let page = 1; page <= 42; page++) assert.equal((await (await w.fetch(request(page))).json()).data.source, page);
  assert.equal(network.length, 42);
  assert.deepEqual(JSON.parse(store.getItem(log)), Array.from({length: 40}, (_, i) => key(i + 1)));
  assert.equal(writes.filter(([name]) => name.startsWith(log + ':')).length, 40);
  assert.ok(writes.filter(([name]) => name === log).every(([, value]) => value.length < 600));
  assert.deepEqual(writes.filter(([name]) => name.startsWith(log + ':')).map(([, value]) => value),
    Array.from({length: 40}, (_, i) => body(i + 1, 'x'.repeat(12000))));
  w.scrollY = 1500;
  w.dispatchEvent(new w.Event('pagehide'));
  assert.equal(JSON.parse(store.getItem(pos)).y, 1500);
});

test('loads only the index at startup and replays ordered pages once before restoring scroll', async t => {
  const {w, reads, writes, network, scrolls} = homepage(t, {
    nav: 'back_forward', missingHtml: true,
    saved: {[log]: JSON.stringify([key(3), key(1), key(2)]), [pos]: position(), [log + ':0']: body(3), [log + ':1']: body(1), [log + ':2']: body(2)}
  });
  assert.deepEqual(reads, [pos, log]);
  await Promise.resolve();
  assert.equal(w.document.documentElement.dataset.bsRestoring, 'true');
  const data = (await (await w.fetch(request(1))).json()).data;
  assert.deepEqual(data.item.map(item => item.id), [1, 2, 3]);
  assert.deepEqual(reads.slice(2), [log + ':1', log + ':2', log + ':0']);
  assert.deepEqual(writes, []);
  assert.deepEqual(network, []);
  await new Promise(resolve => setTimeout(resolve, 160));
  assert.deepEqual(scrolls, [[0, 1500]]);
  assert.equal(w.document.documentElement.dataset.bsRestoring, undefined);
  await w.fetch(request(4));
  assert.deepEqual(network, [request(4)]);
});

test('migrates legacy snapshots and skips replay on reload, roll and expiration', async t => {
  const legacy = {[log]: JSON.stringify({[key(2)]: body(2), [key(1)]: body(1)}), [pos]: position()};
  const prior = homepage(t, {saved: legacy});
  assert.deepEqual(JSON.parse(prior.store.getItem(log)), [key(2), key(1)]);
  assert.deepEqual((await (await prior.w.fetch(request(1))).json()).data.item.map(item => item.id), [1, 2]);

  const snapshot = {[log]: JSON.stringify([key(2), key(1)]), [pos]: position(), [log + ':0']: body(2), [log + ':1']: body(1)};
  for (const opts of [{nav: 'reload'}, {search: '?bs-roll=abc', saved: {[pos]: position(), [log + ':0']: body(2)}}, {saved: {...snapshot, [pos]: position(Date.now() - 31 * 60 * 1000)}}]) {
    const {w, store, network} = homepage(t, {saved: snapshot, ...opts});
    assert.equal(store.getItem(log), null);
    assert.equal(store.getItem(log + ':0'), null);
    assert.equal((await (await w.fetch(request(1))).json()).data.item.length, 1);
    assert.deepEqual(network, [request(1)]);
  }
});

test('a return with a server-rendered head restores only scrolling pages and appends new network pages in order', async t => {
  const swipeKey = '2||12|4|';
  const original = {
    [key(0, 0)]: body('initial'), [key(2, 4)]: body('second'), [swipeKey]: body('swipe'),
    [key(3, 3)]: body('changed head'), [key(1, 4)]: body('first'),
  };
  // Old single-entry snapshots can already contain both the original head and leaked Swipe responses.
  const {w, store, network} = homepage(t, {saved: {[log]: JSON.stringify(original), [pos]: position()}});
  const swipeUrl = endpoint.replace('/wbi/', '/') + '?fresh_idx=2&fresh_type=4&ps=12';
  const items = async url => (await (await w.fetch(url)).json()).data.item.map(item => item.id);
  assert.deepEqual(await items(swipeUrl), [2]);
  assert.deepEqual(await items(request(0, 4)), ['first', 'second']);
  assert.deepEqual(await items(request(1, 4)), [1]);
  assert.deepEqual(network, [swipeUrl, request(1, 4)]);
  const index = JSON.parse(store.getItem(log));
  assert.equal(index.at(-1), key(3, 4));
  assert.equal(JSON.parse(store.getItem(log + ':' + index.indexOf(swipeKey))).data.source, 'swipe');
  const restored = homepage(t, {saved: Object.fromEntries(Object.entries(store))});
  const next = await (await restored.w.fetch(request(0, 4))).json();
  assert.deepEqual(next.data.item.map(item => item.id), ['first', 'second', 1]);
});

test('head initialization restores the most recent head and keeps the scrolling snapshot for the following request', async t => {
  const listed = [key(0, 0), key(1, 4), key(2, 3), key(3, 4)];
  const saved = {[pos]: position(), [log]: JSON.stringify(listed)};
  ['initial', 'first', 'changed head', 'second'].forEach((item, slot) => { saved[log + ':' + slot] = body(item); });
  const {w, network} = homepage(t, {saved});
  const items = async url => (await (await w.fetch(url)).json()).data.item.map(item => item.id);
  assert.deepEqual(await items(request(0, 0)), ['changed head']);
  assert.deepEqual(await items(request(1, 4)), ['first', 'second']);
  assert.deepEqual(network, []);
});

test('the site’s explicit refresh starts a fresh snapshot and stale in-flight pages stay out', async t => {
  const {w, store, network, scrolls} = homepage(t, {saved: {
    [log]: JSON.stringify([key(1, 4), key(2, 4)]), [pos]: position(),
    [log + ':0']: body('old first'), [log + ':1']: body('old second'),
  }});
  const pending = w.fetch(request(1, 3));
  assert.equal(w.document.documentElement.dataset.bsRestoring, 'true');
  const fresh = await (await w.fetch(request(2, 5))).json();
  await pending;
  assert.equal(fresh.data.source, 2);
  assert.deepEqual(network, [request(1, 3), request(2, 5)]);
  assert.equal(w.document.documentElement.dataset.bsRestoring, undefined);
  assert.deepEqual(scrolls, []);
  assert.deepEqual(JSON.parse(store.getItem(log)), [key(2, 5)]);
  await w.fetch(request(3, 4));
  assert.deepEqual(JSON.parse(store.getItem(log)), [key(2, 5), key(3, 4)]);
});

test('the offscreen animation observer releases removed targets and keeps reparented targets', async t => {
  const {window: w} = new JSDOM('<section><div></div></section><aside></aside>', {runScripts: 'outside-only'});
  t.after(() => w.close());
  const source = fs.readFileSync('assets/enhance.js', 'utf8');
  const start = source.indexOf('const loopAnims=new WeakMap()');
  const end = source.indexOf('// A sweep over every animation on the page', start);
  const targets = new Set();
  let onIntersection;
  w.IntersectionObserver = class {
    constructor(callback) { onIntersection = callback; }
    observe(target) { targets.add(target); }
    unobserve(target) { targets.delete(target); }
  };
  w.eval(source.slice(start, end) + '\nwindow.watchLoop = watchLoop; new MutationObserver(releaseDetachedLoops).observe(document.body, {childList: true, subtree: true});');
  const node = w.document.querySelector('div');
  const animation = {
    playState: 'running', effect: {getTiming: () => ({iterations: Infinity})},
    pause() { this.playState = 'paused'; }, play() { this.playState = 'running'; }
  };
  node.getAnimations = () => [animation];
  w.watchLoop(node);
  onIntersection([{target: node, isIntersecting: false}]);
  assert.equal(animation.playState, 'paused');
  w.document.querySelector('aside').append(node);
  await Promise.resolve();
  assert.equal(targets.has(node), true);
  onIntersection([{target: node, isIntersecting: true}]);
  assert.equal(animation.playState, 'running');
  node.parentElement.remove();
  await Promise.resolve();
  assert.equal(targets.size, 0);
  onIntersection([{target: node, isIntersecting: false}]);
  assert.equal(animation.playState, 'running');
  w.document.body.append(node);
  w.watchLoop(node);
  assert.equal(targets.has(node), true);
});
