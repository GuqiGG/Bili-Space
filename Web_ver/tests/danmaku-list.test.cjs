// 弹幕列表：读全部弹幕（字符串 id）、点一条跳到那一秒、复制、点赞和举报的请求参数。全部用模拟接口，不碰真实账号。
const test=require('node:test'),assert=require('node:assert/strict');const {app}=require('./ui-harness.cjs');
const varint=n=>{const a=[];while(n>127){a.push((n%128)|128);n=Math.floor(n/128);}a.push(n);return a;};const field=(n,v)=>[...varint(n*8),...varint(v)];
const str=(n,t)=>{const b=[...new TextEncoder().encode(t)];return [...varint(n*8+2),...varint(b.length),...b];};
const segment=items=>new Uint8Array(items.flatMap(i=>{const b=[...field(2,i.time),...field(3,1),...field(4,25),...field(5,0xffffff),...str(7,i.text),...(i.id?str(12,i.id):[])];return [10,...varint(b.length),...b];}));
const tick=ms=>new Promise(r=>setTimeout(r,ms));
function player(t,{loggedIn=true,rows=null,config={},extra=''}={}){
  const posts=[],rows1=rows;
  const fetchImpl=async(url,init={})=>{url=String(url);
    if(init.method==='POST'){posts.push({url,body:Object.fromEntries(new URLSearchParams(init.body))});return {ok:true,json:async()=>({code:0})};}
    if(url.includes('/nav'))return {ok:true,json:async()=>({code:-101,data:{wbi_img:{img_url:'https://i0.hdslb.com/bfs/wbi/7cd084941338484aae1ad9425b84077c.png',sub_url:'https://i0.hdslb.com/bfs/wbi/4932caff0ff746eab6f01bf08b70ac45.png'}}})};
    if(url.includes('seg.so')){const index=Number(new URL(url).searchParams.get('segment_index'));const rows=rows1?(index===1?rows1:[]):index===1?[{time:5000,text:'开头好听',id:'1234567890123456789'},{time:90000,text:'前方高能',id:'1234567890123456790'}]:[{time:400000,text:'第二段',id:'1234567890123456791'}];
      return {ok:true,headers:{get:()=>null},arrayBuffer:async()=>segment(rows).buffer};}
    return {ok:true,json:async()=>({code:0,data:{}})};};
  const a=app({url:'https://www.bilibili.com/video/BV1cjHK6GEJE/',fetchImpl,html:'<!doctype html><html><body><div class="bpx-player-container"><div class="bpx-player-video-wrap"><video></video></div><div class="bpx-player-progress-schedule"></div><div class="bpx-player-sending-area"><div class="bpx-player-dm-switch"><input type="checkbox"></div>'+extra+'</div></div></body></html>',config:{onboardingSeen:true,languageChosen:true,...config}});t.after(a.close);
  const w=a.w;w.__INITIAL_STATE__={videoData:{bvid:'BV1cjHK6GEJE',cid:4242,duration:500,pages:[{cid:4242}]}};
  if(loggedIn)w.document.cookie='bili_jct=testcsrf; path=/';
  const v=w.document.querySelector('video');Object.defineProperty(v,'duration',{value:500,configurable:true});let now=0;Object.defineProperty(v,'currentTime',{get:()=>now,set:x=>{now=x;},configurable:true});
  w.navigator.clipboard={writeText:async x=>{a.copied=x;}};
  return {a,w,v,posts,get now(){return now;}};
}
test('a list button sits left of the danmaku switch and the panel lists every segment with string ids',async t=>{
  const p=player(t),d=p.w.document;p.w.BiliSpace.mountPlayerTools?.();
  // mountPlayerTools 不对外时，路由同步也会装上
  for(let i=0;i<20&&!d.querySelector('.bs-dm-list-btn');i++)await tick(50);
  const btn=d.querySelector('.bs-dm-list-btn');assert(btn,'list button');assert.equal(btn.nextElementSibling,d.querySelector('.bpx-player-dm-switch'));
  btn.click();await tick(120);
  const panel=d.getElementById('bs-dm-list');assert(panel);assert.match(panel.querySelector('header small').textContent,/3 条/);
  const texts=[...panel.querySelectorAll('.bs-dm-text')].map(x=>x.textContent);assert.deepEqual(texts,['开头好听','前方高能','第二段']);
  assert.equal(btn.getAttribute('aria-expanded'),'true');
  // 点一条跳到那一秒（往前留 0.3 秒）
  panel.querySelectorAll('.bs-dm-row')[1].dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));assert.ok(Math.abs(p.now-89.7)<1e-6,String(p.now));
  // 搜索
  const search=panel.querySelector('.bs-dm-search');search.value='高能';search.dispatchEvent(new p.w.Event('input'));assert.deepEqual([...panel.querySelectorAll('.bs-dm-text')].map(x=>x.textContent),['前方高能']);
  search.value='';search.dispatchEvent(new p.w.Event('input'));
  // 复制
  panel.querySelector('.bs-dm-row [data-act=copy]').dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));await tick(10);assert.equal(p.a.copied,'开头好听');
});
test('like and report send the documented parameters with the full 19-digit id and the csrf cookie',async t=>{
  const p=player(t),d=p.w.document;for(let i=0;i<20&&!d.querySelector('.bs-dm-list-btn');i++)await tick(50);
  d.querySelector('.bs-dm-list-btn').click();await tick(120);const panel=d.getElementById('bs-dm-list');
  const like=panel.querySelector('.bs-dm-row [data-act=like]');like.dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));await tick(20);
  assert.deepEqual(p.posts[0],{url:'https://api.bilibili.com/x/v2/dm/thumbup/add',body:{oid:'4242',dmid:'1234567890123456789',op:'1',platform:'web_player',csrf:'testcsrf'}});
  assert.equal(panel.querySelector('.bs-dm-row [data-act=like]').getAttribute('aria-pressed'),'true');
  panel.querySelectorAll('.bs-dm-row [data-act=report]')[1].dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));
  const box=panel.querySelector('#bs-dm-report');assert.equal(box.hidden,false);assert.equal(box.querySelector('[data-go=send]').disabled,true);
  box.querySelector('[data-reason="7"]').click();box.querySelector('[data-go=send]').click();await tick(20);
  assert.deepEqual(p.posts[1],{url:'https://api.bilibili.com/x/dm/report/add',body:{cid:'4242',dmid:'1234567890123456790',reason:'7',content:'',csrf:'testcsrf'}});
  assert.equal(box.hidden,true);
});
test('signed out, like and report send nothing; Escape closes the report box first and then the list',async t=>{
  const p=player(t,{loggedIn:false}),d=p.w.document;for(let i=0;i<20&&!d.querySelector('.bs-dm-list-btn');i++)await tick(50);
  d.querySelector('.bs-dm-list-btn').click();await tick(120);const panel=d.getElementById('bs-dm-list');
  panel.querySelector('.bs-dm-row [data-act=like]').dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));panel.querySelector('.bs-dm-row [data-act=report]').dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));await tick(10);
  assert.equal(p.posts.length,0);
  panel.dispatchEvent(new p.w.KeyboardEvent('keydown',{key:'Escape',bubbles:true}));assert.equal(d.getElementById('bs-dm-list'),null);
});

