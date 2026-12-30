// 性质测试：把修过的逻辑类 bug 和隐含规则写成「任意输入下都成立」的性质，随机打或在有界范围内穷举。
// 每条注明对应的版本或规则。种子固定，失败时会给出缩小后的反例；换种子：PROP_SEED=123 node --test tests/properties.test.cjs
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const {G,check,checkAsync,exhaustive,extract}=require('./prop.cjs');
const {app}=require('./ui-harness.cjs');

// ---------- 推荐过滤（0.99.0 新增，0.99.1 修过粉丝数卡住后面的卡片） ----------
const bridge=fs.readFileSync('assets/bridge.js','utf8').replace(/\r\n/g,'\n');
const filterBody=bridge.slice(bridge.indexOf('const feedFilter='),bridge.indexOf('// 首页推荐的记录与回放'));
function feedFilter(prefs={},reply=()=>({})){
  const dom=new JSDOM('<!doctype html>',{url:'https://www.bilibili.com/',runScripts:'outside-only'}),w=dom.window;
  w.fetch=async url=>({json:async()=>reply(String(url))});
  const f=w.eval('(()=>{'+filterBody+'return feedFilter;})()');f.setPrefs(prefs);return {f,close:()=>w.close()};
}
const {f:parse,close:closeParse}=feedFilter();
test.after(closeParse);
// B 站的写法：一万以下原样，一亿以下「x.x万」，再往上「x.x亿」
const shown=n=>n<1e4?String(n):n<1e8?(Math.floor(n/1e3)/10).toFixed(1).replace(/\.0$/,'')+'万':(Math.floor(n/1e7)/10).toFixed(1).replace(/\.0$/,'')+'亿';

test('播放量文字：有界范围内穷举，解析结果和原数在显示精度内一致，而且保持大小顺序',()=>{
  exhaustive('一万以下原样',Array.from({length:10000},(_,i)=>i),n=>parse.number(String(n))===n);
  exhaustive('带千位逗号',Array.from({length:2000},(_,i)=>i*997),n=>parse.number(n.toLocaleString('en-US'))===n);
  exhaustive('x.x万',Array.from({length:99991},(_,i)=>i+10),k=>parse.number((k/10).toFixed(1)+'万')===k*1000);
  exhaustive('x.x亿 和 萬',Array.from({length:9999},(_,i)=>i+1),k=>parse.number((k/10).toFixed(1)+'亿')===k*1e7&&parse.number((k/10).toFixed(1)+'萬')===k*1000);
  check('显示后的大小顺序不变',G.tuple(G.int(0,5e9),G.int(0,5e9)),([a,b])=>{const x=parse.number(shown(a)),y=parse.number(shown(b));return a<=b?x<=y:x>=y;},{runs:3000});
  check('解析误差不超过显示精度',G.int(0,5e9),n=>Math.abs(parse.number(shown(n))-n)<(n<1e4?1:n<1e8?1000:1e7));
  check('认不出的文字返回 null，不当成 0',G.string('-—…暂无 \t',0,6),s=>parse.number(s)===null);
});
test('时长文字：0 到 10 小时穷举，「时:分:秒」和「分:秒」都精确',()=>{
  const two=n=>String(n).padStart(2,'0');
  exhaustive('分:秒',Array.from({length:6000},(_,i)=>i),t=>parse.seconds(Math.floor(t/60)+':'+two(t%60))===t);
  exhaustive('时:分:秒',Array.from({length:36000},(_,i)=>i),t=>parse.seconds(Math.floor(t/3600)+':'+two(Math.floor(t/60)%60)+':'+two(t%60))===t);
  check('不是时长格式的返回 null',G.string('0123456789:. a',0,8),s=>/^\d+(:\d+)+$/.test(s.trim())||parse.seconds(s)===null,{runs:3000});
});

