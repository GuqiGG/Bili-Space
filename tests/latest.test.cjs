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

test('feedback 12-18/19: long titles, side-button back from fullscreen, back to the video, comment time, 宽松 margin, popup as options',()=>{
  const fs=require('fs'),js=fs.readFileSync('assets/enhance.js','utf8'),tabs=fs.readFileSync('src/tabs55.hpp','utf8'),ext=fs.readFileSync('src/extensions.hpp','utf8');
  // 长标题、「播放全部」：标题外层跟着内容长高，播放量那一行不被播放器盖住
  assert.match(js,/html\[data-bs-page=video\] :is\(\.video-info-container,\.video-info-title,\.video-info-title-inner\)\{height:auto!important;min-height:0!important\}/);
  // 全屏时侧键返回到另一个标签：先退出全屏
  assert.match(tabs,/if\(to&&to!=t\)\{if\(full\)toggleFull\(false\);activateTab\(to\);\}/);
  // 视频里点出去、在首页标签打开的站内页：后退回到那个视频
  assert.match(tabs,/homeReturnTab=from;homeReturnUrl=uri;activateTab\(homeTab\)/);
  assert.match(tabs,/if\(direction<0&&returnToVideo\(view\)\)return;/);
  assert.match(tabs,/if\(t==homeReturnTab\)\{homeReturnTab=nullptr;homeReturnUrl\.clear\(\);\}/);
  // 评论树里回复的时间不折行
  assert.match(js,/#like,#dislike,#reply,#pubdate\{white-space:nowrap!important;flex-shrink:0!important;overflow-wrap:normal!important\}/);assert.match(js,/@container \(max-width:270px\)\{#pubdate\{flex:0 0 100%!important\}/);
  // 「宽松」让开左下角按钮
  assert.match(js,/\(m==='64'\?84:Number\(m\)\)\+'px'/);
  // 没有选项页的扩展打开弹出页
  assert.match(ext,/for\(const char\* k:\{"action","browser_action","page_action"\}\)/);
});

test('comment tree: depth setting 1-6, and an elbow under a running rail draws only its corner',()=>{
  const fs=require('fs'),js=fs.readFileSync('assets/enhance.js','utf8'),main=fs.readFileSync('src/main.cpp','utf8');
  const start=js.indexOf('function commentTreeLayout('),end=js.indexOf('\nfunction layoutCommentTree');
  const TREE_INDENT=32,TREE_ROOT_X=-40,TREE_AVATAR_Y=23,treeColumn=k=>k===1?TREE_ROOT_X:(k-2)*TREE_INDENT+12,treeMax=()=>3;
  const layout=new Function('TREE_INDENT','TREE_ROOT_X','TREE_AVATAR_Y','treeColumn','treeMax','return '+js.slice(start,end).trim())(TREE_INDENT,TREE_ROOT_X,TREE_AVATAR_Y,treeColumn,treeMax);
  // a, b 都回复楼主；c 回复 b，d 回复 c，e 回复 d
  const items=[{rpid:1,parent:0},{rpid:2,parent:0},{rpid:3,parent:2},{rpid:4,parent:3},{rpid:5,parent:4}];
  const three=layout(items,false,3);
  assert.equal(three.get('1').elbowShort,true,'下面还有同一层的 b：竖线穿过 a，拐弯只画弯角');
  assert.equal(three.get('2').elbowShort,false,'b 是这一层最后一条');
  assert.deepEqual(['1','2','3','4','5'].map(k=>three.get(k).depth),[1,1,2,3,3]);
  assert.deepEqual(['1','2','3','4','5'].map(k=>layout(items,false,1).get(k).depth),[1,1,1,1,1]);
  assert.deepEqual(['1','2','3','4','5'].map(k=>layout(items,false,6).get(k).depth),[1,1,2,3,4]);
  assert.match(js,/height:var\(--bs-elbow-height,400px\)/);
  assert.match(js,/<select id="pref-commentTreeDepth" data-pref="commentTreeDepth">/);
  assert.match(main,/\{"commentTreeDepth",3\}/);assert.match(main,/\(key=="commentTreeDepth"&&n>=1&&n<=6\)/);
  assert.doesNotMatch(js,/#pubdate\{margin-right:auto\}/,'时间后面不能把按钮推到最右边');
});

test('frame generation: auto (AI first) or flow, a sticky fallback to flow, and the SR side-by-side compare',()=>{
  const fs=require('fs'),js=fs.readFileSync('assets/enhance.js','utf8'),main=fs.readFileSync('src/main.cpp','utf8');
  assert.match(js,/data-fi-engine="rife"><span>自动（AI 优先）<\/span>/);assert.match(js,/data-fi-engine="flow"><span>光流（省显卡）<\/span>/);
  assert.match(js,/if\(this\.fi&&PREFS\.fiMode!=='flow'\)loadRife\(d\)/,'选了光流就不加载 RIFE');
  assert.match(js,/this\.fi\?compute\('coarse'\):null,this\.fi\?compute\('fine'\):null/);
  // 算不过来连续 2 秒才换，换了以后这个视频一直用光流、声音延迟归零
  assert.match(js,/if\(now-this\.aiSlowSince<2000\)return this\.aiActive;\r?\n    this\.aiOff=true;if\(this\.aiActive\)\{this\.aiDrop\(\);setAudioDelay\(this\.video,0\);/);
  assert.match(js,/if\(gens>=need&&srcFps\*\(gens\+\.25\)\*cost\/1000<=\.6\)\{pick=z;break;\}/);assert.match(js,/if\(!pick\)return 'slow';/);
  assert.match(js,/const interpolate=this\.fi&&!ai&&!this\.aiActive&&!!this\.coarsePipeline/);
  assert.match(main,/value=="flow"\|\|value=="blend"/);assert.match(main,/key=="fiEngine"&&value\.is_string\(\)&&\(value=="rife"\|\|value=="flow"\)/);
  // 对比：裁掉画布左边、原视频露出来；几处把视频设透明的地方都跳过对比中的那个
  assert.match(js,/g\.canvas\.style\.clipPath=`inset\(0 0 0 \$\{c\.pct\}%\)`/);
  assert.equal((js.match(/srCompare\?\.gpu!==this\)this\.video\.style\.opacity='0'/g)||[]).length,2);
  assert.match(js,/data-bs-view="compare">左右对比<\/button>/);
});

test('mac continuous corners: our pixel radii grow 1.5× with a superellipse; circles and pills stay round; Linux shows the traffic lights',()=>{
  const fs=require('fs'),js=fs.readFileSync('assets/enhance.js','utf8');
  const start=js.indexOf('const MAC_CORNER_SCALE='),end=js.indexOf('function macCornerSheet(');
  const env={};new Function('env',js.slice(start,end)+';env.rules=macCornerRules;')(env);
  const rule=(props)=>{const m=new Map(Object.entries(props)),pr=new Map();return {style:{getPropertyValue:k=>m.get(k)||'',getPropertyPriority:k=>pr.get(k)||'',setProperty:(k,v,p)=>{m.set(k,v);pr.set(k,p||'');}},m,pr};};
  const card=rule({'border-top-left-radius':'16px','border-top-right-radius':'16px','border-bottom-right-radius':'16px','border-bottom-left-radius':'16px'});card.pr.set('border-top-left-radius','important');
  const avatar=rule({'border-top-left-radius':'50%'}),pill=rule({'border-top-left-radius':'999px'}),ellipse=rule({'border-top-left-radius':'10px 6px'});
  env.rules([card,avatar,pill,{cssRules:[ellipse]}]);
  assert.equal(card.m.get('border-top-left-radius'),'24px');assert.equal(card.pr.get('border-top-left-radius'),'important');assert.equal(card.m.get('corner-shape'),'superellipse(1.5)');
  assert.equal(avatar.m.get('corner-shape'),undefined);assert.equal(pill.m.get('corner-shape'),undefined);
  assert.equal(ellipse.m.get('border-top-left-radius'),'15px 9px');
  // 已经处理过（有 corner-shape）的规则不会再放大一次
  env.rules([card]);assert.equal(card.m.get('border-top-left-radius'),'24px');
  assert.match(js,/const lights=PREFS\.trafficLights\|\|NATIVE_PLATFORM==='linux';left\.dataset\.controls=lights\?'traffic':'windows';\$\('\.lights',shadow\)\.hidden=!lights;/);
  assert.doesNotMatch(js,/:host\(\[data-platform=linux\]\) \.lights,/);
});

test('Linux (frameless window) shows the traffic lights and they send the window actions',()=>{
  const {app}=require('./ui-harness.cjs');const a=app({runtime:{platform:'linux'},config:{trafficLights:false}});
  try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot,sent=[];a.w.chrome.webview.postMessage=m=>sent.push(m);
    assert.equal(s.querySelector('.header-left').dataset.controls,'traffic');assert.equal(s.querySelector('.lights').hidden,false);assert.equal(s.querySelector('.window-actions').hidden,true);
    assert.notEqual(a.w.getComputedStyle(s.querySelector('.lights')).display,'none');
    for(const k of ['close','minimize','maximize'])s.querySelector(`.lights [data-window=${k}]`)?.click();
    assert.deepEqual(sent.filter(m=>m?.type==='window').map(m=>m.action),['close','minimize','maximize']);
  }finally{a.close();}
});

test('window frame: rounded transparent corners on Windows 11, square when maximized, full or snapped; header fullscreen acts on the page',()=>{
  const fs=require('fs'),read=p=>fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n'),frame=read('src/window_frame.hpp'),main=read('src/main.cpp'),start=read('src/home_start.hpp'),chrome=read('src/chrome56.hpp');
  assert.match(frame,/dwBuildNumber>=22000/);assert.match(frame,/if\(!on\|\|full\|\|IsZoomed\(hwnd\)\|\|w<=0\|\|h<=0\)return 0;/);assert.match(frame,/if\(arranged&&arranged\(hwnd\)\)return 0;/);
  assert.match(frame,/const MARGINS top\{0,0,1,0\};DwmExtendFrameIntoClientArea/,'去掉圆角旁边露出来的系统细线');
  assert.match(main,/case WM_ERASEBKGND:frame::fill\(/);assert.match(main,/WM_WINDOWPOSCHANGED:frame::update\(hwnd\);/);
  // 窗口底面是透明的：普通 GDI 画的东西都要补成不透明
  assert.match(main,/frame::seal\(canvas,frame::radius\(/);assert.match(start,/frame::seal\(canvas,frame::radius\(/);
  assert.match(chrome,/action=="fullscreen"\|\|action=="pip"\|\|action=="close-video"\)\)\{ViewScope scope\(activeTab->view\);receive\(args\);return;\}/);
});

test('slim pages: reports are swallowed inside the page, everything else passes through',async()=>{
  const fs=require('fs'),vm=require('node:vm'),js=fs.readFileSync('assets/bridge.js','utf8').replace(/\r\n/g,'\n'),source=js.slice(0,js.indexOf('// HDR：'));
  const run=(slim,hideAds=true)=>{const sent=[];class XHR extends EventTarget{open(m,u){this.u=u;}setRequestHeader(){}send(){sent.push('xhr '+this.u);}}class Navigator{sendBeacon(u){sent.push('beacon '+u);return true;}}
    const w={Navigator,XMLHttpRequest:XHR,fetch:async u=>{sent.push('fetch '+(u.url||u));return 'real';}};
    vm.runInNewContext(source,{window:w,INITIAL:{slimPages:slim,hideAds},RUNTIME:{platform:'windows'},Response,Event,WeakSet,Promise,Object,String,setTimeout});return {w,sent,XHR,nav:new Navigator()};};
  const a=run(true);
  assert.equal(a.nav.sendBeacon('//data.bilibili.com/log/web?x'),true);
  assert.equal((await a.w.fetch('https://data.bilibili.com/v2/log/web')).status,200);
  assert.equal((await a.w.fetch({url:'https://cm.bilibili.com/cm/api/fees/pc'})).status,200);
  const x=new a.XHR(),events=[];for(const t of ['readystatechange','load','loadend'])x.addEventListener(t,()=>events.push(t));x.open('POST','https://data.bilibili.com/log/web');x.setRequestHeader('a','b');x.send('{}');await new Promise(r=>setTimeout(r,5));
  assert.deepEqual(events,['readystatechange','load','loadend']);assert.equal(x.status,200);assert.deepEqual(a.sent,[]);
  // 播放进度、别的接口和「长得像」的地址照常发
  assert.equal(await a.w.fetch('https://api.bilibili.com/x/click-interface/web/heartbeat'),'real');await a.w.fetch('https://evil.test/?u=https://data.bilibili.com/');a.nav.sendBeacon('https://api.bilibili.com/x');const y=new a.XHR();y.open('GET','https://api.bilibili.com/y');y.send();
  assert.equal(a.sent.length,4);
  const ads=run(true,false);assert.equal(await ads.w.fetch('https://cm.bilibili.com/x'),'real');
  const off=run(false);await off.w.fetch('https://data.bilibili.com/v2/log/web');assert.equal(off.sent.length,1);
});

test('slim pages: the monitoring script is an empty shell whose methods exist; captcha, login and notes are never refused',()=>{
  const fs=require('fs'),vm=require('node:vm'),shell=fs.readFileSync('src/local_shell.hpp','utf8');
  const code=shell.match(/static const std::string shell="([^"]+)";/)[1],window={};vm.runInNewContext(code,{window,Proxy});
  for(const o of [window.biliMirror,window.__MIRROR_REPORT__]){o.customReportPb({});o.techReportPb('a');o.getInstance().anything();assert.equal(o.then,undefined);}
  const body=shell.slice(shell.indexOf('bool unwanted('),shell.indexOf('bool quietMirror('));
  assert.match(body,/"\/bfs\/seed\/overseas-transform\/"/);assert.match(body,/"\/pages\/nav\/header_sync"/);
  for(const [text,n] of [['/pages/nav/header_sync',22],['/bfs/seed/overseas-transform/',29]]){assert.equal(text.length,n);assert(body.includes(`uri.compare(slash,${n},"${text}")`));}
  const rules=body.replace(/\/\/.*$/gm,'');for(const keep of ['token-iframe','nc-loader','message-notify','reporter-pb','bilinote','du_web_sdk','bili-header'])assert(!rules.includes(keep),keep);
});

test('NVIDIA super resolution can be compared side by side, and turning ours off says the driver may still upscale',()=>{
  const js=require('fs').readFileSync('assets/enhance.js','utf8').replace(/\r\n/g,'\n');
  // 左半边是没经过驱动的画布，右半边露出视频本身；原视频的透明度不动
  assert.match(js,/if\(g\.native\)g\.canvas\.style\.clipPath=`inset\(0 \$\{100-c\.pct\}% 0 0\)`;/);
  assert.match(js,/if\(g\.native\)\{g\.stopped=true;g\.canvas\.remove\(\);syncViewActions\(\);return;\}/);
  assert.match(js,/\('srMode' in patch\|\|'fiMode' in patch\)&&srCompare\?\.gpu\.native\)endSrCompare\(\);/);
  assert.match(js,/NVIDIA App 里开着的话，显卡还是会放大视频/);assert.doesNotMatch(js,/客户端拿不到放大前后的两张画面，没法对比/);
});

test('nothing drawn over the video uses backdrop-filter (it takes the video away from the GPU driver, so NVIDIA super resolution stops)',()=>{
  const js=require('fs').readFileSync('assets/enhance.js','utf8').replace(/\r\n/g,'\n');
  const bar=js.slice(js.indexOf('function installFullscreenTopBar(){'),js.indexOf('function installImmersive(){'));
  assert.doesNotMatch(bar,/backdrop-filter:/);assert.match(bar,/opacity:0;visibility:hidden;/);assert.match(bar,/#bs-fs-top\[data-on\]\{[^}]*visibility:visible/);
  assert.doesNotMatch(js.match(/\n\.bs-sponsor-pill\{[^}]*\}/)[0],/backdrop-filter/);
  assert.match(js,/html\[data-bs-frost=true\] :is\(\.bpx-player-container,#bilibili-player\) :is\(button,\.bs-player-tool\)\{backdrop-filter:none!important/);
  // 网页全屏的播放器外层不能被当成「正在看大图」
  assert.match(js,/&&!e\.querySelector\?\.\('\.bpx-player-container'\)&&\(e\.querySelector\?\.\('img,canvas'\)/);
});
