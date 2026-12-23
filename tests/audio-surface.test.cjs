const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs');const {app}=require('./ui-harness.cjs');
test('volume boost accepts 200 percent and reuses the media graph',()=>{const a=app();try{let count=0,gain; a.w.AudioContext=class{constructor(){this.state='running';this.destination={};}createMediaElementSource(){count++;return{connect(){}};}createGain(){gain={gain:{value:1},connect(){}};return gain;}resume(){return Promise.resolve();}};a.w.BiliSpace.update({volumeBoost:200});assert.equal(gain.gain.value,2);a.w.BiliSpace.update({volumeBoost:150});assert.equal(gain.gain.value,1.5);assert.equal(count,1);a.w.BiliSpace.update({volumeBoost:100});assert.equal(gain.gain.value,1);}finally{a.close();}});
test('an unresumed AudioContext does not hijack original audio',()=>{const a=app();try{let attached=false;a.w.AudioContext=class{constructor(){this.state='suspended';}resume(){return Promise.resolve();}createMediaElementSource(){attached=true;}};a.w.BiliSpace.update({volumeBoost:200});assert.equal(attached,false);assert.equal(a.w.document.querySelector('video').dataset.bsAudio,'pending-gesture');}finally{a.close();}});
test('early dark surface and mini-player override exist',()=>{const a=app();try{assert.equal(a.w.document.documentElement.style.getPropertyValue('background-color'),'rgb(22, 22, 24)');const s=fs.readFileSync('assets/enhance.js','utf8');assert.match(s,/width:min\(360px,calc\(100vw - 32px\)\)/);assert.match(fs.readFileSync('src/main.cpp','utf8'),/put_DefaultBackgroundColor/);}finally{a.close();}});
// 仿真的音频节点：记下谁接到谁，同一个 video 第二次接管会像浏览器一样抛错
function audioWorld(w){
  const taken=new Set(),param=()=>({value:1,setTargetAtTime(v){this.value=v;},cancelScheduledValues(){}});
  class Node{constructor(ctx,kind){this.context=ctx;this.kind=kind;this.to=[];this.gain=param();this.delayTime=param();for(const k of ['threshold','knee','ratio','attack','release'])this[k]=param();}
    connect(n){this.to.push(n);return n;}disconnect(){this.to=[];}getFloatTimeDomainData(){}}
  class Audio{constructor(){this.state='running';this.currentTime=0;this.destination=new Node(this,'speakers');Audio.made.push(this);}resume(){return Promise.resolve();}
    createGain(){return new Node(this,'gain');}createDelay(){return new Node(this,'delay');}createAnalyser(){return new Node(this,'analyser');}createDynamicsCompressor(){return new Node(this,'compressor');}
    createMediaElementSource(v){Audio.calls++;if(taken.has(v))throw new Error('already connected previously');taken.add(v);return new Node(this,'source');}}
  Audio.made=[];Audio.calls=0;w.AudioContext=Audio;return {Audio,taken,Node};
}
const reaches=(from,to,seen=new Set())=>from===to||!seen.has(from)&&(seen.add(from),from.to.some(n=>reaches(n,to,seen)));
const boostApp=()=>{let world;const a=app({url:'https://www.bilibili.com/video/BV1xx411c7mD/',html:'<body><div class="bpx-player-video-wrap"><video></video></div></body>',config:{soundBalance:false,volumeBoost:100},before(w){world=audioWorld(w);}});
  const v=a.w.document.querySelector('video');Object.defineProperty(v,'currentSrc',{value:'blob:x'});return {a,v,...world};};

test('B 站播放器先接管声音（音量均衡）时，音量放大插在它前面，两边都还在工作',()=>{
  const {a,v,Audio}=boostApp();try{
    const site=new a.w.AudioContext(),source=site.createMediaElementSource(v),gain=site.createGain();source.connect(gain);gain.connect(site.destination);
    assert.equal(source.context,site);const made=Audio.made.length;
    a.w.BiliSpace.update({volumeBoost:200});
    assert.equal(v.dataset.bsAudio,'gain-200');assert.equal(Audio.made.length,made,'用 B 站的那个声音环境，不另开');assert.equal(Audio.calls,1);
    const tap=[];const walk=n=>{for(const x of n.to)if(!tap.includes(x)){tap.push(x);walk(x);}};walk(source);
    assert(tap.some(n=>n.kind==='gain'&&n.gain.value===2),'放大那一级在线路上');assert(tap.includes(gain),'B 站自己的那级还在后面');assert(tap.includes(site.destination));
    source.disconnect();assert(!reaches(source,site.destination),'B 站断开时真的断开');
  }finally{a.close();}
});

test('别的程序占着声音、插不进去时：只试一次、只记一条日志，不再每次扫描都重试',()=>{
  const {a,v,Audio,taken}=boostApp();try{
    taken.add(v);const logs=[],post=a.w.chrome?.webview?.postMessage;a.w.chrome={webview:{postMessage:m=>{if(m?.type==='diagnostic')logs.push(m.message);post?.(m);}}};
    a.w.BiliSpace.update({volumeBoost:200});for(let i=0;i<30;i++)a.w.document.dispatchEvent(new a.w.Event('pointerdown'));
    assert.equal(Audio.calls,1);assert.equal(v.dataset.bsAudio,'blocked');assert.equal(logs.filter(x=>/音量增益不可用/.test(x)).length,1);
  }finally{a.close();}
});

test('声音推迟不了的视频不用 AI 补帧（画面会比声音晚 0.35 秒），改用光流',()=>{
  const js=require('node:fs').readFileSync('assets/enhance.js','utf8').replace(/\r\n/g,'\n'),body=js.slice(js.indexOf('  aiOn(plan){\n'),js.indexOf('  aiW(plan){'));
  assert.match(body,/if\(audioBlocked\.has\(this\.video\)&&!this\.aiOff\)\{this\.aiOff=true;if\(this\.aiActive\)this\.aiDrop\(\);audioDelays\.set\(this\.video,0\);/);
  assert(body.indexOf('audioBlocked.has')<body.indexOf('return false;'),'排在其他判断前面');
});

test('我们先接管声音时，B 站再来接管不能报错（否则它换视频时会崩，页面跳回原来的视频）',()=>{
  const {a,v,Audio}=boostApp();try{
    a.w.BiliSpace.update({volumeBoost:200});assert.equal(v.dataset.bsAudio,'gain-200');assert.equal(Audio.calls,1);
    // B 站播放器的写法：新开一个声音环境，接管，建自己的一级，换视频时断开
    const site=new a.w.AudioContext();let source;assert.doesNotThrow(()=>{source=site.createMediaElementSource(v);});
    assert.equal(source.context,site,'是它自己那个环境里的节点，接线不会报错');assert.equal(source.mediaElement,v);
    const gain=site.createGain();source.connect(gain);gain.connect(site.destination);source.disconnect();
    assert.equal(Audio.calls,1,'没有真的去接管第二次');assert.equal(v.dataset.bsAudio,'gain-200');
    a.w.BiliSpace.update({volumeBoost:150});assert.equal(v.dataset.bsAudio,'gain-150','我们的处理还在工作');
  }finally{a.close();}
});