test('merge buttons fold repeated and similar danmaku into one row with a ×count, and the choice is kept',async t=>{
  const rows=[['哈哈哈',1],['哈哈哈',2],['哈哈哈',3],['哈哈哈哈哈',4],['awsl awsl',5],['AWSL',6],['前方高能！！',7],['前方高能',8],['这个视频真好看',9],['这个视频真好看啊',10],['完全不同',11]].map(([text,s],i)=>({time:s*1000,text,id:'10000000000000000'+String(i).padStart(2,'0')}));
  const p=player(t,{rows}),d=p.w.document;for(let i=0;i<20&&!d.querySelector('.bs-dm-list-btn');i++)await tick(50);
  d.querySelector('.bs-dm-list-btn').click();await tick(150);const panel=d.getElementById('bs-dm-list'),texts=()=>[...panel.querySelectorAll('.bs-dm-text')].map(x=>x.textContent);
  assert.equal(texts().length,11);
  panel.querySelector('[data-merge=same]').click();await tick(10);
  assert.deepEqual(texts(),['×3哈哈哈','哈哈哈哈哈','awsl awsl','AWSL','前方高能！！','前方高能','这个视频真好看','这个视频真好看啊','完全不同']);
  assert.equal(p.w.BiliSpace.state.prefs.dmListMerge,'same');
  panel.querySelector('[data-merge=similar]').click();await tick(10);
  assert.deepEqual(texts(),['×4哈哈哈','×2awsl awsl','×2前方高能！！','×2这个视频真好看','完全不同']);
  assert.match(panel.querySelector('header small').textContent,/5 条/);
  // 合并后的一条点下去跳到第一次出现的时间
  panel.querySelectorAll('.bs-dm-row')[1].dispatchEvent(new p.w.MouseEvent('click',{bubbles:true}));assert.ok(Math.abs(p.now-4.7)<1e-6,String(p.now));
  panel.querySelector('[data-merge=off]').click();await tick(10);assert.equal(texts().length,11);
});

