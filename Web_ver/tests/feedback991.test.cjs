// 0.99.1 之后的反馈：评论树、倍速菜单、点 A 出来 D、下载文件名、扩展选项页（issue #42）
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const {app}=require('./ui-harness.cjs');
const js=fs.readFileSync('assets/enhance.js','utf8').replace(/\r\n/g,'\n');
const tabs=fs.readFileSync('src/tabs55.hpp','utf8').replace(/\r\n/g,'\n'),main=fs.readFileSync('src/main.cpp','utf8').replace(/\r\n/g,'\n');

// ---------- 评论树：随机的回复关系下，排出来的顺序都是一棵正确的树 ----------
const treeSource=js.slice(js.indexOf('const TREE_INDENT='),js.indexOf('function layoutCommentTree('));
// 层数来自设置（默认 3）
const {commentTreeLayout,TREE_MAX}=vm.runInNewContext(treeSource+';({commentTreeLayout,TREE_MAX:treeMax()})',{Map,Set,String,Math,Number,PREFS:{commentTreeDepth:3}});
function rng(seed){let a=seed>>>0;return ()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return ((t^t>>>14)>>>0)/4294967296;};}
test('评论树：每条回复出现一次，子回复紧跟在父回复后面、在父回复的下一个同级之前，深度不超过上限',()=>{
  const r=rng(991);
  for(let run=0;run<2000;run++){
    const n=1+Math.floor(r()*14),root=1,items=[];
    for(let i=0;i<n;i++){const id=100+i,pick=r();const parent=pick<.45||!items.length?root:pick<.9?items[Math.floor(r()*items.length)].rpid:999999;items.push({rpid:id,parent});}
    const footer=r()<.5,out=commentTreeLayout(items,footer);
    assert.equal(out.size,n);const orders=[...out.values()].map(x=>x.order).sort((a,b)=>a-b);assert.deepEqual(orders,Array.from({length:n},(_,i)=>i),'顺序不是一个排列');
    const byOrder=[...items].sort((a,b)=>out.get(String(a.rpid)).order-out.get(String(b.rpid)).order);
    const known=new Set(items.map(x=>x.rpid));const parentOf=x=>known.has(x.parent)?x.parent:root;
    for(const x of items){const t=out.get(String(x.rpid));assert(t.depth>=1&&t.depth<=TREE_MAX);
      if(parentOf(x)===root)assert.equal(t.depth,1,'直接回复楼主的应该在第一层');
      else{const p=out.get(String(x.parent));assert(t.order>p.order,'子回复排在父回复前面了');
        // 父回复和子回复之间只能是父回复的其他后代
        for(const y of byOrder.slice(p.order+1,t.order)){let a=y;const seen=new Set();while(parentOf(a)!==root&&a.rpid!==x.parent&&!seen.has(a.rpid)){seen.add(a.rpid);a=items.find(z=>z.rpid===parentOf(a));}assert.equal(a.rpid===x.parent||parentOf(a)===x.parent||a.parent===x.parent,true,'父子之间夹了别的楼');}}
      assert.equal(t.elbowLeft+t.elbowWidth,-4,'拐弯要停在头像左边 4 像素');}
  }
});
test('评论树：开关默认开、两边都有，分页条固定在最后，拐弯挂在头像上',()=>{
  assert.match(js,/commentTree:true/);assert.match(main,/\{"commentTree",true\}/);assert.match(js,/toggle\('commentTree','评论树'/);
  assert.match(js,/#expander-contents\[data-bs-tree\]>#expander-footer\{order:999999\}/);
  assert.match(js,/#user-avatar::before\{content:''/);assert.match(js,/clip-path:inset\(-1px -4000px -4000px -4000px\)/);assert.match(js,/--bs-tree-line/);assert.doesNotMatch(js,/TREE_LINE=.color-mix/,"线要用不透明的固定颜色");
});

// ---------- 倍速：3.0x 和自定义滑条 ----------
test('倍速菜单多出 3.0x 和自定义滑条，点了就是那个速度，B 站自己的选项照常',async t=>{
  const html='<!doctype html><html><body><div class="bpx-player-video-wrap"><video></video></div><div class="bpx-player-ctrl-btn bpx-player-ctrl-playbackrate"><div class="bpx-player-ctrl-playbackrate-result">倍速</div><ul class="bpx-player-ctrl-playbackrate-menu"><li class="bpx-player-ctrl-playbackrate-menu-item" data-value="2">2.0x</li><li class="bpx-player-ctrl-playbackrate-menu-item bpx-state-active" data-value="1">1.0x</li></ul></div></body></html>';
  const a=app({url:'https://www.bilibili.com/video/BV1xx411c7mD/',html});t.after(a.close);
  await new Promise(r=>setTimeout(r,500));
  const d=a.w.document,v=d.querySelector('video');
  assert.deepEqual([...d.querySelectorAll('.bpx-player-ctrl-playbackrate-menu > li')].map(li=>li.classList.contains('bs-rate-custom')?'slider':li.textContent),['slider','3.0x','2.0x','1.0x']);
  d.querySelector('.bs-rate-three').click();assert.equal(v.playbackRate,3);
  const range=d.querySelector('.bs-rate-range');range.value='1.8';range.dispatchEvent(new a.w.Event('input',{bubbles:true}));assert.equal(v.playbackRate,1.8);
  assert.equal(d.querySelector('.bpx-player-ctrl-playbackrate-result').textContent,'1.8x');assert.equal(d.querySelector('.bpx-state-active'),null,'不在列表里的速度不该高亮 B 站的选项');
  range.value='9';range.dispatchEvent(new a.w.Event('input',{bubbles:true}));assert.equal(v.playbackRate,4,'超出范围夹到 4 倍');
});

// ---------- 点 A 出来 D：备用页里的旧视频不能改标签的视频，也不能被揭开 ----------
test('备用页拿去开别的视频时记下里面的旧视频：新视频到之前旧页面的地址不算数、不揭开',()=>{
  assert.match(tabs,/std::wstring staleKey;/);
  assert.match(tabs,/t->staleKey=!hit&&old!=key\?old:std::wstring\{\}/);
  assert.match(tabs,/if\(!t->staleKey\.empty\(\)\)\{if\(key==t->staleKey\)return;t->staleKey\.clear\(\);\}/);
  assert.match(tabs,/if\(blank\|\|stale\)return;/);
});

// ---------- 下载文件名：只用标题 ----------
test('下载的文件名只用标题，不带 BV 号；两处下载用同一个取名函数',()=>{
  const queue=fs.readFileSync('src/download_queue.hpp','utf8');
  assert.match(main,/std::wstring downloadFileName\(const std::string& title/);assert.match(main,/auto name=downloadFileName\(title\)\+L"\.mp4";/);
  assert.match(queue,/auto name=downloadFileName\(source\.value\("title"/);assert.doesNotMatch(queue,/L"_"\+wide\(source\.at\("bvid"\)/);
  assert.match(main,/con\|prn\|aux\|nul\|com\[1-9\]\|lpt\[1-9\]/);
});

// ---------- 扩展选项页（issue #42） ----------
test('扩展的选项页按 ID 找到自己的目录，只放行点过「选项」的扩展页面',()=>{
  const ext=fs.readFileSync('src/extensions.hpp','utf8');
  assert.match(ext,/void remember\(const std::string& id,const std::filesystem::path& root\)\{/);assert.match(ext,/if\(id\)remember\(utf8\(id\),root\);/);
  assert.match(ext,/bool extensionPageAllowed\(const std::wstring& uri\)/);assert.match(main,/\|\|ext::extensionPageAllowed\(uri\);/);
  assert.doesNotMatch(ext,/if\(!o\.empty\(\)&&std::filesystem::exists\(e\.path\(\)\.parent_path\(\)\/wide\(o\)\)\)\{page=o;break;\}/,'不能再拿第一个有选项页的扩展');
});