const card=G.record({view:G.int(0,2e6),duration:G.int(0,3600),followed:G.bool(),fans:G.elements([null,0,500,5000,50000,'fail']),title:G.elements(['日常','抽奖','转发抽奖','vlog'])});
const items=G.array(card,0,12);
const toItems=list=>list.map((c,i)=>({goto:'av',bvid:'BV'+String(i+1).padStart(10,'0'),title:c.title,duration:c.duration,owner:{mid:i+1,name:'up'+(i+1)},stat:{view:c.view},is_followed:c.followed?1:0}));
const fansReply=list=>url=>{const mid=Number(url.split('vmid=')[1]);const f=list[mid-1]?.fans;return f==null||f==='fail'?{code:-412}:{data:{follower:f}};};
const prefs=G.record({feedMinPlay:G.elements([0,1000,10000,100000]),feedMinDuration:G.elements([0,30,60,300]),feedMinFans:G.elements([0,1000,10000]),feedBlockWords:G.elements([[],['抽奖']])});
const kept=async(list,p)=>{const {f,close}=feedFilter(p,fansReply(list));try{return (await f.keep(toItems(list))).map(x=>x.bvid);}finally{close();}};

test('推荐过滤：规则越严，留下的只会越少；关注的人不受播放量和粉丝数限制；查不到粉丝数从不藏视频',async()=>{
  await checkAsync('提高门槛不会多出视频',G.tuple(items,prefs,prefs),async([list,a,b])=>{
    const hi={feedMinPlay:Math.max(a.feedMinPlay,b.feedMinPlay),feedMinDuration:Math.max(a.feedMinDuration,b.feedMinDuration),feedMinFans:Math.max(a.feedMinFans,b.feedMinFans),feedBlockWords:[...new Set([...a.feedBlockWords,...b.feedBlockWords])]};
    const loose=new Set(await kept(list,a)),strict=await kept(list,hi);return strict.every(id=>loose.has(id));},{runs:60});
  await checkAsync('关注的人只会因为时长和标题词被过滤',G.tuple(items,prefs),async([list,p])=>{
    const ids=new Set(await kept(list,p));
    return toItems(list).every((it,i)=>!list[i].followed||ids.has(it.bvid)===(it.duration>=p.feedMinDuration&&!p.feedBlockWords.some(w=>it.title.includes(w))));},{runs:60});
  await checkAsync('粉丝数查不到时放行',G.tuple(items,G.elements([1000,10000])),async([list,minFans])=>{
    const ids=new Set(await kept(list,{feedMinFans:minFans}));
    return toItems(list).every((it,i)=>!(list[i].fans==null||list[i].fans==='fail')||ids.has(it.bvid));},{runs:60});
  await checkAsync('没开任何规则时原样返回',items,async list=>(await kept(list,{})).length===list.length,{runs:30});
});

// ---------- 跳过恰饭（0.99.0 修过跳过没效果：一个视频有多条记录，不能混着用） ----------
const sponsor=extract('assets/enhance.js',['sponsorSegments']);
test('跳过恰饭：只用一条记录，分 P 对得上，优先级最高、同优先级取最新',()=>{
  const row=G.record({cid:G.elements([undefined,0,'',11,22]),priority:G.int(0,3),id:G.int(1,50),n:G.int(0,3)});
  check('选中的记录满足条件',G.tuple(G.array(row,0,6),G.elements(['','11','22'])),([rows,cid])=>{
    const data={videos:{BVaaaaaaaaaa:rows.map((r,i)=>({cid:r.cid,priority:r.priority,id:r.id*10+i,s:Array.from({length:r.n},(_,k)=>[k*100+i,k*100+i+30,'b'+i])}))}};
    const got=sponsor.sponsorSegments(data,{bv:'BVaaaaaaaaaa',cid});
    const ok=data.videos.BVaaaaaaaaaa.filter(x=>!x.cid||!cid||String(x.cid)===cid);
    if(!ok.length)return got.length===0;
    const best=[...ok].sort((a,b)=>b.priority-a.priority||b.id-a.id)[0];
    return got.length===best.s.length&&got.every((g,k)=>g.start===best.s[k][0]&&g.end===best.s[k][1]);},{runs:2000});
  check('数据缺字段或类型不对时不抛错',G.elements([null,{},{videos:null},{videos:{BVaaaaaaaaaa:'x'}},{videos:{BVaaaaaaaaaa:[null,{s:'x'},{s:[[1]]}]}}]),d=>Array.isArray(sponsor.sponsorSegments(d,{bv:'BVaaaaaaaaaa',cid:''})));
});

