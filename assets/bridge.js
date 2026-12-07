// HDR：客户端的画面合成在一些 HDR 显示器上会把 HDR 视频显示得发白（浏览器里正常）。用户关掉「HDR 画质」时，告诉 B 站屏幕不支持 HDR，它就不给 HDR/杜比视界，放普通画质。
if(typeof INITIAL!=='undefined'&&INITIAL&&INITIAL.hdrVideo===false&&typeof window.matchMedia==='function'){const realMatch=window.matchMedia.bind(window);
  window.matchMedia=q=>{const m=realMatch(q);if(!/dynamic-range\s*:\s*high/i.test(String(q)))return m;return new Proxy(m,{get(t,k){if(k==='matches')return false;const v=Reflect.get(t,k);return typeof v==='function'?v.bind(t):v;}});};}
// 首页推荐的记录与回放：首页从客户端的本地缓存打开（启动更快），这样打开的页面浏览器放不进后退缓存，
// 去历史等页面再回来时首页会重新加载，之前往下刷出来的推荐全没了。这里把 B 站每次请求到的推荐（每页 12 条）记下来，
// 回到首页时按原来的顺序交给 B 站自己渲染，补齐到离开时的条数再滚回原位；手动刷新还是换一批。
if(location.hostname==='www.bilibili.com'&&/^\/(?:zh-Hans\/?)?(?:index\.html)?$/.test(location.pathname))try{
 const LOG='bs-feed-log',POS='bs-feed-pos',RCMD=/^\/x\/web-interface\/(?:wbi\/)?index\/top\/feed\/rcmd$/;
 const MAX_PAGES=40,MAX_PAGE_LENGTH=2e6;
 // 首页请求有 fetch_row。客户端的精选也用这个接口，但它的推荐不属于首页快照。
 function feedKey(input){
   try{
     const url=new URL(input?.url??input,location.href),q=url.searchParams;
     if(!RCMD.test(url.pathname)||!q.get('fetch_row'))return '';
     return ['fresh_idx','fetch_row','ps','fresh_type','y_num'].map(k=>q.get(k)).join('|');
   }catch{return '';}
 }
 const read=key=>{try{return sessionStorage.getItem(key);}catch{return null;}};
 const parse=value=>{try{return JSON.parse(value);}catch{return null;}};
 const slotKey=slot=>LOG+':'+slot;
 const pages=new Map();
 function remember(key,body){
   const existing=pages.get(key),slot=existing??pages.size;
   if(slot>=MAX_PAGES)return;
   try{
     sessionStorage.setItem(slotKey(slot),body);
     if(existing!==undefined)return;
     try{sessionStorage.setItem(LOG,JSON.stringify([...pages.keys(),key]));}
     catch{sessionStorage.removeItem(slotKey(slot));return;}
     pages.set(key,slot);
   }catch{}
 }
 function clearSnapshot(){
   try{
     sessionStorage.removeItem(LOG);
     for(let slot=0;slot<MAX_PAGES;slot++)sessionStorage.removeItem(slotKey(slot));
   }catch{}
 }
 const nav=performance.getEntriesByType('navigation')[0]?.type,pos=parse(read(POS));
 function loadSnapshot(){
   const rolling=new URLSearchParams(location.search).has('bs-roll');
   const raw=read(LOG);
   if(nav==='reload'||rolling||!Number.isFinite(pos?.y)||!Number.isFinite(pos?.at)||Date.now()-pos.at>=30*60*1000){
     if(raw!==null||rolling)clearSnapshot();
     return false;
   }
   if(raw===null)return false;
   const saved=parse(raw);
   if(Array.isArray(saved)&&saved.length>1&&saved.length<=MAX_PAGES&&saved.every((key,i)=>typeof key==='string'&&saved.indexOf(key)===i)){
     saved.forEach((key,slot)=>pages.set(key,slot));
   }else{
     clearSnapshot();
     // 旧格式把全部响应存在一项里。迁移后当前页面只保留页索引。
     if(saved&&typeof saved==='object'&&!Array.isArray(saved)&&Object.keys(saved).length>1){
       for(const [key,body] of Object.entries(saved))if(typeof body==='string'&&body.length<MAX_PAGE_LENGTH)remember(key,body);
     }
   }
   return pages.size>1;
 }
 const saved=loadSnapshot()?[...pages].map(([key,slot])=>{
   const [index,rows,,type]=key.split('|');
   return {index:Number(index),rows,type,slot};
 }).filter(page=>page.rows):[];
 // B 站把 0/3/5 渲染到头部，4 才追加到滚动列表。SSR 已带头部时，首个请求可能直接是 4。
 const headPages=saved.filter(page=>['0','3','5'].includes(page.type)).reverse();
 const scrollPages=saved.filter(page=>page.type==='4').sort((a,b)=>a.index-b.index);
 const legacyPages=saved.filter(page=>!page.type).sort((a,b)=>a.index-b.index);
 const replayCount=headPages.length+scrollPages.length+legacyPages.length;
 let replay=replayCount>1;
 let snapshotRevision=0,scrollIndexOffset=0,cancelScrollRestore;
 const stat=window.__bsFeed={nav,start:replay?replayCount:0,served:0,net:0,done:null};
 function replayPages(candidates,firstOnly=false){
   let merged=null;
   for(const {slot} of candidates){
     const page=parse(read(slotKey(slot)));
     if(page?.code!==0||!Array.isArray(page.data?.item)||!page.data.item.length)continue;
     if(!merged)merged=page;
     else for(const item of page.data.item)merged.data.item.push(item);
     stat.served++;
     if(firstOnly)break;
   }
   return merged;
 }
 const realFetch=window.fetch;
 window.fetch=function(input,init){
   const key=feedKey(input);
   if(!key)return realFetch.apply(this,arguments);
   const [index,rows,count,type,columns]=key.split('|');
   let restored=null;
   if(type==='5'){
     // B 站原生的整批刷新会丢掉之前的滚动页，旧请求即使晚到也不能写回。
     replay=false;headPages.length=scrollPages.length=legacyPages.length=0;
     snapshotRevision++;scrollIndexOffset=0;pages.clear();clearSnapshot();cancelScrollRestore?.();
   }else if(replay&&type==='0'){
     restored=replayPages(headPages,true);
     headPages.length=0;
     if(!scrollPages.length)replay=false;
   }else if(replay&&(type==='4'||!type)){
     const candidates=type==='4'?scrollPages:legacyPages;
     restored=replayPages(candidates);
     // 合并回放只消耗一次站点翻页，后续新页在快照中须排到这一批之后。
     if(type==='4'&&restored)scrollIndexOffset=Math.max(0,candidates.at(-1).index-Number(index));
     replay=false;headPages.length=scrollPages.length=legacyPages.length=0;
   }
   if(restored)return Promise.resolve(new Response(JSON.stringify(restored),{status:200,headers:{'Content-Type':'application/json; charset=utf-8'}}));
   stat.net++;
   const revision=snapshotRevision;
   const snapshotKey=type==='4'&&scrollIndexOffset?[Number(index)+scrollIndexOffset,rows,count,type,columns].join('|'):key;
   return realFetch.apply(this,arguments).then(response=>{
     if(response.ok&&revision===snapshotRevision&&pages.size<MAX_PAGES){
       response.clone().text().then(body=>{
         if(revision===snapshotRevision&&body.length<MAX_PAGE_LENGTH&&/"code"\s*:\s*0\b/.test(body))remember(snapshotKey,body);
       }).catch(()=>{});
     }
     return response;
   });
 };
 window.addEventListener('pagehide',()=>{try{sessionStorage.setItem(POS,JSON.stringify({y:scrollY,at:Date.now()}));}catch{}});
 if(replay){
   history.scrollRestoration='manual';
   // 这段脚本比页面的 <html> 元素还早运行，遮挡要等它出现后再加。
   const style=document.createElement('style');style.textContent='html[data-bs-restoring=true] body{opacity:0!important}';
   const cover=()=>{const html=document.documentElement;if(!html)return false;html.dataset.bsRestoring='true';html.append(style);return true;};
   let wait;
   if(!cover()){wait=new MutationObserver(()=>{if(cover())wait.disconnect();});wait.observe(document,{childList:true});}
   const started=Date.now();
   const finish=restore=>{
     const html=document.documentElement;
     stat.done={ms:Date.now()-started,left:replay?pages.size:0,h:html?.scrollHeight||0};
     clearInterval(timer);
     wait?.disconnect();
     if(html){if(restore)scrollTo(0,pos.y);delete html.dataset.bsRestoring;}
     style.remove();
     cancelScrollRestore=undefined;
   };
   cancelScrollRestore=()=>finish(false);
   const timer=setInterval(()=>{
     const html=document.documentElement;
     if(Date.now()-started<=4000&&(replay||!document.body||html.scrollHeight-innerHeight<pos.y-4))return;
     finish(true);
   },80);
 }
}catch(e){console.warn('首页推荐回放出错',e);}
// Native persistence only; no filesystem, process, credential or network bridge.
const native = (type, value = {}) => window.chrome?.webview?.postMessage({ type, ...value });
const gmValues = structuredClone(GM_INITIAL);
// The engine stays enabled; only the upstream floating launcher is disabled.
function withoutFloatingLauncher(value){
  try{
    const v=typeof value==='string'?JSON.parse(value):value;
    if(v&&typeof v==='object'&&!Array.isArray(v))return JSON.stringify({...v,floatingButton:false});
  }catch{}
  return JSON.stringify({floatingButton:false});
}
// Upstream reads its settings from this origin's localStorage, so the stored copy has to be
// rewritten here, before btr.user.js starts; the manager shim below is only the fallback.
for(const key of ['BTR_Userscript.sync','BTR_Userscript.local']){
  try{
    const raw=localStorage.getItem(key);
    if(raw===null)continue;
    const current=JSON.parse(raw);
    if(current&&typeof current==='object'&&current.floatingButton!==false)localStorage.setItem(key,withoutFloatingLauncher(current));
  }catch{}
}
gmValues.sync=withoutFloatingLauncher(gmValues.sync);
const unsafeWindow = window;
const GM_info = {scriptHandler:'Bili-Space',version:'0.1.51',injectInto:'page'};
const GM = {
  getValue: async (key, fallback) => gmValues[key] ?? fallback,
  setValue: async (key, value) => { if(key==='sync')value=withoutFloatingLauncher(value);gmValues[key]=value; native('gm-set',{key,value}); }
};
const GM_getValue = (_key, fallback) => fallback;
const GM_setValue = () => {};
const GM_registerMenuCommand = () => 0;
const GM_unregisterMenuCommand = () => {};
const GM_addStyle = (css) => {
  const el=document.createElement('style');el.textContent=css;
  (document.head||document.documentElement).append(el);return el;
};

