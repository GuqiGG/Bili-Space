const test=require('node:test');
const assert=require('node:assert/strict');
const {app}=require('./ui-harness.cjs');

const findPicker=doc=>doc.querySelector('.bs-cc-picker select');
const languageItem=(code,label)=>  '<div class="bpx-player-ctrl-subtitle-language-item" data-lan="'+code+'">'+
  '<div class="bpx-player-ctrl-subtitle-language-item-text">'+label+'</div></div>';
const playerMarkup='<div id="bilibili-player"><div class="bpx-player-container"><video></video>'+
  '<div class="bpx-player-control-wrap" style="display:none"><div class="bpx-player-ctrl-subtitle">'+
  '<div class="bpx-player-ctrl-subtitle-box" style="display:none">'+
  '<div class="bpx-player-ctrl-subtitle-close-switch bpx-state-active">关闭</div>'+
  '<div class="bpx-player-ctrl-subtitle-language"><div class="bpx-player-ctrl-subtitle-major-inner">'+
  languageItem('zh-CN','中文')+languageItem('en-US','English')+'</div>'+
  '<div class="bpx-player-ctrl-subtitle-minor-inner">'+languageItem('es','Español')+'</div></div>'+
  '</div></div></div></div></div>';
function mountPlayer(doc){
  if(!doc.body){doc.open();doc.write('<!doctype html><html><head></head><body></body></html>');doc.close();}
  doc.querySelector('#bilibili-player')?.remove();
  doc.body.insertAdjacentHTML('beforeend',playerMarkup);
  const panel=doc.querySelector('.bpx-player-ctrl-subtitle');
  const options=[...panel.querySelectorAll('.bpx-player-ctrl-subtitle-close-switch,[data-lan]')];
  const actions=[];
  for(const option of options)option.onclick=()=>{
    actions.push(option.dataset.lan||'off');
    for(const item of options)item.classList.toggle('bpx-state-active',item===option);
  };
  return {panel,options,actions};
}
function choose(w,picker,value){
  picker.value=value;
  picker.dispatchEvent(new w.Event('change',{bubbles:true}));
}
async function until(check){
  for(let i=0;i<60;i++){
    const result=check();if(result)return result;
    await new Promise(resolve=>setTimeout(resolve,20));
  }
  assert.fail('Timed out waiting for caption picker');
}

test('normal video captions are opt-in and mirror the official main language and off control',async()=>{
  const a=app({url:'https://www.bilibili.com/video/BV0000000000/'});
  try{
    const {w}=a,{document:doc}=w,player=mountPlayer(doc);
    assert.equal(findPicker(doc),null);
    w.BiliSpace.update({accessibleCc:true});
    const picker=findPicker(doc);
    assert.equal(picker.getAttribute('aria-label'),'字幕（CC）');
    assert.deepEqual([...picker.options].map(o=>o.text),['关闭字幕','中文','English']);
    assert.equal(picker.value,'off');
    assert.deepEqual(player.actions,[]);
    choose(w,picker,'track:en-US');
    assert.equal(picker.value,'track:en-US');
    player.options[1].click();
    await until(()=>picker.value==='track:zh-CN');
    choose(w,picker,'off');
    assert.equal(picker.value,'off');
    assert.deepEqual(player.actions,['en-US','zh-CN','off']);
    doc.querySelector('.bpx-player-ctrl-subtitle-language').style.display='none';
    await until(()=>picker.disabled);
    assert.equal(picker.options[0].text,'暂无字幕');
    player.panel.remove();
    const replacement=mountPlayer(doc);
    await until(()=>findPicker(doc)?.value==='off');
    choose(w,findPicker(doc),'track:zh-CN');
    w.BiliSpace.update({accessibleCc:false});
    assert.equal(findPicker(doc),null);
    assert.deepEqual(replacement.actions,['zh-CN']);
    assert.ok(replacement.options[1].matches('.bpx-state-active'));
  }finally{a.close();}
});

test('Featured captions use the current hidden toolbar and follow clean mode and video changes',async()=>{
  const a=app({config:{accessibleCc:true,swipeDataSaver:true}});
  try{
    const {w}=a;w.scrollTo=()=>{};
    w.fetch=async url=>({json:async()=>String(url).includes('/feed/rcmd')?{data:{item:[0,1].map(id=>({goto:'av',bvid:'BV'+String(id).padStart(10,'0'),id,title:'Video '+id}))}}:{}});
    w.location.hash='swipe';
    const current=()=>w.document.querySelector('#bs-swipe .bs-swipe-slot.current iframe');
    const first=await until(current),firstDoc=first.contentDocument,firstPlayer=mountPlayer(firstDoc);
    const picker=await until(()=>findPicker(firstDoc));
    assert.equal(picker.value,'off');
    const arrow=new first.contentWindow.KeyboardEvent('keydown',{key:'ArrowDown',bubbles:true,cancelable:true});
    picker.dispatchEvent(arrow);
    assert.equal(arrow.defaultPrevented,false);
    assert.equal(current(),first);
    choose(first.contentWindow,picker,'track:en-US');
    assert.deepEqual(firstPlayer.actions,['en-US']);
    const clean=w.document.querySelector('[data-swipe=clean]');
    clean.click();assert.equal(picker.parentElement.hidden,true);
    clean.click();assert.equal(picker.parentElement.hidden,false);
    w.document.querySelector('[data-swipe=next]').click();
    const second=await until(()=>current()!==first&&current());
    assert.equal(picker.isConnected,false);
    const secondDoc=second.contentDocument;
    secondDoc.open();secondDoc.write('<!doctype html><div id="bilibili-player"><video></video></div>');secondDoc.close();
    const secondPicker=await until(()=>findPicker(second.contentDocument));
    assert.equal(secondPicker.disabled,true);
    assert.equal(secondPicker.options[0].text,'暂无字幕');
    const secondPlayer=mountPlayer(second.contentDocument);
    const newPicker=await until(()=>findPicker(second.contentDocument)?.value==='off'&&findPicker(second.contentDocument));
    choose(second.contentWindow,newPicker,'track:zh-CN');
    assert.deepEqual(secondPlayer.actions,['zh-CN']);
    assert.deepEqual(firstPlayer.actions,['en-US']);
    w.BiliSpace.update({accessibleCc:false});
    assert.equal(findPicker(second.contentDocument),null);
  }finally{a.close();}
});
