const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const root=path.join(__dirname,'..');
test('offline page has one target slot and retries only that address',()=>{
 const html=fs.readFileSync(path.join(root,'assets','offline.html'),'utf8');
 assert.equal(html.split('__TARGET__').length,2);
 assert.match(html,/网络被抓走啦/);assert.match(html,/addEventListener\('online',go\)/);
 assert.doesNotMatch(html,/https?:\/\/(?!www\.w3\.org)/,'offline page must not load anything from the network');
});
test('native swaps in the offline page only for network errors on https pages',()=>{
 const src=fs.readFileSync(path.join(root,'src','main.cpp'),'utf8');
 assert.ok(src.includes('bool offlineStatus('));assert.ok(src.includes('failed.rfind(L"https://",0)!=0'));
 assert.ok(src.includes('target.replace(pos,1,"\\\\u003c")'),'escape < as a JSON escape, not a C++ universal character');
});
