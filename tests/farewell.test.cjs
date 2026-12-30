const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs');const {app}=require('./ui-harness.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const open=(config={},runtime={chromeHost:true,platform:'windows'})=>app({url:'https://www.bilibili.com/__bili_space_chrome__',html:'<!doctype html><html><body></body></html>',runtime,config:{onboardingSeen:true,onboarding10Seen:true,languageChosen:true,marketGuideSeen:true,lastWebSeen:false,...config}});
// jsdom 关掉窗口以后还会再跑一帧动画，先停下来再关
const shut=a=>async()=>{a.w.requestAnimationFrame=()=>0;await wait(100);a.close();};
const until=async(f,ms)=>{for(const end=Date.now()+ms;Date.now()<end;await wait(50)){const r=f();if(r)return r;}return f();};
test('the last web version says so once, for five seconds',async t=>{
  const a=open();t.after(shut(a));const s=a.w.document.querySelector('#bili-space-root').shadowRoot,card=()=>s.querySelector('#farewell');a.w.BiliSpace.chromeActive({url:'https://www.bilibili.com/'});
  assert(await until(card,6000),'it opens by itself');const ok=s.querySelector('[data-farewell=ok]'),started=Date.now();
  assert.match(card().textContent,/最后一个网页版/);assert.equal(ok.disabled,true);
  ok.click();card().dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'Escape',bubbles:true}));card().click();assert(card(),'it cannot be closed early');assert.notEqual(a.w.BiliSpace.state.prefs.lastWebSeen,true);
  s.querySelector('[data-farewell=group]').click();assert(a.messages.some(m=>JSON.stringify(m).includes('open-external')&&JSON.stringify(m).includes('https://qm.qq.com/q/Vl2J5xTpSk')));assert(card(),'joining does not close it');
  assert(await until(()=>!ok.disabled,8000));assert(Date.now()-started>4500,'five seconds');
  ok.click();assert.equal(card(),null);assert.equal(a.w.BiliSpace.state.prefs.lastWebSeen,true);
});
test('it stays away once seen',async t=>{const a=open({lastWebSeen:true});t.after(shut(a));a.w.BiliSpace.chromeActive({url:'https://www.bilibili.com/'});await wait(2500);assert.equal(a.w.document.querySelector('#bili-space-root').shadowRoot.querySelector('#farewell'),null);});
test('every language has it',()=>{const src=fs.readFileSync('assets/enhance.js','utf8'),body=src.slice(src.indexOf('function showFarewell('),src.indexOf('// ---- 插件市场指引'));
  const texts=[...body.matchAll(/>([^<>`$]*[\u4e00-\u9fff][^<>`$]*)</g)].map(m=>m[1]).filter(x=>x!=='知道了');assert.equal(texts.length,4);
  for(const f of fs.readdirSync('assets/i18n')){const d=JSON.parse(fs.readFileSync('assets/i18n/'+f,'utf8'));for(const k of texts)assert(d[k],f+' '+k);}});