test('前方高能: warnings and scared reactions mark the progress bar, a countdown shows 4 s ahead and 跳过这段 jumps past it',async t=>{
  // 100 秒附近有人提前刷「前方高能」，104 秒左右一片「吓死」；开头的「高能预警系统上线」和问「有高能吗」的都不算
  const rows=[[1,'高能预警系统上线'],[2,'前方高能'],[30,'有高能吗？'],[99,'前方高能'],[100,'前方高能'],[100.5,'高能预警'],[104.5,'吓死我了'],[105,'卧槽'],[105.5,'啊啊啊啊啊'],[300,'好看'],[310,'吓死']].map(([s,text],i)=>({time:Math.round(s*1000),text,id:'20000000000000000'+String(i).padStart(2,'0')}));
  const p=player(t,{rows}),d=p.w.document;for(let i=0;i<20&&!d.querySelector('.bs-hi-btn');i++)await tick(50);
  assert.equal(d.querySelector('.bs-hi-btn').getAttribute('aria-pressed'),'false');d.querySelector('.bs-hi-btn').click();
  for(let i=0;i<40&&!d.querySelector('.bs-hi-marks i');i++)await tick(50);
  assert.match(p.w.document.querySelector('#bili-space-root').shadowRoot.querySelector('#toast').textContent,/1 处高能/);
  const marks=[...d.querySelectorAll('.bs-hi-marks i')];assert.equal(marks.length,1,'one 高能 point');
  const at=Number.parseFloat(marks[0].style.left)/100*500;assert.ok(at>=102&&at<=104,String(at));
  assert.equal(d.querySelector('.bs-hi-btn').getAttribute('aria-pressed'),'true');assert.equal(d.querySelector('.bs-hi-btn').nextElementSibling,d.querySelector('.bs-dm-list-btn'));
  p.v.currentTime=90;p.v.dispatchEvent(new p.w.Event('timeupdate'));assert.equal(d.getElementById('bs-hi-tip'),null);
  p.v.currentTime=at-3.5;p.v.dispatchEvent(new p.w.Event('timeupdate'));const tip=d.getElementById('bs-hi-tip');assert(tip,'tip');assert.match(tip.textContent,/前方高能/);assert.equal(tip.querySelector('b').textContent,'4');
  tip.querySelector('.skip').click();assert.equal(p.now,at+5);assert.equal(d.getElementById('bs-hi-tip'),null);
  // 「知道了」只管这一次，拖回前面再播到这里还会提醒
  p.v.currentTime=at-2;p.v.dispatchEvent(new p.w.Event('timeupdate'));assert.equal(d.getElementById('bs-hi-tip'),null,'skipped stays quiet');
  p.v.currentTime=50;p.v.dispatchEvent(new p.w.Event('timeupdate'));p.v.currentTime=at-2;p.v.dispatchEvent(new p.w.Event('timeupdate'));d.querySelector('#bs-hi-tip .ok').click();p.v.dispatchEvent(new p.w.Event('timeupdate'));assert.equal(d.getElementById('bs-hi-tip'),null);
  p.v.currentTime=50;p.v.dispatchEvent(new p.w.Event('timeupdate'));p.v.currentTime=at-1;p.v.dispatchEvent(new p.w.Event('timeupdate'));assert(d.getElementById('bs-hi-tip'));
  // 闪电按钮关掉：标记和提醒都没了
  d.querySelector('.bs-hi-btn').click();await tick(10);assert.equal(p.w.BiliSpace.state.prefs.highEnergy,false);p.v.dispatchEvent(new p.w.Event('timeupdate'));
  p.w.BiliSpace.mountPlayerTools?.();for(let i=0;i<20&&d.querySelector('.bs-hi-marks');i++)await tick(50);assert.equal(d.querySelector('.bs-hi-marks'),null);assert.equal(d.getElementById('bs-hi-tip'),null);
});

