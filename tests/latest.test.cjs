const test=require('node:test'),assert=require('node:assert/strict');const {app}=require('./ui-harness.cjs');
test('centered vector chevron and persisted category whitelist leave no hidden-link placeholders',()=>{const a=app(),s=a.w.document.querySelector('#bili-space-root').shadowRoot;assert(s.querySelector('.back svg'));a.w.BiliSpace.update({categorySelection:[0,2,5]});assert.deepEqual([...s.querySelectorAll('#header-categories a:not([hidden])')].map(a=>a.textContent),['番剧','漫画','游戏']);s.querySelector('[data-tab=categories]').click();let choice=s.querySelector('[data-category="2"]');choice.checked=false;choice.dispatchEvent(new a.w.Event('input',{bubbles:true}));assert.deepEqual([...a.w.BiliSpace.state.prefs.categorySelection],[0,5]);a.w.BiliSpace.update({categorySelection:[]});assert.equal(s.querySelectorAll('#header-categories a:not([hidden])').length,0);a.close();});
test('proxy UI is explicit opt-in, never enables a public node on mount',()=>{const a=app(),s=a.w.document.querySelector('#bili-space-root').shadowRoot;assert(!a.messages.some(m=>m.type==='proxy'));s.querySelector('[data-tab=network]').click();assert.equal(s.querySelector('#proxy-switch').checked,false);const sw=s.querySelector('#proxy-switch');sw.checked=false;sw.dispatchEvent(new a.w.Event('input',{bubbles:true}));assert(a.messages.some(m=>m.type==='proxy'&&m.action==='disable'));a.close();});
test('BTR persisted settings cannot re-enable the launcher but keep engine fields',async()=>{const a=app();a.w.localStorage.setItem('BTR_Userscript.sync',JSON.stringify({enabled:true,floatingButton:true}));a.w.eval('const GM_INITIAL={};\n'+require('fs').readFileSync('assets/bridge.js','utf8')+'\nwindow.testGM=GM;');assert.equal(JSON.parse(a.w.localStorage.getItem('BTR_Userscript.sync')).floatingButton,false);const result=await a.w.testGM.setValue('sync',JSON.stringify({enabled:true,floatingButton:true,concurrency:8})).then(()=>a.w.testGM.getValue('sync'));assert.deepEqual(JSON.parse(result),{enabled:true,floatingButton:false,concurrency:8});a.close();});

test('Windows scrolls natively by default and releases a pending animation when inertia is turned off',t=>{
 const a=app({reduceMotion:false,runtime:{platform:'windows'}});t.after(a.close);
 const w=a.w,d=w.document,el=d.createElement('div');el.style.overflowY='auto';d.body.append(el);
 Object.defineProperty(el,'scrollHeight',{value:1000});Object.defineProperty(el,'clientHeight',{value:100});el.scrollTo=({top})=>el.scrollTop=top;
 const wheel=(extra={})=>{const e=new w.WheelEvent('wheel',{deltaY:96,bubbles:true,cancelable:true,...extra});el.dispatchEvent(e);return e.defaultPrevented};
 assert.equal(wheel(),false);
 const shadow=d.querySelector('#bili-space-root').shadowRoot;
 const option=shadow.querySelector('#pref-wheelInertia');
 assert.equal(option.checked,false);
 option.click();
 assert.ok(a.messages.some(m=>m.type==='config'&&m.value.wheelInertia===true));
 assert.equal(wheel({shiftKey:true}),false);
 assert.equal(wheel({deltaY:12}),false);
 const canceled=new Set();
 w.requestAnimationFrame=()=>763;w.cancelAnimationFrame=id=>canceled.add(id);
 assert.equal(wheel(),true);
 w.BiliSpace.acceptConfig({wheelInertia:false});
 assert.ok(canceled.has(763));
 assert.equal(wheel(),false);
});

