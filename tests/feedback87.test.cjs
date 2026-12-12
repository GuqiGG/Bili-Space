// 0.1.87 之后收到的一批反馈：每条对应一个用户看得到的问题。
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const {app}=require('./ui-harness.cjs');
const source=fs.readFileSync('assets/enhance.js','utf8').replace(/\r\n/g,'\n');
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const slice=(from,to)=>{const a=source.indexOf(from),b=source.indexOf(to,a);assert(a>=0&&b>a,from);return source.slice(a,b);};
const video='https://www.bilibili.com/video/BV1xx411c7mD/';

test('nothing is inserted into the video page until the site has taken over its server-rendered markup',async t=>{
  const a=app({url:video,html:'<!doctype html><html><body><div id="app" data-server-rendered="true"><div class="video-container-v1"><div class="left-container"><div class="bpx-player-container"><video></video></div></div></div></div></body></html>'});
  t.after(a.close);const d=a.w.document;
  await delay(250);assert.equal(d.querySelector('#bili-space-video-bar'),null);
  d.querySelector('#app').removeAttribute('data-server-rendered');
  await delay(250);assert.equal(d.querySelector('.left-container').firstElementChild.id,'bili-space-video-bar');
});

function roll(t,{before,after}){
  const cards=ids=>ids.map(id=>`<a href="https://www.bilibili.com/video/${id}/">x</a>`).join('');
  const dom=new JSDOM(`<!doctype html><body>${cards(after)}<div class="feed-roll-btn"><button>换一换</button></div></body>`,{url:'https://www.bilibili.com/?bs-roll=x',runScripts:'outside-only'});
  t.after(()=>dom.window.close());const w=dom.window;let clicks=0;
  w.sessionStorage.setItem('bs-roll-from',before.join());
  w.document.querySelector('button').addEventListener('click',()=>clicks++);
  w.eval("const PAGE_VIEW=true,pageKind=()=>'home',$=s=>document.querySelector(s);"+slice('const homeHead=','// The search box\'s left edge'));
  return delay(650).then(()=>clicks);
}
const ids=(from,n=6)=>Array.from({length:n},(_,i)=>'BV'+String(from+i).padStart(10,'0'));
test('换一换 does not refresh a second time when the reloaded page already has a new batch',async t=>{
  assert.equal(await roll(t,{before:ids(1),after:ids(100)}),0);
});
test('换一换 still presses the site button when the server sent the same batch again',async t=>{
  assert.equal(await roll(t,{before:ids(1),after:ids(1)}),1);
});