// ---------- 字幕下载（0.99.0 新增） ----------
const subs=extract('assets/enhance.js',['subtitleText','subtitleFileName']);
const srtTime=s=>{const m=/^(\d{2,}):(\d{2}):(\d{2}),(\d{3})$/.exec(s);return m?((+m[1]*60+ +m[2])*60+ +m[3])*1000+ +m[4]:NaN;};
test('字幕 SRT：前 10 分钟逐毫秒穷举，时间戳格式正确且能还原',()=>{
  exhaustive('时间戳还原',{*[Symbol.iterator](){for(let ms=0;ms<600000;ms+=1)yield ms;}},ms=>{
    const out=subs.subtitleText([{from:ms/1000,to:ms/1000,content:'a'}],'srt').split('\r\n')[1].split(' --> ');return srtTime(out[0])===ms;});
  check('任意时间都能还原（到 1000 小时）',G.float(0,3.6e6),t=>srtTime(subs.subtitleText([{from:t,to:t,content:'x'}],'srt').split('\r\n')[1].split(' --> ')[0])===Math.round(t*1000),{runs:3000});
  const line=G.record({from:G.float(-5,5000),to:G.float(-5,5000),content:G.string('ab 字\n\r',0,6)});
  check('有内容的行一行一块，编号从 1 连续',G.array(line,0,8),lines=>{
    const srt=subs.subtitleText(lines,'srt'),blocks=srt?srt.split('\r\n\r\n').filter(Boolean):[];const n=lines.filter(l=>l.content.trim()).length;
    return blocks.length===n&&blocks.every((b,i)=>b.split('\r\n')[0]===String(i+1)&&/^\d{2,}:\d{2}:\d{2},\d{3} --> \d{2,}:\d{2}:\d{2},\d{3}$/.test(b.split('\r\n')[1]));});
  check('TXT 不带时间戳、不留空行',G.array(line,0,8),lines=>{const txt=subs.subtitleText(lines,'txt');return !/-->/.test(txt)&&!txt.split('\r\n').slice(0,-1).some(l=>!l.trim());});
});
test('字幕文件名：任何标题都得到 Windows 能保存的文件名',()=>{
  const reserved=/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)/i;
  const title=G.frequency([[5,G.string('ab字 .<>:"/\\|?*\u0001',0,10)],[1,G.elements(['CON','nul','Com1','aux.','LPT9 ','  ','...'])],[1,G.map(G.int(100,140),n=>'字'.repeat(n-1)+'😀😀')]]);
  check('文件名合法',G.tuple(title,G.elements([{lan:'ai-zh'},{lan:'en/../x'},{}]),G.elements(['srt','txt'])),([t,track,format])=>{
    const name=subs.subtitleFileName(t,track,format);
    if(/[<>:"/\\|?*\u0000-\u001f]/.test(name))throw new Error('有非法字符：'+name);
    if(reserved.test(name))throw new Error('是 Windows 保留名：'+name);
    if(/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/.test(name))throw new Error('截断出半个字符');
    return name.endsWith('.'+format)&&name.length>format.length+2;},{runs:3000});
});

// ---------- 剪贴板里的视频链接（只认 B 站视频） ----------
const clip=extract('assets/enhance.js',['clipboardVideoTarget']);
const bv=G.map(G.string('0123456789abcdefABCDEFxyz',10,10),s=>'BV'+s);
test('剪贴板识别：结果要么为空，要么是干净的 B 站视频地址；同一个视频怎么写都识别成同一个',()=>{
  const OUT=/^(https:\/\/www\.bilibili\.com\/video\/BV[A-Za-z0-9]{10}(\?p=\d+(\.\d+)?(&t=\d+(\.\d+)?)?|\?t=\d+(\.\d+)?)?|https:\/\/b23\.tv\/[A-Za-z0-9/._~%-]*)$/;
  const noise=G.string('ab:/.?#@ 中\n',0,6);
  const hosts=G.elements(['https://www.bilibili.com','http://www.bilibili.com','https://m.bilibili.com','bilibili.com','https://evilbilibili.com','https://bilibili.com.evil','https://user@www.bilibili.com','https://www.bilibili.com:8443','b23.tv']);
  check('输出格式',G.tuple(noise,hosts,bv,G.elements(['','/','?p=2','?t=12.5&spm=x','#reply','?p=x']),noise),parts=>{const out=clip.clipboardVideoTarget(parts[0]+' '+parts[1]+'/video/'+parts[2]+parts[3]+' '+parts[4]);return out===null||OUT.test(out);},{runs:5000});
  check('冒充的域名不认',G.tuple(bv,G.elements(['evilbilibili.com','bilibili.com.evil','user@www.bilibili.com','www.bilibili.com:8443','xbilibili.com'])),([id,host])=>clip.clipboardVideoTarget('https://'+host+'/video/'+id)===null);
  check('同一个视频的不同写法结果相同',G.tuple(bv,G.elements(['https://www.bilibili.com','https://m.bilibili.com','http://bilibili.com','www.bilibili.com']),G.elements(['','/','?spm_id_from=1','#reply1'])),([id,host,tail])=>clip.clipboardVideoTarget(host+'/video/'+id+tail)==='https://www.bilibili.com/video/'+id);
  check('识别结果再识别一次不变',G.tuple(noise,bv,G.elements(['','?p=3','?t=9'])),([n,id,q])=>{const a=clip.clipboardVideoTarget(n+' https://www.bilibili.com/video/'+id+q);return a===null||clip.clipboardVideoTarget(a)===a;});
});

// ---------- 视频页识别（加载动画用）：同一个视频、同一 P 得到同一个键 ----------
const loading=extract('assets/enhance.js',['videoLoadingKey'],{location:{href:'https://www.bilibili.com/'}});
test('视频键：只看路径和分 P，语言前缀、尾斜杠、其他参数和片段都不影响；不是 B 站的地址没有键',()=>{
  check('同一视频同一个键',G.tuple(bv,G.elements(['','/zh-Hans','/en']),G.elements(['','/']),G.elements(['','?spm=1','?t=30','?vd_source=x']),G.elements(['','#reply'])),([id,lang,slash,q,h])=>loading.videoLoadingKey('https://www.bilibili.com'+lang+'/video/'+id+slash+q+h)==='/video/'+id+'?p=1');
  check('分 P 不同键不同',G.tuple(bv,G.int(1,50),G.int(1,50)),([id,a,b])=>(loading.videoLoadingKey('https://www.bilibili.com/video/'+id+'/?p='+a)===loading.videoLoadingKey('https://www.bilibili.com/video/'+id+'/?p='+b))===(a===b));
  check('别的网站没有键',G.tuple(bv,G.elements(['evilbilibili.com','bilibili.com.evil.net','example.com','bilibili.co'])),([id,host])=>loading.videoLoadingKey('https://'+host+'/video/'+id)==='');
});

// ---------- 启动导航记录（0.99.1）：页面交给原生的东西必须干净 ----------
const layout=extract('assets/enhance.js',['homeLayoutHref','homeLayoutLabel','homeLayoutColor'],{location:{href:'https://www.bilibili.com/'}});
test('启动导航记录：链接只会是两个站的简单路径，文字不超过 12 个字，颜色是规整的 rgba',()=>{
  const path=G.string('abz09/_.-?#@%:\\',0,14);
  check('链接',G.tuple(G.elements(['https://www.bilibili.com','https://t.bilibili.com','http://www.bilibili.com','https://evil.com','https://www.bilibili.com:444','https://u:p@t.bilibili.com','//www.bilibili.com','']),path),([h,p])=>{
    const out=layout.homeLayoutHref(h+'/'+p);
    return out===''||out==='https://www.bilibili.com/#swipe'||(/^https:\/\/(www|t)\.bilibili\.com\/[A-Za-z0-9/_.-]*$/.test(out)&&!out.slice(8).includes('//')&&!out.includes('..')&&out.length<=200);},{runs:5000});
  check('文字',G.string('ab 字😀\t\n',0,20),s=>{const out=layout.homeLayoutLabel(s);return out===''||([...out].length<=12&&!/\s{2}|^\s|\s$/.test(out));},{runs:3000});
  check('颜色',G.tuple(G.int(-20,300),G.int(-20,300),G.int(-20,300),G.float(-1,2),G.float(0,1.5)),([r,g,b,a,o])=>{
    const out=layout.homeLayoutColor('rgba('+r+', '+g+', '+b+', '+a+')',o);if(out===''||out===null)return true;
    const m=/^rgba\((\d+),(\d+),(\d+),([\d.]+)\)$/.exec(out);return !!m&&[1,2,3].every(i=>+m[i]>=0&&+m[i]<=255)&&+m[4]>0&&+m[4]<=1;},{runs:5000});
});

// ---------- 换一换（0.1.77、0.1.81、0.99.0 都修过：前几个不变、刷新两次、把旧的换回来） ----------
const roll=extract('assets/enhance.js',['rollStale']);
test('换一换：头部全换了就不再补点，完全没换一定补点',()=>{
  const ids=G.array(G.map(G.int(1,30),n=>'BV'+String(n).padStart(10,'0')),0,8);
  check('全新的一批不补点',G.tuple(ids,G.int(1,8)),([from,n])=>roll.rollStale(from,Array.from({length:n},(_,i)=>'BVnew'+i))===false);
  check('一模一样一定补点',ids,from=>!from.length||roll.rollStale(from,from)===true);
  check('和旧的重合越多越该补点',G.tuple(ids,ids,G.map(G.int(1,30),n=>'BV'+String(n).padStart(10,'0'))),([from,now,extra])=>!roll.rollStale(from,now)||from.includes(extra)===false||now.includes(extra)||roll.rollStale(from,[...now,extra]));
});

// ---------- 搜索框上下键（0.1.39 修过：第一次按上选成倒数第二项） ----------
const search=extract('assets/enhance.js',['stepSearch']);
test('搜索框上下键：第一次按上选最后一项，下选第一项，任意按法都不会越界，上下抵消',()=>{
  check('不越界',G.tuple(G.int(1,12),G.array(G.elements(['ArrowUp','ArrowDown']),0,30),G.int(-1,20)),([n,keys,start])=>{let a=start;for(const k of keys){a=search.stepSearch(a,n,k);if(!(a>=0&&a<n))return false;}return true;},{runs:3000});
  check('第一次',G.int(1,20),n=>search.stepSearch(-1,n,'ArrowUp')===n-1&&search.stepSearch(-1,n,'ArrowDown')===0);
  check('上下抵消',G.tuple(G.int(1,20),G.int(0,19)),([n,a])=>a>=n||search.stepSearch(search.stepSearch(a,n,'ArrowDown'),n,'ArrowUp')===a);
});

// ---------- 音量（0.1.36 修过：200% 增益回跳） ----------
test('音量：设多少读回来就是多少，0 到 200 之外的值夹到边界，0 就是静音',t=>{
  const a=app({html:'<!doctype html><html><body><div class="bpx-player-video-wrap"><video></video></div></body></html>'});t.after(a.close);
  const v=a.w.document.querySelector('video');
  check('读回一致',G.frequency([[6,G.float(0,200)],[1,G.elements([-50,-0.4,0,0.4,199.6,200,250,NaN,'80','x',null])]]),p=>{
    a.w.BiliSpace.setPlayerVolume(p,true);const want=Math.max(0,Math.min(200,Math.round(Number(p)||0)));
    const boost=a.messages.filter(m=>m.type==='config'&&m.value&&'volumeBoost' in m.value).at(-1).value.volumeBoost;
    const got=Math.round((v.muted?0:v.volume)*Math.max(1,Math.min(2,boost/100))*100);
    return got===want&&v.volume>=0&&v.volume<=1&&v.muted===(want===0);},{runs:600});
});

test('原生代码的性质测试在 Windows CI 里编译运行',()=>{
  const script=fs.readFileSync('scripts/test_accounts50_native.ps1','utf8');
  assert.match(script,/zig\.exe c\+\+ tests\/native_property_probe\.cpp [^\n]*-o verification\/native-property-probe\.exe/);
  assert.match(script,/& verification\/native-property-probe\.exe\r?\nif \(\$LASTEXITCODE\) \{ throw /);
});

// ---------- 首页滚动提速：整理卡片时不再读位置（那会逼浏览器同步重新排版），交给 IntersectionObserver ----------
test('整理首页卡片时不读锚点和封面的位置；它们靠近视口后由观察器回调唤醒加载、提前加载封面',async t=>{
  const cards=Array.from({length:6},(_,i)=>`<article class="feed-card"><div class="bili-feed-card"><div class="bili-video-card"><a href="/video/BV12345678${String(i).padStart(2,'0')}/"><img loading="lazy" src="x${i}.jpg"></a></div></div></article>`).join('');
  const observers=[];let rects=0;
  const a=app({config:{hideAds:true},html:`<!doctype html><html><body><main class="bili-feed4-layout"><div class="feed2"><div class="feed-list">${cards}</div><div class="load-more-anchor"></div></div></main></body></html>`,before:w=>{
    w.IntersectionObserver=class{constructor(cb,opts){this.cb=cb;this.opts=opts;this.targets=new Set();observers.push(this);}observe(el){this.targets.add(el);}unobserve(el){this.targets.delete(el);}disconnect(){this.targets.clear();}};
    const real=w.Element.prototype.getBoundingClientRect;w.Element.prototype.getBoundingClientRect=function(){if(this.matches('.load-more-anchor,img'))rects++;return real.call(this);};
  }});t.after(a.close);
  await new Promise(r=>setTimeout(r,400));
  const d=a.w.document,anchor=d.querySelector('.load-more-anchor'),imgs=[...d.querySelectorAll('img')];
  assert.equal(rects,0,'整理时读了锚点或封面的位置');
  const io=q=>observers.find(o=>[...o.targets].some(el=>el.matches(q)));
  assert(io('.load-more-anchor'),'锚点没交给观察器');assert(io('img'),'封面没交给观察器');
  // 封面进入下方 1.5 屏：改成立即加载，之后不再观察
  const cover=io('img');cover.cb(imgs.slice(0,2).map(target=>({target,isIntersecting:true,boundingClientRect:{top:2000,height:100}})));
  assert.deepEqual(imgs.map(i=>i.getAttribute('loading')),['eager','eager','lazy','lazy','lazy','lazy']);assert.equal(imgs[0].fetchPriority,'low');assert(!cover.targets.has(imgs[0]));
  // 锚点变近：触发一次 B 站自己的滚动检查（不用等下一次扫描）
  let wakes=0;a.w.addEventListener('scroll',()=>wakes++);
  io('.load-more-anchor').cb([{target:anchor,isIntersecting:true,boundingClientRect:{top:900,height:10}}]);
  await new Promise(r=>setTimeout(r,600));
  assert(wakes>=1,'锚点变近后没有唤醒加载');assert.equal(rects,0);
});
test('首页卡片上的悬停预览不算正在看的视频',t=>{
  const a=app({html:'<!doctype html><html><body><div class="bili-video-card"><div class="bpx-player-video-wrap"><video></video></div></div></body></html>'});t.after(a.close);
  a.w.BiliSpace.setPlayerVolume(150,true);
  assert.equal(a.messages.filter(m=>m.type==='config'&&m.value&&'volumeBoost' in m.value).length,0,'音量设到了悬停预览上');
});
