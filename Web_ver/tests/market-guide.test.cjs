const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs');const {app}=require('./ui-harness.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
test('the market guide walks through five steps once, and can be opened again',async t=>{
  const a=app({url:'https://www.bilibili.com/__bili_space_chrome__',html:'<!doctype html><html><body></body></html>',runtime:{chromeHost:true,platform:'windows'},config:{onboardingSeen:true,onboarding10Seen:true,languageChosen:true,marketGuideSeen:false}});t.after(a.close);
  const {w}=a;w.Element.prototype.scrollIntoView=()=>{};const s=w.document.querySelector('#bili-space-root').shadowRoot;w.eval("var INITIAL={},APP_INFO={},PLUGIN_TOKEN='t',PLUGINS={plugins:[]};"+fs.readFileSync('assets/plugins.js','utf8'));
  w.BiliSpace.openSettings('plugins',true);await wait(50);
  s.querySelectorAll('#plugins44-panel [role=tab]')[1].click();const again=[...s.querySelectorAll('.market-bar button')].find(b=>b.textContent==='怎么用？');assert(again,'the market offers the guide');again.click();
  const guide=()=>s.querySelector('#market-guide'),go=n=>guide().querySelector(`[data-go=${n}]`);assert(guide());assert.equal(w.BiliSpace.state.prefs.marketGuideSeen,true);
  assert.equal(go('back').hidden,true);const seen=[];
  for(let i=0;i<5;i++){seen.push(guide().querySelector('h3').textContent);assert.match(guide().querySelector('.count').textContent,new RegExp(`^${i+1} / 5$`));if(i===4){assert.equal(go('next').textContent,'完成');assert.equal(go('skip').hidden,true);}go('next').click();}
  assert.equal(new Set(seen).size,5);assert.equal(guide(),null,'finished');
});
test('every language has the guide',()=>{const src=fs.readFileSync('assets/enhance.js','utf8'),steps=src.slice(src.indexOf('const MARKET_STEPS='),src.indexOf('function showMarketGuide')),texts=[...steps.matchAll(/\['[^']+','([^']+)','([^']+)'\]/g)].flatMap(m=>[m[1],m[2]]).concat('怎么用？','带我去看','插件市场上线了');assert.equal(texts.length,13);
  for(const f of fs.readdirSync('assets/i18n')){const d=JSON.parse(fs.readFileSync('assets/i18n/'+f,'utf8'));for(const k of texts)assert(d[k],f+' '+k);}});