// Install before website scripts: Shadow DOM retargeting must not leak typing into player shortcuts.
for(const type of ['keydown','keypress','keyup'])window.addEventListener(type,event=>{
  if(!event.composed)return;const path=event.composedPath(),shell=document.querySelector('#bili-space-root');
  const editor=path.find(el=>el?.matches?.('input,textarea,select,[contenteditable]:not([contenteditable=false]),[role=textbox]'));if(!editor||!editor.getRootNode()?.host)return;
  event.stopImmediatePropagation();
  if(type==='keydown'&&event.ctrlKey&&event.key===','){event.preventDefault();window.BiliSpace?.openSettings();return;}
  if(type==='keydown'&&event.key==='F5'){event.preventDefault();native('window',{action:'reload'});return;}
  const local=new KeyboardEvent(type,{key:event.key,code:event.code,location:event.location,repeat:event.repeat,ctrlKey:event.ctrlKey,shiftKey:event.shiftKey,altKey:event.altKey,metaKey:event.metaKey,isComposing:event.isComposing,bubbles:true,cancelable:true,composed:false});
  if(!editor.dispatchEvent(local))event.preventDefault();
},true);

// Native editors retain their own key handlers. Only outer player/global hotkeys are gated.
const keyboardAdd=EventTarget.prototype.addEventListener,keyboardRemove=EventTarget.prototype.removeEventListener,keyboardWrappers=new WeakMap();
function typingInPage(event){return event.composedPath().some(el=>el?.matches?.('input:not([type=range]):not([type=checkbox]):not([type=radio]):not([type=button]):not([type=submit]),textarea,select,[contenteditable]:not([contenteditable=false]),[role=textbox],bili-comment-textarea,bili-comment-reply-renderer,[data-bs-volume-slider],[role=dialog],[role=alertdialog]'));}
function shouldWrapKeyboard(target,type){return ['keydown','keypress','keyup'].includes(type)&&(target===window||target===document||target?.matches?.('#bilibili-player,.bpx-player-container,.bilibili-player,.bpx-player-video-wrap'));}
EventTarget.prototype.addEventListener=function(type,listener,options){
  if(!listener||!['function','object'].includes(typeof listener)||!shouldWrapKeyboard(this,type))return keyboardAdd.call(this,type,listener,options);
  let byType=keyboardWrappers.get(this);if(!byType){byType=new Map();keyboardWrappers.set(this,byType);}const key=type+':'+Boolean(typeof options==='boolean'?options:options?.capture);let callbacks=byType.get(key);if(!callbacks){callbacks=new WeakMap();byType.set(key,callbacks);}let wrapped=callbacks.get(listener);
  if(!wrapped){wrapped=function(event){if([' ','Spacebar','Enter'].includes(event.key)&&event.composedPath().some(el=>el?.matches?.('button.video-link,#bili-space-download-cancel,#bili-space-video-download,.bs-pip-controls button,[role=alertdialog]')))return;if(!event.ctrlKey&&!event.altKey&&!event.metaKey&&[' ','Spacebar','ArrowLeft','ArrowRight','ArrowUp','ArrowDown','f','d','m','j','k','l','w'].includes(event.key?.length===1?event.key.toLowerCase():event.key)&&typingInPage(event))return;if(typeof listener==='function')return listener.call(this,event);return listener.handleEvent?.call(listener,event);};callbacks.set(listener,wrapped);}
  return keyboardAdd.call(this,type,wrapped,options);
};
EventTarget.prototype.removeEventListener=function(type,listener,options){const key=type+':'+Boolean(typeof options==='boolean'?options:options?.capture),wrapped=listener&&keyboardWrappers.get(this)?.get(key)?.get(listener);return keyboardRemove.call(this,type,wrapped||listener,options);};
// 个人空间秒开：空间页的资料、粉丝数、投稿列表这些接口，打开时先用上次存下的数据（24 小时内）让页面马上画出来，
// 同时在后台照常请求一遍，把新数据存好给下次用。关注状态这类说错了会误导的不缓存。存在 localStorage，最多 80 条。
if(location.hostname==='space.bilibili.com')try{
const STORE='bs-api-cache',MAX_AGE=24*3600*1000,MAX_ITEMS=80,MAX_BYTES=400*1024;
const CACHEABLE=/^https:\/\/api\.bilibili\.com\/x\/(?:space\/(?:wbi\/)?(?:acc\/info|arc\/search|upstat|navnum|top\/arc|masterpiece|notice|setting\/app|myinfo|album\/index|channel\/video)|relation\/stat|polymer\/web-space\/(?:seasons_series_list|home\/seasons_series))/;
const NEVER=/\/relation(?:\?|$)|acc\/relation|\/relation\/(?:tags|tag)/;
const keyOf=url=>{try{const u=new URL(url,location.href);if(!CACHEABLE.test(u.origin+u.pathname)||NEVER.test(u.pathname))return '';
  for(const k of ['w_rid','wts','web_location','dm_img_list','dm_img_str','dm_cover_img_str','dm_img_inter','x-bili-device-req-json','w_webid'])u.searchParams.delete(k);
  u.searchParams.sort();return u.pathname+'?'+u.searchParams.toString();}catch{return '';}};
let table={};try{table=JSON.parse(localStorage.getItem(STORE)||'{}')||{};}catch{table={};}
const save=()=>{try{const keys=Object.keys(table).sort((a,b)=>table[b].at-table[a].at);for(const k of keys.slice(MAX_ITEMS))delete table[k];localStorage.setItem(STORE,JSON.stringify(table));}catch{try{table={};localStorage.removeItem(STORE);}catch{}}};
const remember=(key,text)=>{if(!key||text.length>MAX_BYTES||!/^\s*\{"code":0[,}]/.test(text))return;table[key]={at:Date.now(),body:text};save();};
const fresh=key=>{const hit=key&&table[key];return hit&&Date.now()-hit.at<MAX_AGE?hit.body:null;};
// 后台照常请求一遍，只为了更新缓存
const refresh=(url,key)=>{realFetch(url,{credentials:'include'}).then(r=>r.ok?r.text():null).then(t=>{if(t)remember(key,t);}).catch(()=>{});};
const stat=window.__bsApiCache={served:0,net:0};
const realFetch=window.fetch;
window.fetch=function(input,init){const url=typeof input==='string'?input:input?.url||'';const method=(init?.method||input?.method||'GET').toUpperCase();
  const key=method==='GET'?keyOf(url):'';if(!key)return realFetch.apply(this,arguments);
  const body=fresh(key);if(body){stat.served++;refresh(url,key);return Promise.resolve(new Response(body,{status:200,headers:{'Content-Type':'application/json; charset=utf-8'}}));}
  stat.net++;return realFetch.apply(this,arguments).then(r=>{if(r.ok)r.clone().text().then(t=>remember(key,t)).catch(()=>{});return r;});};
// B 站空间页大多用 XHR（axios）：命中缓存时直接把这个请求做成「已完成」
const XO=XMLHttpRequest.prototype.open,XS=XMLHttpRequest.prototype.send;
XMLHttpRequest.prototype.open=function(method,url){this.__bsKey=String(method).toUpperCase()==='GET'?keyOf(url):'';this.__bsUrl=url;return XO.apply(this,arguments);};
XMLHttpRequest.prototype.send=function(){const key=this.__bsKey,xhr=this;
  if(key){const body=fresh(key);
    if(body){stat.served++;refresh(new URL(xhr.__bsUrl,location.href).href,key);
      const json=()=>{try{return JSON.parse(body);}catch{return null;}};
      const define=(k,v)=>{try{Object.defineProperty(xhr,k,{configurable:true,get:typeof v==='function'?v:()=>v});}catch{}};
      define('readyState',4);define('status',200);define('statusText','OK');define('responseURL',new URL(xhr.__bsUrl,location.href).href);
      define('responseText',body);define('response',()=>xhr.responseType==='json'?json():body);
      xhr.getAllResponseHeaders=()=>'content-type: application/json; charset=utf-8\r\n';xhr.getResponseHeader=n=>/content-type/i.test(n)?'application/json; charset=utf-8':null;
      setTimeout(()=>{for(const type of ['readystatechange','load','loadend'])xhr.dispatchEvent(new ProgressEvent(type));},0);
      return;}
    stat.net++;xhr.addEventListener('load',()=>{if(xhr.status===200&&(xhr.responseType===''||xhr.responseType==='text'))remember(key,xhr.responseText);else if(xhr.status===200&&xhr.responseType==='json'&&xhr.response)remember(key,JSON.stringify(xhr.response));});}
  return XS.apply(this,arguments);};
}catch(e){}
// 首页预加载：后台备用页预先打开的视频（地址带 #bs-prewarm）先不播放，等真的被点开、显示出来再播
if(location.hash==='#bs-prewarm')(()=>{let held=true;const was=new WeakMap();
  // 后台静音先播一下，出了第一帧就停：播放器把开头缓冲好，点进来时接着播、恢复声音
  const grab=v=>{if(!held||was.has(v))return;was.set(v,v.muted);v.muted=true;const stop=()=>{if(held&&v.currentTime>0){v.pause();v.removeEventListener('timeupdate',stop);}};v.addEventListener('timeupdate',stop);};
  const realPlay=HTMLMediaElement.prototype.play;HTMLMediaElement.prototype.play=function(){if(held)grab(this);return realPlay.apply(this,arguments);};
  const kick=()=>{if(!held)return;for(const v of document.querySelectorAll('video')){grab(v);if(v.paused&&v.currentTime===0)realPlay.call(v).catch(()=>{});}};
  const timer=setInterval(()=>{if(!held){clearInterval(timer);return;}kick();},500);
  // 被点开、真正显示出来时自己放开（不只靠客户端通知：页面可能跳转过一次，通知会落在旧页上）
  document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')window.__bsPrewarmRelease?.();});
  window.__bsPrewarmRelease=()=>{if(!held)return;held=false;HTMLMediaElement.prototype.play=realPlay;try{history.replaceState(history.state,'',location.pathname+location.search);}catch{}
    const restore=()=>{for(const v of document.querySelectorAll('video')){if(was.has(v))v.muted=was.get(v);if(v.paused)realPlay.call(v).catch(()=>{});}};
    // B 站播放器起来时可能又把静音设回去，多恢复几次
    restore();setTimeout(restore,300);setTimeout(restore,1000);setTimeout(restore,2500);};})();