test('the danmaku style picked in the A panel is remembered and picked again on the next video, without opening the panel',async t=>{
  const panelHtml='<div class="bpx-player-video-btn-dm"><div class="bpx-player-mode-selection-container"><div class="selection-span active" data-type="fontsize" data-value="25"></div><div class="selection-span" data-type="fontsize" data-value="18"></div><div class="selection-span active" data-type="mode" data-value="1"></div><div class="selection-span" data-type="mode" data-value="5"></div><div class="danmaku-color"><span class="bui-color-picker-input"><input value="#FFFFFF"></span><ul><li class="bui-color-picker-option" data-value="#FE0302"></li></ul></div></div></div>';
  const first=player(t,{extra:panelHtml}),d=first.w.document;for(let i=0;i<20&&!d.querySelector('.bs-dm-list-btn');i++)await tick(50);
  d.querySelector('[data-type=mode][data-value="5"]').click();d.querySelector('[data-type=fontsize][data-value="18"]').click();d.querySelector('.bui-color-picker-option').click();
  assert.deepEqual({...first.w.BiliSpace.state.prefs.dmSendStyle},{mode:'5',fontsize:'18',color:'#FE0302'});
  // 第二个视频：面板是播放器后来才建的，建好以后自动选回去
  const second=player(t,{config:{dmSendStyle:{mode:'5',fontsize:'18',color:'#FE0302'}}}),d2=second.w.document,clicked=[];await tick(100);
  const box=d2.createElement('div');box.innerHTML=panelHtml;
  for(const el of box.querySelectorAll('.selection-span,.bui-color-picker-option'))el.addEventListener('click',()=>clicked.push(el.dataset.type?el.dataset.type+'='+el.dataset.value:'color='+el.dataset.value));
  d2.querySelector('.bpx-player-sending-area').append(box.firstElementChild);
  for(let i=0;i<30&&clicked.length<3;i++)await tick(50);
  assert.deepEqual(clicked.sort(),['color=#FE0302','fontsize=18','mode=5']);
  // 关掉以后不记也不改
  const third=player(t,{extra:panelHtml,config:{dmSendStyleOn:false}}),d3=third.w.document;await tick(200);d3.querySelector('[data-type=mode][data-value="5"]').click();assert.deepEqual({...third.w.BiliSpace.state.prefs.dmSendStyle},{});
});