test('精选 brings a preloaded player back out of the site mini window',async t=>{
  const a=app();t.after(a.close);const {w}=a;w.scrollTo=()=>{};
  w.fetch=async url=>({json:async()=>String(url).includes('/feed/rcmd')?{data:{item:ids(1,3).map((bvid,id)=>({goto:'av',bvid,id,title:bvid}))}}:{}});
  w.location.hash='swipe';let frame;for(let i=0;i<50&&!frame;i++){await delay(20);frame=w.document.querySelector('#bs-swipe .bs-swipe-slot.current iframe');}
  const doc=frame.contentDocument,asked=[];
  doc.open();doc.write('<!doctype html><head></head><div id="bilibili-player"><div class="bpx-player-container" data-screen="mini"><video></video></div></div>');doc.close();
  frame.contentWindow.player={requestStatue:n=>{asked.push(n);doc.querySelector('.bpx-player-container').dataset.screen='normal';}};
  for(let i=0;i<150&&!asked.length;i++)await delay(20);assert.deepEqual(asked,[0]);
  const css=slice('const SWIPE_FRAME_CSS=`','`;');
  assert.match(css,/\.bpx-player-container\[data-screen=mini\]\{position:relative!important;inset:auto!important/);
  assert.match(css,/\[class\*=bpx-player-mini-\]\{display:none!important\}/);
});

test('subtitles are written as SRT with timings and as plain text',()=>{
  const {subtitleText,subtitleFileName,subtitleTracks}=Function(slice('function subtitleText(','async function saveSubtitle')+'return {subtitleText,subtitleFileName,subtitleTracks};')();
  const lines=[{from:0.04,to:2.5,content:'你好'},{from:1,to:2,content:'  '},{from:3661.9996,to:3665.1,content:'第二句\n换行'}];
  assert.equal(subtitleText(lines,'srt'),'1\r\n00:00:00,040 --> 00:00:02,500\r\n你好\r\n\r\n2\r\n01:01:02,000 --> 01:01:05,100\r\n第二句\r\n换行\r\n');
  assert.equal(subtitleText(lines,'txt'),'你好\r\n第二句 换行\r\n');
  assert.equal(subtitleFileName('a/b:c?',{lan:'ai-zh'},'srt'),'a b c.ai-zh.srt');
  assert.deepEqual(subtitleTracks({subtitle:{subtitles:[{lan:'zh',lan_doc:'中文',subtitle_url:'//aisubtitle.hdslb.com/a'},{lan:'x',subtitle_url:'//evil.example/a'},{lan:'y',subtitle_url:''}]}}),[{lan:'zh',name:'中文',url:'https://aisubtitle.hdslb.com/a'}]);
});

test('web fullscreen keeps the header and starts the video below it; element fullscreen hides the header where no host window does it',async t=>{
  const a=app({url:video,html:'<!doctype html><html><body><div class="bpx-player-container" data-screen="normal"><video></video></div></body></html>',runtime:{platform:'macos'}});
  t.after(a.close);const d=a.w.document,player=d.querySelector('.bpx-player-container'),header=d.querySelector('#bili-space-root');
  for(const [screen,display,full] of [['web','',undefined],['normal','',undefined],['full','none','true'],['normal','','false']]){
    player.dataset.screen=screen;await delay(30);
    assert.equal(header.style.display,display,screen);assert.equal(d.documentElement.dataset.bsFull,full,screen);assert.equal(d.documentElement.dataset.bsWebfull,String(screen==='web'),screen);
  }
  assert(!a.messages.some(m=>m.type==='web-fullscreen'));
  assert.match(source,/:is\(\[data-screen=web\],\[data-screen=webscreen\]\)\{position:fixed!important;inset:var\(--bs-header-height,68px\) 0 0 0!important/);
});

test('the right column tabs and comments take clicks although the site turns the column off',()=>{
  assert.match(source,/#bili-space-comment-tabs,#bs-video-comments-panel\{pointer-events:auto\}/);
  assert.match(source,/html\[data-bs-theme=dark\]\{color-scheme:dark;--brand_blue_thin:rgba\(/);
});

test('wide mode fits the picture between the title row and the window bottom, centred, and lets go of it afterwards',async t=>{
  const a=app({url:video,html:'<!doctype html><html><body><div class="video-container-v1"><div class="left-container"><div id="playerWrap"><div class="bpx-player-container" data-screen="normal"><div class="bpx-player-sending-area"></div><video></video></div></div></div><div class="right-container"><div class="right-container-inner"><div class="up-panel-container"></div><div id="list"></div></div></div></div></body></html>'});
  t.after(a.close);const {w}=a,d=w.document,html=d.documentElement,player=d.querySelector('.bpx-player-container');w.scrollTo=()=>{};
  Object.defineProperty(html,'clientWidth',{value:1920});Object.defineProperty(w,'innerHeight',{value:1000,configurable:true});
  d.querySelector('#playerWrap').getBoundingClientRect=()=>({top:220,bottom:1050,left:0,right:0,width:0,height:0});
  d.querySelector('.left-container').getBoundingClientRect=()=>({left:0,right:1000,top:0,bottom:0});d.querySelector('.right-container').getBoundingClientRect=()=>({left:1024,right:1344,top:0,bottom:0});
  player.dataset.screen='wide';await delay(40);
  assert.equal(html.dataset.bsWide,'true');assert.equal(html.style.getPropertyValue('--bs-wide-w'),Math.round(780*16/9)+'px');
  assert(d.querySelector('#list').hasAttribute('data-bs-wide-after'));
  player.dataset.screen='normal';await delay(40);
  assert.equal(html.dataset.bsWide,undefined);assert.equal(html.style.getPropertyValue('--bs-wide-w'),'');assert.equal(d.querySelector('[data-bs-wide-after]'),null);
});
