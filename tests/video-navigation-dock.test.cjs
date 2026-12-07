const test=require('node:test');
const assert=require('node:assert/strict');
const {app}=require('./ui-harness.cjs');

const video='https://www.bilibili.com/video/BV1cjHK6GEJE/';
const related='https://www.bilibili.com/video/BV1ss411m7rT/';
const tick=(ms=0)=>new Promise(resolve=>setTimeout(resolve,ms));

for(const [name,destination] of [['multipart',video+'?p=2'],['recommendation',related]]){
  test(name+' switches through the page handler and waits for a media load',async()=>{
    const a=app({url:video,config:{videoLoadingMode:'video'},html:`<body><div class="bpx-player-container"><video></video></div><a href="${destination}">切换</a></body>`});
    try{
      const {document,history,BiliSpace}=a.w,link=document.querySelector('body > a');
      BiliSpace.finishVideoLoading();
      await tick(10);
      link.onclick=e=>{e.preventDefault();history.pushState({},'',destination);};
      link.click();
      assert.equal(a.w.location.href,destination);
      assert.equal(document.querySelector('#bs-video-loading'),null);
      const player=document.querySelector('video');
      player.dispatchEvent(new a.w.Event('loadstart'));
      assert.ok(document.querySelector('#bs-video-loading'));
      Object.defineProperty(player,'readyState',{value:2});
      player.dispatchEvent(new a.w.Event('loadeddata'));
      for(let i=0;i<15&&document.querySelector('#bs-video-loading');i++)await tick(20);
      assert.equal(document.querySelector('#bs-video-loading'),null);
    }finally{a.close();}
  });
}

test('hosted page reports fullscreen changes even when the entire player is replaced',async()=>{
  const a=app({url:video,runtime:{chromeHost:true,platform:'windows'},config:{onboardingSeen:true},html:'<body><div class="bpx-player-container" data-screen="normal"></div></body>'});
  try{
    const {document}=a.w,player=document.querySelector('.bpx-player-container');
    const states=()=>a.messages.filter(m=>m.type==='web-fullscreen').map(m=>m.on);
    player.dataset.screen='web';
    await tick();
    assert.deepEqual(states(),[true]);
    const normal=player.cloneNode();
    normal.dataset.screen='normal';
    player.replaceWith(normal);
    await tick();
    assert.deepEqual(states(),[true,false]);
    const wrapper=document.createElement('section');
    const expanded=normal.cloneNode();
    expanded.dataset.screen='webscreen';
    wrapper.append(expanded);
    normal.replaceWith(wrapper);
    await tick();
    assert.deepEqual(states(),[true,false,true]);
    expanded.dataset.screen='full';
    await tick();
    assert.deepEqual(states(),[true,false,true]);
    wrapper.remove();
    await tick();
    assert.deepEqual(states(),[true,false,true,false]);
  }finally{a.close();}
});

test('Windows keeps the dock fullscreen signal across DOM and CSS mode handoff',async()=>{
  const a=app({url:video,runtime:{chromeHost:false,platform:'windows'},html:'<body><div class="bpx-player-container" data-screen="normal"></div></body>'});
  try{
    const {document}=a.w,player=document.querySelector('.bpx-player-container');
    const states=()=>a.messages.filter(m=>m.type==='web-fullscreen').map(m=>m.on);
    let fullscreenElement=player;
    Object.defineProperty(document,'fullscreenElement',{get:()=>fullscreenElement});
    document.dispatchEvent(new a.w.Event('fullscreenchange'));
    await tick();
    assert.deepEqual(states(),[true]);
    player.dataset.screen='web';
    fullscreenElement=null;
    document.dispatchEvent(new a.w.Event('fullscreenchange'));
    await tick();
    assert.deepEqual(states(),[true]);
    player.dataset.screen='normal';
    await tick();
    assert.deepEqual(states(),[true,false]);
  }finally{a.close();}
});