test('wheel inertia keeps header Ctrl+wheel zoom independent, needs no Ctrl key event, and is off by default on macOS and Linux but can be turned on there',t=>{
 const win=app({url:'https://www.bilibili.com/__bili_space_chrome__',html:'<!doctype html><html><body></body></html>',runtime:{platform:'windows',chromeHost:true},config:{onboardingSeen:true,languageChosen:true,wheelInertia:true},reduceMotion:false});
 t.after(win.close);
 const {w}=win,d=w.document,el=d.createElement('div');el.style.overflowY='auto';d.body.append(el);
 Object.defineProperty(el,'scrollHeight',{value:1000});Object.defineProperty(el,'clientHeight',{value:100});el.scrollTo=({top})=>el.scrollTop=top;
 let frames=0;w.requestAnimationFrame=()=>++frames;w.cancelAnimationFrame=()=>{};w.performance.now=()=>500;
 const wheel=(extra={})=>{const e=new w.WheelEvent('wheel',{deltaY:96,bubbles:true,cancelable:true,...extra});el.dispatchEvent(e);return e.defaultPrevented};
 // No keydown, keyup or pointerover first: Ctrl was held before the header had focus.
 assert.equal(wheel({ctrlKey:true}),true);
 assert.ok(win.messages.some(m=>m.type==='zoom-step'&&m.dir===-1));
 assert.equal(frames,0);
 assert.equal(wheel(),true);
 assert.equal(frames,1);
 for(const platform of ['macos','linux']){const other=app({runtime:{platform},config:{},reduceMotion:false});t.after(other.close);
  assert.ok(other.w.document.querySelector('#bili-space-root').shadowRoot.querySelector('#pref-wheelInertia'),platform);
  const e=new other.w.WheelEvent('wheel',{deltaY:96,bubbles:true,cancelable:true});other.w.document.body.dispatchEvent(e);assert.equal(e.defaultPrevented,false,platform);}
 const mac=app({runtime:{platform:'macos'},config:{wheelInertia:false},reduceMotion:false});
 t.after(mac.close);
 assert.ok(mac.w.document.querySelector('#bili-space-root').shadowRoot.querySelector('#pref-wheelInertia'));
 const plain=new mac.w.WheelEvent('wheel',{deltaY:96,bubbles:true,cancelable:true});mac.w.document.body.dispatchEvent(plain);
 assert.equal(plain.defaultPrevented,false);
});

test('Windows pages leave Ctrl+wheel to the host and never hold a blocking wheel listener',t=>{
 const blocking=[];
 const a=app({runtime:{platform:'windows',chromeHost:true},reduceMotion:false,before(w){
  for(const target of [w,w.document]){const add=target.addEventListener;target.addEventListener=function(type,fn,options){if(type==='wheel'&&!(options&&options.passive===true))blocking.push(options);return add.call(target,type,fn,options);};}
 }});
 t.after(a.close);
 const {w}=a,d=w.document,el=d.createElement('div');d.body.append(el);
 const wheel=(extra={})=>{const e=new w.WheelEvent('wheel',{deltaY:96,bubbles:true,cancelable:true,...extra});el.dispatchEvent(e);return e.defaultPrevented};
 assert.deepEqual(blocking,[]);
 assert.ok(a.messages.some(m=>m.type==='page-zoom'));
 // Ctrl held before the page loaded or while another view had focus: only the wheel reaches the page.
 assert.equal(wheel({ctrlKey:true}),false);
 d.dispatchEvent(new w.KeyboardEvent('keydown',{key:'Control',ctrlKey:true,bubbles:true}));
 el.dispatchEvent(new w.MouseEvent('pointerover',{ctrlKey:true,bubbles:true}));
 assert.equal(wheel({ctrlKey:true}),false);
 d.dispatchEvent(new w.KeyboardEvent('keyup',{key:'Control',bubbles:true}));
 assert.equal(wheel(),false);
 assert.deepEqual(blocking,[]);
 assert.ok(!a.messages.some(m=>m.type==='zoom-step'));
});

