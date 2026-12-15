// 弹幕列表：读全部弹幕（字符串 id）、点一条跳到那一秒、复制、点赞和举报的请求参数。全部用模拟接口，不碰真实账号。
const test=require('node:test'),assert=require('node:assert/strict');const {app}=require('./ui-harness.cjs');
const varint=n=>{const a=[];while(n>127){a.push((n%128)|128);n=Math.floor(n/128);}a.push(n);return a;};const field=(n,v)=>[...varint(n*8),...varint(v)];
const str=(n,t)=>{const b=[...new TextEncoder().encode(t)];return [...varint(n*8+2),...varint(b.length),...b];};
const segment=items=>new Uint8Array(items.flatMap(i=>{const b=[...field(2,i.time),...field(3,1),...field(4,25),...field(5,0xffffff),...str(7,i.text),...(i.id?str(12,i.id):[])];return [10,...varint(b.length),...b];}));
const tick=ms=>new Promise(r=>setTimeout(r,ms));
function player(t,{loggedIn=true}={}){
  const posts=[];
  const fetchImpl=async(url,init={})=>{url=String(url);
    if(init.method==='POST'){posts.push({url,body:Object.fromEntries(new URLSearchParams(init.body))});return {ok:true,json:async()=>({code:0})};}
    if(url.includes('/nav'))return {ok:true,json:async()=>({code:-101,data:{wbi_img:{img_url:'https://i0.hdslb.com/bfs/wbi/7cd084941338484aae1ad9425b84077c.png',sub_url:'https://i0.hdslb.com/bfs/wbi/4932caff0ff746eab6f01bf08b70ac45.png'}}})};
    if(url.includes('seg.so')){const index=Number(new URL(url).searchParams.get('segment_index'));const rows=index===1?[{time:5000,text:'开头好听',id:'1234567890123456789'},{time:90000,text:'前方高能',id:'1234567890123456790'}]:[{time:400000,text:'第二段',id:'1234567890123456791'}];
      return {ok:true,headers:{get:()=>null},arrayBuffer:async()=>segment(rows).buffer};}
    return {ok:true,json:async()=>({code:0,data:{}})};};
  const a=app({url:'https://www.bilibili.com/video/BV1cjHK6GEJE/',fetchImpl,html:'<!doctype html><html><body><div class="bpx-player-container"><div class="bpx-player-video-wrap"><video></video></div><div class="bpx-player-sending-area"><div class="bpx-player-dm-switch"><input type="checkbox"></div></div></div></body></html>',config:{onboardingSeen:true,languageChosen:true}});t.after(a.close);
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
