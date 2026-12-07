const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs'),vm=require('node:vm');const {app}=require('./ui-harness.cjs');
function cacheContext(disk,requests){const source=fs.readFileSync('assets/enhance.js','utf8'),code=source.slice(source.indexOf('function profileMediaUrl('),source.indexOf('function setProfileImage('))+source.slice(source.indexOf('const PROFILE_MEDIA_CACHE='),source.indexOf('function mergeAccountDecorations('));let count=0,reads=[],revoked=[];const window=new EventTarget();class LocalURL extends URL{static createObjectURL(){return 'blob:fixture-'+(++count);}static revokeObjectURL(url){revoked.push(url);}}const cache={match:async key=>{reads.push(String(key));return disk.get(String(key))?.clone();},put:async(key,r)=>disk.set(String(key),r.clone()),keys:async()=>[...disk.keys()].map(url=>({url})),delete:async key=>disk.delete(typeof key==='string'?key:key.url)};const context=vm.createContext({window,URL:LocalURL,location:{href:'https://www.bilibili.com/'},Response,Blob,Map,Promise,caches:{open:async()=>cache},fetch:async(url,options)=>{requests.push({url,options});return new Response(new Uint8Array([1,2,3]),{headers:{'Content-Type':'image/png'}});},Date,localStorage:{getItem(){return null},setItem(){}}});vm.runInContext(code,context);return {reads,revoked,get:url=>vm.runInContext('cachedProfileMedia('+JSON.stringify(url)+')',context),bind:async source=>{
  const media={dataset:{},getAttribute:()=>null};let resolve;
  const ready=new Promise(done=>{resolve=done;});media.setAttribute=(_name,value)=>{media.src=value;};
  Object.assign(context,{source,media,resolve});vm.runInContext('bindCachedProfileMedia(media,source,resolve)',context);
  await ready;return media.src;
},hide(persisted){const event=new Event('pagehide');event.persisted=persisted;window.dispatchEvent(event);}};}
test('background bytes persist across renderer contexts; concurrent requests deduplicate',async()=>{const disk=new Map(),requests=[],url='https://i0.hdslb.com/bfs/space/test.png';let c=cacheContext(disk,requests);const first=await Promise.all([c.get(url),c.get(url)]);assert.equal(first[0],first[1]);assert.equal(requests.length,1);assert.equal(requests[0].options.credentials,'omit');assert.equal(disk.size,1);c=cacheContext(disk,requests);assert.match(await c.get(url),/^blob:/);assert.equal(requests.length,1);await c.get(url+'?changed=1');assert.equal(requests.length,2);});
test('background disk cache is bounded to twelve media resources',async()=>{const disk=new Map(),requests=[],c=cacheContext(disk,requests);for(let i=0;i<14;i++)await c.get('https://i0.hdslb.com/bfs/space/'+i+'.png');assert.equal(disk.size,12);assert.equal(disk.has('https://i0.hdslb.com/bfs/space/0.png'),false);assert.equal(await c.get('https://untrusted.example/background.png'),'');});
test('background consumer reads only its selected media and releases it on departure', async () => {
  const active='https://i0.hdslb.com/bfs/space/active.png',unused='https://i0.hdslb.com/bfs/space/unused.png';
  const image=()=>new Response(new Uint8Array([1,2,3]),{headers:{'Content-Type':'image/png'}});
  const disk=new Map([[active,image()],[unused,image()]]),requests=[];
  const context=cacheContext(disk,requests);
  assert.deepEqual(context.reads,[]);
  const object=await context.bind(active);
  assert.match(object,/^blob:/);
  assert.deepEqual(context.reads,[active]);
  assert.deepEqual(requests,[]);
  context.hide(true);
  assert.deepEqual(context.revoked,[]);
  assert.equal(await context.get(active),object);
  context.hide(false);
  assert.deepEqual(context.revoked,[object]);
  assert.equal(disk.size,2);
});
test('upload is a pink plus icon in the bottom left dock and opens only official upload link',()=>{const a=app();try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot,upload=s.querySelector('.upload');assert.equal(upload.parentNode,s);assert.equal(upload.textContent,'');assert(upload.querySelector('svg path'));assert.equal(upload.getAttribute('aria-label'),'投稿');assert.equal(upload.href,'https://member.bilibili.com/platform/upload/video/frame');upload.click();assert.ok(a.messages.some(m=>m.type==='open-external'&&m.url===upload.href));a.w.BiliSpace.update({headerUpload:false});assert.equal(upload.hidden,true);assert.match(fs.readFileSync('assets/enhance.js','utf8'),/color:#fb7299!important/);}finally{a.close();}});
