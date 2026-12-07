const test=require('node:test'),assert=require('node:assert/strict'),{app}=require('./ui-harness.cjs');
const bvid=i=>'BV'+String(i).padStart(10,'0');
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function until(check){
  for(let tries=0;tries<40;tries++){
    const result=check();if(result)return result;
    await delay(20);
  }
  assert.fail('Timed out waiting for Swipe');
}
async function openFeed(a){
  const {w}=a;w.scrollTo=()=>{};
  w.fetch=async url=>({json:async()=>{
    const request=new URL(url);
    if(!request.pathname.endsWith('/feed/rcmd'))return {};
    const start=(Number(request.searchParams.get('brush'))-1)*3;
    return {data:{item:[start,start+1,start+2].map(i=>({goto:'av',bvid:bvid(i),id:i,title:'Video '+i}))}};
  }});
  w.location.hash='swipe';
  return until(()=>w.document.querySelector('#bs-swipe .bs-swipe-slot.current')?.closest('#bs-swipe'));
}
const currentFrame=layer=>layer.querySelector('.bs-swipe-slot.current iframe');
const currentId=layer=>currentFrame(layer)?.src.split('/').at(-2);
function mountPlayer(frame){
  const doc=frame.contentDocument,win=frame.contentWindow;
  doc.open();doc.write('<!doctype html><div id="bilibili-player"><video></video><div class="bpx-player-ctrl-quality"></div></div>');doc.close();
  const video=doc.querySelector('video'),menu=doc.querySelector('.bpx-player-ctrl-quality'),choices=[];
  Object.defineProperty(video,'duration',{value:120});video.currentTime=20;video.playbackRate=1.25;
  let quality=80;
  win.player={getQuality:()=>({newQ:quality})};
  for(const [value,label] of [[80,'1080P'],[32,'480P'],[16,'360P']]){
    const item=doc.createElement('button');item.className='bpx-player-ctrl-quality-menu-item';item.dataset.value=String(value);item.textContent=label;
    item.onclick=()=>{choices.push(value);quality=value;};menu.append(item);
  }
  return {doc,win,video,choices};
}
function key(win,target,key,{type='keydown',...options}={}){
  const event=new win.KeyboardEvent(type,{key,bubbles:true,cancelable:true,...options});target.dispatchEvent(event);return event;
}
test('Swipe opt-ins expose native quality options and keep only the current stream in data saver',async()=>{
  const a=app();try{
    const layer=await openFeed(a),quality=layer.querySelector('.bs-swipe-quality');
    assert.equal(quality.hidden,true);assert.ok(layer.querySelectorAll('iframe').length>1);
    const first=currentFrame(layer),player=mountPlayer(first);
    a.w.BiliSpace.update({swipeQualityControls:true,swipeDataSaver:true});
    await until(()=>quality.value==='32');
    assert.equal(quality.hidden,false);assert.equal(layer.querySelectorAll('iframe').length,1);
    assert.deepEqual([...quality.options].map(option=>option.text),['1080P','480P','360P']);
    assert.deepEqual(player.choices,[32]);
    assert.equal(key(a.w,quality,'ArrowDown').defaultPrevented,false);
    quality.value='80';quality.dispatchEvent(new a.w.Event('change',{bubbles:true}));
    assert.deepEqual(player.choices,[32,80]);
    layer.querySelector('[data-swipe=next]').click();
    await until(()=>currentId(layer)===bvid(1));
    assert.equal(layer.querySelectorAll('iframe').length,1);assert.equal(first.isConnected,false);
    const next=mountPlayer(currentFrame(layer));
    await until(()=>quality.value==='32');assert.deepEqual(next.choices,[32]);
    a.w.BiliSpace.update({swipeDataSaver:false,swipeQualityControls:false});
    assert.equal(quality.hidden,true);assert.ok(layer.querySelectorAll('iframe').length>1);
  }finally{a.close();}
});
test('Swipe arrows work in either document, await the next feed page and restore held playback rate',async()=>{
  const a=app({config:{swipeDataSaver:true,fixedPlaybackSpeed:true,holdSpeed:300}});
  try{
    const layer=await openFeed(a),first=mountPlayer(currentFrame(layer));
    await until(()=>first.video.playbackRate===2);
    key(a.w,layer,'ArrowRight',{type:'keyup'});assert.equal(first.video.currentTime,20);
    key(first.win,first.doc.body,'ArrowLeft');assert.equal(first.video.currentTime,15);
    key(first.win,first.doc.body,'ArrowRight');key(first.win,first.doc.body,'ArrowRight',{type:'keyup'});assert.equal(first.video.currentTime,20);
    key(first.win,first.doc.body,'ArrowRight');key(first.win,first.doc.body,'ArrowRight',{repeat:true});assert.equal(first.video.playbackRate,3);
    key(first.win,first.doc.body,'ArrowRight',{type:'keyup'});assert.equal(first.video.playbackRate,2);
    a.w.BiliSpace.update({fixedPlaybackSpeed:false});assert.equal(first.video.playbackRate,1.25);
    const input=layer.querySelector('.bs-swipe-dm input');assert.equal(key(a.w,input,'ArrowDown').defaultPrevented,false);
    const arrow=key(first.win,first.doc.body,'ArrowDown');assert.equal(arrow.defaultPrevented,true);
    await until(()=>currentId(layer)===bvid(1));
    key(a.w,layer,'ArrowDown',{repeat:true});assert.equal(currentId(layer),bvid(1));
    key(a.w,layer,'ArrowDown');await until(()=>currentId(layer)===bvid(2));
    key(a.w,layer,'ArrowDown');await until(()=>currentId(layer)===bvid(3));
    layer.querySelector('[data-swipe=prev]').click();await until(()=>currentId(layer)===bvid(2));
  }finally{a.close();}
});
test('Windows header routes arrows to Featured and leaves chrome controls and modals in charge',async()=>{
  const runtime={platform:'windows',chromeHost:true};
  const config={swipeDataSaver:true,onboardingSeen:true,languageChosen:true,holdSpeed:300};
  const chrome=app({url:'https://www.bilibili.com/__bili_space_chrome__',runtime,config});
  const content=app({runtime,config});
  // Use window timers so jsdom's close also cancels frames scheduled by layout observers.
  for(const {w} of [chrome,content]){
    w.requestAnimationFrame=callback=>w.setTimeout(()=>callback(w.performance.now()),16);
    w.cancelAnimationFrame=id=>w.clearTimeout(id);
  }
  try{
    const {w}=chrome,layer=await openFeed(content);
    const root=w.document.querySelector('#bili-space-root').shadowRoot;
    const route=()=>{
      const messages=chrome.messages.splice(0).filter(m=>m.type==='swipe-key');
      for(const {key,action,repeat} of messages)content.w.BiliSpace.swipeChromeKey(key,action,repeat);
      return messages.map(m=>m.action);
    };
    const header=root.querySelector('#chrome'),input=root.querySelector('.search input');
    const arrow=(target,name,options)=>key(w,target,name,{composed:true,...options});
    assert.equal(arrow(header,'ArrowDown').defaultPrevented,false);
    w.BiliSpace.chromeActive({url:'https://www.bilibili.com/#swipe'});
    arrow(input,'ArrowDown');assert.deepEqual(route(),[]);
    assert.equal(arrow(input,'ArrowLeft').defaultPrevented,false);
    assert.equal(arrow(header,'ArrowDown').defaultPrevented,false); // Search suggestions are still open.
    arrow(input,'Escape');
    assert.equal(arrow(header,'ArrowDown',{shiftKey:true}).defaultPrevented,false);
    assert.equal(arrow(header,'ArrowDown',{isComposing:true}).defaultPrevented,false);
    const modal=w.document.createElement('div');modal.id='plugin-dialog';root.append(modal);
    assert.equal(arrow(header,'ArrowDown').defaultPrevented,false);modal.remove();
    assert.deepEqual(route(),[]);
    assert.equal(arrow(header,'ArrowDown').defaultPrevented,true);assert.deepEqual(route(),['down']);
    await until(()=>currentId(layer)===bvid(1));
    const {video}=mountPlayer(currentFrame(layer));
    arrow(header,'ArrowRight');arrow(header,'ArrowRight',{type:'keyup'});assert.deepEqual(route(),['down','up']);
    assert.equal(video.currentTime,25);
    arrow(header,'ArrowRight');arrow(header,'ArrowRight',{repeat:true});route();assert.equal(video.playbackRate,3);
    w.dispatchEvent(new w.Event('blur'));assert.deepEqual(route(),['cancel']);assert.equal(video.playbackRate,1.25);
    w.BiliSpace.chromeActive({url:'https://www.bilibili.com/video/'+bvid(1)});
    arrow(header,'ArrowDown');assert.deepEqual(route(),[]);
    content.w.BiliSpace.tabHidden();content.w.BiliSpace.swipeChromeKey('ArrowDown','down',false);
    assert.equal(currentId(layer),bvid(1));
    await delay(50);
  }finally{chrome.close();content.close();}
});
test('Featured iframe binds on load and preserves editors, comment focus and modified keys',async()=>{
  const a=app();try{
    const layer=await openFeed(a),frame=currentFrame(layer),{doc,win,video}=mountPlayer(frame);
    const next=[...layer.querySelectorAll('iframe')].find(node=>node!==frame);
    assert.equal(next.tabIndex,-1);
    frame.dispatchEvent(new a.w.Event('load'));
    assert.equal(key(win,doc.body,'ArrowLeft').defaultPrevented,true);assert.equal(video.currentTime,15);
    const comments=doc.createElement('div');comments.id='commentapp';doc.body.append(comments);
    const host=doc.createElement('div');comments.append(host);
    const editor=doc.createElement('div');editor.contentEditable='true';editor.setAttribute('contenteditable','true');host.attachShadow({mode:'open'}).append(editor);
    for(const options of [{shiftKey:true},{ctrlKey:true},{isComposing:true},{keyCode:229}])
      assert.equal(key(win,doc.body,'ArrowDown',options).defaultPrevented,false);
    assert.equal(key(win,editor,'ArrowDown',{composed:true}).defaultPrevented,false);
    layer.querySelector('[data-swipe=reply]').click();
    comments.tabIndex=0;comments.focus();assert.equal(a.w.document.activeElement,frame);
    assert.equal(key(win,comments,'ArrowDown').defaultPrevented,false);
    assert.equal(key(win,comments,'Escape').defaultPrevented,true);assert.equal(a.w.document.activeElement,layer);
    frame.focus();assert.equal(a.w.document.activeElement,frame);
    key(win,doc.body,'ArrowDown');await until(()=>currentId(layer)===bvid(1));
    assert.equal(a.w.document.activeElement,layer);assert.equal(currentFrame(layer).tabIndex,0);
    await delay(50);
  }finally{a.close();}
});
test('Swipe retains only current and next pages, and drops preloads when hidden or under memory pressure',async()=>{
  const a=app();try{
    const layer=await openFeed(a),first=currentFrame(layer);
    const player=mountPlayer(first);player.video.currentTime=43;
    assert.equal(layer.querySelectorAll('iframe').length,2);
    const next=[...layer.querySelectorAll('iframe')].find(frame=>frame!==first);
    a.w.BiliSpace.setMemoryPressure(true);
    assert.equal(currentFrame(layer),first);assert.equal(next.isConnected,false);
    assert.equal(layer.querySelectorAll('iframe').length,1);
    a.w.BiliSpace.tabHidden();a.w.BiliSpace.setMemoryPressure(false);
    assert.equal(layer.querySelectorAll('iframe').length,1);
    a.w.BiliSpace.tabShown();assert.equal(layer.querySelectorAll('iframe').length,2);
    key(a.w,layer,'ArrowDown');await until(()=>currentId(layer)===bvid(1));
    assert.equal(first.isConnected,false);
    assert.deepEqual([...layer.querySelectorAll('iframe')].map(frame=>frame.src.split('/').at(-2)),[bvid(1),bvid(2)]);
    a.w.BiliSpace.setMemoryPressure(true);
    key(a.w,layer,'ArrowUp');await until(()=>currentId(layer)===bvid(0));
    assert.equal(layer.querySelectorAll('iframe').length,1);
    const restored=mountPlayer(currentFrame(layer));restored.video.play=()=>Promise.resolve();
    Object.defineProperty(restored.video,'readyState',{value:2});
    await until(()=>restored.video.currentTime===43);
  }finally{a.close();}
});
test('animated Swipe transitions hold at most two video pages in either direction',async()=>{
  const a=app();try{
    const layer=await openFeed(a);
    a.w.matchMedia=()=>({matches:false,addEventListener(){}});
    const observed=[];
    const observer=new a.w.MutationObserver(()=>observed.push(layer.querySelectorAll('iframe').length));
    observer.observe(layer.querySelector('.bs-swipe-track'),{childList:true});
    key(a.w,layer,'ArrowDown');
    await until(()=>currentId(layer)===bvid(1));
    await until(()=>[...layer.querySelectorAll('iframe')].some(frame=>frame.src.includes(bvid(2))));
    key(a.w,layer,'ArrowUp');
    await until(()=>currentId(layer)===bvid(0));
    assert.ok(observed.length>0);
    assert.ok(observed.every(count=>count<=2),observed.join(', '));
    observer.disconnect();
  }finally{a.close();}
});
test('hiding the application releases the next featured page until restore',async()=>{
  const a=app();try{
    const layer=await openFeed(a),first=currentFrame(layer);
    const {video}=mountPlayer(first);let paused=false,plays=0;
    Object.defineProperty(video,'paused',{get:()=>paused});
    video.pause=()=>{paused=true;};video.play=()=>{plays++;paused=false;return Promise.resolve();};
    a.w.BiliSpace.pauseForTray();
    assert.equal(paused,true);assert.equal(layer.querySelectorAll('iframe').length,1);
    a.w.BiliSpace.restoreFromTray();
    assert.equal(plays,1);assert.equal(currentFrame(layer),first);assert.equal(layer.querySelectorAll('iframe').length,2);
  }finally{a.close();}
});
test('Swipe starts without preloading when the host injects memory pressure',async()=>{
  const a=app({runtime:{platform:'windows',memoryPressure:true}});try{
    const layer=await openFeed(a);
    assert.equal(layer.querySelectorAll('iframe').length,1);
    a.w.BiliSpace.setMemoryPressure(false);
    assert.equal(layer.querySelectorAll('iframe').length,2);
  }finally{a.close();}
});
test('TV arrows reach Swipe after the route changes and do not depend on translated button labels',async()=>{
  const a=app({runtime:{platform:'android',device:'tv'},config:{swipeDataSaver:true}});
  try{
    const layer=await openFeed(a);assert.equal(a.w.__bsTV,true);
    layer.querySelector('[data-swipe=next]').setAttribute('aria-label','Next');
    key(a.w,layer,'ArrowDown');await until(()=>currentId(layer)===bvid(1));
    key(a.w,layer,'ArrowUp');await until(()=>currentId(layer)===bvid(0));
  }finally{a.close();}
});