test('the host zooms Ctrl+wheel over a page itself and never passes it to the page',()=>{
 const fs=require('node:fs'),comp=fs.readFileSync('src/composition56.hpp','utf8'),main=fs.readFileSync('src/main.cpp','utf8');
 const forward=comp.slice(comp.indexOf('bool forwardMouse('),comp.indexOf('bool forwardPointer('));
 const intercept=forward.search(/if\(msg==WM_MOUSEWHEEL&&\(GET_KEYSTATE_WPARAM\(wp\)&MK_CONTROL\)&&target!=chromeController\)\{if\(!\(GET_KEYSTATE_WPARAM\(wp\)&MK_SHIFT\)\)zoomWheel\(GET_WHEEL_DELTA_WPARAM\(wp\)\);return true;\}/);
 assert.ok(intercept>0);
 assert.ok(intercept<forward.indexOf('send(target,'));
 assert.match(main,/void zoomWheel\(int delta\)\{[^}]*if\(!delta\|\|now-at<90\)return;\s*at=now;zoomStep\(delta>0\?1:-1\);/);
 assert.match(main,/void zoomStep\(int dir\)\{[\s\S]{0,600}if\(!dir\|\|!\(zoomBase>0\)\|\|full\|\|pip\|\|!activeTab\|\|!activeTab->controller\)return;/);
});

test('only the header view can step the zoom: a script on a bilibili page cannot zoom the window by posting zoom-step',()=>{
 const fs=require('node:fs'),main=fs.readFileSync('src/main.cpp','utf8'),header=fs.readFileSync('src/chrome56.hpp','utf8');
 // receive() handles every page view's messages: it keeps page-zoom but must not take zoom-step.
 const start=main.indexOf('void receive(ICoreWebView2WebMessageReceivedEventArgs* args){');
 assert.ok(start>0);
 const page=main.slice(start,main.indexOf('\n}\n',start));
 assert.match(page,/type=="page-zoom"\)\{if\(webview\)/);
 assert.match(page,/log\(std::string\("message rejected: "\)/);
 assert.doesNotMatch(page,/zoom-step|zoomStep\(/);
 // The header's own handler takes it before handing everything else to receive().
 const own=header.slice(header.indexOf('void receiveFromHeaderUnchecked(ICoreWebView2WebMessageReceivedEventArgs* args){'));
 const step=own.search(/if\(type=="zoom-step"\)\{zoomStep\(m\.value\("dir",0\)\);return;\}/);
 assert.ok(step>0);
 assert.ok(step<own.indexOf('receive(args);'));
});

test('short wheel inertia progresses, clamps and cancels; precision / reduced-motion remain native',()=>{
 const a=app({reduceMotion:false,config:{wheelInertia:true}}),w=a.w,d=w.document,el=d.createElement('div');el.style.overflowY='auto';d.body.append(el);
 Object.defineProperty(el,'scrollHeight',{value:1000});Object.defineProperty(el,'clientHeight',{value:100});el.scrollTop=0;el.scrollTo=({top})=>el.scrollTop=top;
 let next,clock=0;w.requestAnimationFrame=cb=>(next=cb,1);w.cancelAnimationFrame=()=>{next=null};w.performance.now=()=>clock;
 const wheel=dy=>{const e=new w.WheelEvent('wheel',{deltaY:dy,bubbles:true,cancelable:true});el.dispatchEvent(e);return e};
 assert.equal(wheel(120).defaultPrevented,true);next(30);const partial=el.scrollTop;assert(partial>0&&partial<120);
 // 每帧按经过的时间朝目标收拢：几百毫秒内到位，途中不会超过目标
 for(let t=46;t<=800&&next;t+=16){next(t);assert(el.scrollTop<=120);}assert.equal(el.scrollTop,120);
 wheel(120);d.dispatchEvent(new w.KeyboardEvent('keydown',{key:'PageDown',bubbles:true}));assert.equal(next,null);
 assert.equal(wheel(8).defaultPrevented,false);a.close();
 const b=app({reduceMotion:true,config:{wheelInertia:true}}),e=new b.w.WheelEvent('wheel',{deltaY:120,bubbles:true,cancelable:true});b.w.document.body.dispatchEvent(e);assert.equal(e.defaultPrevented,false);b.close();
});

test('the maximize button turns into the restore icon while the window is maximized, asking the native window for its state',async()=>{
  const a=app();try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot,b=s.querySelector('.window-actions [data-window=maximize]');
    await new Promise(r=>setTimeout(r,30));assert(a.messages.some(m=>m.type==='window'&&m.action==='state'),'asks for the window state on mount');
    assert(b.querySelector('.max-front')&&b.querySelector('.max-back'),'two shapes to morph between');
    a.w.__bsWindowState(false);assert.equal(b.dataset.maximized,'false');assert.equal(b.getAttribute('aria-label'),'最大化');assert('instant' in b.dataset,'the first state shows without motion');
    await new Promise(r=>setTimeout(r,60));a.w.__bsWindowState(true);assert.equal(b.dataset.maximized,'true');assert.equal(b.getAttribute('aria-label'),'还原');assert.equal(b.title,'还原');assert(!('instant' in b.dataset),'later changes animate');
    const before=a.messages.length;a.w.dispatchEvent(new a.w.Event('resize'));await new Promise(r=>setTimeout(r,200));assert(a.messages.slice(before).some(m=>m.type==='window'&&m.action==='state'),'a resize asks again');
  }finally{a.close();}});

test('third-party creation links (花生, updream) are hidden in the upload popover and in the space page 创作中心 card',()=>{
  const html='<!doctype html><html><body><div class="upload-section"><a class="vid" href="https://member.bilibili.com/platform/upload/video/frame">视频投稿</a><div class="upload-section-creative"><a class="upload-section-creative__item" href="https://www.huasheng.cn/?jumpfrom=home"><img alt="用花生创作"></a><a class="upload-section-creative__item" href="https://www.updream.cn?bsource=bili_homePage"><img alt="用updream创作"></a></div></div><a class="other" href="https://www.updream.cn/x">x</a></body></html>';
  const a=app({url:'https://space.bilibili.com/1',html});try{const d=a.w.document,hidden=el=>a.w.getComputedStyle(el).display==='none';
    assert(hidden(d.querySelector('.upload-section-creative')));assert(hidden(d.querySelector('a.other')),'any link to these sites');assert(!hidden(d.querySelector('a.vid')),'视频投稿 stays');}finally{a.close();}});

test('home feed ads without a label are hidden: ad campaign parameters and cards that leave bilibili',async()=>{
  const card=(href,title)=>`<div class="bili-feed-card"><div class="bili-video-card is-rcmd"><a class="bili-video-card__image--link" href="${href}"></a><h3 class="bili-video-card__info--tit">${title}</h3></div></div>`;
  const html='<!doctype html><html><body><div class="container is-version8">'+card('https://www.bilibili.com/video/BV15peG61Ee4?image_material_id=209322024&title_encode=x','白银之城')+card('https://www.oiioii.tv/?track_id=pbaes.abc','一句话就能出完整动画')+card('https://studio.tripo3d.com/?utm_channel=ad&utm_source=bilibili','Tripo')+card('https://www.bilibili.com/video/BV1SsCfzGEW3?trackid=web_pegasus_0','普通视频')+card('https://live.bilibili.com/21743919','直播')+'</div></body></html>';
  const a=app({url:'https://www.bilibili.com/',html});try{await new Promise(r=>setTimeout(r,300));a.w.BiliSpace.scan?.();await new Promise(r=>setTimeout(r,300));
    const marked=[...a.w.document.querySelectorAll('.bili-feed-card')].map(c=>c.dataset.bsAd==='true');
    assert.deepEqual(marked,[true,true,true,false,false]);}finally{a.close();}});

test('number keys set the playback speed on a video page, but not while typing',async()=>{
  const html='<!doctype html><html><body><div class="bpx-player-container"><div class="bpx-player-video-wrap"><video></video></div></div><input id="box"></body></html>';
  const a=app({url:'https://www.bilibili.com/video/BV1cjHK6GEJE/',html});try{const d=a.w.document,v=d.querySelector('video');await new Promise(r=>setTimeout(r,200));
    d.body.dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'2',bubbles:true,cancelable:true}));assert.equal(v.playbackRate,2);
    d.body.dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'1',bubbles:true,cancelable:true}));assert.equal(v.playbackRate,1);
    d.getElementById('box').dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'3',bubbles:true,cancelable:true}));assert.equal(v.playbackRate,1,'typing in a box does not change speed');
    d.body.dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'3',ctrlKey:true,bubbles:true,cancelable:true}));assert.equal(v.playbackRate,1,'with a modifier it is not a speed key');}finally{a.close();}});

test('the fullscreen top bar hides when the pointer leaves the window (multi-monitor) and after a while untouched',async()=>{
  const html='<!doctype html><html><body><div class="bpx-player-container"><div class="bpx-player-video-wrap"><video></video></div></div></body></html>';
  const a=app({url:'https://www.bilibili.com/video/BV1cjHK6GEJE/',html});try{const d=a.w.document;d.documentElement.dataset.bsFull='true';await new Promise(r=>setTimeout(r,100));
    const move=y=>d.body.dispatchEvent(new a.w.MouseEvent('pointermove',{clientX:300,clientY:y,bubbles:true}));
    move(10);const bar=d.getElementById('bs-fs-top');assert(bar&&bar.hasAttribute('data-on'),'shows at the top edge');
    d.body.dispatchEvent(new a.w.MouseEvent('pointerout',{relatedTarget:null,bubbles:true}));await new Promise(r=>setTimeout(r,400));assert(!bar.hasAttribute('data-on'),'hides once the pointer has left the window');
    move(10);assert(bar.hasAttribute('data-on'));await new Promise(r=>setTimeout(r,2700));assert(!bar.hasAttribute('data-on'),'hides after a while untouched');}finally{a.close();}});
