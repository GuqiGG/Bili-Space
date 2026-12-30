/* Bili-Space — explicit ad markers, native chrome, local AI super resolution. */
const ICON_TV='<svg xmlns="http://www.w3.org/2000/svg" class="bs-tv" viewBox="0 0 32 32" aria-hidden="true"><path d="m10 3 6 5 6-5" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"/><rect x="3" y="8" width="26" height="21" rx="6" fill="currentColor"/><path d="M10 16v5m12-5v5" stroke="white" stroke-width="3" stroke-linecap="round"/></svg>';
const ICON_DOWNLOAD='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v10"/><path d="m8 10 4 4 4-4"/><path d="M5 19h14"/></svg>';
const DEFAULT_CATEGORIES=[0,1,2,3,4,13,14,16];
const APP_META=typeof APP_INFO!=='undefined'?APP_INFO:{name:'Bili-Space',version:'0.1.37',author:'未署名'};
const DEFAULTS = {fiEngine:'rife',commentTreeDepth:3,speedKeys:true,fiDefault120:false,dmListMerge:'off',highEnergy:false,dmSendStyleOn:true,dmSendStyle:{},onboarding10Seen:false,sponsorCommunityLookup:false,sponsorSelfPromo:false,swipeBorderless:true,swipeQualityControls:false,swipeDataSaver:false,avatarFollowList:true,devMode:false,dockTipSeen:false,marketGuideSeen:false,lastWebSeen:false,updateChannel:'',theme:'dark',accent:'#fb7299',progressColor:'#fb7299',progressHeight:4,progressRadius:6,progressAlways:false,progressThumb:true,showChannels:true,hideAds:true,slimPages:true,btr:true,font:true,zoom:100,volumeBoost:100,holdSpeed:200,fixedPlaybackSpeed:false,accessibleCc:false,hdrVideo:true,homePreload:false,homeBanner:true,feedHideLive:false,feedHideBangumi:false,feedHideCourse:false,feedHideManga:false,feedOnlyFollow:false,feedHideWatched:false,watchedBadge:true,feedMinPlay:0,feedMinDuration:0,feedMinFans:0,feedBlockUps:[],feedBlockWords:[],wallpaper:0,wallpaperDim:45,memorySaver:false,taskGroup:false,commentTree:true,soundBalance:true,downloadConnections:32,srMode:'off',srScale:2,srFps:60,closeAction:'tray',bossHotkey:false,videoLoadingMode:'page',clipboardAutoOpen:true,experimentalFrost:false,experimentalControlsV1:false,fiMode:'off',srModel:'auto',fiFps:120,fiFlowScale:50,trafficLights:false,logoAutoHide:true,blacklistButtons:true,cornerAutoHide:false,feedColumns:0,feedFixedColumns:0,feedMargin:'auto',experimentalBounce:true,wheelInertia:false,settingsZoom:100,experimentalFullscreenMotion:false,onboardingSeen:false,whatsNewSeen:'',shareSeen:'',newsSeen:[],language:'',languageChosen:false,officialVideoStyle:false,videoDock:true,showClock:false,videoLinkButton:true,videoLinkCompact:false,nativePip:false,pipDanmaku:true,pipDanmakuMinWidth:520,upNotify:true,dynamicCards:true,videoCommentsTabs:false,saveCommentImages:false,commentBlock:true,commentBlockUsers:[],commentBlockWords:[],headerHome:true,headerSwipe:true,headerDynamic:true,headerHistory:true,headerBrand:true,headerSearch:true,headerFavorites:true,headerWatchlater:true,clickGui:false,searchWidth:0,watchlaterOpen:'list',headerMessages:true,headerUpload:true,headerAccount:true,headerBack:true,autoZoom:true,autoZoomTarget:1920,downloader:true,downloaderPath:'',proxy:false,proxyAll:false,proxyNode:'',categoryPreset:0,pluginsDisabled:[],categorySelection:DEFAULT_CATEGORIES.slice()};
const PREFS = { ...DEFAULTS, ...INITIAL };
/* With visual hosting the header runs once, in a persistent header view above the pages (CHROME_VIEW); pages then
   keep their header space but hide their own copy (content mode). */
const CHROME_HOST=typeof RUNTIME!=='undefined'&&!!RUNTIME.chromeHost,CHROME_VIEW=CHROME_HOST&&location.pathname==='/__bili_space_chrome__',CONTENT_VIEW=CHROME_HOST&&!CHROME_VIEW,PAGE_VIEW=!CHROME_VIEW;
let chromeLocation=null;
const NATIVE_PLATFORM=typeof RUNTIME!=='undefined'?RUNTIME.platform||'windows':'windows';
const WINDOWS_NATIVE_PIP=NATIVE_PLATFORM==='windows'&&!(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7);
if(NATIVE_PLATFORM!=='windows'){PREFS.srMode='off';PREFS.fiMode='off';PREFS.downloader=false;}else if(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7){PREFS.srMode='off';PREFS.fiMode='off';}
/* PiP-only renderer. Protocol fields are independently parsed; no third-party parser code. */
function parsePipDanmaku(buffer){
 const bytes=new Uint8Array(buffer);if(bytes.length>8*1024*1024)throw Error('弹幕数据过大');const decoder=new TextDecoder();
 function fields(start,end,visit){let p=start;const varint=()=>{let n=0,m=1;for(let i=0;i<10;i++){if(p>=end)throw Error('弹幕数据不完整');const b=bytes[p++];if(i<7)n+=(b&127)*m;if(!(b&128))return n;m*=128;}throw Error('弹幕编码错误');};
  while(p<end){const tag=varint(),field=Math.floor(tag/8),wire=tag&7;if(!field)throw Error('弹幕字段错误');if(wire===0)visit(field,varint(),false);else if(wire===2){const n=varint(),a=p;p+=n;if(p>end)throw Error('弹幕数据越界');visit(field,[a,p],true);}else if(wire===1||wire===5){p+=wire===1?8:4;if(p>end)throw Error('弹幕数据越界');}else throw Error('弹幕格式不支持');}}
 const result=[];fields(0,bytes.length,(field,value,nested)=>{if(field!==1||!nested)return;if(result.length>=12000)throw Error('弹幕条目过多');const item={time:0,mode:1,size:25,color:0xffffff,text:''};fields(value[0],value[1],(f,v,isText)=>{if(isText){if(f===7)item.text=decoder.decode(bytes.subarray(v[0],v[1])).slice(0,300);else if(f===12)item.id=decoder.decode(bytes.subarray(v[0],v[1])).slice(0,24);else if(f===6)item.hash=decoder.decode(bytes.subarray(v[0],v[1])).slice(0,16);}else if(f===8)item.ctime=v;else if(f===2)item.time=v/1000;else if(f===3)item.mode=v;else if(f===4)item.size=v;else if(f===5)item.color=v&0xffffff;});if(item.text&&Number.isFinite(item.time)&&item.time>=0&&[1,2,3,4,5,6].includes(item.mode))result.push(item);});return result.sort((a,b)=>a.time-b.time);
}
class PipDanmaku {
 constructor(){this.cache=new Map();this.pending=new Map();this.active=[];this.lanes=[];this.merge=new Map();this.last=-1;this.generation=0;this.status='关闭';}
 clear(){for(const item of this.active){item.animation?.cancel();item.node.remove();}this.active=[];this.lanes=[];this.merge.clear();this.last=-1;}
 stop(){clearInterval(this.timer);this.timer=null;this.abort?.abort();this.generation++;this.clear();if(this.stage)this.stage.hidden=true;this.status='关闭';}
 requestSignal(){return AbortSignal.any&&AbortSignal.timeout?AbortSignal.any([this.abort.signal,AbortSignal.timeout(15000)]):this.abort.signal;}
 async json(url,allowAnonymous=false){const r=await fetch(url,{credentials:'include',signal:this.requestSignal()});if(!r.ok)throw Error('弹幕接口不可用');const data=await r.json();if(data.code!==0&&!(allowAnonymous&&data.data?.wbi_img))throw Error('弹幕接口不可用');return data.data;}
 async identify(){const bvid=location.pathname.match(/BV[a-z0-9]{10}/i)?.[0],page=Math.max(1,Number(new URLSearchParams(location.search).get('p'))||1);let view=window.__INITIAL_STATE__?.videoData;
  if(!view||view.bvid&&view.bvid!==bvid)view=null;if(!view&&bvid)view=await this.json('https://api.bilibili.com/x/web-interface/view?bvid='+encodeURIComponent(bvid));
  const cid=Number(view?.pages?.[page-1]?.cid||view?.cid||window.cid);if(!Number.isSafeInteger(cid)||cid<=0)throw Error('暂无弹幕信息');return cid;
 }
 async segment(index){const key=this.cid+':'+index;if(this.cache.has(key))return this.cache.get(key);if(this.pending.has(key))return this.pending.get(key);const generation=this.generation;
  const request=(async()=>{const params={type:1,oid:this.cid,segment_index:index},query=downloadWbiQuery(params,this.keys);const r=await fetch('https://api.bilibili.com/x/v2/dm/wbi/web/seg.so?'+query,{credentials:'include',signal:this.requestSignal()});if(!r.ok)throw Error('弹幕加载失败');if(Number(r.headers?.get('Content-Length'))>8*1024*1024)throw Error('弹幕数据过大');const items=parsePipDanmaku(await r.arrayBuffer());if(generation!==this.generation)return [];this.cache.set(key,items);while(this.cache.size>3)this.cache.delete(this.cache.keys().next().value);this.status='已加载';return items;})();this.pending.set(key,request);try{return await request;}finally{if(generation===this.generation)this.pending.delete(key);}
 }
 start(video,width,height){const key=currentVideoLink();if(this.video===video&&this.key===key&&this.timer){this.resize(width,height);return;}
  this.stop();this.video=video;this.key=key;this.cid=0;this.keys=null;this.cache.clear();this.pending.clear();this.abort=new AbortController();const generation=this.generation;this.status='加载中';
  if(!this.stage){this.stage=document.createElement('div');this.stage.id='bs-pip-danmaku';this.stage.setAttribute('aria-hidden','true');document.body.append(this.stage);}this.stage.hidden=false;this.resize(width,height);
  this.timer=setInterval(()=>this.tick(),120);
  (async()=>{const cid=await this.identify(),nav=await this.json('https://api.bilibili.com/x/web-interface/nav',true);if(generation!==this.generation)return;this.cid=cid;this.keys=nav.wbi_img;await this.segment(Math.floor(video.currentTime/360)+1);this.last=Math.max(0,video.currentTime-.2);})().catch(e=>{if(generation===this.generation&&e.name!=='AbortError'){this.status='暂不可用';diagnostic('画中画弹幕：'+e.message);}});
 }
 resize(width,height){const ratio=this.video.videoWidth&&this.video.videoHeight?this.video.videoWidth/this.video.videoHeight:16/9,w=Math.min(width,height*ratio),h=w/ratio;if(this.width===w&&this.height===h)return;this.width=w;this.height=h;this.font=Math.max(13,Math.min(24,w/34));this.stage.style.cssText=`left:${(width-w)/2}px;top:${(height-h)/2}px;width:${w}px;height:${h}px;--bs-pip-dm-font:${this.font}px`;this.stage.dataset.font=String(this.font.toFixed(1));this.clear();}
 emit(item,time){const prefs=window.BiliCommunity44?.state?.settings,custom=prefs?.danmakuEnabled,helpers=window.BiliCommunity44?.helpers;if(custom&&prefs.density===0)return;if(custom&&helpers&&(helpers.blocked(item.text,prefs.keywords)||(prefs.filterNoise&&helpers.noise(item.text))||!helpers.areaAllowed(item.mode,prefs)))return;const mergeKey=custom&&prefs.mergeRepeats&&helpers?(Number(item.mode)||1)+':'+String(item.text??'').normalize('NFKC').trim().toLocaleLowerCase():'';if(mergeKey){const live=this.merge.get(mergeKey);if(live&&time-live.started<=prefs.mergeWindow&&live.node.isConnected){live.count++;live.node.textContent=live.text+' ×'+Math.min(9999,live.count);return;}}const rowHeight=this.font*1.6,count=Math.max(1,Math.min(10,Math.floor(this.height*.65/rowHeight*(custom?prefs.density/100:1))));let lane=-1;for(let i=0;i<count;i++)if(!this.lanes[i]||this.lanes[i]<=time){lane=i;break;}if(lane<0)return;
  const node=document.createElement('span');node.className='bs-pip-comment';node.textContent=item.text;if(custom)node.style.opacity=String(prefs.opacity/100);node.style.color='#'+item.color.toString(16).padStart(6,'0');node.style.fontSize=Math.max(10,Math.min(32,this.font*(item.size||25)/25))+'px';node.style.top=(item.mode===4?Math.max(0,this.height-50-lane*rowHeight):8+lane*rowHeight)+'px';this.stage.append(node);const fixed=[4,5].includes(item.mode)||matchMedia('(prefers-reduced-motion: reduce)').matches,duration=(fixed?4000:6500)/(custom?prefs.speed:1);this.lanes[lane]=time+duration/1000;
  const textWidth=node.getBoundingClientRect().width||item.text.length*this.font;const frames=fixed?[{transform:`translateX(${Math.max(0,(this.width-textWidth)/2)}px)`},{transform:`translateX(${Math.max(0,(this.width-textWidth)/2)}px)`}]:item.mode===6?[{transform:`translateX(${-textWidth}px)`},{transform:`translateX(${this.width}px)`}]:[{transform:`translateX(${this.width}px)`},{transform:`translateX(${-textWidth}px)`}];
  if(!node.animate){node.remove();return;}const animation=node.animate(frames,{duration,easing:'linear',fill:'forwards'});animation.playbackRate=this.video.playbackRate||1;const record={node,animation,end:time+duration/1000,mergeKey};this.active.push(record);if(mergeKey)this.merge.set(mergeKey,{node,text:String(item.text??''),count:1,started:time});animation.onfinish=()=>{node.remove();this.active=this.active.filter(r=>r!==record);if(mergeKey&&this.merge.get(mergeKey)?.node===node)this.merge.delete(mergeKey);};
 }
 tick(){if(!pipActive||!PREFS.pipDanmaku||currentVideoLink()!==this.key||playbackVideo()!==this.video){syncPipPresentation();return;}const time=this.video.currentTime;if(!Number.isFinite(time))return;
  if(this.last>=0&&(time<this.last-.2||time-this.last>2))this.clear();
  for(const record of [...this.active]){if(record.end<time){record.animation.cancel();record.node.remove();this.active=this.active.filter(r=>r!==record);}else{record.animation.playbackRate=this.video.playbackRate||1;this.video.paused?record.animation.pause():record.animation.play();}}
  if(this.video.paused){this.last=time;return;}if(!this.cid||!this.keys)return;const index=Math.floor(time/360)+1,key=this.cid+':'+index,items=this.cache.get(key);
  if(!items){if(!this.pending.has(key)&&Date.now()>(this.retryAt||0)){this.retryAt=Date.now()+10000;this.segment(index).catch(()=>{this.status='暂不可用';});}return;}
  const from=this.last<0?time-.2:this.last;for(const item of items)if(item.time>from&&item.time<=time)this.emit(item,time);this.last=time;
 }
}
const pipDanmaku=new PipDanmaku();
function syncPipPresentation(){const video=playbackVideo(),eligible=pipActive&&PREFS.pipDanmaku&&innerWidth>=PREFS.pipDanmakuMinWidth&&innerHeight>=140;if(!eligible||!video){if(pipDanmaku.timer)pipDanmaku.stop();}else pipDanmaku.start(video,innerWidth,innerHeight);syncPipPlayback();}
function syncPipPlayback(){const button=$('.bs-pip-play');if(!button)return;const paused=playbackVideo()?.paused!==false;button.dataset.paused=String(paused);button.setAttribute('aria-label',paused?'播放':'暂停');button.setAttribute('aria-pressed',String(!paused));button.title=paused?'播放':'暂停';}

const $ = (q, root=document) => root.querySelector(q);
const $$ = (q, root=document) => [...root.querySelectorAll(q)];
// 跳过恰饭片段：数据来自 BiliSkip（github.com/bakapiano/bilibili-skip-ad，MIT）的公开共享库，收了原 SponsorBlock 中文社区的
// 历史标注和新视频的识别结果。只发 BV 号哈希的前 4 位，对方不知道在看哪个视频；先走国内 CDN，不通再走源站。
// 播到某段开头就跳到结尾，播放器里冒出一个能撤销的小提示。一段只自动跳一次，撤销后这段不再跳。
const sponsor={key:'',segs:[],done:new Set(),pending:null,video:null};
function sponsorIds(){const bv=(location.pathname.match(/\/video\/(BV[0-9A-Za-z]{10})/)||[])[1];if(!bv)return null;let cid='';try{cid=String(window.player?.getManifest?.()?.cid||window.__INITIAL_STATE__?.cid||window.__INITIAL_STATE__?.videoData?.cid||'');}catch{}return {bv,cid};}
const SPONSOR_HOSTS=['https://cdn.biliskipad.bakapiano.com','https://biliskipad.bakapiano.com'];
async function sponsorJson(url){
  const ctl=new AbortController(),timer=setTimeout(()=>ctl.abort(),8000);
  try{const r=await fetch(url,{credentials:'omit',referrerPolicy:'no-referrer',signal:ctl.signal});return r.ok?await r.json():null;}catch{return null;}finally{clearTimeout(timer);}
}
// 同一个视频可能有好几条记录（社区标注、不同版本的识别）：分 P 对得上的里面取优先级最高、最新的一条，不混着用。
function sponsorSegments(data,ids){
  const rows=(Array.isArray(data?.videos?.[ids.bv])?data.videos[ids.bv]:[]).filter(x=>x&&Array.isArray(x.s)&&(!x.cid||!ids.cid||String(x.cid)===ids.cid));
  const best=rows.sort((a,b)=>(Number(b.priority)||0)-(Number(a.priority)||0)||(Number(b.id)||0)-(Number(a.id)||0))[0];
  return (best?.s||[]).map(x=>({start:Number(x?.[0]),end:Number(x?.[1]),brand:String(x?.[2]||'').slice(0,20),cat:'sponsor'}));
}
async function sponsorLoad(ids){
  const key=ids.bv+':'+ids.cid;if(sponsor.key===key)return;sponsor.key=key;sponsor.segs=[];sponsor.done=new Set();
  const use=list=>{if(sponsor.key!==key)return;sponsor.segs=[...sponsor.segs,...list].map(x=>({...x,id:x.id||x.start+'-'+x.end})).filter(x=>isFinite(x.start)&&isFinite(x.end)&&x.start>=0&&x.end-x.start>=1).sort((a,b)=>a.start-b.start);};
  try{
    const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(ids.bv))),prefix=[...hash.slice(0,2)].map(x=>x.toString(16).padStart(2,'0')).join('');
    for(const host of SPONSOR_HOSTS){const data=await sponsorJson(host+'/v2/skip/'+prefix);if(data?.videos){use(sponsorSegments(data,ids));break;}}
  }catch{}
  // 「自我推广」这一类只有原来的社区服务有
  if(PREFS.sponsorSelfPromo){const list=await sponsorJson('https://bsb.prts.cc/api/skipSegments?videoID='+encodeURIComponent(ids.bv));
    if(Array.isArray(list))use(list.filter(x=>x&&x.actionType==='skip'&&x.category==='selfpromo'&&Array.isArray(x.segment)&&(!x.cid||!ids.cid||String(x.cid)===ids.cid)).map(x=>({start:+x.segment[0],end:+x.segment[1],id:String(x.UUID||x.segment.join('-')),cat:'selfpromo'})));}
}
function sponsorTick(){
  if(CHROME_VIEW||!PREFS.sponsorCommunityLookup||pageKind()!=='video')return;const ids=sponsorIds();if(!ids)return;
  const v=playbackVideo();if(!v||v.paused||v.seeking||v.readyState<2)return; // 真开始播放才去查，光打开页面不发请求
  if(sponsor.key!==ids.bv+':'+ids.cid){sponsorLoad(ids);return;}const t=v.currentTime;
  for(const seg of sponsor.segs){if(sponsor.done.has(seg.id))continue;if(t>=seg.start&&t<seg.end-.5&&t<seg.start+2){sponsor.done.add(seg.id);v.currentTime=seg.end;sponsorNotice(v,seg);break;}}
}
function sponsorNotice(v,seg){
  const host=v.closest('.bpx-player-container')||v.parentElement;if(!host)return;$('.bs-sponsor-pill',host)?.remove();
  const pill=document.createElement('div');pill.className='bs-sponsor-pill';pill.setAttribute('role','status');
  const sec=Math.round(seg.end-seg.start);pill.innerHTML=`<span>已跳过${seg.cat==='selfpromo'?'自我推广':seg.brand&&seg.brand!=='赞助商'?escapeHtml(seg.brand)+' 广告':'恰饭片段'} · ${sec} 秒</span><button type="button">撤销</button>`;
  pill.querySelector('button').addEventListener('click',e=>{e.stopPropagation();v.currentTime=seg.start;pill.remove();});
  host.append(pill);setTimeout(()=>pill.classList.add('out'),4200);setTimeout(()=>pill.remove(),4600);
}
setInterval(sponsorTick,250);
// 精选 plays its videos inside frames; while it is open the picture enhancer works on its current one.
var swipeCurrentVideo=()=>null;
function enhanceTarget(){return swipeCurrentVideo()||playbackVideo();}
// 页面上一个 video 都没有时（首页大部分时候）直接返回：几个计时器每次都来问，不用每次整页查三遍选择器
const pageVideos=document.getElementsByTagName('video');
// 首页卡片上悬停时 B 站会放一个结构和正式播放器一样的预览，它不算正在看的视频（音量增强、画中画都不该作用到它上面）
const PREVIEW_CARD='.video-page-card-small,.bili-video-card,.feed-card,.card-box,.rec-list,.recommend-list-v1';
function playbackVideo(){if(!pageVideos.length)return null;const outside=v=>!v.closest(PREVIEW_CARD),main=[...new Set($$('.bpx-player-video-wrap video,#bilibili-player video,.bilibili-player-video video'))].filter(outside),all=main.length?main:$$('video').filter(outside);return all.sort((a,b)=>{const score=v=>{const r=v.getBoundingClientRect();return (!v.hidden&&getComputedStyle(v).display!=='none'&&r.width>1&&r.height>1?100:0)+v.readyState;};return score(b)-score(a);})[0]||null;}
const AD_SELECTOR = [
  '.recommended-swipe','.bili-feed4-layout .recommended-swipe',
  '.ad-report','.ad-floor-exp','.ad-floor-cover','.video-page-card-small.ad',
  '.video-page-special-card-small','.video-page-game-card-small',
  '#slide_ad','.ad-slide','.vcd','.video-page-ad-small','.video-page-ad',
  '.video-page-special-card','.activity-m-v1',
  '.couplet-locs','.palette-button-adcard','.desktop-download-tip',
  'a[href*="/cm.bilibili.com/"]','a[href*="/game.bilibili.com/"]',
  // 首页信息流里的广告卡：不写「广告」两个字，链接带投放参数（广告主每次都换，拉黑 UP 主没用）
  '.bili-video-card a[href*="image_material_id="]','.bili-video-card a[href*="track_id=pbaes"]','.bili-video-card a[href*="utm_channel=ad"]','.bili-video-card a[href*="creative_id="]',
  'a[href*="specialRecommendByOp"]','[data-target-url*="specialRecommendByOp"]',
  '.left-entry a[href*="/blackboard/activity-"]','.left-entry .download-entry',
  '.left-entry a[href*="app.bilibili.com"]','.left-entry a[href*="bilibili.com/s16"]'
].join(',');
const AD_CONTAINER = '.feed-card,.bili-video-card,.video-card,.video-page-card-small,.video-page-special-card-small,.ad-report,.ad-floor-exp,.video-page-special-card';
const AD_LABEL = '.bili-video-card__info--text-ad,.bili-video-card__stats--text,[data-ad-label]';
const FEED_CARD = '.feed-card,.bili-feed-card,.bili-video-card,.floor-single-card';
let root, shadow, style, currentTab='appearance', lastFocus, scanTimer, gpu, interpolator;
let status='未开启', pipActive=false, fullActive=false;
let downloaderInfo={installed:false,mcp:false,running:false,message:'正在检测下载器…'};
const pipHiddenHosts=new Map();
// Each view numbers its own setting changes; the native echo carries the sender's id, so a view only skips an echo of
// its own older change (a dragged slider) and never a change made in another view - the header's settings panel and the
// page count separately, and comparing one's number with the other's dropped every panel change once the page had
// saved anything itself (the per-row setting then never reached the feed).
let revision=0;const VIEW_ID=Math.random().toString(36).slice(2,12);
let routeKey='', loadingTimer, accountRequest, accountChecked=0;
let homeLoadWakeKey='',homeLoadWakeTimer,homeLoadRetryTimer;
const mediaTheme=matchMedia('(prefers-color-scheme: dark)');
const HEADER_ITEMS=[
  ['headerHome','首页','[data-route="home"]'],['headerSwipe','精选','[data-route="swipe"]'],['headerDynamic','动态','[data-route="dynamic"]'],['headerHistory','历史','[data-route="history"]'],
  ['headerBrand','显示 Logo','.brand'],['headerSearch','搜索栏','.search'],['headerFavorites','收藏夹按钮','.favorites-wrap'],['headerWatchlater','稍后再看按钮','.watchlater'],['headerMessages','消息按钮','.messages'],['headerUpload','投稿按钮','.upload'],['headerAccount','头像 / 登录入口','.account'],['headerBack','分区展开入口','.back']
];
function applyHeaderPreferences(){
  if(!shadow)return;
  if(!PREFS.headerFavorites)favoritesController?.close();
  if($('.upload',shadow).parentElement!==shadow)shadow.append($('.upload',shadow));
  const left=$('.header-left',shadow);let slot=$('.brand-slot',shadow);if(!slot){slot=document.createElement('span');slot.className='brand-slot';left.insertBefore(slot,$('.nav-lane',shadow));slot.append($('.brand-label',shadow));}/* Linux 窗口没有系统标题栏：用左上角三个点关闭、最小化、最大化 */const lights=PREFS.trafficLights||NATIVE_PLATFORM==='linux';left.dataset.controls=lights?'traffic':'windows';$('.lights',shadow).hidden=!lights;$('.window-actions',shadow).hidden=lights;if(NATIVE_PLATFORM==='macos'){left.dataset.controls='native';$('.lights',shadow).hidden=true;$('.window-actions',shadow).hidden=true;}
  for(const [key,,selector] of HEADER_ITEMS)if(key!=='headerBack')$(selector,shadow).hidden=!PREFS[key];
  syncCategoryVisibility();
  syncHeaderBrand();
  syncNavigationControls();
  $('.upload',shadow).hidden=!PREFS.headerUpload||pageKind()!=='home';
  const categoriesOpen=$('.back',shadow).getAttribute('aria-expanded')==='true';
  $('.primary-nav',shadow).hidden=categoriesOpen||!$$('.primary-nav a',shadow).some(a=>!a.hidden);
  if(!PREFS.headerBack)setCategories(false);
  updateHeaderClock();requestAnimationFrame(layoutHeaderLeading);syncPipPresentation();
  $$('#header-categories a',shadow).forEach((a,i)=>a.hidden=!PREFS.categorySelection.includes(i));
  let empty=$('.category-empty',shadow);if(!empty){empty=document.createElement('button');empty.type='button';empty.className='category-empty';empty.textContent='未选择分区 · 前往设置';empty.onclick=()=>{openSettings('categories');currentTab='categories';renderSettings();};$('#header-categories',shadow).append(empty);}empty.hidden=PREFS.categorySelection.length>0;
}
let brandMotion=[],brandShown,brandStateRequested=false;
/* Header motion is compositor-only: the layout change applies at once, elements that moved slide from their previous
   place with `translate`, new ones fade in, and leaving ones are replaced by a fading ghost outside the layout.
   Nothing animates width or margin, so a page busy loading cannot stall the header. */
let headerFlipMotion=[];
function headerZoom(){return parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--bs-ui-scale'))||1;}
function headerFlip(apply,extra=[]){
  const left=shadow&&$('.header-left',shadow);if(!left||CONTENT_VIEW){apply();return;}
  const tracked=[...left.children,...extra].filter(el=>el&&!el.dataset.ghost);
  const visible=el=>!el.hidden&&el.isConnected&&getComputedStyle(el).display!=='none';
  const before=new Map(tracked.map(el=>[el,visible(el)?el.getBoundingClientRect():null])),origin=left.getBoundingClientRect();
  headerFlipMotion.forEach(m=>{m.onfinish=null;m.cancel();});headerFlipMotion=[];$$('[data-ghost]',left).forEach(g=>g.remove());
  apply();settleHeader();
  if(!left.animate||headerMotionReduced())return;
  const zoom=headerZoom(),slide={duration:380,easing:'cubic-bezier(.32,.72,0,1)'};
  // New items uncover from the side their neighbours slide away from, so nothing sweeps across a half-shown item.
  let drift=0;for(const el of tracked){const was=before.get(el);if(was&&visible(el))drift+=was.left-el.getBoundingClientRect().left;}
  const hidden=drift>0?'inset(-4px 0 -4px 100%)':'inset(-4px 100% -4px 0)';
  for(const el of tracked){
    const was=before.get(el),now=visible(el)?el.getBoundingClientRect():null;
    if(was&&now){const dx=(was.left-now.left)/zoom;if(Math.abs(dx)>.5)headerFlipMotion.push(holdForReveal(el.animate([{translate:dx+'px 0px'},{translate:'0px 0px'}],slide)));}
    // Arrivals take exactly as long as departures (200ms), so the logo comes in while back/forward go out.
    else if(!was&&now)headerFlipMotion.push(holdForReveal(el.animate([{opacity:0,clipPath:hidden},{opacity:getComputedStyle(el).opacity,clipPath:'inset(-4px 0 -4px 0)'}],{duration:200,easing:'cubic-bezier(0,0,.2,1)'})));
    else if(was&&!now&&was.width>0){
      const wasHidden=el.hidden;el.hidden=false;const look=getComputedStyle(el),keep={display:look.display==='none'?'inline-flex':look.display,alignItems:'center',justifyContent:look.justifyContent,fontSize:look.fontSize,fontWeight:look.fontWeight,fontFamily:look.fontFamily,lineHeight:look.lineHeight,color:look.color,padding:look.padding,boxSizing:'border-box'};el.hidden=wasHidden;
      const ghost=el.cloneNode(true);ghost.hidden=false;Object.assign(ghost.style,keep);ghost.removeAttribute('id');ghost.dataset.ghost='true';ghost.inert=true;ghost.setAttribute('aria-hidden','true');
      Object.assign(ghost.style,{position:'absolute',left:(was.left-origin.left)/zoom+'px',top:(was.top-origin.top)/zoom+'px',width:was.width/zoom+'px',height:was.height/zoom+'px',margin:'0',pointerEvents:'none'});
      left.append(ghost);const m=holdForReveal(ghost.animate([{opacity:1,translate:'0px 0px'},{opacity:0,translate:'-8px 0px'}],{duration:200,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'}));m.onfinish=()=>ghost.remove();headerFlipMotion.push(m);
    }
  }
}
function syncHeaderBrand(){
  const slot=$('.brand-slot',shadow),label=$('.brand-label',shadow);if(!slot||!label)return;
  if(brandShown===undefined&&typeof RUNTIME!=='undefined'&&!brandStateRequested){brandStateRequested=true;slot.hidden=true;label.hidden=true;let fallback;window.__bsAcceptBrandState=previous=>{if(brandShown!==undefined)return;clearTimeout(fallback);brandShown=typeof previous==='boolean'?previous:false;syncHeaderBrand();};fallback=setTimeout(()=>window.__bsAcceptBrandState(false),150);native('header-brand',{action:'read'});return;}
  if(brandShown===undefined&&brandStateRequested)return;
  const show=!!PREFS.headerBrand&&(!PREFS.logoAutoHide||pageKind()==='home');if(brandShown===show){if(!brandMotion.length){slot.hidden=!show;label.hidden=!show;}return;}
  const initial=brandShown===undefined;brandShown=show;native('header-brand',{action:'write',shown:show});
  if(initial&&show){slot.hidden=false;label.hidden=false;return;}
  headerFlip(()=>{slot.hidden=!show;label.hidden=!show;});
}
let navigationState,navigationMask,navigationRequested=false,navigationMotion=[];
window.__bsAcceptNavigationState=value=>{/* the header view learns history from chromeActive; this only seeds it */if(!(CHROME_VIEW&&navigationState))navigationState={back:!!value.back,forward:!!value.forward};acceptRouteOrigin(value.route);if(navigationMask===undefined)navigationMask=Number(value.visible)&3;if(categoryShown===undefined)categoryShown=!!value.categoryVisible;syncNavigationControls();syncCategoryVisibility();};
function syncNavigationControls(){
  if(CHROME_VIEW&&chromeHoldControls)return;const group=$('.history-controls',shadow);if(!group)return;
  if(!navigationState){if(typeof RUNTIME!=='undefined'){group.hidden=true;if(!navigationRequested){navigationRequested=true;native('navigation-state',{action:'read'});}return;}navigationState={back:history.length>1,forward:false};navigationMask=0;}
  const home=pageKind()==='home',mask=home?0:3,previous=navigationMask;
  const buttons=[$('.history-back',shadow),$('.history-forward',shadow)];buttons[0].disabled=!navigationState.back;buttons[1].disabled=!navigationState.forward;
  if(previous===mask){group.hidden=!mask;buttons.forEach((b,i)=>b.hidden=!(mask&(1<<i)));return;}
  navigationMask=mask;native('navigation-state',{action:'visibility',visible:mask});
  headerFlip(()=>{group.hidden=!mask;buttons.forEach((b,i)=>b.hidden=!(mask&(1<<i)));},buttons);
}
let categoryShown,categoryMotion=[];
function syncCategoryVisibility(){
  const button=$('.back',shadow);if(!button)return;
  if(categoryShown===undefined){if(typeof RUNTIME!=='undefined'){button.hidden=true;return;}categoryShown=false;}
  const show=!!PREFS.headerBack,previous=categoryShown;if(previous===show){button.hidden=!show;return;}
  categoryShown=show;native('navigation-state',{action:'category-visibility',visible:show});
  headerFlip(()=>{button.hidden=!show;});
}
// The clock shows minutes, so it wakes once a minute, on the minute, and only while it is switched on.
let headerClockTimer;function scheduleHeaderClock(){clearTimeout(headerClockTimer);updateHeaderClock();if(CONTENT_VIEW||!PREFS.showClock)return;const now=new Date();headerClockTimer=setTimeout(scheduleHeaderClock,(60-now.getSeconds())*1000-now.getMilliseconds()+30);}
function updateHeaderClock(){if(!shadow||CONTENT_VIEW)return;const clock=$('.header-clock',shadow);if(!clock)return;clock.hidden=!PREFS.showClock;if(clock.hidden){clock.textContent='';return;}const now=new Date();clock.textContent=now.toLocaleTimeString([], {hour:'2-digit',minute:'2-digit',hour12:false});clock.dateTime=now.toISOString();clock.title=now.toLocaleString();}
function layoutHeaderLeading(){if(!shadow||CONTENT_VIEW)return; // the page's own header copy is hidden in content views
const brand=$('.brand',shadow),dock=$('.brand-leading',shadow),nav=$('.primary-nav',shadow),left=$('.header-left',shadow);if(!dock||brand.hidden)return;const stop=nav&&!nav.hidden?nav.getBoundingClientRect().right:left.getBoundingClientRect().left+110;const available=Math.max(36,brand.getBoundingClientRect().left-stop-16);dock.style.maxWidth=available+'px';dock.dataset.compact=String(available<(PREFS.showClock?150:100));
  // The clock never overlaps the nav: with too little room beside the logo it steps aside instead of being cut.
  const clock=$('.header-clock',dock);if(clock)dock.dataset.clockHidden=String(PREFS.showClock&&available<(clock.scrollWidth||44)+(dock.dataset.compact==='true'?44:8));}
let favoritesController,accountsController;
let copiedVideoLinkTimer;
function currentVideoLink(){
  const location=chromeLocation||window.location;if(pageKind()!=='video')return '';const path=location.pathname.replace(/^\/(?:zh-Hans|zh-Hant|en)(?=\/|$)/,'').replace(/\/$/,'');
  const url=new URL('https://www.bilibili.com'+path);for(const key of ['p','t']){const value=new URLSearchParams(location.search).get(key);if(value&&/^\d+(?:\.\d+)?$/.test(value))url.searchParams.set(key,value);}return url.href;
}
function syncVideoLink(){
  if(!shadow)return;const button=$('.video-link',shadow);if(!button)return;const url=currentVideoLink();button.hidden=!url||!PREFS.videoLinkButton;button.dataset.mini=String(!!PREFS.videoLinkCompact);
  if(button.dataset.url!==url){clearTimeout(copiedVideoLinkTimer);delete button.dataset.copied;delete button.dataset.copyUrl;button.dataset.url=url;$('.video-link-text',button).textContent=url.replace('https://www.','');}
  requestAnimationFrame(layoutHeaderLeading);button.title=url?'点击复制链接 · Shift+点击复制当前时间点\n'+url:'';button.setAttribute('aria-label',url?'复制视频链接（Shift+点击含当前时间）：'+url:'复制视频链接');
}
function copyCurrentVideoLink(withTime=false){
  const base=currentVideoLink();if(!base)return;const url=new URL(base),video=playbackVideo();
  if(withTime){if(!video||!Number.isFinite(video.currentTime)||video.currentTime<0){toast('当前视频时间尚未就绪');return;}url.searchParams.set('t',String(Math.floor(video.currentTime)));}
  const button=$('.video-link',shadow);button.dataset.copyUrl=url.href;native('copy-video-link',{url:url.href});
}
function videoLinkCopied(ok,url){
  const button=$('.video-link',shadow);if(!button||button.dataset.url!==currentVideoLink()||(button.dataset.copyUrl?button.dataset.copyUrl!==url:button.dataset.url!==url))return;
  if(!ok){toast('复制失败，请重试');return;}clearTimeout(copiedVideoLinkTimer);button.dataset.copied='true';$('.video-link-text',button).textContent=button.dataset.url===url?'已复制':'已复制时间点';
  copiedVideoLinkTimer=setTimeout(()=>{delete button.dataset.copied;$('.video-link-text',button).textContent=button.dataset.url.replace('https://www.','');},1400);
}
// B 站的视频页先由服务器渲染好，它的脚本随后才接管（Vue hydration），接管时自己摘掉 data-server-rendered。
// 在那之前往里面插东西，它会发现对不上，把整块连同已经在播的播放器拆掉重做：闪一下画面和声音就黑了，有时再也起不来。
// 拆开简介里的文本节点（把网址变成链接）也算对不上，同样要等它接管之后再做。
let pageAppTimer=0;
function pageAppPending(host){
  if(!host?.closest?.('[data-server-rendered]'))return false;
  // 它的脚本没加载成功时不会接管，别让我们的按钮一直不出现
  if(document.readyState==='complete'&&performance.now()>20000)return false;
  clearTimeout(pageAppTimer);pageAppTimer=setTimeout(()=>{mountVideoHome();linkifyDescriptions();syncVideoCommentsTabs();},80);return true;
}
// 内置视频下载只有 Windows 有；别的平台同一个按钮叫「字幕」，点开只有字幕
const SUBTITLE_ONLY=NATIVE_PLATFORM!=='windows',downloadLabel=SUBTITLE_ONLY?'字幕':'下载',downloadShown=()=>SUBTITLE_ONLY||!!PREFS.downloader;
function mountVideoHome(){
  const bar=$('#bili-space-video-bar');
  if(pageKind()!=='video'||bar)delete document.documentElement.dataset.bsVideoBarWait;
  if(pageKind()!=='video'){if(bar)bar.hidden=true;return;}
  if(bar){bar.hidden=false;const download=$('#bili-space-video-download',bar),progress=$('#bili-space-download-progress',bar);if(download)download.hidden=!downloadShown();if(progress)progress.hidden=!downloadShown()||!progress.textContent;const cancel=$('#bili-space-download-cancel',bar);if(cancel)cancel.hidden=!PREFS.downloader||download?.dataset.state!=='busy'||cancel.dataset.started!=='true';return;}
  const host=$('.left-container')||$('.video-info-container')||$('#viewbox_report')||$('.video-container-v1,.video-container-v2');
  if(!host)return;
  // 等它接管期间先留出顶栏的位置，插入顶栏时播放器不会往下跳
  if(pageAppPending(host)){if(host.matches('.left-container'))document.documentElement.dataset.bsVideoBarWait='true';return;}
  delete document.documentElement.dataset.bsVideoBarWait;
  const row=document.createElement('div');row.id='bili-space-video-bar';row.className='bs-video-bar';
  row.innerHTML=`<a id="bili-space-video-home" class="bs-video-home" href="https://www.bilibili.com/" aria-label="返回 B站首页">${ICON_TV}<span>首页</span></a><button type="button" id="bili-space-video-download" class="bs-video-download" aria-label="${SUBTITLE_ONLY?'保存这个视频的字幕':'用下载器保存这个视频'}" title="${SUBTITLE_ONLY?'把字幕存成 SRT 或 TXT':'使用内置下载器保存视频'}"${downloadShown()?'':' hidden'}>${ICON_DOWNLOAD}<span>${downloadLabel}</span></button><span id="bili-space-download-progress" class="bs-download-progress" role="status" aria-live="off" hidden></span><button type="button" id="bili-space-download-cancel" class="bs-video-download" hidden>取消</button>`;
  host.prepend(row);
}
// Resolve an official combined audio/video stream; native code saves it without another app.
let downloadTimer,downloadDisplayPage,downloadCancelling=false;
function downloadDisplay(text){const button=$('#bili-space-video-download'),label=$('#bili-space-download-progress');if(downloadCancelling||!downloadShown()||!button||!label||button.dataset.state!=='busy'||downloadDisplayPage!==currentVideoLink())return;label.hidden=false;label.textContent=text;}
function downloadProgress(info){const speed=Math.max(0,Number(info?.bytesPerSecond)||0),unit=speed>=1048576?(speed/1048576).toFixed(1)+' MB/s':speed>=1024?(speed/1024).toFixed(1)+' KB/s':Math.round(speed)+' B/s';const seconds=info?.etaSeconds,eta=seconds===null||!Number.isFinite(Number(seconds))?'计算中':Math.max(0,Math.ceil(seconds)),remaining=typeof eta==='number'?(eta>=3600?Math.floor(eta/3600)+'小时':'')+String(Math.floor(eta%3600/60)).padStart(2,'0')+':'+String(eta%60).padStart(2,'0'):eta;downloadDisplay((info?.percent===null?'下载中':Math.floor(Math.max(0,Math.min(100,Number(info.percent)||0)))+'%')+' · '+unit+' · 预计剩余 '+remaining);}
async function downloadJson(url){const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),20000);try{const response=await fetch(url,{credentials:'include',signal:controller.signal});if(!response.ok)throw Error('下载接口返回 HTTP '+response.status);return await response.json();}finally{clearTimeout(timer);}}
function downloadWbiQuery(params,keys){
  const raw=[keys?.img_url,keys?.sub_url].map(x=>new URL(x).pathname.split('/').pop().split('.')[0]).join('');if(raw.length!==64)throw Error('未能获取官方签名参数');
  const order=[46,47,18,2,53,8,23,32,15,50,10,31,58,3,45,35,27,43,5,49,33,9,42,19,29,28,14,39,12,38,41,13,37,48,7,16,24,55,40,61,26,17,0,1,60,51,30,4,22,25,54,21,56,59,6,63,57,62,11,36,20,34,44,52],key=order.map(i=>raw[i]).join('').slice(0,32),values={...params,wts:Math.floor(Date.now()/1000)};
  const query=Object.keys(values).sort().map(k=>encodeURIComponent(k)+'='+encodeURIComponent(String(values[k]).replace(/[!'()*]/g,''))).join('&');return query+'&w_rid='+profileMd5(query+key);
}
function downloadStreamUrls(stream){
  const candidates=[stream?.baseUrl,stream?.base_url,stream?.url,...(Array.isArray(stream?.backupUrl)?stream.backupUrl:[]),...(Array.isArray(stream?.backup_url)?stream.backup_url:[])],urls=[];
  for(const raw of candidates){if(typeof raw!=='string')continue;try{const u=new URL(raw,location.href);if(u.protocol==='http:')u.protocol='https:';if(u.protocol!=='https:'||u.username||u.password||u.hash)continue;const host=u.hostname.toLowerCase();if(['bilivideo.com','bilivideo.cn','hdslb.com'].some(d=>host===d||host.endsWith('.'+d))||host==='upos-hz-mirrorakam.akamaized.net')urls.push(u.href);}catch{}}
  // Prefer ordinary CDN backups over peer-assisted hosts; do not trust arbitrary peer domains.
  const peer=url=>/(?:mcdn|pcdn|mirror14b)/i.test(new URL(url).hostname),all=[...new Set(urls)];return [...all.filter(u=>!peer(u)),...all.filter(peer)];
}
function chooseDownloadStreams(data,want=0){
  const videos=(data?.dash?.video||[]).filter(x=>x.codecid===7||String(x.codecs||'').startsWith('avc1')).sort((a,b)=>b.id-a.id||b.bandwidth-a.bandwidth),audios=(data?.dash?.audio||[]).filter(x=>String(x.codecs||'').startsWith('mp4a')).sort((a,b)=>b.bandwidth-a.bandwidth);
  const nodes=x=>{const result=downloadStreamUrls(x);if(!result.length)throw Error('没有可用的官方 CDN 地址（含备用地址），未启动下载');return result;};
  // 选了清晰度就用那一档（没有那一档就用比它低的里最高的）
  const pick=want?videos.find(x=>x.id===want)||videos.find(x=>x.id<want)||videos[0]:videos[0];
  if(videos.length){if(!audios.length)throw Error('暂不支持该视频的非 AAC 音轨，未保存无声视频');const [url,...backups]=nodes(pick),[audioUrl,...audioBackups]=nodes(audios[0]);return {url,audioUrl,backups,audioBackups,quality:pick.id};}
  if(data?.durl?.length===1){const [url,...backups]=nodes(data.durl[0]);return {url,audioUrl:'',backups,audioBackups:[],quality:data.quality};}
  throw Error('未获取到可保存的 AVC/AAC 视频流；不绕过账号或地区限制');
}
// 下载前选清晰度：有不止一档时在下载按钮下面弹出一个小菜单，默认最高；Esc 或点别处取消
function downloadQualities(data){const names={};(data?.accept_quality||[]).forEach((q,i)=>{names[q]=data.accept_description?.[i];});
  const seen=new Set(),list=[];for(const v of (data?.dash?.video||[]).filter(x=>x.codecid===7||String(x.codecs||'').startsWith('avc1')).sort((a,b)=>b.id-a.id)){if(seen.has(v.id))continue;seen.add(v.id);list.push({id:v.id,name:names[v.id]||(v.height?v.height+'P':String(v.id)),size:v.width&&v.height?v.width+'×'+v.height:''});}
  return list;}
// 字幕（AI 生成或 UP 上传的）和清晰度放在同一个下载菜单里：SRT 带时间轴，TXT 只有文字，都是 UTF-8。
function subtitleText(lines,format){
  const rows=(Array.isArray(lines)?lines:[]).filter(x=>String(x?.content??'').trim()),two=(n,k=2)=>String(n).padStart(k,'0');
  const at=t=>{const ms=Math.max(0,Math.round((Number(t)||0)*1000));return two(Math.floor(ms/3600000))+':'+two(Math.floor(ms/60000)%60)+':'+two(Math.floor(ms/1000)%60)+','+two(ms%1000,3);};
  const text=x=>String(x.content).replace(/\r/g,'').split('\n').map(l=>l.trim()).filter(Boolean);
  if(format==='txt')return rows.length?rows.map(x=>text(x).join(' ')).join('\r\n')+'\r\n':'';
  return rows.map((x,i)=>[i+1,at(x.from)+' --> '+at(x.to),...text(x),''].join('\r\n')).join('\r\n');
}
function subtitleFileName(title,track,format){
  // 按字符截断，不切开表情这类两个码元的字；CON、NUL 这些是 Windows 保留名，前面加个下划线
  let name=[...String(title||'字幕').replace(/[<>:"/\\|?*\u0000-\u001f]/g,' ').replace(/\s+/g,' ').trim()].slice(0,120).join('').trim()||'字幕';
  if(/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|\s|$)/i.test(name))name='_'+name;
  return name+'.'+String(track.lan||'sub').replace(/[^\w-]/g,'')+'.'+format;
}
function subtitleTracks(data){
  return (data?.subtitle?.subtitles||[]).map(x=>({lan:x.lan,name:x.lan_doc||x.lan,url:String(x.subtitle_url||'').replace(/^(?:https?:)?\/\//,'https://')}))
    .filter(x=>{try{const host=new URL(x.url).hostname;return ['hdslb.com','bilibili.com','bilivideo.com'].some(d=>host===d||host.endsWith('.'+d));}catch{return false;}});
}
const textSaves=new Map();
function saveTextNative(name,text){return new Promise((ok,fail)=>{const id=Math.random().toString(36).slice(2);textSaves.set(id,{ok,fail});native('save-text',{id,name,text});});}
function textSaved(r){const job=textSaves.get(r?.id);if(!job)return;textSaves.delete(r.id);if(r.ok)job.ok();else job.fail(Error(r.cancelled?'已取消':r.message||'保存失败，请重试'));}
async function saveSubtitle(track,format,title){
  // 字幕文件的域名不接受带 Cookie 的跨域请求，不能用 downloadJson
  const response=await fetch(track.url);if(!response.ok)throw Error('字幕接口返回 HTTP '+response.status);
  const body=(await response.json())?.body;if(!body?.length)throw Error('这条字幕是空的');
  // WebKit 和安卓的网页视图不会处理「下载一段文字」，交给外壳弹保存窗口
  if(SUBTITLE_ONLY)return saveTextNative(subtitleFileName(title,track,format),subtitleText(body,format));
  const url=URL.createObjectURL(new Blob([subtitleText(body,format)],{type:'text/plain;charset=utf-8'})),a=document.createElement('a');
  a.href=url;a.download=subtitleFileName(title,track,format);a.hidden=true;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),60000);
}
function askDownloadQuality(button,list,subtitles=[],note=''){return new Promise(done=>{
  const menu=document.createElement('div');menu.id='bs-download-quality';menu.setAttribute('role','menu');
  const st=document.createElement('style');st.textContent='#bs-download-quality{position:fixed;z-index:2147483646;min-width:180px;padding:6px;border-radius:12px;background:var(--bs-panel,#27272b);color:#f2f2f4;border:1px solid #ffffff14;box-shadow:0 14px 40px #0006;font:13px/1.3 system-ui,"Microsoft YaHei UI",sans-serif;animation:bsq .18s cubic-bezier(.23,1,.32,1)}@keyframes bsq{from{opacity:0;transform:translateY(-4px)}}#bs-download-quality p{margin:4px 10px 6px;color:#9a9aa3;font-size:12px}#bs-download-quality button{all:unset;box-sizing:border-box;display:flex;justify-content:space-between;gap:16px;width:100%;padding:9px 10px;border-radius:8px;cursor:pointer}#bs-download-quality button:hover,#bs-download-quality button:focus-visible{background:#ffffff14}#bs-download-quality small{color:#8d8d96}#bs-download-quality{max-height:70vh;overflow:auto}#bs-download-quality .bsq-sub{display:flex;align-items:center;gap:6px;padding:3px 4px 3px 10px}#bs-download-quality .bsq-sub span{flex:1}#bs-download-quality .bsq-sub button{width:auto;padding:6px 9px;background:#ffffff0d}#bs-download-quality hr{border:0;border-top:1px solid #ffffff14;margin:6px 4px}';
  menu.append(st);if(list.length){const head=document.createElement('p');head.textContent='选择下载清晰度';menu.append(head);}
  for(const q of list){const b=document.createElement('button');b.type='button';b.setAttribute('role','menuitem');const n=document.createElement('span');n.textContent=q.name;const m=document.createElement('small');m.textContent=q.size;b.append(n,m);b.onclick=()=>finish(q.id);menu.append(b);}
  if(subtitles.length||note){if(list.length)menu.append(document.createElement('hr'));const title=document.createElement('p');title.textContent=subtitles.length?'字幕':note;menu.append(title);}
  for(const track of subtitles){const row=document.createElement('div');row.className='bsq-sub';const n=document.createElement('span');n.textContent=track.name;row.append(n);
    for(const format of ['srt','txt']){const b=document.createElement('button');b.type='button';b.setAttribute('role','menuitem');b.textContent=format.toUpperCase();b.title=format==='srt'?'带时间轴':'只有文字';b.setAttribute('aria-label',track.name+' '+b.textContent);b.onclick=()=>finish({track,format});row.append(b);}
    menu.append(row);}
  const finish=id=>{removeEventListener('pointerdown',outside,true);removeEventListener('keydown',key,true);menu.remove();done(id);};
  const outside=e=>{if(!menu.contains(e.target))finish(0);},key=e=>{if(e.key==='Escape'){e.preventDefault();finish(0);}};
  document.body.append(menu);const r=button.getBoundingClientRect(),w=menu.offsetWidth,h=menu.offsetHeight;
  menu.style.left=Math.max(8,Math.min(innerWidth-w-8,r.left))+'px';menu.style.top=(r.bottom+6+h<innerHeight?r.bottom+6:Math.max(8,r.top-h-6))+'px';
  setTimeout(()=>{addEventListener('pointerdown',outside,true);addEventListener('keydown',key,true);menu.querySelector('button')?.focus();});});}
async function requestDownload(){
  const button=$('#bili-space-video-download');if(!button||button.dataset.state==='busy')return;
  downloadCancelling=false;button.dataset.state='busy';downloadDisplayPage=currentVideoLink();$('span',button).textContent='解析中';downloadDisplay('正在解析下载信息…');
  try{
    const bvid=location.pathname.match(/BV[a-zA-Z0-9]{10}/)?.[0];if(!bvid)throw Error(SUBTITLE_ONLY?'目前只支持普通视频的字幕':'当前内置下载仅支持 BV 视频页');
    const view=await downloadJson('https://api.bilibili.com/x/web-interface/view?bvid='+bvid);
    if(view.code!==0)throw Error(view.message||'视频信息获取失败');
    const page=Math.max(1,Number(new URLSearchParams(location.search).get('p'))||1),cid=view.data.pages?.[page-1]?.cid;if(!cid)throw Error('未找到当前分P');
    const nav=await downloadJson('https://api.bilibili.com/x/web-interface/nav');
    let info=null,choices=[],want=0;
    if(!SUBTITLE_ONLY){
      const query=downloadWbiQuery({bvid,cid,qn:127,fnver:0,fnval:4048,fourk:1},nav.data?.wbi_img);
      info=await downloadJson('https://api.bilibili.com/x/player/wbi/playurl?'+query);
      if(info.code!==0)throw Error(info.message||'下载地址获取失败');
      choices=downloadQualities(info.data);
    }
    // 字幕列表拿不到不影响下视频
    const extra=await downloadJson('https://api.bilibili.com/x/player/wbi/v2?'+downloadWbiQuery({aid:view.data.aid,cid},nav.data?.wbi_img)).catch(()=>null);
    const subtitles=subtitleTracks(extra?.data),note=!subtitles.length&&extra?.data?.need_login_subtitle?'登录后可以下载字幕':'';
    if(SUBTITLE_ONLY&&!subtitles.length)throw Error(note||'这个视频没有字幕');
    if(choices.length>1||subtitles.length||note){$('span',button).textContent='选择内容';downloadDisplay(SUBTITLE_ONLY?'选择要保存的字幕…':'选择要下载的清晰度或字幕…');want=await askDownloadQuality(button,choices,subtitles,note);if(!want){settleDownload(false,'已取消下载',true);return;}}
    if(want.track){const part=view.data.pages?.length>1?` P${page} ${view.data.pages[page-1]?.part||''}`:'';await saveSubtitle(want.track,want.format,(view.data.title||document.title)+part);settleDownload(true,'',true);return;}
    const media=chooseDownloadStreams(info.data,want);if(!/^https:\/\//.test(media.url)||media.audioUrl&&!/^https:\/\//.test(media.audioUrl))throw Error('下载地址不是安全 HTTPS 地址');
    $('span',button).textContent='选择保存位置';downloadDisplay('等待选择保存位置…');native('downloader',{action:'save',...media,title:view.data.title||document.title});
  }catch(e){settleDownload(false,e.message||'解析失败');}
}
function settleDownload(ok,message,silent){
  clearTimeout(downloadTimer);downloadCancelling=false;const cancel=$('#bili-space-download-cancel');if(cancel){cancel.hidden=true;cancel.disabled=false;cancel.textContent='取消';delete cancel.dataset.started;}
  const button=$('#bili-space-video-download');
  if(button&&button.dataset.state==='busy'){
    const progress=$('#bili-space-download-progress');if(progress){progress.hidden=!downloadShown();progress.textContent=ok?'已保存':message.includes('取消')?'已取消':SUBTITLE_ONLY?'':'下载未完成';}downloadDisplayPage='';
    button.dataset.state=ok?'done':'blocked';
    const label=$('span',button);if(label)label.textContent=ok?'已保存':downloadLabel;
    setTimeout(()=>{if(button.dataset.state==='busy')return;button.dataset.state='';const text=$('span',button);if(text)text.textContent=downloadLabel;},ok?4000:6000);
  }
  if(!silent||message)toast(message);
}

// The player's bottom bars keep pixel heights computed for B站's own column width. At other
// widths the danmaku bar lands on top of the like/coin/favorite/share toolbar (or leaves a hole),
// so measure the real gap and offset the toolbar instead of fighting the player's internals.
let videoAlignTimer;
function alignVideoToolbar(){
  if(pageKind()!=='video'||fullActive||pipActive)return;
  const bar=$('.bpx-player-sending-area')||$('.bpx-player-sending-bar');
  const toolbar=$('.video-toolbar-container');
  if(!bar||!toolbar||bar.getBoundingClientRect().height<10)return;
  toolbar.style.removeProperty('margin-top');
  const base=parseFloat(getComputedStyle(toolbar).marginTop)||0;
  const delta=Math.round(bar.getBoundingClientRect().bottom-toolbar.getBoundingClientRect().top);
  if(!delta)return;
  toolbar.style.setProperty('margin-top',Math.max(-480,Math.min(480,Math.round(base+delta)))+'px','important');
}
// 宽屏模式，和 B 站网页版一样：标题和 UP 主一行在上，视频在下面横跨两栏，整体居中；视频按 16:9 缩到底边正好落在窗口底，
// 不用滚动就能看到控制栏。B 站自己的算法按它的窄栏和页头来，放在这里会比窗口还高。
let wideOn=false,wideTimer=0;
function syncWideLayout(){
  if(!PAGE_VIEW)return;const html=document.documentElement,box=document.querySelector('.bpx-player-container'),on=pageKind()==='video'&&box?.dataset.screen==='wide';
  if(!on){if(wideOn){wideOn=false;delete html.dataset.bsWide;for(const k of ['h','w','row','push'])html.style.removeProperty('--bs-wide-'+k);document.querySelector('[data-bs-wide-after]')?.removeAttribute('data-bs-wide-after');scheduleVideoAlign();}return;}
  const row=document.querySelector('.video-container-v1,.video-container-v2'),left=row?.querySelector(':scope > .left-container'),right=row?.querySelector(':scope > .right-container'),wrap=document.querySelector('#playerWrap');if(!row||!left||!wrap)return;
  const entering=!wideOn,style=getComputedStyle(row),pad=(parseFloat(style.paddingLeft)||0)+(parseFloat(style.paddingRight)||0),full=html.clientWidth-pad,bar=box.querySelector('.bpx-player-sending-area')?.offsetHeight||46;
  wideOn=true;html.dataset.bsWide='true';
  // 整行变窄后标题可能多折一行、视频跟着下移，所以量两遍
  let width=Math.round(full);
  for(let i=0;i<2;i++){
    html.style.setProperty('--bs-wide-w',width+'px');html.style.setProperty('--bs-wide-row',Math.round(width+pad)+'px');
    const top=wrap.getBoundingClientRect().top+scrollY;width=Math.round(Math.max(Math.min(full,720),Math.min(full,(innerHeight-top)*16/9)));
  }
  html.style.setProperty('--bs-wide-w',width+'px');html.style.setProperty('--bs-wide-row',Math.round(width+pad)+'px');html.style.setProperty('--bs-wide-h',Math.round(width*9/16+bar)+'px');
  // 右栏在旁边时：UP 主信息留在标题旁边，它后面的内容整体让到播放器下面
  const stacked=!right||right.getBoundingClientRect().left<left.getBoundingClientRect().right-4,inner=right?.querySelector('.right-container-inner')||right,tabs=right?.querySelector('#bili-space-comment-tabs');
  const first=inner?.querySelector(':scope > .up-panel-container'),after=stacked?null:tabs||first?.nextElementSibling;
  const old=document.querySelector('[data-bs-wide-after]');if(old&&old!==after)old.removeAttribute('data-bs-wide-after');
  if(after){html.style.setProperty('--bs-wide-push','0px');after.setAttribute('data-bs-wide-after','');html.style.setProperty('--bs-wide-push',Math.max(0,Math.round(wrap.getBoundingClientRect().bottom+16-after.getBoundingClientRect().top))+'px');}
  if(entering){scheduleVideoAlign();if(scrollY>0&&scrollY<innerHeight)scrollTo({top:0,behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'auto':'smooth'});}
}
addEventListener('resize',()=>{if(wideOn){clearTimeout(wideTimer);wideTimer=setTimeout(()=>{syncWideLayout();/* 顶栏高度随窗口稍后才变，再量一次 */wideTimer=setTimeout(syncWideLayout,400);},80);}});
function scheduleVideoAlign(){
  const video=playbackVideo();
  if(video&&!video.dataset.bsAlign){
    video.dataset.bsAlign='1';
    video.addEventListener('loadedmetadata',scheduleVideoAlign);
    video.addEventListener('resize',scheduleVideoAlign);
  }
  clearTimeout(videoAlignTimer);
  requestAnimationFrame(()=>{
    alignVideoToolbar();
    videoAlignTimer=setTimeout(()=>{alignVideoToolbar();setTimeout(()=>{alignVideoToolbar();setTimeout(alignVideoToolbar,900);},420);},120);
  });
}
// While a navigation is being previewed, the header is laid out for the destination instead of the current page.
let routePreview=null;
// 直播间（live.bilibili.com/房间号，也包括 blanc/h5 的房间页）
const isLiveRoom=()=>location.hostname==='live.bilibili.com'&&/^\/(?:blanc\/|h5\/)?\d+/.test(location.pathname);
function pageKind(at=routePreview||chromeLocation||location){
  const path=at.pathname.replace(/^\/(?:zh-Hans|zh-Hant|en)(?=\/|$)/,'')||'/';
  if(at.hostname==='space.bilibili.com')return 'space';
  if(at.hostname==='search.bilibili.com')return 'search';
  if(at.hostname==='t.bilibili.com'||/^\/opus(?:\/|$)/.test(path))return 'dynamic';
  if(/\/(?:account\/)?history(?:\/|$)/.test(path))return 'history';
  if(/^\/(?:video|bangumi|list)(?:\/|$)/.test(path))return 'video';
  if(at.hostname==='message.bilibili.com')return 'messages';
  if(at.hostname==='www.bilibili.com'&&/^\/toy(?:\/|$)/.test(path))return 'toy';
  return /^\/(?:index\.html)?$/.test(path)?(CHROME_VIEW&&at.hash==='#swipe'?'swipe':'home'):'other';
}
/* Brand, history and category changes are decided before the native host shows a freshly loaded page; hold them on their first frame until it is visible. */
const revealMotion=[];let revealFallback;function holdForReveal(m){if(typeof RUNTIME!=='undefined'&&!headerSurfaceReady&&m?.pause){m.pause();revealMotion.push(m);clearTimeout(revealFallback);revealFallback=setTimeout(releaseHeldMotion,1200);}return m;}
// The fallback never plays held motion in a page that is still hidden (a video view loading behind the opener).
function releaseHeldMotion(){if(document.visibilityState==='hidden'){document.addEventListener('visibilitychange',releaseHeldMotion,{once:true});return;}revealMotion.splice(0).forEach(x=>{try{x.play();}catch{}});}
let headerSurfaceReady=false,headerRouteFrame,routeOrigin=typeof RUNTIME!=='undefined'?undefined:'',routeArrived=false,reportedRoute,videoHomeShown,videoHomeMotion=[],videoHomeTimer;
const headerMotionReduced=()=>CONTENT_VIEW||matchMedia('(prefers-reduced-motion: reduce)').matches;
/* The previous page's route comes back from the native host, so a full page load can continue the header motion it started. */
function acceptRouteOrigin(route){if(routeOrigin!==undefined)return;routeOrigin=['home','swipe','dynamic','history','video','other'].includes(route)?route:'';if(!headerSurfaceReady&&shadow&&routeOrigin)syncVideoHome(routeOrigin==='video',false);arriveHeaderRoute();}
function arriveHeaderRoute(){if(routeArrived||!headerSurfaceReady||routeOrigin===undefined||!shadow)return;routeArrived=true;const kind=pageKind();syncVideoHome(kind==='video',true);if(routeOrigin&&routeOrigin!==kind)slideRouteIndicator(routeLink(routeOrigin),routeLink(kind));}
function surfaceRevealed(){const first=!headerSurfaceReady;headerSurfaceReady=true;const held=revealMotion.splice(0);held.forEach(m=>{try{m.play();}catch{}});if(first&&routeOrigin===undefined)setTimeout(()=>acceptRouteOrigin(''),150);arriveHeaderRoute();}
/* Local-first pages: the native host opens the account's saved copy instantly, so after each visit the official HTML of the
   current page and the other header destinations is refetched quietly and saved for the next switch. */
const LOCAL_PAGES=/^https:\/\/(?:www\.bilibili\.com\/(?:zh-Hans\/?)?(?:history|account\/history)?|t\.bilibili\.com\/(?:zh-Hans)?|message\.bilibili\.com\/|space\.bilibili\.com\/(?:zh-Hans\/)?\d{1,20}\/?)$/;
function warmLocalPages(){
  if(CHROME_VIEW||typeof RUNTIME==='undefined'||navigator.connection?.saveData)return;const mid=(document.cookie.match(/(?:^|;\s*)DedeUserID=(\d{1,20})(?:;|$)/)||[])[1];
  const now=Date.now(),urls=[...new Set([location.href.split(/[?#]/)[0],'https://www.bilibili.com/','https://t.bilibili.com/','https://www.bilibili.com/history','https://message.bilibili.com/',mid&&'https://space.bilibili.com/'+mid].filter(u=>u&&LOCAL_PAGES.test(u)))].filter(u=>{try{const key='bs-warm:'+u,last=Number(localStorage.getItem(key))||0;if(now-last<600000)return false;localStorage.setItem(key,String(now));}catch{}return true;});
  if(!urls.length)return;if(NATIVE_PLATFORM==='macos'){native('page-warm',{urls});return;}
  urls.forEach((url,i)=>setTimeout(()=>fetch(url,{credentials:'include',mode:'no-cors',cache:'no-store',priority:'low'}).catch(()=>{}),i*1500));
}
window.addEventListener('load',()=>setTimeout(()=>(window.requestIdleCallback||setTimeout)(warmLocalPages,{timeout:4000}),6000),{once:true});
function routeLink(route){return route&&shadow?$('.primary-nav a[data-route="'+route+'"]',shadow):null;}
/* The current-page underline travels from the previous item instead of jumping; with no previous item it grows from its centre. */
function slideRouteIndicator(fromLink,toLink){
  if(!toLink?.animate||headerMotionReduced()||toLink.closest('nav')?.hidden)return;const to=toLink.getBoundingClientRect();if(!to.width)return;
  const from=fromLink&&fromLink!==toLink?fromLink.getBoundingClientRect():null;
  const frames=from?.width?[{transform:'translateX('+((from.left+from.width/2)-(to.left+to.width/2))+'px) scaleX('+(from.width/to.width)+')'},{transform:'none'}]:[{transform:'scaleX(0)',opacity:0},{transform:'none',opacity:1}];
  try{toLink.animate(frames,{duration:420,easing:'cubic-bezier(.32,.72,0,1)',pseudoElement:'::after'});}catch{}
}
/* Video pages trade the nav Home item for the television Home: with window buttons both resize in place, with traffic lights the row shifts. */
function syncVideoHome(show,animate){
  const left=$('.header-left',shadow),top=$('.video-home-top',shadow),home=$('.primary-nav a[data-route=home]',shadow);if(!left||!top)return;
  if(videoHomeShown===show)return;const previous=videoHomeShown,windows=left.dataset.controls==='windows';videoHomeShown=show;
  // A content view keeps its header copy hidden: set the state without measuring (each measurement lays out the whole page).
  if(CONTENT_VIEW){top.hidden=!show;left.dataset.video=String(show);return;}
  const topWidth=top.hidden?0:top.getBoundingClientRect().width,homeWidth=home&&getComputedStyle(home).display!=='none'?home.getBoundingClientRect().width:0;
  cancelAnimationFrame(headerRouteFrame);clearTimeout(videoHomeTimer);videoHomeMotion.forEach(m=>{m.onfinish=null;m.cancel();});videoHomeMotion=[];delete top.dataset.leaving;if(home)delete home.dataset.leaving;
  if(!animate||previous===undefined||!top.animate||headerMotionReduced()){left.dataset.instant='true';top.hidden=!show;left.dataset.video=String(show);void left.offsetWidth;delete left.dataset.instant;return;}
  settleHeader();
  if(!windows){if(show){top.hidden=false;headerRouteFrame=requestAnimationFrame(()=>{headerRouteFrame=requestAnimationFrame(()=>{left.dataset.video='true';});});}else{left.dataset.video='false';videoHomeTimer=setTimeout(()=>{if(!videoHomeShown)top.hidden=true;},260);}return;}
  headerFlip(()=>{top.hidden=!show;left.dataset.video=String(show);},[...$$('.primary-nav a',shadow)]);
}
// With 跳转到普通视频页, a video opened from 稍后再看 (/list/watchlater?bvid=…, /medialist/play/watchlater/…) becomes its plain
// video page, keeping the part and time; the list page itself is left alone.
function redirectWatchlater(){if(CHROME_VIEW||PREFS.watchlaterOpen!=='video')return false;let url;try{url=new URL(location.href);}catch{return false;}
  if(!/(^|\.)bilibili\.com$/.test(url.hostname))return false;const path=url.pathname;let bvid='';
  if(/^\/list\/watchlater\/?$/.test(path))bvid=url.searchParams.get('bvid')||'';else{const m=path.match(/^\/medialist\/play\/watchlater\/(BV[0-9A-Za-z]{10})/);if(m)bvid=m[1];}
  if(!/^BV[0-9A-Za-z]{10}$/.test(bvid))return false;const target=new URL('https://www.bilibili.com/video/'+bvid+'/');for(const key of ['p','t'])if(/^\d+(\.\d+)?$/.test(url.searchParams.get(key)||''))target.searchParams.set(key,url.searchParams.get(key));
  location.replace(target.href);return true;}
function syncRoute({addedCards}={}){
  if(redirectWatchlater())return;
  const key=(chromeLocation||location).href,kind=pageKind();
  document.documentElement.dataset.bsPage=kind;if(CONTENT_VIEW)document.documentElement.dataset.bsHosted='true';syncFeedRoll();scheduleHomeLayout();
  if(kind!=='home')document.documentElement.dataset.bsBannerUnderlap='false';
  if(shadow){syncNavigationControls();syncHeaderBrand();$('.upload',shadow).hidden=!PREFS.headerUpload||kind!=='home';
    // 左下角设置按钮只在首页显示（手机上它是底部标签栏的一格，一直在）
    {const gear=$('#settings-trigger',shadow);if(gear){gear.hidden=kind!=='home'&&deviceKind()==='desktop';if(CHROME_VIEW)reportChromeLayout();}}syncFeedFilter();}
  mountVideoHome();syncVideoCommentsTabs(kind);
  if(kind==='video'&&key!==routeKey)scheduleVideoAlign();
  else{const toolbar=$('.video-toolbar-container');if(toolbar)toolbar.style.removeProperty('margin-top');}
  mountHomeBanner();
  compactHomeFeed(addedCards);syncPrewarmBadges();
  if(!shadow)return;
  if(CHROME_VIEW&&swipeOn!==(kind==='swipe'))setSwipeActive(kind==='swipe');
  syncVideoLink();syncVideoHome(kind==='video',routeArrived);if(kind!==reportedRoute){reportedRoute=kind;native('navigation-state',{action:'route',route:kind});}
  const formerRoute=$('nav a[aria-current=page]',shadow);
  $$('nav a[data-route]',shadow).forEach(a=>{
    if(a.dataset.route===(kind==='home'&&typeof swipe!=='undefined'&&swipe?'swipe':kind))a.setAttribute('aria-current','page');else a.removeAttribute('aria-current');
  });
  const currentRoute=$('nav a[aria-current=page]',shadow);if(routeArrived&&currentRoute&&currentRoute!==formerRoute)slideRouteIndicator(formerRoute,currentRoute);syncRouteRefreshLabels();
  if(key!==routeKey){
    routeKey=key;native('navigation-state',{action:'read'});
    if(kind==='video'&&PAGE_VIEW)reportTabInfo();
    else if(kind!=='video')cancelVideoLoading();
    const query=new URLSearchParams(location.search).get('keyword');
    if(query!==null)$('.search input',shadow).value=query;
  }
}
function mountHomeBanner(){
  if(pageKind()!=='home')return;
  const banner=$('.bili-header__banner')||$('.bili-header .bili-banner');if(!banner)return;
  banner.dataset.bsBanner='true';document.documentElement.dataset.bsBannerUnderlap='false';
  // Reveal only the banner's header ancestors, not the duplicate webpage toolbar.
  for(let host=banner.parentElement;host&&host.matches('.bili-header,#biliMainHeader,#bili-header-container,#internationalHeader,.international-header');host=host.parentElement){
    host.dataset.bsBannerHost='true';
  }
  if(!$('.bs-banner-brand',banner)){
    const brand=document.createElement('span');brand.className='bs-banner-brand';
    brand.setAttribute('aria-label','Bili Space');brand.innerHTML='Bili <b>Space</b>';banner.append(brand);
  }
  // Native animated layers and handlers remain untouched. Static overseas banners get a subtle fallback.
  if(!banner.dataset.bsMotion){
    banner.dataset.bsMotion=$('.animated-banner,video,canvas',banner)?'native':'static';
    if(banner.dataset.bsMotion==='static'){
      let frame;
      banner.addEventListener('pointermove',e=>{
        if(e.pointerType!=='mouse'||matchMedia('(prefers-reduced-motion: reduce)').matches)return;
        cancelAnimationFrame(frame);frame=requestAnimationFrame(()=>{const r=banner.getBoundingClientRect();banner.style.setProperty('--bs-banner-x',(((e.clientX-r.left)/r.width-.5)*12).toFixed(2)+'px');});
      },{passive:true});
      banner.addEventListener('pointerleave',()=>{cancelAnimationFrame(frame);banner.style.setProperty('--bs-banner-x','0px');});
    }
  }
}
// Avoid invalidating styles on cards whose markers haven't changed.
const setData=(el,key,value)=>{if(el.dataset[key]!==value)el.dataset[key]=value;};
const skeletonSince=new WeakMap();let stuckCheckTimer=0,nextSkeletonCheck=Infinity;
function homeFeedActive(){return pageKind()==='home'&&!document.documentElement.dataset.bsSwipe;}
function compactHomeFeed(addedCards){
  if(!homeFeedActive())return;
  // A later batch may be the first pass after an older skeleton's three-second deadline.
  if(Date.now()>=nextSkeletonCheck)addedCards=null;
  if(!addedCards)nextSkeletonCheck=Infinity;
  const channelButton=$('.header-channel .header-channel-fixed-arrow');
  if(channelButton&&!channelButton.hasAttribute('aria-expanded')){
    channelButton.setAttribute('role','button');channelButton.tabIndex=0;
    channelButton.setAttribute('aria-label','展开分区');channelButton.setAttribute('aria-expanded','false');
  }
  if(addedCards)for(const card of addedCards)markAds(card);
  else markAds();
  const inners=[],grids=[];
  for(const layout of $$('.bili-feed4-layout')){
    const feeds=$$('.feed2',layout);
    const hosts=feeds.length?feeds:$$('.recommended-container_floor-aside,.recommended-container_overseas',layout);
    for(const host of hosts){
      setData(host,'bsFeed','grid');grids.push(host);
      setData(host,'bsPrefetch',String(!navigator.connection?.saveData));
      const cards=addedCards?addedCards.filter(card=>host.contains(card)):$$(FEED_CARD,host);
      for(const card of cards){
        // A promotion may itself contain video-card markup; never flatten its clipping box.
        if(PREFS.hideAds&&card.closest('[data-bs-ad=true]'))continue;
        const sentinel=card.closest('.load-more-anchor');
        if(sentinel){setData(sentinel,'bsFeed','sentinel');continue;}
        // Keep Vue-owned nodes and their event handlers; flatten layout boxes only.
        const outer=card.parentElement.closest(FEED_CARD);
        if(outer&&host.contains(outer))continue;
        const inner=card.matches('.bili-video-card')?null:$('.bili-video-card',card);inners.push([card,inner]);
        for(let p=card.parentElement;p&&p!==host;p=p.parentElement)setData(p,'bsFeed','wrapper');
      }
    }
  }
  // Read before enabling container queries on new cards. Interleaving these reads with
  // data-bs-feed or data-bs-empty writes can force layout for each card in Chromium.
  const emptyCards=inners.map(([,inner])=>!!inner&&getComputedStyle(inner).display==='none');
  // 一直停在灰色骨架的卡片（多半是被净化掉内容的广告位，B 站永远不会再填它）：3 秒后还是空的就收起来，不留灰块
  const now=Date.now();let pending=false;
  for(let i=0;i<inners.length;i++){
    const [card]=inners[i];setData(card,'bsFeed','card');
    if(emptyCards[i])setData(card,'bsEmpty','true');else if(card.dataset.bsEmpty)delete card.dataset.bsEmpty;
    const filled=!!card.querySelector('a[href]:not([href="javascript:;"]),img[src]:not([src=""])');
    if(filled){if(card.dataset.bsStuck)delete card.dataset.bsStuck;skeletonSince.delete(card);continue;}
    if(!skeletonSince.has(card))skeletonSince.set(card,now);
    const deadline=skeletonSince.get(card)+3000;
    if(now>=deadline)setData(card,'bsStuck','true');
    else{nextSkeletonCheck=Math.min(nextSkeletonCheck,deadline);pending=true;}}
  if(pending){clearTimeout(stuckCheckTimer);stuckCheckTimer=setTimeout(compactHomeFeed,3100);}
  filterHomeCards(inners.map(([card])=>card));
  for(const host of grids)wakeHomeLoader(host);
  if(!navigator.connection?.saveData)eagerNearbyCovers();
}
// ---- 推荐过滤（规则在 bridge.js 的 feedFilter）----
// 接口拿到的卡片在进页面前就筛过；服务器直出的头几张、设置改动后已经在页面上的，在这里按同一套规则收起。
let feedRulesKey='';
function applyFeedFilter(){
  if(typeof feedFilter==='undefined'||!PAGE_VIEW)return;feedFilter.setPrefs(PREFS);
  const key=JSON.stringify([PREFS.feedOnlyFollow,PREFS.feedHideWatched,PREFS.watchedBadge,PREFS.feedMinPlay,PREFS.feedMinDuration,PREFS.feedMinFans,PREFS.feedBlockUps,PREFS.feedBlockWords]);
  if(key===feedRulesKey)return;const first=!feedRulesKey;feedRulesKey=key;if(!first&&pageKind()==='home')compactHomeFeed();
  if(pageKind()==='home'&&(PREFS.feedHideWatched||PREFS.watchedBadge!==false))importWatched();
}
function readFeedCard(card){
  const link=card.querySelector('a[href*="/video/BV"]'),bvid=link?.getAttribute('href').match(/BV\w{10}/)?.[0]||'';
  const live=!!card.querySelector('a[href*="live.bilibili.com"]'),known=feedFilter.known.get(bvid);if(known)return known;
  const text=q=>card.querySelector(q)?.textContent.trim()||'',owner=card.querySelector('a[href*="space.bilibili.com/"]');
  if(!bvid&&!card.querySelector('a[href]:not([href="javascript:;"])'))return null;
  const stats=text('.bili-video-card__stats--item');
  return {bvid,video:!!bvid,title:card.querySelector('.bili-video-card__info--tit[title],.title[title]')?.getAttribute('title')||text('.bili-video-card__info--tit')||text('.title'),
    name:text('.bili-video-card__info--author')||text('.bili-live-card__info--uname')||(live?[...card.querySelectorAll('p[title]')].at(-1)?.getAttribute('title')||'':''),
    mid:Number(owner?.getAttribute('href').match(/space\.bilibili\.com\/(\d+)/)?.[1])||0,play:bvid&&stats?feedFilter.number(stats):null,duration:feedFilter.seconds(text('.bili-video-card__stats__duration')),
    followed:/已关注/.test(text('.bili-video-card__info--icon-text'))};
}
// 追加卡片时只把新卡片交进来：粉丝数还在查的时候，后面几批里待定的卡片也记下来，查完一起再看一遍。
// 查过还是没有的 UP 主由 feedFilter 记着（和首页接口、精选共用），10 分钟内 reason 直接放行，不再是待定；以前查完立刻再查，一直请求下去
let askingCardFans=false;const cardsAwaitingFans=new Set();
function filterHomeCards(cards){
  if(typeof feedFilter==='undefined')return;
  const active=feedFilter.active(),badge=PREFS.watchedBadge!==false,watched=badge||active?feedFilter.watched():{},unknown=[];
  for(const card of cards){
    const item=active||badge?readFeedCard(card):null,why=item&&active?feedFilter.reason(item,{at:watched}):'';
    if(why==='pending'){unknown.push(item.mid);cardsAwaitingFans.add(card);}else cardsAwaitingFans.delete(card);
    if(why&&why!=='pending')setData(card,'bsFiltered',why);else if(card.dataset.bsFiltered)delete card.dataset.bsFiltered;
    if(badge&&item?.bvid&&watched[item.bvid])setData(card,'bsSeen','true');else if(card.dataset.bsSeen)delete card.dataset.bsSeen;
  }
  if(unknown.length&&!askingCardFans){askingCardFans=true;feedFilter.learnFans(unknown).finally(()=>{askingCardFans=false;const again=[...cardsAwaitingFans].filter(c=>c.isConnected);cardsAwaitingFans.clear();filterHomeCards(again);});}
}
// 看过的标准：看了一分钟，或者看了一半。登录后顺便把历史记录里最近的也算上（手机上看过的）。
function watchWatched(){
  if(!PAGE_VIEW)return;
  setInterval(()=>{if(pageKind()!=='video'||document.hidden)return;const v=playbackVideo(),id=location.pathname.match(/\/video\/(BV\w{10})/)?.[1];if(id&&v&&!v.paused)markIfWatched(id,v);},5000);
  // 别的视图（比如视频标签）把看过、不想看写进同一个 localStorage 时，首页会收到 storage 事件。追加卡片时只看新卡片，所以这时整页重跑一次
  window.addEventListener('storage',e=>{if((e.key===null||e.key==='bs-watched'||e.key==='bs-feed-hidden')&&homeFeedActive())scheduleScan();});
}
function markIfWatched(id,v){if(typeof feedFilter!=='undefined'&&Number.isFinite(v.duration)&&v.currentTime>=Math.min(60,v.duration*.5))feedFilter.markWatched([id]);}
async function importWatched(){
  const last=Number(localStorage.getItem('bs-watched-import'))||0;if(Date.now()-last<30*60000||!swipeCookie('DedeUserID'))return;localStorage.setItem('bs-watched-import',String(Date.now()));
  let url='https://api.bilibili.com/x/web-interface/history/cursor?ps=30&type=archive',added=0;
  for(let i=0;i<4;i++){const j=await swipeApi(url),list=j?.data?.list||[];if(!list.length)break;
    added+=feedFilter.markWatched(list.filter(x=>x.progress===-1||x.progress>=60||x.duration&&x.progress>=x.duration*.5).map(x=>x.history?.bvid||''));
    const c=j.data.cursor;if(!c?.view_at)break;url=`https://api.bilibili.com/x/web-interface/history/cursor?ps=30&type=archive&max=${c.max}&view_at=${c.view_at}&business=${c.business||'archive'}`;}
  if(added&&pageKind()==='home')compactHomeFeed();
}
// ---- 首页壁纸：图片压到 2560 宽以内存在本机 IndexedDB（顶栏里的设置和首页同一个站点，读得到同一份）----
function wallpaperStore(mode,value){return new Promise((ok,fail)=>{const open=indexedDB.open('bs-wallpaper',1);open.onupgradeneeded=()=>open.result.createObjectStore('image');open.onerror=()=>fail(open.error);
  open.onsuccess=()=>{const db=open.result,tx=db.transaction('image',mode),store=tx.objectStore('image'),req=mode==='readonly'?store.get('home'):value?store.put(value,'home'):store.clear();tx.oncomplete=()=>{db.close();ok(req.result);};tx.onerror=()=>{db.close();fail(tx.error);};};});}
let wallpaperShown=0,wallpaperUrl='';
async function applyWallpaper(){
  if(!PAGE_VIEW||location.hostname!=='www.bilibili.com'&&!wallpaperShown)return;const html=document.documentElement,on=Number(PREFS.wallpaper)||0;
  html.style.setProperty('--bs-wallpaper-dim',String(Math.max(0,Math.min(90,Number(PREFS.wallpaperDim)||0))/100));
  if(on===wallpaperShown)return;wallpaperShown=on;let blob=null;if(on)try{blob=await wallpaperStore('readonly');}catch{}
  if(wallpaperShown!==on)return;if(wallpaperUrl){URL.revokeObjectURL(wallpaperUrl);wallpaperUrl='';}
  if(!blob){delete html.dataset.bsWallpaper;html.style.removeProperty('--bs-wallpaper');return;}
  wallpaperUrl=URL.createObjectURL(blob);html.style.setProperty('--bs-wallpaper',`url("${wallpaperUrl}")`);html.dataset.bsWallpaper='true';
}
function chooseWallpaper(){
  if(location.hostname!=='www.bilibili.com'){toast('请先回到首页再换壁纸');return;}
  const input=document.createElement('input');input.type='file';input.accept='image/png,image/jpeg,image/webp,image/avif,image/bmp';
  input.onchange=async()=>{const file=input.files?.[0];if(!file)return;
    try{const image=await createImageBitmap(file),k=Math.min(1,2560/Math.max(image.width,image.height)),c=document.createElement('canvas');c.width=Math.round(image.width*k);c.height=Math.round(image.height*k);c.getContext('2d').drawImage(image,0,0,c.width,c.height);image.close();
      const blob=await new Promise(r=>c.toBlob(r,'image/webp',.88));if(!blob)throw Error();await wallpaperStore('readwrite',blob);update({wallpaper:Math.floor(Date.now()/1000)});renderSettings();toast('壁纸已换好');}
    catch{toast('这张图片打不开，换一张试试');}};
  input.click();
}
async function clearWallpaper(){try{await wallpaperStore('readwrite',null);}catch{}update({wallpaper:0});renderSettings();toast('已恢复默认背景');}
// ---- 直播间的拉黑按钮：点一次变成「确定拉黑？」，再点一次才执行，之后可以撤销 ----
function installLiveBlock(){
  if(!PAGE_VIEW||location.hostname!=='live.bilibili.com')return;const room=location.pathname.match(/^\/(?:blanc\/|h5\/)?(\d+)/)?.[1];if(!room)return;
  let owner=null,tries=0;
  const mount=async()=>{const host=$('#head-info-vm .header-right')||$('#head-info-vm .right-ctnr');if(!host){if(++tries<40)setTimeout(mount,750);return;}
    if($('#bs-live-block'))return;
    owner??=(await swipeApi('https://api.live.bilibili.com/room/v1/Room/get_info?room_id='+room))?.data?.uid;if(!owner||$('#bs-live-block'))return;
    const b=document.createElement('button');b.id='bs-live-block';b.type='button';b.textContent='拉黑主播';b.hidden=PREFS.blacklistButtons===false;let armed=0,done=false;
    b.onclick=async()=>{if(!swipeCookie('DedeUserID')){toast('请先登录 B站');return;}
      if(!done&&!armed){b.textContent='确定拉黑？';armed=setTimeout(()=>{armed=0;b.textContent='拉黑主播';},3000);return;}
      clearTimeout(armed);armed=0;b.disabled=true;const j=await swipeApi('https://api.bilibili.com/x/relation/modify',{fid:owner,act:done?6:5,re_src:11});b.disabled=false;
      if(j?.code===0||!done&&j?.code===22120){done=!done;b.textContent=done?'已拉黑 · 撤销':'拉黑主播';toast(done?'已拉黑这位主播':'已取消拉黑');}else{b.textContent=done?'已拉黑 · 撤销':'拉黑主播';toast(j?.message||'操作失败，请稍后再试');}};
    host.prepend(b);};
  setTimeout(mount,1500);
}
// ---- 我的评论 ----
// 存在 www.bilibili.com 的 IndexedDB；动态、空间等别的站点发的由外壳转给顶栏层来存。
function commentStore(mode,run){return new Promise((ok,fail)=>{const open=indexedDB.open('bs-my-comments',1);open.onupgradeneeded=()=>open.result.createObjectStore('c',{keyPath:'id'});open.onerror=()=>fail(open.error);
  open.onsuccess=()=>{const db=open.result,tx=db.transaction('c',mode),req=run(tx.objectStore('c'));tx.oncomplete=()=>{db.close();ok(req?.result);};tx.onerror=tx.onabort=()=>{db.close();fail(tx.error);};};});}
const cleanComment=c=>c&&/^\d+$/.test(String(c.id))&&c.text?{id:String(c.id),text:String(c.text).slice(0,4000),at:Number(c.at)||0,mid:String(c.mid||''),title:String(c.title||'').slice(0,200),url:/^https:\/\/[a-z.]*bilibili\.com\//.test(c.url||'')?String(c.url).slice(0,500):'',sent:!!c.sent}:null;
// 同一条评论可能先从通知里找到、又在客户端里发过：信息全的留下，不互相覆盖成空的
async function saveComments(list){const rows=list.map(cleanComment).filter(Boolean);if(!rows.length)return;
  await commentStore('readwrite',store=>{for(const row of rows){const get=store.get(row.id);get.onsuccess=()=>{const old=get.result;store.put(old?{...old,...Object.fromEntries(Object.entries(row).filter(([,v])=>v)),sent:old.sent||row.sent}:row);};}});}
function rememberComment(c){saveComments([{...c,sent:true}]).catch(()=>{});}
function installSentComments(){
  if(!PAGE_VIEW||typeof sentComment==='undefined')return;
  sentComment.on(c=>{const title=document.title.replace(/[-_]\s*(?:哔哩哔哩|bilibili).*$/i,'').trim(),value={...c,mid:c.mid||swipeCookie('DedeUserID'),title,url:location.origin+location.pathname+'#reply'+c.id};
    if(location.hostname==='www.bilibili.com')rememberComment(value);else native('comment-posted',{value});});
}
let commentSync=null;
// 通知里的条目：收到的赞直接带着评论原文；回复我的里，target 是我被回复的那条（空的话就是我的楼主评论）
function commentsFromFeeds(kind,data,mid){
  const at=x=>Number(x)||0,link=(item,id)=>{let u=String(item.uri||'');if(!/^https:/.test(u))return '';u=u.split('#')[0];return id?u+'#reply'+id:u;};
  if(kind==='like')return (data?.total?.items||[]).filter(x=>x.item?.type==='reply').map(x=>({id:x.item.item_id,text:x.item.title||x.item.desc,at:at(x.item.ctime),title:x.item.detail_name||'',url:link(x.item,x.item.item_id),mid}));
  return (data?.items||[]).filter(x=>x.item?.type==='reply').map(x=>{const i=x.item,own=i.target_reply_content&&at(i.target_id)?[i.target_id,i.target_reply_content]:[i.root_id||i.target_id,i.root_reply_content||i.title];
    return {id:own[0],text:own[1],at:0,title:i.root_reply_content&&i.title!==own[1]?i.title:'',url:link(i,own[0]),mid};});
}
async function syncComments(mid,tell){
  const key='bs-comments-synced:'+mid,done=localStorage.getItem(key)==='1';let found=0,whole=true;
  for(const kind of ['like','reply']){let cursor=null;
    for(let page=0;page<80;page++){
      const q=new URLSearchParams({platform:'web',build:'0',mobi_app:'web'});if(cursor){q.set('id',cursor.id);q.set(kind+'_time',cursor.time);}
      const j=await swipeApi(`https://api.bilibili.com/x/msgfeed/${kind}?${q}`);if(j?.code!==0){whole=false;break;}
      const rows=commentsFromFeeds(kind,j.data,mid).map(cleanComment).filter(Boolean),have=new Set((await commentStore('readonly',s=>s.getAllKeys()))||[]),fresh=rows.filter(r=>!have.has(r.id));
      await saveComments(rows);found+=fresh.length;tell(found);
      const next=kind==='like'?j.data?.total?.cursor:j.data?.cursor;
      if(!next||next.is_end||done&&rows.length&&!fresh.length)break;cursor=next;if(page===79)whole=false;await new Promise(r=>setTimeout(r,260));
    }}
  if(whole)localStorage.setItem(key,'1');return {found,whole};
}
function renderMyComments(panel){
  const list=$('#mc-list',panel),status=$('#mc-status',panel),query=$('#mc-query',panel);let all=[],shown=60,timer;
  if(location.hostname!=='www.bilibili.com'){status.textContent='请回到首页再打开这一页';return;}
  const mid=swipeCookie('DedeUserID');if(!mid){status.textContent='登录后可以查看';return;}
  const draw=()=>{const words=query.value.trim().toLowerCase(),rows=words?all.filter(c=>(c.text+' '+c.title).toLowerCase().includes(words)):all;list.replaceChildren();
    for(const c of rows.slice(0,shown)){const row=document.createElement(c.url?'a':'div');row.className='mc-row';if(c.url){row.href=c.url;row.addEventListener('click',e=>{e.preventDefault();closeSettings();if(CHROME_VIEW)native('navigate',{url:c.url});else location.href=c.url;});}
      const text=document.createElement('p'),meta=document.createElement('small');text.textContent=c.text;meta.textContent=[c.at?new Date(c.at*1000).toLocaleDateString('zh-CN'):'',c.title].filter(Boolean).join(' · ')||'打开看看';row.append(text,meta);list.append(row);}
    if(rows.length>shown){const more=document.createElement('button');more.type='button';more.className='link';more.textContent=`再显示一些（还有 ${rows.length-shown} 条）`;more.onclick=()=>{shown+=100;draw();};list.append(more);}
    if(!rows.length){const empty=document.createElement('p');empty.className='mc-empty';empty.textContent=words?'没有找到':commentSync?'正在从通知里找…':'还没有记录';list.append(empty);}};
  const load=async()=>{all=((await commentStore('readonly',s=>s.getAll()))||[]).filter(c=>!c.mid||c.mid===mid).sort((a,b)=>BigInt(b.id)>BigInt(a.id)?1:-1);/* 评论编号按时间递增；从回复里找回的没有日期，按编号排也不会乱 */if(list.isConnected)draw();};
  const say=text=>{const el=shadow&&$('#mc-status',shadow);if(el)el.textContent=text;};
  query.addEventListener('input',()=>{clearTimeout(timer);timer=setTimeout(()=>{shown=60;draw();},120);});
  load().then(()=>{if(!commentSync)commentSync=syncComments(mid,n=>{say(n?`正在从通知里找，新找到 ${n} 条…`:'正在从通知里找…');}).finally(()=>{commentSync=null;});
    commentSync.then(async r=>{await load();say(`共 ${all.length} 条${r.whole?'':'，部分通知没读完，稍后再打开会接着找'}`);}).catch(()=>say(`共 ${all.length} 条`));}).catch(()=>{status.textContent='读不到本地记录';});
}
function setFloatingChannels(panel,open){
  const button=panel?.querySelector('.header-channel-fixed-arrow');if(!button)return;
  panel.dataset.bsExpanded=String(open);
  button.setAttribute('aria-expanded',String(open));button.setAttribute('aria-label',open?'收起分区':'展开分区');
}
function installFloatingChannels(){
  if(!PAGE_VIEW)return;
  function toggle(event){
    const button=event.target.closest?.('.header-channel .header-channel-fixed-arrow');
    if(button&&PREFS.showChannels&&pageKind()==='home'){
      event.preventDefault();const panel=button.closest('.header-channel-fixed');
      setFloatingChannels(panel,panel?.dataset.bsExpanded!=='true');
    }
  }
  document.addEventListener('click',event=>{
    const open=$('.header-channel-fixed[data-bs-expanded=true]');
    if(open&&!open.contains(event.target))setFloatingChannels(open,false);
    toggle(event);
  });
  document.addEventListener('keydown',event=>{
    if(!event.repeat&&['Enter',' '].includes(event.key))toggle(event);
    if(event.key==='Escape')setFloatingChannels($('.header-channel-fixed[data-bs-expanded=true]'),false);
  });
}
// 「加载更多」的锚点离视口多近，由 IntersectionObserver 在排版之后告诉我们。刚改完卡片就读它的位置会逼浏览器同步重新排版，
// 这是首页往下翻时我们自己代码里最大的一块开销（8 秒滚动里约 140 ms）。锚点变近时补一次唤醒，和以前每次扫描时检查的效果一样。
const homeAnchorState=new WeakMap();let homeAnchorWatch=null;
function homeAnchorNear(anchor,host){
  if(typeof IntersectionObserver!=='function'){const r=anchor.getBoundingClientRect();return anchor.isConnected&&r.height>0&&r.bottom>0&&r.bottom<innerHeight+180;}
  homeAnchorWatch??=new IntersectionObserver(entries=>{for(const e of entries){const state=homeAnchorState.get(e.target);if(!state)continue;const was=state.near;
    state.near=e.isIntersecting&&e.boundingClientRect.height>0;if(state.near&&!was&&state.host.isConnected)wakeHomeLoader(state.host);}},{rootMargin:'0px 0px 180px 0px'});
  let state=homeAnchorState.get(anchor);if(!state){state={near:false,host};homeAnchorState.set(anchor,state);homeAnchorWatch.observe(anchor);}
  return anchor.isConnected&&state.near;
}
// 往下 1.5 屏以内的封面提前加载（不等 B 站的懒加载）。位置同样交给 IntersectionObserver，不在改完卡片后逐张读位置。
const coverWatched=new WeakSet();let coverWatch=null;
function eagerNearbyCovers(){
  const covers=$$('.bili-feed4-layout [data-bs-feed=card] img[loading=lazy]');
  if(typeof IntersectionObserver!=='function'){let budget=12;for(const img of covers){if(!budget)break;const r=img.getBoundingClientRect();if(r.top>=innerHeight*2.5)break;if(r.bottom>=0){img.loading='eager';img.decoding='async';if(r.top>innerHeight)img.fetchPriority='low';budget--;}}return;}
  coverWatch??=new IntersectionObserver(entries=>{for(const e of entries){if(!e.isIntersecting)continue;const img=e.target;coverWatch.unobserve(img);
    if(img.getAttribute('loading')==='lazy'){img.setAttribute('loading','eager');img.decoding='async';if(e.boundingClientRect.top>innerHeight)img.fetchPriority='low';}}},{rootMargin:'0px 0px 150% 0px'});
  for(const img of covers)if(!coverWatched.has(img)){coverWatched.add(img);coverWatch.observe(img);}
}
function wakeHomeLoader(host){
  if(!PREFS.hideAds||navigator.connection?.saveData)return;
  const anchor=$('.load-more-anchor',host);if(!anchor)return;
  const near=()=>homeAnchorNear(anchor,host);
  if(!near())return;
  const key=location.href+':'+$$('.bili-video-card a[href*="/video/"],.floor-single-card:not(.floor-skeleton)',host).length;
  if(key===homeLoadWakeKey)return;
  homeLoadWakeKey=key;clearTimeout(homeLoadWakeTimer);clearTimeout(homeLoadRetryTimer);
  // Current Bili pagination checks geometry on scroll, not only IntersectionObserver.
  // Recheck after layout without scrolling the viewport or duplicating its API/controller.
  const wake=()=>{if(pageKind()==='home'&&PREFS.hideAds&&!navigator.connection?.saveData&&near()){
    host.dataset.bsPrefetchWakes=String(Number(host.dataset.bsPrefetchWakes||0)+1);window.dispatchEvent(new Event('scroll'));
  }};
  homeLoadWakeTimer=setTimeout(()=>{wake();homeLoadRetryTimer=setTimeout(()=>{if(key===homeLoadWakeKey)wake();},1200);},450);
}

// Existing headerBack preference remains compatible with previously saved settings.
const CATEGORIES=[['番剧','https://www.bilibili.com/anime/'],['国创','https://www.bilibili.com/guochuang/'],['漫画','https://manga.bilibili.com/'],['直播','https://live.bilibili.com/'],['动画','https://www.bilibili.com/v/douga/'],['游戏','https://www.bilibili.com/v/game/'],['音乐','https://www.bilibili.com/v/music/'],['舞蹈','https://www.bilibili.com/v/dance/'],['鬼畜','https://www.bilibili.com/v/kichiku/'],['知识','https://www.bilibili.com/v/knowledge/'],['科技','https://www.bilibili.com/v/tech/'],['美食','https://www.bilibili.com/v/food/'],['生活','https://www.bilibili.com/v/life/'],['影视','https://www.bilibili.com/v/cinephile/'],['电影','https://www.bilibili.com/movie/'],['电视剧','https://www.bilibili.com/tv/'],['纪录片','https://www.bilibili.com/documentary/'],['专栏','https://www.bilibili.com/read/home']];
let primaryNavMotion;
/* Opening the channel list pushes the main nav out to the right as the channels slide in from the left, and closing reverses it. */
function setPrimaryNavHidden(nav,hide,instant){
  const shown=!nav.hidden&&nav.dataset.leaving!=='true';if(shown===!hide)return;
  const from=primaryNavMotion?{opacity:getComputedStyle(nav).opacity,translate:getComputedStyle(nav).translate||'0px 0px'}:null;primaryNavMotion?.cancel();primaryNavMotion=null;delete nav.dataset.leaving;
  if(instant||!nav.animate||headerMotionReduced()){nav.hidden=hide;return;}
  if(hide){nav.dataset.leaving='true';const m=primaryNavMotion=nav.animate([from||{opacity:1,translate:'0px 0px'},{opacity:0,translate:'12px 0px'}],{duration:180,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});m.playbackRate=CATEGORY_SPEED;m.onfinish=()=>{if(primaryNavMotion!==m)return;nav.hidden=true;delete nav.dataset.leaving;m.cancel();primaryNavMotion=null;};}
  else{nav.hidden=false;const m=primaryNavMotion=nav.animate([from||{opacity:0,translate:'12px 0px'},{opacity:1,translate:'0px 0px'}],{duration:320,easing:'cubic-bezier(.32,.72,0,1)'});m.playbackRate=CATEGORY_SPEED;m.onfinish=()=>{if(primaryNavMotion===m)primaryNavMotion=null;};}
}
let headerSettleTimer;
// The current nav item only offers refresh 1.5s after the header last moved, and only once the pointer moves again.
function settleHeader(ms=1500){const left=shadow&&$('.header-left',shadow);if(!left)return;left.dataset.settling='true';clearTimeout(headerSettleTimer);headerSettleTimer=setTimeout(()=>{const release=()=>{delete left.dataset.settling;};left.addEventListener('pointermove',release,{once:true});},ms);}
// Samples an underdamped spring: `step` settles 0→1 with overshoot, `kick` starts and ends at rest and swings around 0 (peak 1).
function springCurve(stiffness,damping,steps=60){
  const w=Math.sqrt(stiffness),z=Math.min(.95,damping/(2*w)),wd=w*Math.sqrt(1-z*z),decay=t=>Math.exp(-z*w*t);
  let end=.1;while(end<4&&decay(end)>.003)end+=.02;
  const at=i=>i/steps*end,raw=[...Array(steps+1).keys()].map(i=>decay(at(i))*Math.sin(wd*at(i))),peak=Math.max(...raw.map(Math.abs))||1;
  return{duration:Math.round(end*1000),step:[...Array(steps+1).keys()].map(i=>{const t=at(i);return i===steps?1:1-decay(t)*(Math.cos(wd*t)+z*w/wd*Math.sin(wd*t));}),kick:raw.map((v,i)=>i===steps?0:v/peak)};
}
// Pointer-leave flourishes for the Windows caption buttons; each glyph ends exactly where it started.
const WINDOW_LEAVE_MOTION={
  close(svg,button,from=0){
    // A replay picks the spin up from the current angle and still lands on a whole turn.
    const to=from+1080+((360-from%360)%360),timing={duration:1350,easing:'cubic-bezier(.07,.83,.16,1)'};
    svg.animate([{transform:`rotate(${from}deg)`,filter:'blur(.8px)'},{filter:'blur(.45px)',offset:.3},{transform:`rotate(${to}deg)`,filter:'blur(0px)'}],timing);
    // Trailing copies lag by an angle that shrinks with progress, so the smear tightens as the spin slows.
    for(const [lag,alpha] of [[30,.5],[60,.3],[90,.16],[120,.07]]){
      const ghost=svg.cloneNode(true);ghost.classList.add('motion-ghost');ghost.setAttribute('aria-hidden','true');button.append(ghost);
      ghost.animate([{transform:`rotate(${from-lag}deg)`,opacity:alpha,filter:'blur(1.1px)'},{opacity:alpha*.35,offset:.32},{opacity:0,offset:.62},{transform:`rotate(${to}deg)`,opacity:0,filter:'blur(0px)'}],timing).finished.catch(()=>{}).finally(()=>ghost.remove());
    }
  },
  maximize(svg){
    const {duration,step,kick}=springCurve(240,10),n=kick.length-1;
    svg.animate(step.map((v,i)=>{const k=kick[i],lead=kick[Math.min(n,i+4)],s=1+k*.2;return{transform:`rotate(${v*90}deg) scale(${s*(1+lead*.14)},${s*(1-lead*.14)})`};}),{duration:duration+120});
  },
  minimize(svg,button,from,e){
    const path=svg.querySelector('path'),r=svg.getBoundingClientRect();
    if(!path||!r.width||!CSS.supports?.('d','path("M0 0")')){const {duration,kick}=springCurve(300,9);svg.animate(kick.map(k=>({transform:`translateY(${k*3}px) scale(${1+k*.5},${1-k*.3})`})),{duration});return;}
    // The line is a rubber band the pointer drags as it leaves: the near end stretches and the middle bows toward it, then it springs back.
    const k=16/r.width,mx=(e.clientX-r.left)*k-8,my=(e.clientY-r.top)*k-8,len=Math.hypot(mx,my)||1,ux=mx/len,uy=my/len,f=n=>n.toFixed(2);
    const shape=p=>{const x1=3+ux*p*(ux>0?.8:2.8),x2=13+ux*p*(ux>0?2.8:.8),y=8+uy*p*.9;return{d:`path("M${f(x1)} ${f(y)}Q${f(8+ux*p*1.8)} ${f(8+uy*p*5.5)} ${f(x2)} ${f(y)}")`};};
    const grab=130,{duration,step}=springCurve(380,7),total=grab+duration,a=grab/total;
    const frames=[{...shape(0),offset:0,easing:'cubic-bezier(.2,.9,.35,1)'},{...shape(1),offset:a},...step.slice(1).map((v,i)=>({...shape(1-v),offset:a+(1-a)*(i+1)/(step.length-1)}))];
    path.animate(frames,{duration:total});
  }
};
// 右上角的最大化按钮跟着窗口状态换形态。Windows 问原生程序（IsZoomed），Mac/Linux 看窗口是不是铺满了屏幕。
// 第一次拿到状态时不放动画，之后每次变化都放。
let windowMaximized=null;
function setWindowMaximized(on){
  on=!!on;if(on===windowMaximized)return;const first=windowMaximized===null;windowMaximized=on;
  const b=shadow&&$('.window-actions [data-window=maximize]',shadow);if(!b)return;
  if(first)b.dataset.instant='';b.dataset.maximized=String(on);const label=on?'还原':'最大化';b.setAttribute('aria-label',label);b.title=label;
  if('instant' in b.dataset)setTimeout(()=>delete b.dataset.instant,50);
}
let windowStateTimer=0;
function syncWindowState(delay=0){clearTimeout(windowStateTimer);windowStateTimer=setTimeout(()=>{
  if(NATIVE_PLATFORM==='windows')native('window',{action:'state'});else setWindowMaximized(outerWidth>=screen.availWidth-2&&outerHeight>=screen.availHeight-2);},delay);}
window.__bsWindowState=on=>setWindowMaximized(on);
function windowLeaveMotion(e,button){
  const svg=button.querySelector('svg:not(.motion-ghost)'),play=WINDOW_LEAVE_MOTION[button.dataset.window];
  if(e.pointerType!=='mouse'||!play||!svg?.animate||headerMotionReduced())return;
  // Every leave replays from the top; the close spin continues from wherever it currently points.
  const m=getComputedStyle(svg).transform.match(/matrix\(([^,]+),([^,]+)/),angle=m?(Math.atan2(+m[2],+m[1])*180/Math.PI+360)%360:0;
  svg.getAnimations({subtree:true}).forEach(a=>a.cancel());button.querySelectorAll('.motion-ghost').forEach(g=>g.remove());
  play(svg,button,Math.round(angle),e);
}
let categoryLinkMotion=[],categoryHoldTimer,categoryNavTimer=0;
// Keeps the strip visible while links leave on their own; the CSS fade would otherwise hide them after 180ms.
function holdCategoryStrip(links,hold){clearTimeout(categoryHoldTimer);links.style.opacity=hold?'1':'';links.style.transform=hold?'none':'';links.style.transition=hold?'none':'';}
// Rare collapse: one channel snags, strains toward the trigger like rubber, snaps free the wrong way, hangs out there, then dashes home.
function stuckCategoryFrames(dx,dy){
  const side=dx<=0?1:-1,out=side*150;
  return[
    {transform:'none',easing:'linear'},
    {transform:'translate(0px,0px) rotate(0deg)',offset:.08},
    {transform:`translate(${-side*2}px,0px) rotate(${-side*4}deg)`,offset:.12},{transform:`translate(${side*2}px,0px) rotate(${side*3}deg)`,offset:.16},
    {transform:`translate(${-side*3}px,0px) rotate(${-side*5}deg)`,offset:.2},{transform:`translate(${side}px,0px) rotate(${side*2}deg)`,offset:.24},
    {transform:`translate(${-side*4}px,0px) rotate(${-side*6}deg)`,offset:.28,easing:'cubic-bezier(.3,0,.7,1)'},
    {transform:`translate(${(dx*.14).toFixed(1)}px,${(dy*.14).toFixed(1)}px) scale(1.75,.62)`,offset:.46,easing:'cubic-bezier(.15,0,.2,1)'},
    {transform:`translate(${out*.35}px,-2px) rotate(${-side*14}deg) scale(.86,1.18)`,offset:.52,easing:'cubic-bezier(.1,.7,.3,1)'},
    {transform:`translate(${out}px,-6px) rotate(${-side*26}deg) scale(.9)`,offset:.64,opacity:1,easing:'ease-in-out'},
    {transform:`translate(${out*.96}px,-2px) rotate(${-side*18}deg) scale(.92)`,offset:.72,easing:'ease-in-out'},
    {transform:`translate(${out}px,-5px) rotate(${-side*22}deg) scale(.9)`,offset:.78,easing:'cubic-bezier(.3,1.6,.6,1)'},
    {transform:`translate(${out*.97}px,-3px) rotate(${side*10}deg) scale(1.12,.9)`,offset:.83,opacity:1,easing:'cubic-bezier(.6,0,.9,.4)'},
    {transform:`translate(${((out+dx)/2).toFixed(1)}px,${(dy/2).toFixed(1)}px) rotate(0deg) scale(1.7,.68)`,offset:.93,opacity:.85,filter:'blur(1.5px)'},
    {transform:`translate(${dx.toFixed(1)}px,${dy.toFixed(1)}px) scale(.25,.45)`,opacity:0,filter:'blur(4px)'}
  ];
}
// The whole channel-strip choreography plays at 1.14x; timers that wait for it are divided by the same rate.
const CATEGORY_SPEED=1.14;
function animateCategoryLinks(links,open){
  categoryLinkMotion.forEach(m=>m.cancel());categoryLinkMotion=[];holdCategoryStrip(links,false);
  if(!links.animate||headerMotionReduced())return;
  const items=$$(':scope>a:not([hidden]),:scope>.category-empty',links),dropdown=getComputedStyle(links).position==='fixed';
  const away=d=>dropdown?`translateY(${(d*-14).toFixed(2)}px)`:`translateX(${(d*-34).toFixed(2)}px)`;
  if(open){
    // Each link springs out from the trigger a beat after its left neighbour, overshoots, and wobbles like jelly as it lands.
    const {duration,step,kick}=springCurve(320,11),n=kick.length-1,gap=Math.min(32,420/Math.max(1,items.length));
    const frames=step.map((v,i)=>{const wobble=kick[Math.min(n,i+3)]*.12,s=.7+.3*v;return{transform:`${away(1-v)} scale(${(s*(1+wobble)).toFixed(4)},${(s*(1-wobble)).toFixed(4)})`,opacity:Math.min(1,v*1.8).toFixed(3),filter:`blur(${(Math.max(0,1-v)*6).toFixed(2)}px)`};});
    categoryLinkMotion=items.map((item,i)=>item.animate(frames,{duration,delay:i*gap,fill:'backwards'}));categoryLinkMotion.forEach(m=>m.playbackRate=CATEGORY_SPEED);
  }else{
    // Links wind up away from the trigger, then get sucked into it, stretching on the way; the nearest goes first.
    const trigger=$('.back',shadow),aim=trigger?.getBoundingClientRect(),zoom=headerZoom(),gap=Math.min(24,160/Math.max(1,items.length));
    if(!aim||!items.length)return;
    const tx=aim.left+aim.width/2,ty=aim.top+aim.height/2,stuck=items.length>1&&(categoryEggForced||Math.random()<.01)?Math.floor(Math.random()*items.length):-1;
    holdCategoryStrip(links,true);
    categoryLinkMotion=items.map((item,i)=>{
      const r=item.getBoundingClientRect(),dx=(tx-(r.left+r.width/2))/zoom,dy=(ty-(r.top+r.height/2))/zoom,wind=dx<0?6:-6;
      if(i===stuck)return item.animate(stuckCategoryFrames(dx,dy),{duration:2300,delay:i*gap,fill:'forwards'});
      return item.animate([
        {transform:'none',easing:'cubic-bezier(.3,0,.5,1)'},
        {transform:`translate(${wind}px,0px) scale(1.06,.94)`,offset:.28,easing:'cubic-bezier(.6,0,.9,.5)'},
        {transform:`translate(${(dx*.55).toFixed(1)}px,${(dy*.55).toFixed(1)}px) scale(1.45,.72)`,offset:.72,opacity:.9,filter:'blur(1px)'},
        {transform:`translate(${dx.toFixed(1)}px,${dy.toFixed(1)}px) scale(.25,.45)`,opacity:0,filter:'blur(4px)'}
      ],{duration:300,delay:i*gap,fill:'forwards'});
    });
    categoryLinkMotion.forEach(m=>m.playbackRate=CATEGORY_SPEED);
    const timing=categoryLinkMotion.map(m=>m.effect.getTiming()),last=Math.max(...timing.map(t=>(t.delay||0)+t.duration))/CATEGORY_SPEED;
    categoryHoldTimer=setTimeout(()=>holdCategoryStrip(links,false),last+20);
    // Hand the lane back to the main nav as the last channel is swallowed (for the snag, as it dashes home).
    return Math.max(...timing.map((t,i)=>(t.delay||0)+t.duration*(i===stuck?.97:.8)))/CATEGORY_SPEED;
  }
  return 0;
}
function setCategories(open,keyboard=false){
  if(!shadow)return;
  const trigger=$('.back',shadow),links=$('#header-categories',shadow),lane=$('.nav-lane',shadow),nav=$('.primary-nav',shadow);
  open=Boolean(open&&PREFS.headerBack);
  let navDelay=0;
  if(trigger.getAttribute('aria-expanded')!==String(open)){clearTimeout(categoryNavTimer);categoryNavTimer=0;if(keyboard){categoryLinkMotion.forEach(m=>m.cancel());categoryLinkMotion=[];holdCategoryStrip(links,false);}else navDelay=animateCategoryLinks(links,open)||0;}
  if(!keyboard&&trigger.getAttribute('aria-expanded')!==String(open))settleHeader();trigger.dataset.instant=String(keyboard);trigger.setAttribute('aria-expanded',String(open));links.inert=!open;
  trigger.setAttribute('aria-label',open?'返回主导航':'展开分区');
  $('.header-left',shadow).dataset.categories=String(open);
  // The main nav waits until the channels have been pulled back in, so the two never share the lane.
  const hideNav=open||!$$('a',nav).some(a=>!a.hidden);
  if(!hideNav&&navDelay)categoryNavTimer=setTimeout(()=>{categoryNavTimer=0;if(trigger.getAttribute('aria-expanded')!=='true')setPrimaryNavHidden(nav,false,false);},navDelay);
  else if(hideNav||!categoryNavTimer){clearTimeout(categoryNavTimer);categoryNavTimer=0;setPrimaryNavHidden(nav,hideNav,keyboard);}
  nav.inert=open;
  lane.style.setProperty('--category-space','100%');
  nav.style.transform='none';
  if(keyboard)lane.classList.add('instant');else lane.classList.remove('instant');
}
let playbackSuspended=false,completedVideoKey='',videoLoadTimer,videoWaitTimer,loadFrameOwner,loadFrameHandle;const watchedLoadingVideos=new WeakSet(),videoLoadingEvents=[];
function cancelLoadingFrame(){if(loadFrameOwner?.cancelVideoFrameCallback&&loadFrameHandle!=null)loadFrameOwner.cancelVideoFrameCallback(loadFrameHandle);loadFrameOwner=null;loadFrameHandle=null;}
/* 视频卡片放大过渡：点击卡片时，封面从卡片位置放大成播放窗口；新视频页接住同一画面，等界面就绪后再对齐真实播放器并淡出。
   侧键/顶栏返回或前进时反过来演：播放页离开时把播放器位置交给上一页，上一页把封面从播放器收回卡片；前进再放一次。 */
const CARD_MORPH_KEY='bs-card-morph-v1',CARD_MORPH_RET='bs-card-morph-ret-v1',CARD_MORPH_ACK='bs-card-morph-ack',CARD_MORPH_MS=360,CARD_MORPH_BACK_MS=320,CARD_MORPH_BACK_WAIT=1800,CARD_MORPH_BACK_WINDOW=8000,CARD_MORPH_MAXAGE=15000,CARD_MORPH_RET_MAXAGE=21600000;
const CARD_MORPH_SEL='.bili-video-card,.feed-card,.floor-single-card,.bili-dyn-card-video,.video-page-card-small,.video-page-special-card-small,.video-card';
let cardMorph=null,cardMorphNavigating=false,cardMorphNavTimer=0,cardMorphBack=null;
function cardMorphReduced(){try{return matchMedia('(prefers-reduced-motion: reduce)').matches;}catch{return false;}}
function cardMorphTop(){const v=parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--bs-header-height'));return Number.isFinite(v)?v:58;}
function cardMorphTopFor(width){const w=Math.max(320,width||innerWidth||1240),scale=Math.round(Math.min(1.28,Math.max(1,1+.2*Math.pow(1240/w,2)))*50)/50;return Math.round((w<=800?102:58)*scale);}
function cardMorphDestArea(w,h,top){
  const aw=Math.max(0,w),ah=Math.max(0,h-top);let dw=Math.min(aw*.72,1360),dh=dw*9/16;const maxH=ah*.8;
  if(dh>maxH&&maxH>0){dh=maxH;dw=dh*16/9;}
  dw=Math.max(120,Math.round(dw));dh=Math.max(68,Math.round(dh));
  return {x:Math.round((aw-dw)/2),y:Math.round(top+(ah-dh)/2),w:dw,h:dh};
}
function cardMorphDest(){return cardMorphDestArea(innerWidth,innerHeight,cardMorphTop());}
function cardMorphBv(){try{const m=location.pathname.match(/BV[0-9A-Za-z]{10}/);if(m)return m[0];const q=new URLSearchParams(location.search).get('bvid')||'';return /^BV[0-9A-Za-z]{10}$/.test(q)?q:'';}catch{return '';}}
function cardMorphPageKey(value=location.href){
  try{
    const u=new URL(value,location.href);
    for(const k of ['vd_source','spm_id_from','trackid','from_spmid','share_source','share_medium','share_plat','share_session_id','share_tag','timestamp','unique_k','bbid','ts','spm'])u.searchParams.delete(k);
    return u.origin+u.pathname+u.search+u.hash;
  }catch{return '';}
}
function cardMorphCover(card){
  const imgs=[...card.querySelectorAll('img')].map(img=>({img,r:img.getBoundingClientRect()})).filter(i=>i.r.width>60&&i.r.height>40&&i.r.bottom>0&&i.r.top<innerHeight&&i.r.right>0&&i.r.left<innerWidth);
  if(imgs.length){
    imgs.sort((a,b)=>b.r.width*b.r.height-a.r.width*a.r.height);const img=imgs[0].img;
    const box=img.closest('.bili-video-card__image,.bili-video-card__cover,.video-card__image,.bili-dyn-card-video__cover,.cover-container')||img;
    const br=box.getBoundingClientRect(),ir=img.getBoundingClientRect(),r=(br.width>=60&&br.height>=40)?br:ir;
    const src=img.currentSrc||img.src||'';if(!/^https?:\/\//i.test(src))return null;
    const rad=parseFloat(getComputedStyle(box).borderTopLeftRadius)||8;
    return {src,rect:{x:r.left,y:r.top,w:r.width,h:r.height},radius:Math.min(18,rad)};
  }
  const box=card.querySelector('.bili-video-card__image,.bili-video-card__cover,.bili-dyn-card-video__cover,.cover-container');
  if(box){const bg=getComputedStyle(box).backgroundImage||'',m=bg.match(/url\(["']?(.*?)["']?\)/),r=box.getBoundingClientRect();
    if(m&&m[1]&&/^https?:\/\//i.test(m[1])&&r.width>60&&r.height>40&&r.bottom>0&&r.top<innerHeight)return {src:m[1],rect:{x:r.left,y:r.top,w:r.width,h:r.height},radius:Math.min(18,parseFloat(getComputedStyle(box).borderTopLeftRadius)||8)};}
  return null;
}
function cardMorphHit(a){
  try{
    const u=new URL(a.href,location.href);
    if(u.origin!=='https://www.bilibili.com'||u.username||u.password)return null;
    if(u.href.length>4096)return null;
    let bv='';
    if(/^\/(?:zh-Hans\/)?video\/BV[0-9A-Za-z]{10}\/?$/.test(u.pathname)){bv=(u.pathname.match(/BV[0-9A-Za-z]{10}/)||[])[0]||'';if(!u.pathname.endsWith('/'))u.pathname+='/';}
    else if(/^\/list\/watchlater\/?$/.test(u.pathname)&&/^BV[0-9A-Za-z]{10}$/.test(u.searchParams.get('bvid')||''))bv=u.searchParams.get('bvid')||'';
    else return null;
    if(!bv)return null;
    const card=a.closest(CARD_MORPH_SEL);
    if(!card||!document.documentElement.contains(card))return null;
    const cover=cardMorphCover(card);if(!cover)return null;
    const key=videoLoadingKey(u.href);if(!key)return null;
    const p=u.searchParams.get('p')||'1';
    return {url:u.href,key,bv,p,cover};
  }catch{return null;}
}
function cardMorphRead(key,bv,p){
  try{
    const st=JSON.parse(localStorage.getItem(CARD_MORPH_KEY)||'null');if(!st)return null;
    if(Date.now()-(Number(st.t)||0)>CARD_MORPH_MAXAGE)return null;
    if(st.k===key)return st;
    if(bv&&st.bv===bv&&(st.p||'1')===p)return st;
    return null;
  }catch{return null;}
}
function cardMorphForget(key){
  try{const st=JSON.parse(localStorage.getItem(CARD_MORPH_KEY)||'null');if(st&&(!key||st.k===key||(st.bv&&st.bv===key)))localStorage.removeItem(CARD_MORPH_KEY);}catch{}
}
function cardMorphRetRead(){try{const r=JSON.parse(localStorage.getItem(CARD_MORPH_RET)||'null');return r&&typeof r==='object'?r:null;}catch{return null;}}
function cardMorphNameRet(prefix){try{const n=window.name||'';if(n.startsWith(prefix))return JSON.parse(n.slice(prefix.length));}catch{}return null;}
function cardMorphPlayerRect(){
  const els=document.querySelectorAll('.bpx-player-container,#bilibili-player,.bpx-player-video-wrap,.bpx-player-primary-area');
  for(const el of els){const r=el.getBoundingClientRect();if(r.width<120||r.height<70)continue;if(r.bottom<0||r.top>innerHeight)continue;return {x:r.left,y:r.top,w:r.width,h:r.height};}
  return null;
}
function cardMorphFindCard(bv,p){
  try{
    if(!bv)return null;
    const as=document.querySelectorAll('a[href*="'+bv+'"]');
    for(const a of as){if(a.getRootNode()!==document)continue;const hit=cardMorphHit(a);if(hit&&hit.bv===bv&&(hit.p||'1')===(p||'1'))return hit;}
  }catch{}
  return null;
}
function cardMorphOutClear(){
  if(!cardMorph)return;
  try{cardMorph.anim?.cancel?.();}catch{}
  cardMorph.layer?.remove();cardMorph=null;
}
function cardMorphBackClear(){
  const st=cardMorphBack;if(!st)return;cardMorphBack=null;st.done=true;
  try{clearTimeout(st.timer);clearInterval(st.iv);st.anim?.cancel?.();}catch{}
  st.layer?.remove();
}
function startCardMorph(hit){
  if(cardMorphReduced())return 0;
  cardMorphBackClear();
  const dest=cardMorphDest();
  const st={k:hit.key,bv:hit.bv,p:hit.p,u:hit.url,t:Date.now(),c:hit.cover.src,cr:{x:Math.round(hit.cover.rect.x),y:Math.round(hit.cover.rect.y),w:Math.round(hit.cover.rect.w),h:Math.round(hit.cover.rect.h)},rad:hit.cover.radius||8,from:cardMorphPageKey(),sy:Math.round(scrollY||0)};
  try{localStorage.setItem(CARD_MORPH_KEY,JSON.stringify(st));}catch{}
  try{window.name='bsm1:'+JSON.stringify(st);}catch{}
  const layer=document.createElement('div');layer.id='bs-card-morph';layer.setAttribute('aria-hidden','true');
  layer.innerHTML='<div class="bs-cm-bg"></div><img class="bs-cm-cover" alt="" draggable="false"><div class="bs-cm-spin">'+ICON_TV+'<p>正在打开视频…</p></div>';
  document.documentElement.append(layer);
  const base=layer.getBoundingClientRect(),c=hit.cover.rect,img=layer.querySelector('.bs-cm-cover'),bg=layer.querySelector('.bs-cm-bg');
  img.src=hit.cover.src;
  const from={left:(c.x-base.left)+'px',top:(c.y-base.top)+'px',width:c.w+'px',height:c.h+'px',borderRadius:Math.max(0,Math.min(18,hit.cover.radius||8))+'px'};
  const to={left:(dest.x-base.left)+'px',top:(dest.y-base.top)+'px',width:dest.w+'px',height:dest.h+'px',borderRadius:'12px'};
  for(const k in from)img.style[k]=from[k];
  bg.animate([{opacity:0},{opacity:1}],{duration:Math.max(80,CARD_MORPH_MS-70),easing:'cubic-bezier(.3,0,.2,1)',fill:'forwards'});
  const anim=img.animate([from,to],{duration:CARD_MORPH_MS,easing:'cubic-bezier(.22,1,.36,1)',fill:'forwards'});
  cardMorph={key:hit.key,layer,img,anim};
  anim.finished.catch(()=>{}).then(()=>{if(cardMorph&&cardMorph.layer===layer&&layer.isConnected)layer.classList.add('bs-cm-ready');});
  setTimeout(()=>{if(cardMorph&&cardMorph.layer===layer)cardMorphOutClear();},CARD_MORPH_MAXAGE);
  return CARD_MORPH_MS;
}
function cardMorphIncoming(key){
  if(CHROME_VIEW||!key)return false;
  if($('#bs-video-loading'))return false;
  const p=new URLSearchParams(location.search).get('p')||'1',bv=cardMorphBv();
  const st=cardMorphRead(key,bv,p);if(!st)return false;
  const layer=document.createElement('div');layer.id='bs-video-loading';layer.className='bs-morph';layer.dataset.morph='1';layer.dataset.key=key;
  layer.setAttribute('role','status');layer.setAttribute('aria-live','polite');
  layer.innerHTML='<div class="bs-cm-bg"></div><img class="bs-cm-cover" alt="" draggable="false"><div class="bs-cm-spin">'+ICON_TV+'<p>正在打开视频…</p></div>';
  document.documentElement.append(layer);
  const img=layer.querySelector('.bs-cm-cover');if(st.c)img.src=st.c;
  const base=layer.getBoundingClientRect(),dest=cardMorphDest(),bg=layer.querySelector('.bs-cm-bg');
  const to={left:(dest.x-base.left)+'px',top:(dest.y-base.top)+'px',width:dest.w+'px',height:dest.h+'px',borderRadius:'12px'};
  if(st.hist&&st.cr&&!cardMorphReduced()){
    const from={left:(st.cr.x-base.left)+'px',top:(st.cr.y-base.top)+'px',width:st.cr.w+'px',height:st.cr.h+'px',borderRadius:Math.max(0,Math.min(18,st.rad||8))+'px'};
    for(const k in from)img.style[k]=from[k];
    bg.style.opacity='0';
    try{bg.animate([{opacity:0},{opacity:1}],{duration:Math.max(80,CARD_MORPH_MS-70),easing:'cubic-bezier(.3,0,.2,1)',fill:'forwards'});}catch{}
    let a=null;try{a=img.animate([from,to],{duration:CARD_MORPH_MS,easing:'cubic-bezier(.22,1,.36,1)',fill:'forwards'});}catch{}
    if(a&&a.finished)a.finished.catch(()=>{}).then(()=>{if(layer.isConnected&&!layer.classList.contains('leaving'))layer.classList.add('bs-cm-ready');});
  }else{
    img.style.left=to.left;img.style.top=to.top;img.style.width=to.width;img.style.height=to.height;img.style.borderRadius='12px';
  }
  const cardMorphAck=()=>{try{localStorage.setItem(CARD_MORPH_ACK,JSON.stringify({t:Date.now(),k:key}));}catch{}};
  requestAnimationFrame(()=>requestAnimationFrame(()=>setTimeout(cardMorphAck,70)));
  recordVideoLoading('enter');
  requestAnimationFrame(()=>requestAnimationFrame(()=>{if(layer.isConnected&&!layer.classList.contains('leaving'))layer.classList.add('bs-cm-ready');}));
  clearTimeout(videoLoadingCap);videoLoadingCap=setTimeout(()=>{if($('#bs-video-loading')===layer)finishVideoLoading();},15000);
  return true;
}
function finishCardMorph(layer){
  if(layer.dataset.finishing==='1')return;layer.dataset.finishing='1';
  completedVideoKey=layer.dataset.key||videoLoadingKey();
  clearTimeout(videoWaitTimer);cancelLoadingFrame();clearTimeout(videoLoadTimer);
  recordVideoLoading('exit');
  layer.classList.add('leaving','bs-cm-done');
  cardMorphForget(layer.dataset.key||'');
  const reduced=cardMorphReduced(),img=layer.querySelector('.bs-cm-cover');
  const done=()=>{layer.remove();recordVideoLoading('removed');};
  const fade=()=>{
    if(reduced)return Promise.resolve();
    return layer.animate([{opacity:1},{opacity:0}],{duration:240,easing:'ease-out',fill:'forwards'}).finished.catch(()=>{});
  };
  if(!img||reduced){fade().then(done);return;}
  const base=layer.getBoundingClientRect(),cur=img.getBoundingClientRect(),p=cardMorphPlayerRect();
  let move=Promise.resolve();
  if(p&&cur.width>1&&(Math.abs(cur.left-p.x)+Math.abs(cur.top-p.y)+Math.abs(cur.width-p.w)+Math.abs(cur.height-p.h)>8)){
    const from={left:(cur.left-base.left)+'px',top:(cur.top-base.top)+'px',width:cur.width+'px',height:cur.height+'px',borderRadius:getComputedStyle(img).borderTopLeftRadius};
    const to={left:(p.x-base.left)+'px',top:(p.y-base.top)+'px',width:p.w+'px',height:p.h+'px',borderRadius:'0px'};
    const a=img.animate([from,to],{duration:280,easing:'cubic-bezier(.48,0,.22,1)',fill:'forwards'});
    move=a.finished.catch(()=>{});
  }
  move.then(fade).then(done);
}
function cardMorphIncomingShown(){
  if(CHROME_VIEW||pageKind()!=='video')return;
  const key=videoLoadingKey();if(!key)return;
  const existing=$('#bs-video-loading');
  if(existing&&existing.dataset.morph==='1')return;
  const p=new URLSearchParams(location.search).get('p')||'1',bv=cardMorphBv();
  if(!cardMorphRead(key,bv,p))return;
  if(existing)cancelVideoLoading();
  if(!cardMorphIncoming(key))return;
  requestAnimationFrame(()=>requestAnimationFrame(()=>{
    const l=$('#bs-video-loading');
    if(l&&l.dataset.morph==='1'&&!l.classList.contains('leaving'))finishVideoLoading();
  }));
}
/* 进视频页时收下上一页交来的状态：window.name 能跨域带过（动态页 t.bilibili.com 与视频页不同源），同源时 localStorage 也有一份。 */
function cardMorphIntake(){
  if(CHROME_VIEW)return '';
  const key=videoLoadingKey();if(!key)return '';
  const bv=cardMorphBv();
  const nm=cardMorphNameRet('bsm1:');try{if((window.name||'').startsWith('bsm1:'))window.name='';}catch{}
  if(nm&&typeof nm==='object'&&nm.c&&Date.now()-(Number(nm.t)||0)<=CARD_MORPH_MAXAGE&&nm.k===key&&(!nm.bv||!bv||nm.bv===bv)){
    try{localStorage.setItem(CARD_MORPH_KEY,JSON.stringify(nm));}catch{}
    try{localStorage.setItem(CARD_MORPH_RET,JSON.stringify({k:nm.k,bv:nm.bv||bv,p:nm.p||'1',u:nm.u||location.href,c:nm.c,cr:nm.cr,rad:nm.rad||8,from:nm.from||'',sy:nm.sy||0,vt:Date.now(),bt:0}));}catch{}
    return 'click';
  }
  try{
    const nav=performance.getEntriesByType('navigation')[0];
    if(nav&&nav.type==='back_forward'){
      const ret=cardMorphRetRead();
      if(ret&&ret.c&&ret.cr&&ret.k===key&&Date.now()-(Number(ret.vt)||0)<=CARD_MORPH_RET_MAXAGE&&(!ret.bv||!bv||ret.bv===bv)){
        const st={k:key,bv:ret.bv||bv,p:ret.p||'1',u:ret.u||location.href,t:Date.now(),c:ret.c,cr:ret.cr,rad:ret.rad||8,from:ret.from||'',hist:1};
        try{localStorage.setItem(CARD_MORPH_KEY,JSON.stringify(st));}catch{}
        return 'history';
      }
    }
  }catch{}
  return '';
}
/* 离开视频页：把播放器现在的位置交给下一页（同源写 localStorage，跨域靠 window.name）。 */
function cardMorphLeaveVideo(){
  if(CHROME_VIEW||pageKind()!=='video')return;
  const key=videoLoadingKey();if(!key)return;
  const ret=cardMorphRetRead();if(!ret||!(ret.cr&&ret.c)||!ret.k||ret.k!==key)return;
  const bv=cardMorphBv();
  if(bv&&ret.bv&&bv!==ret.bv)return;
  if(Date.now()-(Number(ret.vt)||0)>CARD_MORPH_RET_MAXAGE)return;
  let pr=cardMorphPlayerRect();const d=cardMorphDest();
  if(!pr||pr.w<120||pr.h<70||pr.x+pr.w<60||pr.y+pr.h<60||pr.x>innerWidth-60||pr.y>innerHeight-60)pr=d;
  const out={k:ret.k,bv:ret.bv||bv,p:ret.p||new URLSearchParams(location.search).get('p')||'1',u:ret.u||location.href,c:ret.c,cr:ret.cr,rad:ret.rad||8,fav:ret.fav?1:0,from:ret.from||'',sy:ret.sy||0,vt:ret.vt||Date.now(),pr:{x:Math.round(pr.x),y:Math.round(pr.y),w:Math.round(pr.w),h:Math.round(pr.h)},bt:Date.now()};
  try{localStorage.setItem(CARD_MORPH_RET,JSON.stringify(out));}catch{}
  try{window.name='bsm2:'+JSON.stringify(out);}catch{}
}
function cardMorphBackPending(){
  if(CHROME_VIEW||pageKind()==='video')return null;
  const now=Date.now(),here=cardMorphPageKey();
  const ok=ret=>ret&&ret.bt&&!ret.fav&&now-(Number(ret.bt)||0)<=CARD_MORPH_BACK_WINDOW&&ret.pr&&ret.pr.w>0&&(ret.from||'')===here;
  let ret=cardMorphNameRet('bsm2:');
  if(ret&&ret.fav){try{if((window.name||'').startsWith('bsm2:'))window.name='';}catch{}ret=null;}
  if(!ok(ret))ret=null;
  if(!ret){ret=cardMorphRetRead();if(!ok(ret))ret=null;}
  return ret||null;
}
function cardMorphBackConsume(){
  try{if((window.name||'').startsWith('bsm2:'))window.name='';}catch{}
  try{const r=JSON.parse(localStorage.getItem(CARD_MORPH_RET)||'null');if(r&&r.bt){r.bt=0;localStorage.setItem(CARD_MORPH_RET,JSON.stringify(r));}}catch{}
}
/* 返回上一页（视频页 → 列表页）：封面从播放器的位置收回原来的卡片，再淡出露出列表。 */
function cardMorphBackStart(){
  if(CHROME_VIEW||cardMorphBack)return false;
  const ret=cardMorphBackPending();if(!ret)return false;
  cardMorphBackConsume();
  if(cardMorphReduced())return false;
  if(cardMorph)cardMorphOutClear();
  const layer=document.createElement('div');layer.id='bs-card-morph';layer.setAttribute('aria-hidden','true');
  layer.innerHTML='<div class="bs-cm-bg"></div><img class="bs-cm-cover" alt="" draggable="false">';
  document.documentElement.append(layer);
  const base=layer.getBoundingClientRect(),img=layer.querySelector('.bs-cm-cover'),bg=layer.querySelector('.bs-cm-bg');
  img.src=ret.c||'';
  const pr=ret.pr;
  const from={left:(pr.x-base.left)+'px',top:(pr.y-base.top)+'px',width:pr.w+'px',height:pr.h+'px',borderRadius:'0px'};
  for(const k in from)img.style[k]=from[k];
  bg.style.opacity='1';
  const state=cardMorphBack={layer,img,bg,anim:null,timer:0,iv:0,ret,done:false};
  const finish=()=>{
    if(cardMorphBack!==state)return;state.done=true;clearTimeout(state.timer);clearInterval(state.iv);
    let a=null;try{a=layer.animate([{opacity:1},{opacity:0}],{duration:200,easing:'ease-out',fill:'forwards'});}catch{}
    const rm=()=>{if(cardMorphBack===state){try{a?.cancel?.();}catch{}layer.remove();cardMorphBack=null;}};
    if(a&&a.finished)a.finished.catch(()=>{}).then(rm);else rm();
  };
  const moveTo=cover=>{
    if(cardMorphBack!==state||state.done)return;
    clearTimeout(state.timer);clearInterval(state.iv);
    const target=cover.rect;
    if(target.w<30||target.h<20||target.y>innerHeight-10||target.y+target.h<10||target.x>innerWidth-10||target.x+target.w<10){finish();return;}
    try{state.anim?.cancel?.();}catch{}
    const cur=img.getBoundingClientRect();
    const rad=Math.max(0,Math.min(18,cover.radius||8));
    if(!(cur.width>2&&cur.height>2)){finish();return;}
    // 用 transform 收放（合成线程执行）：页面还在主线程忙渲染时也不会卡帧
    img.style.left=(cur.left-base.left)+'px';img.style.top=(cur.top-base.top)+'px';img.style.width=cur.width+'px';img.style.height=cur.height+'px';img.style.borderRadius='0px';img.style.transformOrigin='0 0';img.style.willChange='transform';
    const dx=target.x-cur.left,dy=target.y-cur.top,sx=target.w/cur.width,sy2=target.h/cur.height;
    state.t1={dx,dy,sx,sy:sy2};
    try{state.anim=img.animate([{transform:'translate(0px,0px) scale(1,1)'},{transform:'translate('+dx+'px,'+dy+'px) scale('+sx+','+sy2+')'}],{duration:CARD_MORPH_BACK_MS,easing:'cubic-bezier(.4,0,.2,1)',fill:'forwards'});}catch{}
    const wait=state.anim&&state.anim.finished?state.anim.finished.catch(()=>{}):Promise.resolve();
    wait.then(()=>{
      if(cardMorphBack!==state||state.done)return;
      try{img.style.borderRadius=rad+'px';}catch{}
      // 收完落到目标后再核对一次真实卡片位置（页面布局或滚动可能在动画期间变了）：偏差明显就补一段对位再淡出
      const hit=cardMorphFindCard(ret.bv,ret.p);
      if(hit&&state.t1){
        const cur=img.getBoundingClientRect(),tr=hit.cover.rect;
        if(Math.abs(tr.x-cur.x)+Math.abs(tr.y-cur.y)+Math.abs(tr.w-cur.width)+Math.abs(tr.h-cur.height)>18){
          const t1=state.t1,s2x=tr.w/cur.width,s2y=tr.h/cur.height;
          const fromT='translate('+t1.dx+'px,'+t1.dy+'px) scale('+t1.sx+','+t1.sy+')';
          const toT='translate('+(t1.dx+tr.x-cur.x)+'px,'+(t1.dy+tr.y-cur.y)+'px) scale('+(t1.sx*s2x)+','+(t1.sy*s2y)+')';
          let a2=null;try{a2=state.anim=img.animate([{transform:fromT},{transform:toT}],{duration:180,easing:'cubic-bezier(.4,0,.2,1)',fill:'forwards'});}catch{}
          if(a2&&a2.finished)a2.finished.catch(()=>{}).then(()=>{if(cardMorphBack===state)finish();});else finish();
          return;
        }
      }
      finish();
    });
  };
  const look=()=>{
    if(cardMorphBack!==state||state.done)return false;
    const hit=cardMorphFindCard(ret.bv,ret.p);
    if(hit){moveTo(hit.cover);return true;}
    return false;
  };
  const sy=Number(ret.sy)||0;
  const rad=Math.min(18,ret.rad||8);
  const restored=()=>Math.abs(sy-Math.round(scrollY||0))<=4;
  const tryScroll=()=>{if(sy>4&&!restored()){try{scrollTo(0,sy);}catch{}}};
  tryScroll();
  const crValid=()=>!!(ret.cr&&ret.cr.w>=30&&ret.cr.h>=20);
  const crTarget=()=>crValid()&&restored()?{rect:{x:ret.cr.x,y:ret.cr.y,w:ret.cr.w,h:ret.cr.h},radius:rad}:null;
  const scheduleScroll=()=>{tryScroll();setTimeout(tryScroll,160);setTimeout(tryScroll,380);setTimeout(tryScroll,700);setTimeout(tryScroll,1100);};
  // 落地页卡片还没渲染（例如动态页信息流要等接口）时不等卡片出现：滚动已还原就直接按点击时记下的卡片位置马上收紧，避免画面定住几百毫秒。
  // 滚动还没还原时把目标按文档坐标折算到当前视口；目标仍在屏幕内就直接演，演完把滚动位置拉回去。
  const first=crTarget();
  if(first){moveTo(first);scheduleScroll();return true;}
  if(crValid()){
    const dy=sy-Math.round(scrollY||0),ty=ret.cr.y+dy;
    if(ty>=8&&ty<=innerHeight-40&&ty+ret.cr.h<=innerHeight+24){moveTo({rect:{x:ret.cr.x,y:ty,w:ret.cr.w,h:ret.cr.h},radius:rad});scheduleScroll();return true;}
  }
  scheduleScroll();
  state.timer=setTimeout(()=>{clearInterval(state.iv);if(cardMorphBack===state&&!state.done)finish();},CARD_MORPH_BACK_WAIT);
  state.iv=setInterval(()=>{
    if(cardMorphBack!==state||state.done)return;
    if(look())return;
    tryScroll();
    const t=crTarget();if(t)moveTo(t);
  },70);
  return true;
}
/* 历史前进回到视频页（整页载入后没有 bfcache 时）：从卡片收回的位置再演一次放大。 */
function cardMorphForwardRestore(){
  if(CHROME_VIEW||pageKind()!=='video')return false;
  if($('#bs-video-loading,#bs-card-morph'))return false;
  const ret=cardMorphRetRead();
  if(!ret||!ret.bt||Date.now()-ret.bt>60000||!ret.c||!ret.cr)return false;
  const key=videoLoadingKey();if(!key||(ret.k||'')!==key)return false;
  const bv=cardMorphBv();if(bv&&ret.bv&&bv!==ret.bv)return false;
  if(cardMorphReduced())return false;
  const dest=cardMorphPlayerRect()||cardMorphDest();
  const layer=document.createElement('div');layer.id='bs-card-morph';layer.setAttribute('aria-hidden','true');
  layer.innerHTML='<div class="bs-cm-bg"></div><img class="bs-cm-cover" alt="" draggable="false">';
  document.documentElement.append(layer);
  const base=layer.getBoundingClientRect(),img=layer.querySelector('.bs-cm-cover'),bg=layer.querySelector('.bs-cm-bg');
  img.src=ret.c||'';
  const from={left:(ret.cr.x-base.left)+'px',top:(ret.cr.y-base.top)+'px',width:ret.cr.w+'px',height:ret.cr.h+'px',borderRadius:Math.max(0,Math.min(18,ret.rad||8))+'px'};
  const to={left:(dest.x-base.left)+'px',top:(dest.y-base.top)+'px',width:dest.w+'px',height:dest.h+'px',borderRadius:'12px'};
  for(const k in from)img.style[k]=from[k];
  bg.style.opacity='0';
  try{bg.animate([{opacity:0},{opacity:1}],{duration:140,easing:'ease-out',fill:'forwards'});}catch{}
  const state=cardMorphBack={layer,img,bg,anim:null,timer:0,iv:0,ret,done:false};
  const rm=()=>{try{state.anim?.cancel?.();}catch{}layer.remove();if(cardMorphBack===state)cardMorphBack=null;};
  let a=null;try{a=state.anim=img.animate([from,to],{duration:CARD_MORPH_MS,easing:'cubic-bezier(.22,1,.36,1)',fill:'forwards'});}catch{}
  (a&&a.finished?a.finished.catch(()=>{}):Promise.resolve()).then(()=>{if(cardMorphBack!==state)return;let f=null;try{f=layer.animate([{opacity:1},{opacity:0}],{duration:180,easing:'ease-out',fill:'forwards'});}catch{}if(f&&f.finished)f.finished.catch(()=>{}).then(rm);else rm();});
  return true;
}
/* 顶栏收藏夹面板在另一个视图里：在那里直接用同一套状态放大封面，等视频页的接续层写好 ACK 再淡出。 */
function startFavCardMorph(card){
  if(!CHROME_VIEW||!shadow||cardMorphReduced())return 0;
  try{
    const u=new URL(card.href,location.href);
    if(u.origin!=='https://www.bilibili.com')return 0;
    const m=u.pathname.match(/^\/video\/(BV[0-9A-Za-z]{10})\/?$/);if(!m)return 0;
    if(!u.pathname.endsWith('/'))u.pathname+='/';
    const bv=m[1],box=card.querySelector('.favorites-cover'),img=box?.querySelector('img');
    if(!box||!img)return 0;
    const r=box.getBoundingClientRect();if(r.width<60||r.height<40)return 0;
    const src=img.currentSrc||img.src||'';if(!/^https?:\/\//i.test(src))return 0;
    const top=cardMorphTopFor(innerWidth),dest=cardMorphDestArea(innerWidth,innerHeight,top),key=videoLoadingKey(u.href);
    if(!key)return 0;
    const cr={x:Math.round(r.left),y:Math.round(r.top),w:Math.round(r.width),h:Math.round(r.height)},rad=Math.min(18,parseFloat(getComputedStyle(box).borderTopLeftRadius)||8),p=u.searchParams.get('p')||'1';
    const from=cardMorphPageKey(chromeLocation?chromeLocation.href:location.href);
    const st={k:key,bv,p,u:u.href,t:Date.now(),c:src,cr,rad,from,sy:0};
    try{localStorage.setItem(CARD_MORPH_KEY,JSON.stringify(st));localStorage.setItem(CARD_MORPH_RET,JSON.stringify({k:key,bv,p,u:u.href,c:src,cr,rad,from,sy:0,vt:Date.now(),bt:0,fav:1}));}catch{}
    const layer=document.createElement('div');layer.id='bs-fav-morph';layer.setAttribute('aria-hidden','true');
    layer.style.cssText='position:fixed;left:0;right:0;bottom:0;z-index:2147483000;pointer-events:none;overflow:hidden;top:'+top+'px';
    layer.innerHTML='<div style="position:absolute;inset:0;background:var(--bg,#161618)"></div><img alt="" draggable="false" style="position:absolute;display:block;object-fit:cover;object-position:center;background:#1a1a1e;box-shadow:0 18px 50px rgba(0,0,0,.35);will-change:left,top,width,height;border-radius:'+rad+'px"><div style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);display:flex;flex-direction:column;align-items:center;gap:8px;padding:16px 22px;border-radius:16px;background:rgba(12,12,14,.55);backdrop-filter:blur(6px);opacity:0;transition:opacity .22s ease;text-align:center;color:#f4f4f6;font-size:13px;line-height:1.4">'+ICON_TV+'<p style="margin:0">正在打开视频…</p></div>';
    shadow.append(layer);
    const base=layer.getBoundingClientRect(),im=layer.querySelector('img'),bg=layer.firstElementChild,spin=layer.lastElementChild;
    im.src=src;
    const a={left:(cr.x-base.left)+'px',top:(cr.y-base.top)+'px',width:cr.w+'px',height:cr.h+'px',borderRadius:rad+'px'};
    const b={left:(dest.x-base.left)+'px',top:(dest.y-base.top)+'px',width:dest.w+'px',height:dest.h+'px',borderRadius:'12px'};
    for(const k in a)im.style[k]=a[k];
    const svg=spin.querySelector('svg');if(svg){svg.style.width='44px';svg.style.height='44px';svg.style.color='var(--accent,#fb7299)';try{svg.animate([{transform:'rotate(0deg)'},{transform:'rotate(360deg)'}],{duration:700,iterations:Infinity,easing:'cubic-bezier(.77,0,.175,1)'});}catch{}}
    bg.animate([{opacity:0},{opacity:1}],{duration:Math.max(80,CARD_MORPH_MS-70),easing:'cubic-bezier(.3,0,.2,1)',fill:'forwards'});
    const anim=im.animate([a,b],{duration:CARD_MORPH_MS,easing:'cubic-bezier(.22,1,.36,1)',fill:'forwards'});
    anim.finished.catch(()=>{}).then(()=>{try{spin.style.opacity='1';}catch{}});
    const t0=Date.now();let iv=0,to=0,gone=false;
    const clean=()=>{
      if(gone)return;gone=true;clearInterval(iv);clearTimeout(to);window.removeEventListener('storage',onSt);
      let f=null;try{f=layer.animate([{opacity:1},{opacity:0}],{duration:140,easing:'ease-out',fill:'forwards'});}catch{}
      const rm=()=>{try{f?.cancel?.();}catch{}layer.remove();};
      if(f&&f.finished)f.finished.catch(()=>{}).then(rm);else rm();
    };
    const check=()=>{
      if(gone)return;
      let ok=false;try{const ack=JSON.parse(localStorage.getItem(CARD_MORPH_ACK)||'null');ok=!!ack&&(Number(ack.t)||0)>=t0&&ack.k===key;}catch{}
      if(ok||Date.now()-t0>4500)clean();
    };
    const onSt=e=>{if(e.key===CARD_MORPH_ACK||e.key===null)check();};
    window.addEventListener('storage',onSt);
    iv=setInterval(check,120);to=setTimeout(check,4500);
    return CARD_MORPH_MS;
  }catch{return 0;}
}
/* 从收藏夹点开的视频离开/返回时：封面从播放器位置收回顶栏的收藏按钮（按钮在顶栏视图里，所以这段动画在顶栏视图里做）。 */
let favBackPoll=0;
function favBackConsume(ret){try{ret.bt=0;localStorage.setItem(CARD_MORPH_RET,JSON.stringify(ret));}catch{}}
function favBackShrink(ret){
  if(!CHROME_VIEW||!shadow||shadow.querySelector('#bs-fav-morph,#bs-fav-back'))return false;
  const pr=ret.pr;if(!pr||!(pr.w>60&&pr.h>40))return false;
  const btn=shadow.querySelector('.favorites-wrap .favorites')||shadow.querySelector('.favorites');
  let target=null;
  if(btn){const r=btn.getBoundingClientRect();if(r.width>6&&r.height>6&&r.right>0&&r.bottom>0&&r.left<innerWidth&&r.top<innerHeight)target={x:r.left,y:r.top,w:r.width,h:r.height};}
  favBackConsume(ret);
  const layer=document.createElement('div');layer.id='bs-fav-back';layer.setAttribute('aria-hidden','true');
  const top=cardMorphTopFor(innerWidth);
  layer.style.cssText='position:fixed;inset:0;z-index:2147483000;pointer-events:none;overflow:hidden';
  layer.innerHTML='<div style="position:absolute;left:0;right:0;bottom:0;top:'+top+'px;background:var(--bg,#161618)"></div><img alt="" draggable="false" style="position:absolute;display:block;object-fit:cover;object-position:center;background:#1a1a1e;will-change:left,top,width,height;border-radius:0px">';
  shadow.append(layer);
  const im=layer.querySelector('img');im.src=ret.c||'';
  const a={left:pr.x+'px',top:pr.y+'px',width:pr.w+'px',height:pr.h+'px',borderRadius:'0px'};
  for(const k in a)im.style[k]=a[k];
  const rm=()=>{try{layer.remove();}catch{}};
  let done=false;
  const finish=()=>{
    if(done)return;done=true;
    let f=null;try{f=layer.animate([{opacity:1},{opacity:0}],{duration:200,easing:'ease-out',fill:'forwards'});}catch{}
    if(f&&f.finished)f.finished.catch(()=>{}).then(rm);else rm();
  };
  if(!target||cardMorphReduced()){setTimeout(finish,120);return true;}
  const to={left:target.x+'px',top:target.y+'px',width:target.w+'px',height:target.h+'px',borderRadius:Math.min(12,Math.round(target.h/2))+'px'};
  let anim=null;
  try{anim=im.animate([a,to],{duration:CARD_MORPH_BACK_MS,easing:'cubic-bezier(.4,0,.2,1)',fill:'forwards'});}catch{}
  if(anim&&anim.finished)anim.finished.catch(()=>{}).then(finish);else finish();
  setTimeout(finish,CARD_MORPH_BACK_MS+900);
  return true;
}
function favBackWatch(next,state){
  if(!CHROME_VIEW||!next)return;
  if(pageKind(next)==='video'){clearTimeout(favBackPoll);favBackPoll=0;return;}
  const look=()=>{
    if(shadow&&shadow.querySelector('#bs-fav-morph,#bs-fav-back'))return true;
    const ret=cardMorphRetRead();if(!ret||!ret.fav||!ret.bt||!ret.pr)return false;
    const age=Date.now()-(Number(ret.bt)||0);
    if(age<0||age>CARD_MORPH_BACK_WINDOW)return false;
    return favBackShrink(ret);
  };
  if(look())return;
  if(!state||!state.starting||favBackPoll)return;
  const until=Date.now()+1400;
  const tick=()=>{
    if(Date.now()>until||look()){clearTimeout(favBackPoll);favBackPoll=0;return;}
    favBackPoll=setTimeout(tick,45);
  };
  favBackPoll=setTimeout(tick,35);
}
window.__bsFavMorph=startFavCardMorph;
function installCardMorph(){
  if(CHROME_VIEW||typeof RUNTIME==='undefined')return;
  addEventListener('pagehide',()=>{clearTimeout(cardMorphNavTimer);cardMorphLeaveVideo();cardMorphOutClear();cardMorphBackClear();});
  addEventListener('pageshow',e=>{if(!e.persisted)return;if(pageKind()==='video')cardMorphForwardRestore();else cardMorphBackStart();});
  document.addEventListener('click',e=>{
    if(e.defaultPrevented||e.button!==0||e.ctrlKey||e.metaKey||e.shiftKey||e.altKey)return;
    const path=e.composedPath();
    if(path.some(n=>n?.matches?.('button,[role=button],input,textarea,select,.home-card-blacklist-overlay,.video-card-blacklist-overlay,.bili-video-card__info--cancel')))return;
    const a=path.find(n=>n?.matches?.('a[href]'));
    if(!a||a.getRootNode()!==document||a.hasAttribute('download')||(a.target&&!/^_(self|blank)$/i.test(a.target)))return;
    const hit=cardMorphHit(a);if(!hit)return;
    if(cardMorph||cardMorphNavigating){e.stopImmediatePropagation();e.preventDefault();return;}
    e.preventDefault();e.stopImmediatePropagation();
    const ms=startCardMorph(hit);
    cardMorphNavigating=true;
    cardMorphNavTimer=setTimeout(()=>{
      cardMorphNavigating=false;
      const dock=!!RUNTIME.directVideo&&PREFS.videoDock!==false&&!PREFS.officialVideoStyle&&!pipActive&&!fullActive&&pageKind()!=='video';
      if(dock)native('navigate',{url:hit.url});else location.href=hit.url;
    },Math.max(0,ms-20));
  },true);
}
function videoLoadingKey(value=location.href){try{const url=new URL(value,location.href);if(!/(^|\.)bilibili\.com$/i.test(url.hostname)&&url.hostname!=='bili-space.local')return '';const path=url.pathname.replace(/^\/(?:zh-Hans|zh-Hant|en)(?=\/|$)/,'').replace(/\/$/,'');return /^\/(?:video|bangumi|list)(?:\/|$)/.test(path)?path+'?p='+(url.searchParams.get('p')||'1'):'';}catch{return '';}}
function watchVideoLoading(){const video=playbackVideo();if(!video||watchedLoadingVideos.has(video))return;watchedLoadingVideos.add(video);const start=()=>{if(video.isConnected&&pageKind()==='video'&&videoLoadingKey()!==completedVideoKey){beginVideoLoading();settleVideoLoading();}};video.addEventListener('emptied',start);video.addEventListener('loadstart',start);for(const event of ['loadeddata','playing','timeupdate'])video.addEventListener(event,()=>{if($('#bs-video-loading'))settleVideoLoading();});if($('#bs-video-loading'))settleVideoLoading();}
function recordVideoLoading(event){videoLoadingEvents.push({event,time:performance.now(),videoReady:playbackVideo()?.readyState,videoTime:playbackVideo()?.currentTime});if(videoLoadingEvents.length>24)videoLoadingEvents.shift();}
let videoLoadingCap=0;
function cancelVideoLoading(){clearTimeout(videoLoadTimer);clearTimeout(videoWaitTimer);cancelLoadingFrame();const layer=$('#bs-video-loading');if(layer){if(layer.dataset.morph==='1')cardMorphForget(layer.dataset.key||'');layer.remove();recordVideoLoading('cancelled');}}
function beginVideoLoading(target=location.href){
  if(CHROME_VIEW)return;
  const key=videoLoadingKey(target);if(!key||key===completedVideoKey)return;
  let layer=$('#bs-video-loading');if(layer?.dataset.key===key)return;if(layer)cancelVideoLoading();
  if(cardMorph&&cardMorph.key===key)return;
  if(cardMorphIncoming(key))return;
  recordVideoLoading('enter');layer=document.createElement('div');layer.id='bs-video-loading';layer.dataset.key=key;layer.setAttribute('role','status');layer.setAttribute('aria-live','polite');layer.innerHTML='<div>'+ICON_TV+'<p>正在打开视频…</p></div>';document.documentElement.append(layer);setTimeout(()=>settleVideoLoading(),0);
  // Whatever happens to the navigation (a request that never ends keeps the page from ever reporting it finished), the cover goes after 15s.
  clearTimeout(videoLoadingCap);videoLoadingCap=setTimeout(()=>{if($('#bs-video-loading')===layer)finishVideoLoading();},15000);
}
/* The header moves the moment a navigation starts, in the page that is still fully loaded, and records the
   destination's state with the native host so the new page opens already settled instead of replaying it. */
function previewHeaderRoute(target){
  if(!shadow)return;let url;try{url=new URL(target,location.href);}catch{return;}
  if(!/(^|\.)bilibili\.com$/i.test(url.hostname))return;const kind=pageKind(url);if(kind===pageKind())return;
  const former=$('nav a[aria-current=page]',shadow);routePreview=url;settleHeader();if(CHROME_VIEW){navigationState={back:true,forward:false};chromeHoldControls=false;chromeAssume={};}
  try{
    syncHeaderBrand();syncNavigationControls();
    $$('nav a[data-route]',shadow).forEach(a=>{if(a.dataset.route===(kind==='home'&&typeof swipe!=='undefined'&&swipe?'swipe':kind))a.setAttribute('aria-current','page');else a.removeAttribute('aria-current');});
    const link=routeLink(kind);if(link&&link!==former)slideRouteIndicator(former,link);syncRouteRefreshLabels();
    reportedRoute=kind;native('navigation-state',{action:'route',route:kind});
  }finally{routePreview=null;}
  // The header view has no page of its own to load, so it adopts the destination now; otherwise the next route sync
  // would still read the old address, slide back, and slide forward again once the native host reports the move.
  if(CHROME_VIEW){chromeLocation=url;chromePending={kind,until:Date.now()+8000,previewed:Date.now()};}
}
function beginNavigation(target){previewHeaderRoute(target);const url=new URL(target,location.href);if(videoLoadingKey(url.href)){setLoading(false);beginVideoLoading(url.href);}else{cancelVideoLoading();setLoading(url.hostname==='search.bilibili.com');}}
function finishVideoLoading(){
  const layer=$('#bs-video-loading');if(!layer||layer.classList.contains('leaving'))return;if(layer.dataset.morph==='1'){finishCardMorph(layer);return;}completedVideoKey=layer.dataset.key;clearTimeout(videoWaitTimer);cancelLoadingFrame();clearTimeout(videoLoadTimer);if(!layer.classList.contains('leaving'))recordVideoLoading('exit');layer.classList.add('leaving');layer.style.background='transparent';const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;videoLoadTimer=setTimeout(()=>{layer.remove();recordVideoLoading('removed');},reduced?0:120);
}
function videoInterfaceReady(){return !!$('.video-info-container,#viewbox_report,.video-container-v1,.video-container-v2,.left-container,.bpx-player-container,.bpx-player-video-wrap,#bilibili-player');}
function revealFade(){if(pageKind()!=='video'||$('#bs-video-loading'))return;if(cardMorphIncoming(videoLoadingKey())){requestAnimationFrame(()=>requestAnimationFrame(()=>{const ml=$('#bs-video-loading');if(ml&&ml.dataset.morph==='1'&&!ml.classList.contains('leaving'))finishVideoLoading();}));return;}const layer=document.createElement('div');layer.id='bs-video-loading';layer.dataset.key=videoLoadingKey();layer.setAttribute('aria-hidden','true');layer.innerHTML='<div>'+ICON_TV+'<p>正在打开视频…</p></div>';document.documentElement.append(layer);requestAnimationFrame(()=>requestAnimationFrame(finishVideoLoading));}
function settleVideoLoading(failed=false){
  const layer=$('#bs-video-loading');if(!layer)return;if(failed){toast('页面加载失败，请检查网络后重试。');finishVideoLoading();return;}
  if(layer.dataset.waiting)return;layer.dataset.waiting='true';const start=performance.now();
  const wait=()=>{
    if($('#bs-video-loading')!==layer||layer.classList.contains('leaving'))return;
    const video=playbackVideo(),waitForVideo=PREFS.videoLoadingMode==='video';
    if(layer.dataset.key===videoLoadingKey()&&(waitForVideo?video?.readyState>=2:videoInterfaceReady())){finishVideoLoading();return;}
    if(performance.now()-start>12000){finishVideoLoading();return;}
    $('p',layer).textContent=PREFS.videoLoadingMode==='video'?'正在加载视频画面…':'正在打开视频页面…';videoWaitTimer=setTimeout(wait,50);
  };wait();
}

// The header's search spinner stops as soon as the results are on screen, not when every thumbnail has loaded.
function clearSearchBusy(){if(!CHROME_VIEW||!shadow)return;const form=$('.search',shadow);if(form?.getAttribute('aria-busy')!=='true')return;form.setAttribute('aria-busy','false');$('#search-status',shadow).textContent='';clearTimeout(loadingTimer);}
function watchSearchReady(){if(!CONTENT_VIEW||pageKind()!=='search')return;let sent=false;const ready=()=>{if(sent)return;sent=true;observer.disconnect();native('page-ready');};
  const check=()=>{if(document.querySelector('.video-list .bili-video-card,.search-content .bili-video-card,.search-page .bili-video-card,.video-list-item,.search-nodata-container,.search-no-result'))ready();};
  const observer=new MutationObserver(check);observer.observe(document.documentElement,{childList:true,subtree:true});check();addEventListener('load',ready,{once:true});setTimeout(ready,8000);}
function setLoading(on,failed=false){
  if(!on)updatePagePending(failed);
  if(!on&&pageKind()==='video')settleVideoLoading(failed);else if(pageKind()!=='video')cancelVideoLoading();
  if(!shadow)return;
  const form=$('.search',shadow);form.setAttribute('aria-busy',String(on));
  $('#search-status',shadow).textContent=on?'正在加载搜索结果…':failed?'加载失败，请重试':'';
  clearTimeout(loadingTimer);
  if(on)loadingTimer=setTimeout(()=>setLoading(false,true),20000);
}
const searchSuggestionCache=new Map();
let searchHistory=[],searchSuggestions=[],searchSuggestTimer,searchSuggestRequest,searchSuggestRevision=0,searchActive=-1,searchComposing=false,searchSuggestStatus='',searchHistoryExpanded=false;
function sanitizeSearchHistory(items){return Array.isArray(items)?[...new Set(items.filter(x=>typeof x==='string'&&x.trim()&&x.length<=100&&!/[\r\n\t\0]/.test(x)).map(x=>x.trim()))].slice(0,20):[];}
function acceptSearchHistory(items){searchHistory=sanitizeSearchHistory(items);if(shadow&&root?.isConnected&&!$('#search-panel',shadow).hidden)renderSearchPanel();}
const OFFICIAL_HISTORY_URL='https://s1.hdslb.com/bfs/seed/jinkela/short/cols/iframe.html',OFFICIAL_HISTORY_ORIGIN='https://s1.hdslb.com',OFFICIAL_HISTORY_KEY='search_history:search_history';
let officialHistoryFrame,officialHistoryReady,officialHistoryQueue=Promise.resolve(),officialHistoryStatus='';
async function historyFrame(){
  if(officialHistoryReady)return officialHistoryReady;
  officialHistoryReady=new Promise((resolve,reject)=>{const start=()=>{officialHistoryFrame=$('iframe[src="'+OFFICIAL_HISTORY_URL+'"]');if(officialHistoryFrame){resolve(officialHistoryFrame);return;}const frame=document.createElement('iframe');officialHistoryFrame=frame;frame.dataset.count='1';frame.hidden=true;frame.style.setProperty('display','none','important');frame.src=OFFICIAL_HISTORY_URL;frame.setAttribute('aria-hidden','true');const timer=setTimeout(()=>reject(Error('history frame timeout')),5000);frame.addEventListener('load',()=>{frame.dataset.loaded='true';clearTimeout(timer);resolve(frame);},{once:true});document.body.append(frame);};if(document.body)start();else document.addEventListener('DOMContentLoaded',start,{once:true});}).catch(error=>{officialHistoryReady=null;throw error;});return officialHistoryReady;
}
async function officialHistoryRequest(type,value,key=OFFICIAL_HISTORY_KEY){const frame=await historyFrame();return new Promise((resolve,reject)=>{const id='bili-space-history-'+crypto.randomUUID(),timer=setTimeout(()=>{window.removeEventListener('message',receive);reject(Error('official history unavailable'));},2000);function receive(e){if(e.origin!==OFFICIAL_HISTORY_ORIGIN||e.source!==frame.contentWindow||e.data?.type!=='COLS_RES'||e.data.id!==id||e.data.key!==key)return;clearTimeout(timer);window.removeEventListener('message',receive);resolve(e.data.value);}window.addEventListener('message',receive);frame.contentWindow.postMessage({type,key,id,...(type==='COLS_SET'?{value}:{})},OFFICIAL_HISTORY_ORIGIN);});}
function officialRecords(raw){try{const values=JSON.parse(raw||'[]');if(!Array.isArray(values))return [];const seen=new Set();return values.filter(x=>x&&typeof x.value==='string'&&x.value.trim()&&x.value.length<=100&&!seen.has(x.value)&&seen.add(x.value)).slice(0,20);}catch{return [];}}
async function readOfficialSearchHistory(){let raw=await officialHistoryRequest('COLS_GET');if(raw===null||raw===undefined){const legacy=localStorage.getItem('search_history');if(legacy){raw=legacy;await officialHistoryRequest('COLS_SET',JSON.stringify(officialRecords(raw)));}}return officialRecords(raw);}
async function loadOfficialSearchHistory(){try{const records=await readOfficialSearchHistory();officialHistoryStatus='';acceptSearchHistory(records.map(x=>x.value));}catch{officialHistoryStatus='暂时无法获取历史记录';if(shadow&&root?.isConnected&&!$('#search-panel',shadow).hidden)renderSearchPanel();}}
function changeSearchHistory(action,term){const operation=officialHistoryQueue.then(async()=>{let records=await readOfficialSearchHistory();if(action==='add')records=[{value:term,timestamp:Date.now()},...records.filter(x=>x.value!==term)].slice(0,20);else if(action==='delete')records=records.filter(x=>x.value!==term);else records=[];await officialHistoryRequest('COLS_SET',JSON.stringify(records));await officialHistoryRequest('COLS_SET','1','search_history:migrated');officialHistoryStatus='';acceptSearchHistory(records.map(x=>x.value));});officialHistoryQueue=operation.catch(()=>{officialHistoryStatus='暂时无法获取历史记录';toast('无法更新B站搜索历史，请稍后重试。');if(shadow&&root?.isConnected&&!$('#search-panel',shadow).hidden)renderSearchPanel();});return officialHistoryQueue;}

// 搜索框里按上下键：第一次按上选最后一项、按下选第一项，之后循环（0.1.39 修过第一次按上选成倒数第二项）
function stepSearch(active,length,key){return active<0||active>=length?(key==='ArrowUp'?length-1:0):(active+(key==='ArrowDown'?1:-1)+length)%length;}
function closeSearchPanel(){if(!shadow)return;const panel=$('#search-panel',shadow);if(!panel.hidden&&panel.dataset.closing!=='true'&&panel.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches){const visual=getComputedStyle(panel);openSearchPanel.motion?.cancel();panel.dataset.closing='true';const m=openSearchPanel.motion=panel.animate([{opacity:visual.opacity,transform:visual.transform},{opacity:0,transform:'translateY(-4px) scale(.98)'}],{duration:140,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});m.onfinish=()=>{if(openSearchPanel.motion!==m)return;panel.hidden=true;delete panel.dataset.closing;m.cancel();openSearchPanel.motion=null;};}else if(panel.dataset.closing!=='true')panel.hidden=true;$('.search input',shadow).setAttribute('aria-expanded','false');$('.search input',shadow).removeAttribute('aria-activedescendant');clearTimeout(searchSuggestTimer);searchSuggestRequest?.abort();searchSuggestRevision++;searchActive=-1;}
function renderSearchPanel(){
  const panel=$('#search-panel',shadow),input=$('.search input',shadow);panel.replaceChildren();searchActive=-1;input.removeAttribute('aria-activedescendant');
  const heading=(label)=>{const h=document.createElement('h2');h.textContent=label;panel.append(h);return h;};
  const choice=(term,history)=>{const row=document.createElement('div');row.className=history?'search-history-chip':'search-row';const button=document.createElement('button');button.type='button';button.className='search-choice';button.dataset.query=term;button.dataset.searchKind=history?'history':'suggestion';button.textContent=term;button.id='search-option-'+panel.querySelectorAll('[data-query]').length;button.setAttribute('role','option');button.tabIndex=-1;row.append(button);if(history){const remove=document.createElement('button');remove.type='button';remove.className='search-remove';remove.dataset.remove=term;remove.innerHTML='<svg viewBox="0 0 10 10" aria-hidden="true"><path d="M2.5 2.5l5 5M7.5 2.5l-5 5"/></svg>';remove.setAttribute('aria-label','删除搜索历史：'+term);row.append(remove);}(history?$('.search-history-chips',panel):panel).append(row);};
  if(!input.value.length){if(searchHistory.length){const h=heading('搜索历史'),clear=document.createElement('button');clear.type='button';clear.className='search-clear';clear.dataset.clear='true';clear.textContent='清空';clear.setAttribute('aria-label','清空搜索历史');h.append(clear);const chips=document.createElement('div');chips.className='search-history-chips';panel.append(chips);(searchHistoryExpanded?searchHistory:searchHistory.slice(0,6)).forEach(term=>choice(term,true));if(searchHistory.length>6){const more=document.createElement('button');more.type='button';more.className='search-clear';more.dataset.historyMore='true';more.setAttribute('aria-expanded',String(searchHistoryExpanded));more.textContent=searchHistoryExpanded?'收起历史':'更多历史';panel.append(more);}}
  else{heading('搜索历史');const empty=document.createElement('p');empty.textContent=officialHistoryStatus||'暂无搜索历史';panel.append(empty);}
  }else{heading('猜你想搜');searchSuggestions.forEach(term=>choice(term,false));if(!searchSuggestions.length&&searchSuggestStatus){const status=document.createElement('p');status.setAttribute('role','status');status.textContent=searchSuggestStatus||'';panel.append(status);}}
}
function openSearchPanel(){if(!shadow)return;favoritesController?.close();const closing=$('#search-panel',shadow).dataset.closing==='true',wasHidden=$('#search-panel',shadow).hidden||closing;if(closing){delete $('#search-panel',shadow).dataset.closing;openSearchPanel.motion?.cancel();openSearchPanel.motion=null;}if(wasHidden)searchHistoryExpanded=false;$('#search-panel',shadow).hidden=false;if(wasHidden&&!matchMedia('(prefers-reduced-motion: reduce)').matches){const p=$('#search-panel',shadow);openSearchPanel.motion?.cancel();openSearchPanel.motion=p.animate?.([{opacity:0,transform:'translateY(-4px) scale(.98,.88)',filter:'blur(2px)'},{opacity:1,transform:'translateY(0) scale(1)',filter:'blur(0px)'}],{duration:180,easing:'cubic-bezier(.32,.72,0,1)'});}$('.search input',shadow).setAttribute('aria-expanded','true');renderSearchPanel();if(!$('.search input',shadow).value.length)loadOfficialSearchHistory();queueSearchSuggestions();}
function queueSearchSuggestions(){
  clearTimeout(searchSuggestTimer);searchSuggestRequest?.abort();const revision=++searchSuggestRevision,query=$('.search input',shadow).value;searchSuggestions=[];searchSuggestStatus='';renderSearchPanel();if(!query.trim()){searchSuggestStatus='';renderSearchPanel();return;}
  const cached=searchSuggestionCache.get(query);if(cached&&Date.now()-cached.time<60000){searchSuggestions=cached.items;searchSuggestStatus=searchSuggestions.length?'':'暂无建议';renderSearchPanel();return;}
  searchSuggestTimer=setTimeout(async()=>{const controller=new AbortController();searchSuggestRequest=controller;const timeout=setTimeout(()=>controller.abort(),5000);try{
    const term=query.toWellFormed?query.toWellFormed():Array.from(query).map(c=>c.length===1&&/[\uD800-\uDFFF]/.test(c)?'�':c).join(''),params='highlight=0&term='+encodeURIComponent(term)+'&spmid=333.1007';
    let tags,error;for(const endpoint of ['https://api.bilibili.com/x/web-interface/suggest?','https://s.search.bilibili.com/main/suggest?']){try{const response=await fetch(endpoint+params+'&main_ver=v1',{credentials:'include',signal:controller.signal});if(!response.ok)throw Error('suggestion unavailable');const data=await response.json(),payload=data.data||data;if(data.code!==undefined&&data.code!==0)throw Error('suggestion unavailable');tags=payload.result?.tag??payload.tag??[];if(!Array.isArray(tags))throw Error('invalid suggestions');error=null;break;}catch(e){error=e;if(controller.signal.aborted)throw e;}}if(error)throw error;if(revision!==searchSuggestRevision)return;
    searchSuggestions=sanitizeSearchHistory(tags.map(item=>typeof item==='string'?item:item.value||item.term)).slice(0,8);searchSuggestionCache.set(query,{time:Date.now(),items:searchSuggestions});while(searchSuggestionCache.size>32)searchSuggestionCache.delete(searchSuggestionCache.keys().next().value);searchSuggestStatus=searchSuggestions.length?'':'暂无建议';
  }catch{if(revision!==searchSuggestRevision)return;searchSuggestions=[];searchSuggestStatus='暂时无法获取建议';}finally{clearTimeout(timeout);if(revision===searchSuggestRevision&&!$('#search-panel',shadow).hidden)renderSearchPanel();}},180);
}
function chooseSearch(term){$('.search input',shadow).value=term;submitSearch();}
function installSearchPanel(){
  const form=$('.search',shadow),input=$('input',form),panel=$('#search-panel',shadow);
  input.setAttribute('role','combobox');input.setAttribute('aria-autocomplete','list');input.setAttribute('aria-controls','search-panel');input.setAttribute('aria-expanded','false');
  input.addEventListener('focus',openSearchPanel);input.addEventListener('click',()=>{if(panel.hidden)openSearchPanel();});input.addEventListener('input',e=>{if(e.isComposing||searchComposing){searchSuggestions=[];renderSearchPanel();return;}panel.hidden=false;input.setAttribute('aria-expanded','true');queueSearchSuggestions();});
  input.addEventListener('compositionstart',()=>searchComposing=true);input.addEventListener('compositionend',()=>{searchComposing=false;openSearchPanel();});
  input.addEventListener('keydown',e=>{if(e.isComposing||searchComposing)return;const keyboardChoices=()=>$$('[data-search-kind='+ (input.value.length?'suggestion':'history')+']',panel);const options=keyboardChoices();if(e.key==='Escape'&&!panel.hidden){e.preventDefault();e.stopPropagation();closeSearchPanel();return;}if(['ArrowDown','ArrowUp'].includes(e.key)){e.preventDefault();e.stopPropagation();if(panel.hidden)openSearchPanel();const choices=keyboardChoices();if(!choices.length)return;searchActive=stepSearch(searchActive,choices.length,e.key);choices.forEach((el,i)=>{el.classList.toggle('selected',i===searchActive);el.setAttribute('aria-selected',String(i===searchActive));});input.setAttribute('aria-activedescendant',choices[searchActive].id);choices[searchActive].scrollIntoView?.({block:'nearest'});}else if(e.key==='Enter'&&!panel.hidden&&options[searchActive]){e.preventDefault();e.stopPropagation();chooseSearch(options[searchActive].dataset.query);}});
  panel.addEventListener('pointerdown',e=>e.preventDefault());panel.addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;if(b.dataset.historyMore){searchHistoryExpanded=!searchHistoryExpanded;renderSearchPanel();}else if(b.dataset.remove!==undefined){changeSearchHistory('delete',b.dataset.remove);renderSearchPanel();}else if(b.dataset.clear){changeSearchHistory('clear');renderSearchPanel();}else if(b.dataset.query!==undefined)chooseSearch(b.dataset.query);});
  form.addEventListener('focusout',e=>{if(!form.contains(e.relatedTarget))closeSearchPanel();});document.addEventListener('pointerdown',e=>{if(!e.composedPath().includes(form))closeSearchPanel();},{passive:true});
}
async function submitSearch(){
  const input=$('.search input',shadow),query=input.value.trim();
  if(!query||searchComposing)return;
  closeSearchPanel();
  const url='https://search.bilibili.com/all?keyword='+encodeURIComponent(query);
  beginNavigation(url);changeSearchHistory('add',query);native('navigate',{url});
}
function profileMd5(text){
  const bytes=new TextEncoder().encode(text),size=(((bytes.length+8)>>>6)+1)*64,buffer=new Uint8Array(size);buffer.set(bytes);buffer[bytes.length]=128;const view=new DataView(buffer.buffer);view.setUint32(size-8,bytes.length*8,true);view.setUint32(size-4,Math.floor(bytes.length/536870912),true);let a=0x67452301,b=0xefcdab89,c=0x98badcfe,d=0x10325476;const shifts=[[7,12,17,22],[5,9,14,20],[4,11,16,23],[6,10,15,21]];
  for(let offset=0;offset<size;offset+=64){let A=a,B=b,C=c,D=d;for(let i=0;i<64;i++){let f,g;if(i<16){f=(B&C)|(~B&D);g=i;}else if(i<32){f=(D&B)|(~D&C);g=(5*i+1)%16;}else if(i<48){f=B^C^D;g=(3*i+5)%16;}else{f=C^(B|~D);g=(7*i)%16;}const n=(A+f+(Math.floor(Math.abs(Math.sin(i+1))*4294967296)>>>0)+view.getUint32(offset+g*4,true))|0,r=shifts[i>>>4][i%4],old=D;D=C;C=B;B=(B+((n<<r)|(n>>>(32-r))))|0;A=old;}a=(a+A)|0;b=(b+B)|0;c=(c+C)|0;d=(d+D)|0;}
  const result=new DataView(new ArrayBuffer(16));[a,b,c,d].forEach((n,i)=>result.setInt32(i*4,n,true));return [...new Uint8Array(result.buffer)].map(x=>x.toString(16).padStart(2,'0')).join('');
}
function ownSpaceInfoPath(profile){const keys=profile.wbi;if(!keys?.img_url||!keys?.sub_url)return '';try{const raw=[keys.img_url,keys.sub_url].map(x=>new URL(x).pathname.split('/').pop().split('.')[0]).join(''),order=[46,47,18,2,53,8,23,32,15,50,10,31,58,3,45,35,27,43,5,49,33,9,42,19,29,28,14,39,12,38,41,13,37,48,7,16,24,55,40,61,26,17,0,1,60,51,30,4,22,25,54,21,56,59,6,63,57,62,11,36,20,34,44,52];if(raw.length!==64)return '';const key=order.map(i=>raw[i]).join('').slice(0,32),params={mid:String(profile.mid),platform:'web',web_location:'1550101',wts:String(Math.floor(Date.now()/1000))},query=Object.keys(params).sort().map(k=>encodeURIComponent(k)+'='+encodeURIComponent(params[k].replace(/[!'()*]/g,''))).join('&');return '/x/space/wbi/acc/info?'+query+'&w_rid='+profileMd5(query+key);}catch{return '';}}
const OFFICIAL_SPACE_BANNERS={1:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_spring.png",2:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_bike.png",5:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_become_idol.png",11:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_universe.png",10:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_star_war.png",12:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_ace_agent.png",3:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_starry_sky.png",14:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_sunny.png",6:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_greenery.png",13:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_wonderland.png",15:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_extracurricular.png",4:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_star_cluster.png",7:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_lolita.png",9:"https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_dark_door.png"};
function profileMediaUrl(value){if(typeof value!=='string'||!value||value.length>4096)return '';try{const url=new URL(value.startsWith('bfs/')?'https://i0.hdslb.com/'+value:value,location.href);if(!['https:','http:'].includes(url.protocol)||url.username||url.password||!/(^|\.)(hdslb|bilibili|bilivideo)\.com$/i.test(url.hostname))return '';url.protocol='https:';return url.href;}catch{return '';}}
function setProfileImage(host,className,url,alt){let image=$('.'+className,host);if(!url){image?.remove();return;}if(!image){image=document.createElement('img');image.className=className;image.alt=alt;image.referrerPolicy='no-referrer';image.onerror=()=>image.hidden=true;host.append(image);}if(image.getAttribute('src')!==url){image.hidden=false;image.src=url;}}
const PROFILE_MEDIA_CACHE='bili-space-backgrounds-v1',PROFILE_MEDIA_LIMIT=8*1024*1024,PROFILE_MEDIA_ENTRIES=12;const profileMediaBlobs=new Map(),profileMediaPending=new Map();
let profileMediaDisposed=false;
window.addEventListener('pagehide',event=>{
  if(event.persisted)return;
  profileMediaDisposed=true;
  for(const object of profileMediaBlobs.values())URL.revokeObjectURL(object);
  profileMediaBlobs.clear();
});
async function boundedProfileBlob(response){const type=response.headers.get('content-type')||'';if(!/^(image\/|video\/(mp4|webm))/.test(type)||Number(response.headers.get('content-length')||0)>PROFILE_MEDIA_LIMIT)return null;if(!response.body?.getReader){const blob=await response.blob();return blob.size<=PROFILE_MEDIA_LIMIT?blob:null;}const reader=response.body.getReader(),chunks=[];let size=0;for(;;){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>PROFILE_MEDIA_LIMIT){await reader.cancel();return null;}chunks.push(value);}return new Blob(chunks,{type});}
function cachedProfileMedia(value){const url=profileMediaUrl(value);if(!url||profileMediaDisposed)return Promise.resolve(url);if(profileMediaBlobs.has(url))return Promise.resolve(profileMediaBlobs.get(url));if(profileMediaPending.has(url))return profileMediaPending.get(url);if(typeof caches==='undefined'||!URL.createObjectURL)return Promise.resolve(url);
  const task=(async()=>{try{const cache=await caches.open(PROFILE_MEDIA_CACHE);let response=await cache.match(url),blob;if(response){blob=await boundedProfileBlob(response);}else{response=await fetch(url,{mode:'cors',credentials:'omit',cache:'force-cache',referrerPolicy:'no-referrer'});if(!response.ok||Number(response.headers.get('content-length')||0)>PROFILE_MEDIA_LIMIT)return url;blob=await boundedProfileBlob(response);if(!blob)return url;try{await cache.put(url,new Response(blob,{headers:{'Content-Type':blob.type}}));const keys=await cache.keys();for(const key of keys.slice(0,Math.max(0,keys.length-PROFILE_MEDIA_ENTRIES)))await cache.delete(key);}catch{}}
    if(profileMediaDisposed||!blob||blob.size>PROFILE_MEDIA_LIMIT||!/^(image\/|video\/(mp4|webm))/.test(blob.type))return url;const object=URL.createObjectURL(blob);profileMediaBlobs.set(url,object);return object;
  }catch{return url;}finally{profileMediaPending.delete(url);}})();profileMediaPending.set(url,task);return task;
}
function cachedProfileBanner(mid){try{const record=JSON.parse(localStorage.getItem('bili-space:background:'+mid)||'null');if(record?.mid!==String(mid)||Date.now()-record.updated>30*86400000)return {};return {banner:profileMediaUrl(record.banner),bannerStatic:profileMediaUrl(record.bannerStatic)};}catch{return {};}}
function rememberProfileBanner(profile){if(!profile?.banner)return;try{localStorage.setItem('bili-space:background:'+profile.mid,JSON.stringify({mid:String(profile.mid),banner:profileMediaUrl(profile.banner),bannerStatic:profileMediaUrl(profile.bannerStatic),updated:Date.now()}));}catch{}}
function bindCachedProfileMedia(media,source,ready){if(media.dataset.bsBackgroundSource===source)return;media.dataset.bsBackgroundSource=source;const apply=url=>{if(media.dataset.bsBackgroundSource!==source)return;if(media.getAttribute('src')!==url)media.src=url;ready?.();};if(profileMediaBlobs.has(source))apply(profileMediaBlobs.get(source));else cachedProfileMedia(source).then(apply);}
function cacheSpaceBackgrounds(){if(location.hostname!=='space.bilibili.com')return;for(const node of $$('.space-theme-bg,.header-toutu,.header-toutu [style*="background"],.space-header [style*="background-image"]')){const css=getComputedStyle(node).backgroundImage,match=css.match(/^url\((["']?)(.*?)\1\)$/);if(!match)continue;const source=profileMediaUrl(match[2]);if(!source)continue;const apply=url=>{if(!node.isConnected||node.dataset.bsBackgroundSource!==source)return;const current=getComputedStyle(node).backgroundImage;if(current.includes(source)||current.includes(match[2]))node.style.setProperty('background-image','url("'+url+'")',node.style.getPropertyPriority('background-image'));};node.dataset.bsBackgroundSource=source;if(profileMediaBlobs.has(source))apply(profileMediaBlobs.get(source));else cachedProfileMedia(source).then(apply);}}
function mergeAccountDecorations(info={},cardData={}){
  if(!accountProfile)return;const card=cardData.card||{},mid=String(accountProfile.mid);if(info.mid!==undefined&&String(info.mid)!==mid)info={};if(card.mid!==undefined&&String(card.mid)!==mid)return;
  const photo=info.top_photo_v2||info.toutu||{},theme=info.theme||{},pendant=info.pendant||card.pendant||accountProfile.pendant||{},vip=info.vip||card.vip||accountProfile.vip||{};
  accountProfile.face=profileMediaUrl(info.face||card.face||accountProfile.face);
  accountProfile.banner=profileMediaUrl(photo.l_200h_img||photo.l_img||OFFICIAL_SPACE_BANNERS[photo.sid]||theme.toutu||info.top_photo||cardData.space?.l_img||accountProfile.banner);
  accountProfile.bannerStatic=profileMediaUrl(info.top_photo||photo.l_img||accountProfile.banner);
  accountProfile.pendant=pendant;accountProfile.vip=vip;rememberProfileBanner(accountProfile);
}
function renderAccountDecorations(){
  const card=$('#account-card',shadow),account=$('.account',shadow),portrait=$('.account-portrait',card),banner=$('.account-banner',card),profile=accountProfile;
  // accountChecked stays 0 until the first status read finishes. Until then the header
  // cannot know whether this is a signed-out visitor or a slow network, so it shows a
  // neutral avatar placeholder instead of flashing "登录 B站" over a real profile.
  const settled=accountChecked!==0;
  const face=profileMediaUrl(profile?.face),pendant=profile?.pendant||{},vip=profile?.vip||{},reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
  const frame=profileMediaUrl((reduced&&pendant.image_enhance_frame)||pendant.image_enhance||pendant.image||pendant.image_enhance_frame);
  const vipType=Number(vip.type??vip.vipType),vipStatus=Number(vip.status??vip.vipStatus),isVip=vipType>0&&vipStatus===1;
  const badge=isVip?(profileMediaUrl(vip.avatar_subscript_url||vip.avatar_icon?.icon_resource?.url)||'https://i0.hdslb.com/bfs/seed/jinkela/short/user-avatar/'+(Number(vip.avatar_subscript)===2?'small-vip':'big-vip')+'.svg'):'';
  if(face){delete account.dataset.pending;if(!$('.account-face',account))account.replaceChildren();for(const host of [account,portrait]){setProfileImage(host,'account-face',face,profile.uname||'我的头像');setProfileImage(host,'account-pendant',frame,pendant.name||'头像挂件');setProfileImage(host,'account-vip-badge',badge,'大会员');}}else{portrait.replaceChildren();if(!profile&&settled){account.replaceChildren(document.createTextNode('登录 B站'));account.removeAttribute('title');account.setAttribute('aria-label','登录 B站');delete account.dataset.authenticated;account.href='https://passport.bilibili.com/login?gourl=https%3A%2F%2Fwww.bilibili.com%2F';}else if(!profile){account.dataset.pending='true';account.setAttribute('aria-label','正在读取账号');account.removeAttribute('title');}}
  portrait.hidden=!face;
  const label=$('.account-vip-label',card);label.textContent=isVip?(vip.label?.text||'大会员'):'';label.hidden=!isVip;
  const src=profileMediaUrl((reduced&&profile?.bannerStatic)||profile?.banner);banner.hidden=!src;
  if(!src){$('video',banner)?.pause();banner.replaceChildren();return;}
  const video=/\.(mp4|webm)(?:$|[?#])/i.test(src);let media=banner.firstElementChild;if(!media||media.tagName!==(video?'VIDEO':'IMG')){media=document.createElement(video?'video':'img');media.referrerPolicy='no-referrer';if(video){media.muted=true;media.loop=true;if(profile.bannerStatic&&profile.bannerStatic!==src)media.poster=profile.bannerStatic;media.playsInline=true;media.preload='metadata';media.setAttribute('aria-label','主页动态横幅');media.onerror=()=>{if(profile.bannerStatic&&profile.bannerStatic!==src){profile.banner=profile.bannerStatic;renderAccountDecorations();}else banner.hidden=true;};}else{media.alt='我的主页横幅';media.onerror=()=>banner.hidden=true;}banner.replaceChildren(media);}bindCachedProfileMedia(media,src,()=>{if(video&&!card.hidden&&!reduced)media.play().catch(()=>{});});
  if(video){if(!card.hidden&&!reduced)media.play().catch(()=>{});else media.pause();}
}
let accountProfile=null,accountStatsAt=0,accountStatsRequest=null,accountHideTimer,accountShowTimer,accountMotion;
let messageUnread={feed:{},direct:{}},messageAccount='',messageRequest=null,messageChecked=0;
function unreadNumber(value){return Number.isSafeInteger(value)&&value>0?Math.min(value,999999):0;}
function messageUnreadCounts(){
  const {feed:f,direct:d}=messageUnread;
  const likes=Math.max(unreadNumber(f.recv_like),unreadNumber(f.like)),replies=Math.max(unreadNumber(f.recv_reply),unreadNumber(f.reply)+unreadNumber(f.at));
  return {count:likes+replies+unreadNumber(f.follow??f.follower)+unreadNumber(f.up)+unreadNumber(f.coin)+unreadNumber(f.favorite)+unreadNumber(f.danmu)+unreadNumber(d.follow_unread)+unreadNumber(d.unfollow_unread),
    system:unreadNumber(f.sys_msg)+unreadNumber(d.biz_msg_follow_unread)+unreadNumber(d.biz_msg_unfollow_unread)>0};
}
/* Replies, mentions and likes show their counts; system notices and private messages only show a dot, as on the official site. */
function messageMenuCounts(){const {feed:f,direct:d}=messageUnread;return {reply:unreadNumber(f.reply)||unreadNumber(f.recv_reply),at:unreadNumber(f.at),love:Math.max(unreadNumber(f.recv_like),unreadNumber(f.like)),system:unreadNumber(f.sys_msg)+unreadNumber(d.biz_msg_follow_unread)+unreadNumber(d.biz_msg_unfollow_unread)>0,whisper:unreadNumber(d.follow_unread)+unreadNumber(d.unfollow_unread)>0};}
function renderMessageMenu(){
  const menu=shadow&&$('#messages-menu',shadow);if(!menu)return;const counts=messageMenuCounts();
  for(const item of $$('.messages-item',menu)){const value=counts[item.dataset.kind],badge=$('.messages-count',item),label=$('span',item).textContent;
    if(typeof value==='boolean'){badge.hidden=!value;badge.dataset.kind='dot';badge.textContent='';item.setAttribute('aria-label',value?label+'，有未读':label);}
    else{badge.hidden=!value;badge.dataset.kind='count';badge.textContent=value>99?'99+':String(value);item.setAttribute('aria-label',value?label+'，'+value+' 条未读':label);}}
}
function renderMessageUnread(){
  renderMessageMenu();if(!shadow)return;const link=$('.messages',shadow);if(!link)return;
  let badge=$('.message-unread',link);if(!badge){badge=document.createElement('span');badge.className='message-unread';badge.setAttribute('aria-hidden','true');link.append(badge);}
  const {count,system}=messageUnreadCounts();badge.hidden=!count&&!system;badge.dataset.kind=count?'count':'dot';badge.textContent=count?(count>99?'99+':String(count)):'';
  const label=count?'消息 · '+count+' 条未读互动或私信'+(system?'，另有系统消息':''):system?'消息 · 有未读系统消息':'消息';link.setAttribute('aria-label',label);link.title=label;
}
let messageMenuShowTimer,messageMenuHideTimer,messageMenuMotion;
function placeMessageMenu(menu,link){const r=link.getBoundingClientRect(),width=menu.offsetWidth||168;menu.style.left=Math.round(Math.max(12,Math.min(innerWidth-width-12,r.left+r.width/2-width/2)))+'px';menu.style.top=Math.round(r.bottom+8)+'px';}
function showMessageMenu(){
  clearTimeout(messageMenuHideTimer);const menu=$('#messages-menu',shadow),link=$('.messages',shadow);if(!menu||!link||link.hidden||!PREFS.headerMessages)return;
  if(menu.dataset.open==='true')return;menu.hidden=false;placeMessageMenu(menu,link);renderMessageMenu();menu.dataset.open='true';link.setAttribute('aria-expanded','true');
  if(Date.now()-messageChecked>15000)refreshMessageUnread(true);
  if(menu.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches){const visual=getComputedStyle(menu),from=messageMenuMotion?{opacity:visual.opacity,transform:visual.transform}:{opacity:0,transform:'translateY(-6px) scale(.97)'};messageMenuMotion?.cancel();const m=messageMenuMotion=menu.animate([from,{opacity:1,offset:.45},{opacity:1,transform:'none'}],{duration:300,easing:'cubic-bezier(.32,.72,0,1)'});m.onfinish=()=>{if(messageMenuMotion===m)messageMenuMotion=null;};}
}
function hideMessageMenu(instant=false){
  clearTimeout(messageMenuShowTimer);const menu=shadow&&$('#messages-menu',shadow);if(!menu||menu.dataset.open!=='true')return;menu.dataset.open='false';$('.messages',shadow)?.setAttribute('aria-expanded','false');
  if(instant||!menu.animate||matchMedia('(prefers-reduced-motion: reduce)').matches){messageMenuMotion?.cancel();messageMenuMotion=null;menu.hidden=true;return;}
  const visual=getComputedStyle(menu),from={opacity:visual.opacity,transform:visual.transform};messageMenuMotion?.cancel();const m=messageMenuMotion=menu.animate([from,{opacity:0,transform:'translateY(-4px) scale(.98)'}],{duration:140,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});
  m.onfinish=()=>{if(messageMenuMotion!==m)return;menu.hidden=menu.dataset.open!=='true';m.cancel();messageMenuMotion=null;};
}
const ICON_REFRESH='<svg class="route-refresh" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 11.5A8 8 0 1 1 17.7 6"/><path d="M20 4.5V9h-4.5"/></svg>';
function installRouteRefresh(){
  for(const link of $$('.primary-nav a[data-route]',shadow)){if($('.route-text',link))continue;const text=document.createElement('span');text.className='route-text';text.append(...link.childNodes);link.append(text);link.insertAdjacentHTML('beforeend',ICON_REFRESH);
    link.addEventListener('click',e=>{if(link.getAttribute('aria-current')!=='page'||e.button||e.ctrlKey||e.metaKey||e.shiftKey)return;e.preventDefault();e.stopImmediatePropagation();const icon=$('.route-refresh',link);icon.removeAttribute('data-spin');void icon.getBoundingClientRect();icon.dataset.spin='true';if(CHROME_VIEW)icon.addEventListener('animationend',()=>icon.removeAttribute('data-spin'),{once:true});beginNavigation?.((chromeLocation||location).href);setTimeout(()=>CHROME_VIEW?native('window',{action:'reload'}):location.reload(),140);},true);}
  syncRouteRefreshLabels();settleHeader();
}
function syncRouteRefreshLabels(){if(!shadow)return;for(const link of $$('.primary-nav a[data-route]',shadow)){const label=$('.route-text',link)?.textContent||link.textContent;link.removeAttribute('title');if(link.getAttribute('aria-current')==='page')link.setAttribute('aria-label','刷新'+label);else link.removeAttribute('aria-label');}}
function installVideoLinkDrag(){
  const button=$('.video-link',shadow);if(!button)return;let start=null;
  button.addEventListener('mousedown',e=>{if(e.button===0)start={x:e.screenX,y:e.screenY};});
  window.addEventListener('mousemove',e=>{if(!start||!(e.buttons&1))return;if(Math.hypot(e.screenX-start.x,e.screenY-start.y)>4){start=null;button.dataset.dragged='true';native('window',{action:'drag',screenX:e.screenX,screenY:e.screenY});}},true);
  window.addEventListener('mouseup',()=>{start=null;setTimeout(()=>delete button.dataset.dragged,0);},true);
  button.addEventListener('click',e=>{if(button.dataset.dragged==='true'){e.preventDefault();e.stopImmediatePropagation();delete button.dataset.dragged;}},true);
}
// While the pointer rests on an empty search box, its placeholder gives way to a random line from search-quips.txt.
// Lines are drawn from a shuffled deck, and two lines of the same kind (same opening) never come back to back.
let categoryEggForced=false,searchQuips=null,searchQuipDeck=[],searchQuipLast='';
const SEARCH_QUIPS_FALLBACK=['今天也要好好吃饭哦','三连不迷路，搜索不迷茫','搜索框：我准备好了','据说按回车会有好事发生','猫猫视频包治百病'];
function localAsset(path){return (typeof RUNTIME!=='undefined'&&['macos','linux','ios'].includes(RUNTIME.platform)?'bili-space://assets/':'https://bili-space.local/')+path;}
// Languages: the client's own UI (the shell's shadow root and the few elements it adds to pages) is written in Simplified
// Chinese and translated as it renders, from assets/i18n/<lang>.json (source text → translation; scripts/i18n_build.py).
// A text is only replaced when known phrases cover every Chinese character in it, so Bilibili's own content
// (titles, names, comments) that passes through the shell is never half-translated.
const LANGUAGES=[['zh-CN','简体中文'],['zh-TW','繁體中文（台灣）'],['zh-HK','繁體中文（香港）'],['yue','粵語'],['en','English'],['ja','日本語'],['ko','한국어'],['es','Español'],['fr','Français'],['de','Deutsch'],['ru','Русский'],['pt-BR','Português (Brasil)'],['lolcat','萌猫语 喵']];
const LANG_TAGS={'zh-CN':'zh-Hans-CN','zh-TW':'zh-Hant-TW','zh-HK':'zh-Hant-HK',yue:'yue-Hant-HK',lolcat:'zh-Hans-CN'};
function uiLanguage(){return LANGUAGES.some(x=>x[0]===PREFS.language)?PREFS.language:'zh-CN';}
function suggestedLanguage(){
  for(const raw of navigator.languages||[navigator.language||'']){const l=String(raw).toLowerCase();
    if(/^zh-(tw|hant-tw)/.test(l))return 'zh-TW';if(/^yue/.test(l))return 'yue';if(/^zh-(hk|mo|hant)/.test(l))return 'zh-HK';if(/^zh/.test(l))return 'zh-CN';if(/^pt/.test(l))return 'pt-BR';
    const hit=LANGUAGES.find(([k])=>k===l.split('-')[0]);if(hit)return hit[0];}
  return 'zh-CN';
}
let i18nLang='zh-CN',i18nDict=null,i18nRe=null,i18nLoading=null,i18nPageTimer=0;
const i18nTexts=new WeakMap(),i18nAttrs=new WeakMap(),I18N_ATTRS=['title','aria-label','placeholder','alt'];
const cjkCount=s=>(String(s).match(/[㐀-鿿豈-﫿]/g)||[]).length;
function translateText(src){
  if(!i18nDict||!src||!cjkCount(src))return src;
  const key=src.trim();if(Object.prototype.hasOwnProperty.call(i18nDict,key))return src.replace(key,i18nDict[key]);
  let covered=0;const out=src.replace(i18nRe,m=>{covered+=cjkCount(m);return i18nDict[m];});
  return covered===cjkCount(src)?out:src;
}
function i18nSkip(el){return !!el.closest?.('[data-i18n-skip],textarea,[contenteditable=true],style,script');}
function translateTextNode(n){
  const rec=i18nTexts.get(n),cur=n.data,src=rec&&cur===rec.out?rec.src:cur,out=translateText(src);
  if(out!==cur)n.data=out;i18nTexts.set(n,{src,out});
}
function translateAttrs(el){
  let map=i18nAttrs.get(el);
  for(const a of I18N_ATTRS){if(!el.hasAttribute(a))continue;const cur=el.getAttribute(a),rec=map?.[a],src=rec&&cur===rec.out?rec.src:cur,out=translateText(src);
    if(out!==cur)el.setAttribute(a,out);(map||(map={}))[a]={src,out};}
  if(map)i18nAttrs.set(el,map);
}
function translateTree(node){
  if(!node)return;
  if(node.nodeType===3){if(node.parentElement&&!i18nSkip(node.parentElement))translateTextNode(node);return;}
  if(node.nodeType!==1&&node.nodeType!==11)return;
  if(node.nodeType===1){if(i18nSkip(node))return;translateAttrs(node);}
  const walk=document.createTreeWalker(node,NodeFilter.SHOW_ELEMENT|NodeFilter.SHOW_TEXT,{acceptNode:n=>n.nodeType===1&&n.matches('[data-i18n-skip],style,script,textarea')?NodeFilter.FILTER_REJECT:NodeFilter.FILTER_ACCEPT});
  for(let n=walk.nextNode();n;n=walk.nextNode()){if(n.nodeType===3)translateTextNode(n);else translateAttrs(n);}
}
const i18nObserver=new MutationObserver(records=>{for(const r of records){
  if(r.type==='characterData'){if(r.target.parentElement&&!i18nSkip(r.target.parentElement))translateTextNode(r.target);}
  else if(r.type==='attributes'){if(!i18nSkip(r.target))translateAttrs(r.target);}
  else r.addedNodes.forEach(translateTree);}});
const i18nWatched=new WeakSet();
function watchI18n(node){if(!node||i18nWatched.has(node))return;i18nWatched.add(node);translateTree(node);i18nObserver.observe(node,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:I18N_ATTRS});}
// Elements the client adds to Bilibili's pages; the page itself is never observed (danmaku would make that costly).
function watchPageI18n(again=false){for(const el of document.querySelectorAll('[id^="bili-space-"]:not(#bili-space-root),[class^="bs-"]:not([class^="bs-"] *)')){if(again&&i18nWatched.has(el))translateTree(el);else watchI18n(el);}}
function loadDictionary(lang){
  return fetch(localAsset('i18n/'+lang+'.json')).then(r=>r.ok?r.json():null).catch(()=>null).then(dict=>{
    if(!dict)return null;const keys=Object.keys(dict).filter(k=>dict[k]!==null&&dict[k]!==k).sort((a,b)=>b.length-a.length);
    return {dict,re:new RegExp(keys.map(k=>k.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')).join('|'),'g')};});
}
function setLanguage(lang){
  if(!LANGUAGES.some(x=>x[0]===lang))lang='zh-CN';
  const tag=LANG_TAGS[lang]||lang;if(root)root.setAttribute('lang',tag);if(CHROME_VIEW)document.documentElement.lang=tag;
  searchQuips=null;searchQuipDeck=[];
  // Pages are only rescanned for the client's own elements while a translation is active (Simplified Chinese needs none).
  clearInterval(i18nPageTimer);i18nPageTimer=0;if(CONTENT_VIEW&&lang!=='zh-CN')i18nPageTimer=setInterval(watchPageI18n,1500);
  const apply=()=>{if(shadow)translateTree(shadow);if(CONTENT_VIEW)watchPageI18n(true);translateTree(accessibleCc?.select);};
  if(lang==='zh-CN'){i18nLang=lang;i18nDict=null;i18nRe=null;apply();return Promise.resolve();}
  const ticket=i18nLoading=loadDictionary(lang).then(d=>{if(i18nLoading!==ticket)return;i18nLang=lang;i18nDict=d?.dict||null;i18nRe=d?.re||null;apply();});
  return ticket;
}
function startI18n(){
  if(!shadow)return;watchI18n(shadow);
  const lang=uiLanguage();if(lang!=='zh-CN'){root.style.visibility='hidden';const show=()=>{root.style.visibility='';};setLanguage(lang).then(show,show);setTimeout(show,700);}
  else setLanguage(lang);
}
// Once per install and after updating to a version that brings languages: pick one (the system language is preselected).
let languageTimer=0;
function scheduleLanguagePicker(delay=800){
  if(PREFS.languageChosen||CONTENT_VIEW||typeof RUNTIME==='undefined')return;
  clearTimeout(languageTimer);languageTimer=setTimeout(()=>{
    if(PREFS.languageChosen||!shadow||$('#language-pick',shadow))return;
    const page=String((CHROME_VIEW?chromeLocation:location.href)||'');
    if(document.visibilityState!=='visible'||!/^https:\/\/[^/]*bilibili\.com\//.test(page)||$('#settings:not([hidden])',shadow)){scheduleLanguagePicker(1000);return;}
    showLanguagePicker();
  },delay);
}
function showLanguagePicker(){
  if(!shadow||$('#language-pick',shadow))return;
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches,previous=shadow.activeElement;let choice=PREFS.language&&LANGUAGES.some(x=>x[0]===PREFS.language)?PREFS.language:suggestedLanguage();
  const layer=document.createElement('div');layer.id='language-pick';layer.className='wn-layer';layer.dataset.i18nSkip='';
  layer.innerHTML=`<section class="wn-card lang-card" role="dialog" aria-modal="true" aria-labelledby="lang-title">
<header><div><p class="wn-eyebrow">Bili-Space</p><h2 id="lang-title">选择语言 · Language</h2></div></header>
<div class="lang-grid" role="radiogroup" aria-label="Language">${LANGUAGES.map(([k,n])=>`<button type="button" role="radio" data-lang="${k}" aria-checked="${k===choice}">${escapeHtml(n)}</button>`).join('')}</div>
<footer><span class="wn-gap"></span><button type="button" class="wn-primary" data-lang-ok>OK</button></footer></section>`;
  shadow.append(layer);reportChromeLayout();
  const card=$('.wn-card',layer);
  const pick=k=>{choice=k;$$('[data-lang]',layer).forEach(b=>b.setAttribute('aria-checked',String(b.dataset.lang===k)));};
  const close=()=>{update({language:choice,languageChosen:true});const done=()=>{layer.remove();reportChromeLayout();previous?.focus?.();scheduleOnboarding();scheduleWhatsNew();};
    if(still)done();else{card.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.97)'}],{duration:220,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:260,easing:'ease-in',fill:'forwards'}).onfinish=done;}};
  layer.addEventListener('click',e=>{const b=e.target.closest('[data-lang]');if(b){pick(b.dataset.lang);return;}if(e.target.closest('[data-lang-ok]'))close();});
  layer.addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();close();}else if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close();}
    else if(['ArrowRight','ArrowLeft','ArrowDown','ArrowUp'].includes(e.key)){e.preventDefault();const i=LANGUAGES.findIndex(x=>x[0]===choice),step={ArrowRight:1,ArrowLeft:-1,ArrowDown:2,ArrowUp:-2}[e.key];pick(LANGUAGES[(i+step+LANGUAGES.length)%LANGUAGES.length][0]);$(`[data-lang="${choice}"]`,layer).focus();}});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:240,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(14px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:'cubic-bezier(.32,.72,0,1)'});}
  requestAnimationFrame(()=>$(`[data-lang="${choice}"]`,layer)?.focus({preventScroll:true}));
}
function loadSearchQuips(){
  if(searchQuips)return searchQuips;
  const lang=uiLanguage(),file={'zh-CN':'search-quips.txt','zh-TW':'search-quips.zh-TW.txt','zh-HK':'search-quips.zh-HK.txt',yue:'search-quips.zh-HK.txt',lolcat:'search-quips.lolcat.txt'}[lang];
  if(!file)return searchQuips=Promise.resolve(SEARCH_QUIPS_FALLBACK);
  searchQuips=fetch(localAsset(file)).then(r=>r.ok?r.text():'').then(text=>{const list=text.split(/\r?\n/).map(x=>x.trim()).filter(Boolean);return list.length?list:SEARCH_QUIPS_FALLBACK;}).catch(()=>SEARCH_QUIPS_FALLBACK);
  return searchQuips;
}
function nextSearchQuip(list){
  for(let tries=0;tries<6;tries++){
    if(!searchQuipDeck.length){searchQuipDeck=list.slice();for(let i=searchQuipDeck.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[searchQuipDeck[i],searchQuipDeck[j]]=[searchQuipDeck[j],searchQuipDeck[i]];}}
    const line=searchQuipDeck.pop();if(tries<5&&searchQuipLast&&line.slice(0,3)===searchQuipLast.slice(0,3))continue;searchQuipLast=line;return line;
  }
  return searchQuipDeck.pop()||list[0];
}
function installSearchQuips(){
  const form=$('.search',shadow),input=$('.search input',shadow);if(!form||!input||$('.search-quip',form))return;
  const placeholder=input.getAttribute('placeholder')||'';
  const layer=document.createElement('span');layer.className='search-quip';layer.setAttribute('aria-hidden','true');
  const plain=document.createElement('span'),quip=document.createElement('span');plain.className='sq-plain';quip.className='sq-line';plain.textContent=placeholder;
  // Three fading copies trail the line as it sweeps in: a left-to-right motion blur that closes up as the line slows.
  const trails=[0,1,2].map(()=>{const t=document.createElement('span');t.className='sq-trail';return t;});
  layer.append(plain,...trails,quip);form.insertBefore(layer,input.nextSibling);
  const still=()=>matchMedia('(prefers-reduced-motion: reduce)').matches;
  // One rule decides what shows: a line while the pointer is on the box and it is empty, the placeholder otherwise.
  let hovering=false,shown=false,motions=[],list=null;
  const stop=()=>{motions.forEach(m=>m.cancel());motions=[];};
  const play=(el,frames,options)=>{const m=el.animate(frames,{fill:'both',...options,duration:still()?1:options.duration,delay:still()?0:(options.delay||0)});motions.push(m);return m;};
  const SWEEP='cubic-bezier(.16,1,.3,1)';
  const sync=(instant=false)=>{
    const want=hovering&&!input.value&&!!list;
    if(want===shown)return;shown=want;stop();
    if(want){
      const line=nextSearchQuip(list);quip.textContent=line;trails.forEach(t=>t.textContent=line);quip.style.fontSize='';
      input.setAttribute('placeholder','');layer.dataset.on='true';
      // A long line shrinks to fit the box (down to 10.5px) before it is cut with an ellipsis.
      const room=layer.clientWidth,need=quip.scrollWidth;const size=room&&need>room?Math.max(10.5,12*room/need).toFixed(2)+'px':'';quip.style.fontSize=size;trails.forEach(t=>t.style.fontSize=size);
      // The placeholder fades away gradually from its left end, the same way the new line arrives.
      play(plain,[{maskPosition:'100% 0',webkitMaskPosition:'100% 0',transform:'none',filter:'blur(0)'},{maskPosition:'0% 0',webkitMaskPosition:'0% 0',transform:'translateX(10px)',filter:'blur(1.5px)'}],{duration:300,easing:'cubic-bezier(.32,.72,0,1)'});
      play(quip,[{clipPath:'inset(0 100% 0 0)',transform:'translateX(-22px)',filter:'blur(3px)',opacity:.4},{clipPath:'inset(0 0 0 0)',transform:'none',filter:'blur(0)',opacity:1}],{duration:560,delay:150,easing:SWEEP});
      // The trails are revealed by the same wipe, so the streak only ever lies behind the leading edge.
      trails.forEach((t,k)=>play(t,[{clipPath:'inset(0 100% 0 0)',transform:`translateX(${-(30+k*16)}px)`,opacity:0,filter:`blur(${2+k}px)`},{offset:.22,opacity:.3-k*.08},{clipPath:'inset(0 0 0 0)',transform:'translateX(0)',opacity:0,filter:'blur(0)'}],{duration:440+k*70,delay:150,easing:SWEEP}));
      return;
    }
    const done=()=>{if(shown)return;stop();delete layer.dataset.on;input.setAttribute('placeholder',placeholder);};
    if(instant||input.value){done();return;}
    // On the way out the line draws back into its left edge, then the placeholder settles in again.
    play(quip,[{clipPath:'inset(0 0 0 0)',transform:'none',opacity:1},{clipPath:'inset(0 100% 0 0)',transform:'translateX(-10px)',opacity:.3}],{duration:270,easing:'cubic-bezier(.45,0,.75,.35)'});
    play(plain,[{opacity:0,transform:'translateX(-8px)',filter:'blur(2px)'},{opacity:1,transform:'none',filter:'blur(0)'}],{duration:320,delay:230,easing:'cubic-bezier(.32,.72,0,1)'}).onfinish=done;
  };
  form.addEventListener('pointerenter',e=>{if(e.pointerType&&e.pointerType!=='mouse')return;hovering=true;if(list)sync();else loadSearchQuips().then(l=>{list=l;sync();});});
  form.addEventListener('pointerleave',()=>{hovering=false;sync();});
  input.addEventListener('input',()=>sync(true));
}
// Rest the pointer on the avatar for 10 seconds and it starts to turn, slowly at first and ever faster, smeared by a
// rotational motion blur (fading copies spread behind it by its speed). Leaving lets it brake in the same direction
// and settle upright on a whole turn, the smear closing up as it slows.
function installAvatarSpin(){
  const account=$('.account',shadow);if(!account||account.dataset.spin)return;account.dataset.spin='ready';
  const TRAILS=4,MAX_SPEED=1080,WAIT=10000;
  let hoverAt=0,angle=0,speed=0,frame=0,last=0,brake=null,ghosts=[];
  const reduced=()=>matchMedia('(prefers-reduced-motion: reduce)').matches;
  const face=()=>account.querySelector(':scope>.account-face:not(.account-spin-ghost)');
  // Only the face turns; the pendant and the badge stay put. Each trail is a copy of the face placed just under the
  // pendant, rebuilt whenever the avatar itself is redrawn.
  // The face is centred with a transform of its own; the turn is appended to it so it spins about its visual centre.
  let spinning=null,base='';
  const ensureGhosts=()=>{
    const img=face();if(spinning&&spinning!==img){spinning.style.transform='';spinning.style.filter='';}
    if(img&&spinning!==img){img.style.transform='';const t=getComputedStyle(img).transform;base=t&&t!=='none'?t:'';}spinning=img;
    if(ghosts.length&&ghosts.every(g=>g.isConnected)&&ghosts[0].dataset.src===img?.src)return;
    ghosts.forEach(g=>g.remove());ghosts=[];if(!img)return;
    for(let k=1;k<=TRAILS;k++){const g=img.cloneNode();g.alt='';g.classList.add('account-spin-ghost');g.setAttribute('aria-hidden','true');g.dataset.src=img.src;img.after(g);ghosts.push(g);}
  };
  const paint=()=>{
    ensureGhosts();if(!spinning)return;
    const smear=Math.min(1,speed/MAX_SPEED),turn=angle%360;
    spinning.style.transform=`${base} rotate(${turn.toFixed(2)}deg)`;spinning.style.filter=smear>.02?`blur(${(smear*.9).toFixed(2)}px)`:'';
    ghosts.forEach((g,i)=>{const k=i+1,lag=Math.min(70,speed*.014*k);g.style.transform=`${base} rotate(${(turn-lag).toFixed(2)}deg)`;g.style.opacity=(smear*.42/k).toFixed(3);});
  };
  const reset=()=>{angle=0;speed=0;brake=null;if(spinning){spinning.style.transform='';spinning.style.filter='';}spinning=null;ghosts.forEach(g=>g.remove());ghosts=[];};
  const tick=now=>{
    const dt=Math.min(.05,(now-last)/1000)||0;last=now;
    if(brake){
      const t=Math.min(1,(now-brake.start)/brake.duration),e=1-(1-t)*(1-t);
      angle=brake.from+(brake.to-brake.from)*e;speed=brake.speed*(1-t);
      if(t>=1){reset();frame=0;return;}
    }else if(hoverAt&&now-hoverAt>=WAIT){
      // Ever faster: the speed grows with the square of the time spent spinning, up to three turns a second.
      const spun=(now-hoverAt-WAIT)/1000;speed=Math.min(MAX_SPEED,18+40*spun+32*spun*spun);angle+=speed*dt;
    }
    if(speed||brake)paint();frame=requestAnimationFrame(tick);
  };
  const run=()=>{if(!frame){last=performance.now();frame=requestAnimationFrame(tick);}};
  // The header redraws around the avatar (its card, the hover styles) and can report a leave and a re-entry within a few
  // frames while the pointer has not moved; only a leave that lasts 180ms counts, so the 10 seconds are not reset.
  let leaveTimer=0;
  account.addEventListener('pointerenter',e=>{if(e.pointerType&&e.pointerType!=='mouse')return;if(leaveTimer){clearTimeout(leaveTimer);leaveTimer=0;return;}if(reduced()||brake)return;hoverAt=performance.now();run();});
  account.addEventListener('pointerleave',()=>{clearTimeout(leaveTimer);leaveTimer=setTimeout(()=>{leaveTimer=0;
    hoverAt=0;if(!speed||brake){if(!speed&&!brake){cancelAnimationFrame(frame);frame=0;}return;}
    // Brake in the same direction and land upright: the stop is the next whole turn past about a second of braking.
    const from=angle,to=Math.ceil((from+speed*.6)/360)*360,duration=Math.min(3200,Math.max(450,2000*(to-from)/Math.max(speed,1)));
    brake={from,to,duration,speed,start:performance.now()};run();
  },180);});
}
// 换一换 lives in the client's own layer (like the settings button) on the home page: it stays put while the feed
// scrolls, and asks the visible page to roll its feed. The page's own roll buttons are hidden behind it.
const ICON_ROLL='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 11a8 8 0 0 0-14.5-4.6L4 8"/><path d="M4 4v4h4"/><path d="M4 13a8 8 0 0 0 14.5 4.6L20 16"/><path d="M20 20v-4h-4"/></svg>';
function installFeedRoll(){
  if(!CHROME_VIEW||$('#feed-roll',shadow))return;
  const button=document.createElement('button');button.id='feed-roll';button.type='button';button.className='feed-roll';button.hidden=true;button.setAttribute('aria-label','换一换');button.title='换一批推荐';
  button.innerHTML=ICON_ROLL+'<span>换一换</span>';shadow.append(button);
  const top=document.createElement('button');top.id='page-top';top.type='button';top.className='page-top';top.hidden=true;top.setAttribute('aria-label','回到顶部');
  top.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 7.5 18 14H6z"/></svg><span>顶部</span>';shadow.append(top);
  top.addEventListener('click',()=>native('page-top'));
  let turn=0;
  button.addEventListener('click',()=>{native('feed-roll');turn+=360;const icon=$('svg',button);
    if(icon&&!matchMedia('(prefers-reduced-motion: reduce)').matches)icon.animate([{rotate:`${turn-360}deg`},{rotate:`${turn}deg`}],{duration:620,easing:'cubic-bezier(.32,.72,0,1)',fill:'forwards'});});
  syncFeedRoll();
}
// ---- 首页左下角的过滤按钮：常用的几条直接在小面板里改，改完首页换一批；屏蔽名单等在设置里 ----
const FEED_SWITCHES=[['feedOnlyFollow','只看关注'],['feedHideWatched','不推荐看过的']];
const ICON_FILTER='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4.6 5h14.8a.9.9 0 0 1 .68 1.49L14.5 12.9v4.55a1 1 0 0 1-.53.88l-3.44 1.84a.7.7 0 0 1-1.03-.62V12.9L3.92 6.49A.9.9 0 0 1 4.6 5Z"/></svg>';
let feedFilterTimer=0,feedFilterDirty=false;
const feedQuickOn=()=>FEED_SWITCHES.some(([k])=>PREFS[k])||FEED_LIMITS.some(([k])=>Number(PREFS[k])>0);
function installFeedFilter(){
  if(CONTENT_VIEW||!shadow||$('#feed-filter',shadow))return;
  const button=document.createElement('button');button.id='feed-filter';button.type='button';button.hidden=true;button.title='首页过滤';button.setAttribute('aria-label','首页过滤');
  button.setAttribute('aria-haspopup','dialog');button.setAttribute('aria-controls','feed-filter-panel');button.setAttribute('aria-expanded','false');button.innerHTML=ICON_FILTER;
  const panel=document.createElement('section');panel.id='feed-filter-panel';panel.hidden=true;panel.tabIndex=-1;panel.setAttribute('role','dialog');panel.setAttribute('aria-label','首页过滤');
  panel.innerHTML='<div class="ff-head"><h2>首页过滤</h2><button type="button" data-feed-reset>重置</button></div>'+FEED_SWITCHES.map(([k,n])=>`<label>${n}<input type="checkbox" data-feed="${k}"></label>`).join('')
    +FEED_LIMITS.map(([k,n,,options])=>`<label>${n}<select data-feed="${k}">${options.map(([v,t])=>`<option value="${v}">${t}</option>`).join('')}</select></label>`).join('')+'<button type="button" data-feed-more>更多过滤设置</button>';
  shadow.append(button,panel);
  const change=patch=>{update(patch);feedFilterDirty=true;clearTimeout(feedFilterTimer);
    // Windows 的面板在顶栏层，首页重新载入时它还开着，马上就能看到效果；其他平台在同一个页面里，关掉面板再换
    if(CHROME_VIEW)feedFilterTimer=setTimeout(rollAfterFilter,350);};
  button.addEventListener('click',()=>{if(!panel.hidden){closeFeedFilter();return;}panel.hidden=false;button.setAttribute('aria-expanded','true');syncFeedFilter();panel.focus({preventScroll:true});reportChromeLayout();});
  panel.addEventListener('change',e=>{const el=e.target,key=el.dataset.feed;if(!key)return;const value=el.type==='checkbox'?el.checked:Number(el.value);change({[key]:value});if(key==='feedOnlyFollow'&&value&&!accountProfile?.mid)toast('登录后才能只看关注');});
  panel.addEventListener('click',e=>{if(e.target.closest('[data-feed-reset]')){change(Object.fromEntries([...FEED_SWITCHES.map(([k])=>[k,false]),...FEED_LIMITS.map(([k])=>[k,0])]));panel.focus({preventScroll:true});}
    else if(e.target.closest('[data-feed-more]')){closeFeedFilter();openSettings('clean',false,true);}});
  panel.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();closeFeedFilter();button.focus();}});
  // 点到网页上时焦点会离开顶栏层；下拉框展开时焦点还在面板里
  panel.addEventListener('focusout',()=>setTimeout(()=>{if(!panel.hidden&&(!document.hasFocus()||!panel.contains(shadow.activeElement))&&shadow.activeElement!==button)closeFeedFilter();}));
  document.addEventListener('pointerdown',e=>{const path=e.composedPath();if(!path.includes(panel)&&!path.includes(button))closeFeedFilter();},{passive:true});
  syncFeedFilter();
}
function rollAfterFilter(){clearTimeout(feedFilterTimer);if(!feedFilterDirty)return;feedFilterDirty=false;if(CHROME_VIEW)native('feed-roll');else rollFeed();}
function closeFeedFilter(){const panel=shadow&&$('#feed-filter-panel',shadow);if(!panel||panel.hidden)return;panel.hidden=true;$('#feed-filter',shadow).setAttribute('aria-expanded','false');reportChromeLayout();rollAfterFilter();}
function syncFeedFilter(){
  const button=shadow&&$('#feed-filter',shadow),panel=shadow&&$('#feed-filter-panel',shadow);if(!button||!panel)return;
  const home=pageKind(chromeLocation||location)==='home';if(button.hidden===home){button.hidden=!home;reportChromeLayout();}if(!home)closeFeedFilter();
  button.dataset.on=String(feedQuickOn()||!!PREFS.feedBlockUps?.length||!!PREFS.feedBlockWords?.length);$('[data-feed-reset]',panel).hidden=!feedQuickOn();
  for(const el of $$('[data-feed]',panel)){if(el.type==='checkbox')el.checked=!!PREFS[el.dataset.feed];else el.value=String(PREFS[el.dataset.feed]||0);}
}
let pageScrolled=false;
function syncFeedRoll(){if(!CHROME_VIEW||!shadow)return;const button=$('#feed-roll',shadow),top=$('#page-top',shadow);if(!button||!top)return;const home=pageKind(chromeLocation||location)==='home';
  if(button.hidden===!home&&top.hidden===!(home&&pageScrolled))return;button.hidden=!home;top.hidden=!(home&&pageScrolled);reportChromeLayout();}
function setPageScrolled(on){if(!CHROME_VIEW)return;pageScrolled=!!on;syncFeedRoll();scheduleHomeLayout();}
// The page tells the client's layer when it has scrolled far enough for 顶部 to be worth showing (and again when it comes to the front).
function watchPageScroll(){if(!CONTENT_VIEW)return;let was=null,frame=0;const check=()=>{frame=0;const past=scrollY>innerHeight*.6;if(past!==was){was=past;native('page-scrolled',{past});}};
  addEventListener('scroll',()=>{if(!frame)frame=requestAnimationFrame(check);},{passive:true});document.addEventListener('visibilitychange',()=>{if(!document.hidden){was=null;check();}});check();}
function scrollPageTop(){if(CONTENT_VIEW)scrollTo({top:0,behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'auto':'smooth'});}
// B 站自己的「换一换」只换头部。整页重新载入，从源站获取下一批推荐。
const homeHead=()=>[...new Set([...document.querySelectorAll('a[href*="/video/BV"]')].map(a=>a.getAttribute('href').match(/BV\w+/)?.[0]).filter(Boolean))].slice(0,8);
function rollFeed(){if(!PAGE_VIEW||pageKind(location)!=='home')return;try{sessionStorage.removeItem('bs-feed-log');sessionStorage.removeItem('bs-feed-pos');sessionStorage.setItem('bs-roll-from',homeHead().join());}catch{}
  history.scrollRestoration='manual';scrollTo(0,0);
  const u=new URL(location.href);u.searchParams.set('bs-roll',Date.now().toString(36));location.replace(u.href);}
// 重新载入后的头部和换之前一半以上相同，才算没换（再点一次 B 站自己的换一换）；还没出来也算没换
function rollStale(from,now){return !now.length||now.filter(id=>from.includes(id)).length*2>now.length;}
function finishHomeRoll(){
  if(!PAGE_VIEW||pageKind(location)!=='home')return;
  const u=new URL(location.href);if(!u.searchParams.has('bs-roll'))return;
  u.searchParams.delete('bs-roll');history.replaceState(history.state,'',u.pathname+u.search+u.hash);
  // 服务端直出的头部通常已经是新的一批，再点一次等于刷新两次（有时还把旧视频换回来）。只有头部真的没换时才补点。
  let from=[];try{from=(sessionStorage.getItem('bs-roll-from')||'').split(',').filter(Boolean);sessionStorage.removeItem('bs-roll-from');}catch{}
  const stale=()=>rollStale(from,homeHead());
  // 点站点的实际按钮，外层 .feed-roll-btn 只是容器。
  let tries=0;
  const roll=()=>{
    if(pageKind(location)!=='home'||!stale())return;
    const button=$('.feed-roll-btn button')||$('button.feed-roll-btn,button.roll-btn');
    if(button&&!button.disabled){button.click();return;}
    if(++tries<40)setTimeout(roll,150);
  };
  // SSR may already contain an inert button. Give the site's scripts time to hydrate it first.
  const start=()=>setTimeout(roll,400);
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
}
try{finishHomeRoll();}catch{}
// The search box's left edge is a grip: drag it to make the box wider or narrower (remembered; double-click resets).
// While it moves the box squashes like jelly with the speed of the drag, and on release it springs back with a wobble.
function installSearchGrip(){
  const form=$('.search',shadow);if(!form||$('.search-grip',form))return;
  const grip=document.createElement('span');grip.className='search-grip';grip.setAttribute('role','separator');grip.setAttribute('aria-orientation','vertical');grip.setAttribute('aria-label','拖动调整搜索栏宽度');grip.title='拖动调整搜索栏宽度 · 双击恢复';form.prepend(grip);
  const still=()=>matchMedia('(prefers-reduced-motion: reduce)').matches;
  // offsetWidth is the box's own width, free of the header's CSS zoom and of the squash; pointer travel is converted
  // with the zoom measured when the drag starts.
  let ratio=1;const measure=()=>form.offsetWidth;
  const apply=w=>{if(!w){form.style.removeProperty('--search-width');form.removeAttribute('data-sized');}else{form.style.setProperty('--search-width',w.toFixed(1)+'px');form.dataset.sized='true';}requestAnimationFrame(layoutHeaderLeading);};
  apply(Number(PREFS.searchWidth)||0);
  // The width chases the pointer at a limited speed (lagging behind is fine); the squash follows how fast the width
  // actually moves, through a damped spring on the height, so it settles with a wobble when the box catches up.
  const MAX_SPEED=900,input=$('input',form);let width=0,goal=0,widthSpeed=0,y=1,vy=0,lean=0,frame=0,last=0,dragging=false,maxWidth=640;
  const step=now=>{const dt=Math.min(.034,(now-last)/1000||.016);last=now;
    if(goal&&width){const want=Math.max(-MAX_SPEED,Math.min(MAX_SPEED,(goal-width)*14));widthSpeed+=(want-widthSpeed)*Math.min(1,dt*18);const move=widthSpeed*dt;
      if(Math.abs(goal-width)<.3&&Math.abs(widthSpeed)<6){width=goal;widthSpeed=0;}else width+=Math.abs(move)>Math.abs(goal-width)?goal-width:move;apply(width);}
    // A soft, lightly damped spring: it overshoots and wobbles like a drop of liquid. Squashed, the corners round off
    // further; moving, the box leans the way it is being pulled.
    const target=1-Math.min(.3,Math.abs(widthSpeed)/MAX_SPEED*.3);vy+=(-150*(y-target)-4.2*vy)*dt;y+=vy*dt;
    lean+=((Math.max(-1,Math.min(1,widthSpeed/MAX_SPEED))*-7)-lean)*Math.min(1,dt*10);
    // Only the box's backing plate deforms; the text, the line and the search icon stay crisp, and the corners keep their radius.
    // Height only: the plate squashes and springs vertically; its width always matches the box.
    const sy=Math.max(.66,Math.min(1.22,y)),sx=1;form.style.setProperty('--jelly',`scaleY(${sy.toFixed(4)})`);
    // The plate stretches from its right edge, so its left edge moves; the grip and the text ride along with that edge.
    form.style.setProperty('--jelly-edge',(-(sx-1)*form.offsetWidth).toFixed(2)+'px');
    const resting=!dragging&&width===goal&&Math.abs(y-1)<.002&&Math.abs(vy)<.01&&Math.abs(lean)<.05;
    if(resting){endJelly();frame=0;y=1;vy=0;lean=0;reportChromeLayout();return;}frame=requestAnimationFrame(step);};
  // The plate copies the field's own look when the motion starts, so it matches every theme and the frosted style.
  const startJelly=()=>{if(form.dataset.jelly||!input)return;const cs=getComputedStyle(input);
    for(const [name,value] of [['--jelly-bg',cs.backgroundColor],['--jelly-border',cs.borderTopWidth+' solid '+cs.borderTopColor],['--jelly-radius',cs.borderTopLeftRadius],['--jelly-shadow',cs.boxShadow]])form.style.setProperty(name,value);form.dataset.jelly='true';};
  const endJelly=()=>{delete form.dataset.jelly;for(const name of ['--jelly','--jelly-edge','--jelly-bg','--jelly-border','--jelly-radius','--jelly-shadow'])form.style.removeProperty(name);};
  const run=()=>{startJelly();if(!frame){last=performance.now();frame=requestAnimationFrame(step);}};
  // The widest the box may get: its left edge stays 24px clear of the rightmost thing on the header's left side.
  const roomLeft=()=>{const left=form.getBoundingClientRect().left;let edge=0;const stripOpen=$('.back',shadow)?.getAttribute('aria-expanded')==='true';for(const el of $$('.header-left :is(a,button,.brand-label)',shadow)){if(el.closest('.search')||(!stripOpen&&el.closest('.category-links')))continue;const r=el.getBoundingClientRect();if(r.width&&r.height&&getComputedStyle(el).visibility!=='hidden'&&r.right<left+4)edge=Math.max(edge,r.right);}
    // The centre column (logo, and the clock / video link docked beside it) has to fit between them as well.
    const brand=$('.brand',shadow),dock=$('.brand-leading',shadow);const clockNode=$('.header-clock',shadow),linkNode=$('.video-link',shadow);const docked=(PREFS.showClock?(clockNode?.scrollWidth||44)+52:0)+(linkNode&&!linkNode.hidden?44:0);const centre=(brand&&!brand.hidden?brand.getBoundingClientRect().width:0)+(docked?(docked+16)*(ratio||1):0);
    return Math.max(140,Math.min(640,measure()+(left-edge-24-centre)/ratio));};
  let startX=0,startW=0;
  grip.addEventListener('pointerdown',e=>{if(e.button)return;e.preventDefault();grip.setPointerCapture(e.pointerId);dragging=true;form.dataset.dragging='true';startX=e.clientX;startW=width=goal=measure();ratio=(form.getBoundingClientRect().width/Math.max(1,startW))||1;widthSpeed=0;maxWidth=roomLeft();if(!still())run();});
  grip.addEventListener('pointermove',e=>{if(!dragging)return;goal=Math.max(140,Math.min(maxWidth,startW+(startX-e.clientX)/ratio));if(still()){width=goal;apply(width);}else run();});
  const end=()=>{if(!dragging)return;dragging=false;delete form.dataset.dragging;update({searchWidth:Math.round(goal)});if(still()){apply(goal);reportChromeLayout();}else{vy+=1.2;run();}};
  grip.addEventListener('pointerup',end);grip.addEventListener('pointercancel',end);
  grip.addEventListener('dblclick',()=>{goal=width=0;apply(0);update({searchWidth:0});if(!still()){vy-=2;run();}reportChromeLayout();});
}
// A quiet easter egg: the 稍后再看 clock tells the real time. The hour hand is drawn pointing at 12 and the minute hand
// at 3; both turn from there, updated every second so the minute hand creeps instead of jumping. Pressing the button
// spins the hands (the face stays still): the minute hand races four quick turns and the hour hand one, both coming
// back to the current time, the minute hand with a little overshoot.
let clockHandsTimer=0;
function clockAngles(){const now=new Date(),m=now.getMinutes()+now.getSeconds()/60+now.getMilliseconds()/60000;return {minute:m*6-90,hour:(now.getHours()%12+m/60)*30};}
function syncClockHands(){
  clearTimeout(clockHandsTimer);if(!CHROME_VIEW||!shadow)return;const link=$('.watchlater',shadow);if(!link)return;
  const {minute,hour}=clockAngles();$('.wl-minute',link)?.style.setProperty('rotate',minute.toFixed(2)+'deg');$('.wl-hour',link)?.style.setProperty('rotate',hour.toFixed(2)+'deg');
  if(!document.hidden&&!link.hidden)clockHandsTimer=setTimeout(syncClockHands,1000-new Date().getMilliseconds()+5);
}
function installWatchlaterSpin(){
  const link=$('.watchlater',shadow);if(!link||link.dataset.spin)return;link.dataset.spin='ready';syncClockHands();
  document.addEventListener('visibilitychange',()=>{if(!document.hidden)syncClockHands();});
  // While pointed at, the minute hand sweeps round (the hour hand creeps); leaving lets them ease home instead of snapping:
  // the minute hand finishes its turn, the hour hand winds back.
  const SWEEP=1400,CREEP=16800;let sweeping=null;
  const angleOf=(anim,period)=>anim?((anim.currentTime||0)%period)/period*360:0;
  link.addEventListener('pointerenter',e=>{if(e.pointerType&&e.pointerType!=='mouse')return;if(matchMedia('(prefers-reduced-motion: reduce)').matches||sweeping)return;const minute=$('.wl-minute',link),hour=$('.wl-hour',link);
    for(const hand of [minute,hour])hand?.getAnimations().forEach(a=>{if(a.id==='wl-home')a.cancel();});
    sweeping={minute:minute?.animate([{transform:'rotate(0deg)'},{transform:'rotate(360deg)'}],{duration:SWEEP,iterations:Infinity}),hour:hour?.animate([{transform:'rotate(0deg)'},{transform:'rotate(360deg)'}],{duration:CREEP,iterations:Infinity})};});
  link.addEventListener('pointerleave',()=>{if(!sweeping)return;const {minute:mAnim,hour:hAnim}=sweeping;sweeping=null;const m=angleOf(mAnim,SWEEP),h=angleOf(hAnim,CREEP);mAnim?.cancel();hAnim?.cancel();
    const home=(hand,from,to,ms)=>{const a=hand?.animate([{transform:`rotate(${from}deg)`},{transform:`rotate(${to}deg)`}],{duration:ms,easing:'cubic-bezier(.22,1,.36,1)'});if(a)a.id='wl-home';};
    home($('.wl-minute',link),m,360,Math.max(260,Math.min(700,(360-m)*2.2)));home($('.wl-hour',link),h,0,420);});
  link.addEventListener('click',()=>{if(matchMedia('(prefers-reduced-motion: reduce)').matches)return;const minute=$('.wl-minute',link),hour=$('.wl-hour',link),at=clockAngles();
    for(const hand of [minute,hour])hand?.getAnimations().forEach(a=>{if(!(a instanceof CSSAnimation))a.cancel();});
    const m=at.minute,h=at.hour;
    minute?.animate([{rotate:m+'deg'},{rotate:(m+1452)+'deg',offset:.8},{rotate:(m+1432)+'deg',offset:.92},{rotate:(m+1440)+'deg'}],{duration:1150,easing:'cubic-bezier(.16,.84,.3,1)'});
    hour?.animate([{rotate:h+'deg'},{rotate:(h+360)+'deg'}],{duration:1050,easing:'cubic-bezier(.2,.8,.25,1)'});});
}
// Built-in plugin 悬浮设置面板 (off by default): Settings opens as floating, draggable panels in the style of a game
// mod menu, one per settings page. Its modules are read from the settings pages themselves, so they always match:
// left-click switches a toggle (or steps a choice), right-click unfolds a module's details, right-click on a title
// folds the panel. Positions and folds are remembered on this machine. Right Shift opens it too.
const CLICKGUI_LAYOUT_KEY='bs-clickgui-layout';
function clickGuiLayout(){try{return JSON.parse(localStorage.getItem(CLICKGUI_LAYOUT_KEY)||'{}')||{};}catch{return {};}}
function saveClickGuiLayout(layout){try{localStorage.setItem(CLICKGUI_LAYOUT_KEY,JSON.stringify(layout));}catch{}}
function clickGuiModules(){
  const selected=currentTab,pages=[];
  try{for(const [tab,[category]] of Object.entries(tabs)){
    currentTab=tab;const template=document.createElement('template');template.innerHTML=tabContent();if(ASSEMBLED.includes(tab)){const box=document.createElement('div');box.append(template.content);organizeSettings(box,tab);template.content.append(...box.childNodes);}const seen=new Set(),modules=[];
    for(const control of $$('input[data-pref],select[data-pref]',template.content)){
      const key=control.dataset.pref;if(!key||seen.has(key))continue;seen.add(key);
      const holder=control.closest('.row,.chip,label')||control.parentElement;const labelNode=($('label,.label,span',holder)||holder).cloneNode(true);
      const hint=$('.hint',labelNode)?.textContent.trim()||'';$$('.hint',labelNode).forEach(n=>n.remove());const name=labelNode.textContent.trim().replace(/\s+/g,' ')||key;
      const kind=control.tagName==='SELECT'?'select':control.type==='checkbox'?'toggle':control.type==='range'?'range':'';if(!kind||control.disabled)continue;
      modules.push({key,name,hint,kind,options:kind==='select'?[...control.options].map(o=>[o.value,o.textContent.trim()]):null,
        min:Number(control.min||0),max:Number(control.max||100),step:Number(control.step||1),unit:holder.querySelector('output')?.textContent.replace(/[\d.\s-]/g,'')||''});
    }
    if(modules.length)pages.push({tab,category,modules});
  }}finally{currentTab=selected;}
  return pages;
}
function clickGuiValue(module){const value=PREFS[module.key];if(module.kind==='toggle')return !!value;if(module.kind==='select'){const v=String(value??'');return module.options.find(([o])=>o===v)?v:module.options[0]?.[0];}return Number(value);}
function setClickGuiValue(module,value){const typed=module.kind==='select'&&module.options.every(([o])=>/^-?\d+$/.test(o))?Number(value):value;update({[module.key]:typed});}
function closeClickGui(){const layer=$('#clickgui',shadow);if(!layer||layer.dataset.closing)return;layer.dataset.closing='true';
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches;const done=()=>{layer.remove();reportChromeLayout();};
  if(still){done();return;}$$('.cg-panel',layer).forEach((p,i)=>p.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(-10px) scale(.96)'}],{duration:160,delay:i*18,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'}));
  layer.animate([{opacity:1},{opacity:0}],{duration:240,delay:80,easing:'ease-in',fill:'forwards'}).onfinish=done;}
function openClickGui(){
  if(!CHROME_VIEW||!shadow)return;if($('#clickgui',shadow)){closeClickGui();return;}
  closeSettings?.();const pages=clickGuiModules(),layout=clickGuiLayout(),still=matchMedia('(prefers-reduced-motion: reduce)').matches;
  const layer=document.createElement('div');layer.id='clickgui';layer.className='cg-layer';layer.setAttribute('role','dialog');layer.setAttribute('aria-label','悬浮设置面板');
  const stateText=m=>{const v=clickGuiValue(m);if(m.kind==='select')return m.options.find(([o])=>o===v)?.[1]||'';if(m.kind==='range')return v+(m.unit||'');return '';};
  const row=m=>{const on=m.kind==='toggle'&&clickGuiValue(m);return `<div class="cg-mod" data-key="${escapeHtml(m.key)}" data-kind="${m.kind}" data-on="${on}" tabindex="0" role="button"><span class="cg-name">${escapeHtml(m.name)}</span><span class="cg-state">${escapeHtml(stateText(m))}</span></div><div class="cg-detail" hidden></div>`;};
  pages.forEach((page,i)=>{const saved=layout[page.tab]||{};const panel=document.createElement('section');panel.className='cg-panel';panel.dataset.tab=page.tab;
    panel.style.left=(saved.x??(18+(i%6)*206))+'px';panel.style.top=(saved.y??(76+Math.floor(i/6)*330))+'px';if(saved.folded)panel.dataset.folded='true';
    panel.innerHTML=`<header class="cg-title"><span>${escapeHtml(page.category)}</span><small>${page.modules.length}</small></header><div class="cg-body">${page.modules.map(row).join('')}</div>`;layer.append(panel);});
  const hint=document.createElement('p');hint.className='cg-hint';hint.textContent='左键开关 · 右键展开 · 拖动标题移动 · 右键标题折叠 · Esc 关闭';layer.append(hint);
  const classic=document.createElement('button');classic.type='button';classic.className='cg-classic';classic.textContent='经典设置';layer.append(classic);
  shadow.append(layer);reportChromeLayout();
  const find=key=>pages.flatMap(p=>p.modules).find(m=>m.key===key);
  const refresh=el=>{const m=find(el.dataset.key);if(!m)return;el.dataset.on=String(m.kind==='toggle'&&clickGuiValue(m));$('.cg-state',el).textContent=stateText(m);const d=el.nextElementSibling;if(d&&!d.hidden)fillDetail(d,m);};
  const fillDetail=(detail,m)=>{const v=clickGuiValue(m);let html=m.hint?`<p>${escapeHtml(m.hint)}</p>`:'';
    if(m.kind==='select')html+=`<div class="cg-options">${m.options.map(([o,t])=>`<button type="button" data-value="${escapeHtml(o)}" aria-pressed="${o===v}">${escapeHtml(t)}</button>`).join('')}</div>`;
    else if(m.kind==='range')html+=`<label class="cg-range"><input type="range" min="${m.min}" max="${m.max}" step="${m.step}" value="${v}"><output>${v}${escapeHtml(m.unit)}</output></label>`;
    else if(!m.hint)html+='<p>左键切换开关</p>';detail.innerHTML=html;};
  const unfold=el=>{const m=find(el.dataset.key),detail=el.nextElementSibling;if(!m||!detail)return;const open=detail.hidden;
    if(open){fillDetail(detail,m);detail.hidden=false;el.dataset.open='true';if(!still)detail.animate([{opacity:0,clipPath:'inset(0 0 100% 0)'},{opacity:1,clipPath:'inset(0 0 0 0)'}],{duration:220,easing:'cubic-bezier(.32,.72,0,1)'});}
    else{delete el.dataset.open;if(still){detail.hidden=true;return;}detail.animate([{opacity:1,clipPath:'inset(0 0 0 0)'},{opacity:0,clipPath:'inset(0 0 100% 0)'}],{duration:150,easing:'cubic-bezier(.4,0,1,1)'}).onfinish=()=>{detail.hidden=true;};}};
  const press=el=>{const m=find(el.dataset.key);if(!m)return;
    if(m.kind==='toggle')setClickGuiValue(m,!clickGuiValue(m));
    else if(m.kind==='select'){const i=m.options.findIndex(([o])=>o===clickGuiValue(m));setClickGuiValue(m,m.options[(i+1)%m.options.length][0]);}
    else{unfold(el);return;}
    refresh(el);if(!still)el.animate([{scale:.97},{scale:1}],{duration:220,easing:'cubic-bezier(.32,1.6,.5,1)'});};
  layer.addEventListener('click',e=>{if(e.target===layer){closeClickGui();return;}if(e.target===classic){closeClickGui();openSettings(undefined,true,true);return;}
    const option=e.target.closest('.cg-options button');if(option){const el=option.closest('.cg-detail').previousElementSibling,m=find(el.dataset.key);setClickGuiValue(m,option.dataset.value);refresh(el);return;}
    const mod=e.target.closest('.cg-mod');if(mod)press(mod);});
  layer.addEventListener('input',e=>{const input=e.target.closest('.cg-range input');if(!input)return;const el=input.closest('.cg-detail').previousElementSibling,m=find(el.dataset.key);$('output',input.parentElement).textContent=input.value+(m.unit||'');$('.cg-state',el).textContent=input.value+(m.unit||'');});
  layer.addEventListener('change',e=>{const input=e.target.closest('.cg-range input');if(!input)return;const el=input.closest('.cg-detail').previousElementSibling,m=find(el.dataset.key);setClickGuiValue(m,Number(input.value));});
  layer.addEventListener('contextmenu',e=>{e.preventDefault();const title=e.target.closest('.cg-title');if(title){const panel=title.parentElement;panel.toggleAttribute('data-folded');const l=clickGuiLayout();l[panel.dataset.tab]={...l[panel.dataset.tab],folded:panel.hasAttribute('data-folded')};saveClickGuiLayout(l);return;}
    const mod=e.target.closest('.cg-mod');if(mod)unfold(mod);});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'||e.code==='ShiftRight'){e.preventDefault();e.stopPropagation();closeClickGui();return;}
    const mod=e.target.closest?.('.cg-mod');if(!mod)return;if(e.key==='Enter'||e.key===' '){e.preventDefault();press(mod);}else if(e.key==='ArrowRight'||e.key==='ArrowLeft'){e.preventDefault();unfold(mod);}});
  // Panels move by their titles; where they end up is remembered.
  layer.addEventListener('pointerdown',e=>{const title=e.target.closest('.cg-title');if(!title||e.button!==0)return;const panel=title.parentElement;e.preventDefault();title.setPointerCapture(e.pointerId);
    const z=Number(getComputedStyle(panel).zIndex)||1;$$('.cg-panel',layer).forEach(p=>p.style.zIndex='1');panel.style.zIndex=String(Math.max(2,z+1));
    const sx=e.clientX,sy=e.clientY,ox=panel.offsetLeft,oy=panel.offsetTop;panel.dataset.dragging='true';
    const move=ev=>{panel.style.left=Math.max(0,Math.min(innerWidth-60,ox+ev.clientX-sx))+'px';panel.style.top=Math.max(0,Math.min(innerHeight-28,oy+ev.clientY-sy))+'px';};
    const up=()=>{title.removeEventListener('pointermove',move);delete panel.dataset.dragging;const l=clickGuiLayout();l[panel.dataset.tab]={...l[panel.dataset.tab],x:panel.offsetLeft,y:panel.offsetTop};saveClickGuiLayout(l);};
    title.addEventListener('pointermove',move);title.addEventListener('pointerup',up,{once:true});title.addEventListener('pointercancel',up,{once:true});});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:200,easing:'ease-out'});$$('.cg-panel',layer).forEach((p,i)=>p.animate([{opacity:0,transform:'translateY(-14px) scale(.94)'},{opacity:1,transform:'none'}],{duration:340,delay:i*35,easing:'cubic-bezier(.32,1.3,.5,1)',fill:'backwards'}));}
  requestAnimationFrame(()=>$('.cg-mod',layer)?.focus({preventScroll:true}));
}
function installMessagesMenu(){
  const link=$('.messages',shadow),menu=$('#messages-menu',shadow);if(!link||!menu)return;shadow.append(menu);link.setAttribute('aria-haspopup','true');link.setAttribute('aria-controls','messages-menu');link.setAttribute('aria-expanded','false');
  const enter=e=>{if(e.pointerType&&e.pointerType!=='mouse')return;clearTimeout(messageMenuHideTimer);clearTimeout(messageMenuShowTimer);messageMenuShowTimer=setTimeout(showMessageMenu,90);};
  const leave=e=>{if(e.pointerType&&e.pointerType!=='mouse')return;clearTimeout(messageMenuShowTimer);clearTimeout(messageMenuHideTimer);messageMenuHideTimer=setTimeout(()=>hideMessageMenu(),200);};
  for(const el of [link,menu]){el.addEventListener('pointerenter',enter);el.addEventListener('pointerleave',leave);el.addEventListener('keydown',e=>{if(e.key==='Escape'&&menu.dataset.open==='true'){e.preventDefault();e.stopPropagation();hideMessageMenu(true);link.focus();}});}
  link.addEventListener('focus',()=>{if(link.matches(':focus-visible'))showMessageMenu();});
  for(const el of [link,menu])el.addEventListener('focusout',e=>{if(!link.contains(e.relatedTarget)&&!menu.contains(e.relatedTarget))hideMessageMenu();});
  menu.addEventListener('click',e=>{if(e.target.closest('a'))hideMessageMenu(true);});document.addEventListener('pointerdown',e=>{const path=e.composedPath();if(!path.includes(menu)&&!path.includes(link))hideMessageMenu();},{passive:true});
  window.addEventListener('resize',()=>{if(menu.dataset.open==='true')placeMessageMenu(menu,link);});window.addEventListener('pagehide',()=>hideMessageMenu(true));
}
function resetMessageUnread(){messageRequest?.abort();messageRequest=null;messageAccount='';messageChecked=0;messageUnread={feed:{},direct:{}};renderMessageUnread();}
async function refreshMessageUnread(force=false){
  if(CONTENT_VIEW)return;
  const mid=accountProfile?.mid;if(!mid){resetMessageUnread();return;}
  if(document.hidden||playbackSuspended||!PREFS.headerMessages)return;
  if(messageAccount!==String(mid)){resetMessageUnread();messageAccount=String(mid);}
  if(messageRequest||(!force&&Date.now()-messageChecked<60000))return;
  const account=messageAccount,request=new AbortController();messageRequest=request;messageChecked=Date.now();const timer=setTimeout(()=>request.abort(),6000);
  const read=async(url,key)=>{try{const r=await fetch(url,{credentials:'include',signal:request.signal,cache:'no-store'});if(!r.ok)return;const j=await r.json();
      if(request.signal.aborted||messageAccount!==account)return;
      if(j.code===-101){resetMessageUnread();return;}if(j.code!==0||!j.data||typeof j.data!=='object'||Array.isArray(j.data))return;
      messageUnread[key]=j.data;renderMessageUnread();
    }catch{/* Keep the last confirmed counts during a temporary network failure. */}};
  try{await Promise.all([read('https://api.vc.bilibili.com/x/im/web/msgfeed/unread?build=0&mobi_app=web','feed'),read('https://api.vc.bilibili.com/session_svr/v1/session_svr/single_unread?unread_type=0&build=0&mobi_app=web','direct')]);}
  finally{clearTimeout(timer);if(messageRequest===request)messageRequest=null;}
}
function renderAccountCard(){
  if(!shadow)return;accountsController?.setProfile(accountProfile);const card=$('#account-card',shadow);if(!card)return;
  renderAccountDecorations();
  $('.account-name',card).textContent=accountProfile?.uname||'尚未登录';$('.account-name',card).title=accountProfile?.uname||'';
  $('.account-level',card).textContent=Number.isInteger(accountProfile?.level)?'Lv.'+accountProfile.level:'等级 —';
  for(const key of ['follower','following','likes'])$('[data-stat='+key+']',card).textContent=Number.isFinite(accountProfile?.[key])?new Intl.NumberFormat('zh-CN').format(accountProfile[key]):'—';
  $('.account-status',card).textContent=accountProfile?'':'登录后查看账户信息';
}
async function refreshAccountStats(){
  if(!accountProfile||accountStatsRequest||Date.now()-accountStatsAt<(accountProfile.banner?60000:5000))return;accountStatsAt=Date.now();const current=accountProfile;
  const get=async path=>{const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),6000);try{const r=await fetch('https://api.bilibili.com'+path,{credentials:'include',signal:controller.signal});if(!r.ok)return null;const j=await r.json();return j.code===0?j.data:null;}catch{return null;}finally{clearTimeout(timer);}};
  const spacePath=ownSpaceInfoPath(current),officialRequest=spacePath?get(spacePath).then(data=>{if(data&&accountProfile===current){mergeAccountDecorations(data);renderAccountCard();}return data;}):Promise.resolve(null);
  accountStatsRequest=Promise.all([get('/x/web-interface/nav/stat'),get('/x/space/upstat?mid='+encodeURIComponent(current.mid)),get('/x/space/myinfo'),get('/x/web-interface/card?mid='+encodeURIComponent(current.mid)),get('/x/space/v2/myinfo'),officialRequest]).then(([stats,up,info,card,space,official])=>{if(accountProfile!==current)return;for(const key of ['follower','following'])if(Number.isFinite(stats?.[key])&&stats[key]>=0)current[key]=stats[key];if(Number.isFinite(up?.likes)&&up.likes>=0)current.likes=up.likes;mergeAccountDecorations({...space,...info,...official,top_photo_v2:official?.top_photo_v2||info?.top_photo_v2||space?.toutu,theme:official?.theme||info?.theme||space?.theme},card||{});renderAccountCard();}).finally(()=>accountStatsRequest=null);await accountStatsRequest;
}
function showAccountCard(animate=true){clearTimeout(accountHideTimer);const card=$('#account-card',shadow),wasHidden=card.hidden||card.dataset.open!=='true';card.hidden=false;renderAccountCard();$('.account',shadow).setAttribute('aria-expanded','true');const from=accountMotion?getComputedStyle(card).transform:null;accountMotion?.cancel();card.dataset.open='true';if(animate&&wasHidden&&!matchMedia('(prefers-reduced-motion: reduce)').matches&&card.animate){card.style.transition='none';const frames=[];for(let i=0;i<=30;i++){const t=i/30*.5,x=1-Math.exp(-5*t)*(Math.cos(Math.sqrt(75)*t)+5/Math.sqrt(75)*Math.sin(Math.sqrt(75)*t)),scale=.96+.04*x;frames.push({offset:i/30,opacity:Math.min(1,t/.12),transform:i===30?'translateY(0) scale(1)':(i===0&&from&&from!=='none'?from:'translateY('+(-6*(1-x))+'px) scale('+scale+')')});}accountMotion=card.animate(frames,{duration:500,easing:'linear'});}refreshAccountStats();}

function hideAccountCard(){clearTimeout(accountShowTimer);const card=$('#account-card',shadow);if(!card)return;const visual=getComputedStyle(card);const from={opacity:visual.opacity,transform:visual.transform};accountMotion?.cancel();card.dataset.open='false';$('.account',shadow).setAttribute('aria-expanded','false');if(card.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches){card.style.transition='none';accountMotion=card.animate([from,{opacity:0,transform:'translateY(-4px) scale(.98)'}],{duration:120,easing:'cubic-bezier(.23,1,.32,1)'});}accountHideTimer=setTimeout(()=>{card.hidden=true;$('video',card)?.pause();},180);}

async function refreshAccount(force=false){
  if(accountRequest||(!force&&Date.now()-accountChecked<60000))return;
  accountChecked=Date.now();accountRequest=new AbortController();
  const request=accountRequest,timeout=setTimeout(()=>request.abort(),8000);
  try{
    const response=await fetch('https://api.bilibili.com/x/web-interface/nav',{credentials:'include',signal:accountRequest.signal});
    if(!response.ok)throw Error('account status unavailable');
    const result=await response.json(),data=result.data;if(request.signal.aborted||accountRequest!==request)return;
    if(result.code!==0||!data?.isLogin){if(accountsController?.isAdding())return;accountProfile=null;resetMessageUnread();renderAccountCard();return;}if(accountsController?.isAdding()){accountsController.acceptLoginProfile(data);return;}if(!accountProfile||String(accountProfile.mid)!==String(data.mid)){accountProfile={mid:data.mid,...cachedProfileBanner(data.mid)};accountStatsAt=0;}Object.assign(accountProfile,{uname:String(data.uname||'我的主页'),level:Number.isInteger(data.level_info?.current_level)?data.level_info.current_level:null,face:profileMediaUrl(data.face),wbi:data.wbi_img||accountProfile.wbi,vip:data.vip||{type:data.vipType,status:data.vipStatus,avatar_subscript:data.vip_avatar_subscript},pendant:data.pendant||accountProfile.pendant});renderAccountCard();refreshMessageUnread();
    const face=new URL(data.face,location.href);
    if(!['https:','http:'].includes(face.protocol)||!/(^|\.)(hdslb|bilibili)\.com$/i.test(face.hostname))return;
    face.protocol='https:';
    const account=$('.account',shadow),img=document.createElement('img');
    img.src=face.href;img.alt=data.uname||'我的头像';img.referrerPolicy='no-referrer';
    renderAccountDecorations();account.setAttribute('aria-label',data.uname||'我的主页');account.title=data.uname||'我的主页';
    if(/^\d+$/.test(String(data.mid)))account.href='https://space.bilibili.com/'+data.mid+(PREFS.avatarFollowList!==false?'/relation/follow':'') /* 设置：点头像进关注列表（默认）或个人空间 */;
    account.dataset.authenticated='true';
  }catch(_){
    // Login cookies stay in the browser. A failed status read must not fake a profile.
  }finally{clearTimeout(timeout);if(accountRequest===request)accountRequest=null;}
}

// 只由设置决定、又影响页面几何的根元素标记：首页 feed 的宽度和边距、卡片规则、频道条、横幅、广告和过滤的 CSS 都挂在
// data-bs-page=home 和这些标记上。文档一出现就设好（prepareShell），直出的首屏按最终布局只排一次；以前要等 DOMContentLoaded 的
// applyPreferences 才设，首页先按 B 站原版排、再按客户端的设置整体重排（实测 feed 1745→1649 像素），本地导航也要等这次重排后才能交接。
function applyPageFlags(){
  const html=document.documentElement;if(!html)return {dark:false,toy:false};
  const dark=PREFS.theme==='dark'||(PREFS.theme==='system'&&mediaTheme.matches),toy=PAGE_VIEW&&pageKind(location)==='toy';
  html.dataset.bsTheme=toy?'site':dark?'dark':'light';html.dataset.bsFrost=String(!!PREFS.experimentalFrost);
  html.classList.toggle('night-mode',dark&&!toy);html.classList.toggle('bili_dark',dark&&!toy);
  html.dataset.bsFont=String(PREFS.font&&!toy);html.dataset.bsChannels=String(PREFS.showChannels);
  // 「宽松」要让开左下角的按钮（离左边 20、宽 44，右边到 64），再空 20：按 84 算，设置里存的还是 '64'
  {const m=['64','32','16','8'].includes(String(PREFS.feedMargin))?String(PREFS.feedMargin):'auto';html.dataset.bsFeedMargin=m;if(m!=='auto')html.style.setProperty('--bs-feed-margin',(m==='64'?84:Number(m))+'px');else html.style.removeProperty('--bs-feed-margin');}
  html.dataset.bsBlacklist=String(PREFS.blacklistButtons!==false);html.dataset.bsVer=String(APP_META?.version||'');html.dataset.bsDynCards=String(PREFS.dynamicCards!==false);html.dataset.bsSwipeBorderless=String(PREFS.swipeBorderless!==false);
  html.dataset.bsHomeBanner=String(!!PREFS.homeBanner);html.dataset.bsHideLive=String(!!PREFS.feedHideLive);html.dataset.bsHideBangumi=String(!!PREFS.feedHideBangumi);html.dataset.bsHideCourse=String(!!PREFS.feedHideCourse);html.dataset.bsHideManga=String(!!PREFS.feedHideManga);
  html.dataset.bsAds=String(PREFS.hideAds);html.dataset.bsWatched=String(PREFS.watchedBadge!==false);
  html.dataset.bsFixedFeed=String(Number.isInteger(PREFS.feedFixedColumns)&&PREFS.feedFixedColumns>=2&&PREFS.feedFixedColumns<=8);
  html.dataset.bsAlways=String(PREFS.progressAlways);html.dataset.bsThumb=String(PREFS.progressThumb);
  html.style.setProperty('--bs-accent',PREFS.accent);html.style.setProperty('--bs-tree-line',dark?'#3c3c44':'#d2d2d8');
  const kind=pageKind();html.dataset.bsPage=kind;if(CONTENT_VIEW)html.dataset.bsHosted='true';
  return {dark,toy};
}
function applyPreferences() {root?.style.setProperty('--bs-settings-zoom',String(Math.min(160,Math.max(80,Number(PREFS.settingsZoom)||100))/100));
  const html=document.documentElement;if(!html)return;
  // Toy 是 UP 主自己做的小作品，配色、字体都是作品的一部分：只给顶栏让出位置，其余一概不改
  const {dark,toy}=applyPageFlags();html.dataset.bsBannerUnderlap='false';
  // The header view only draws the header; its page must stay see-through in either theme or it hides the page below.
  if(CHROME_VIEW){html.style.setProperty('background-color','transparent','important');if(!$('#bs-chrome-clear'))document.head?.append(Object.assign(document.createElement('style'),{id:'bs-chrome-clear',textContent:'html:root:root,html:root:root body{background:transparent!important}'}));}else if(toy)html.style.removeProperty('background-color');else html.style.setProperty('background-color',dark?'#161618':'#fafafa','important');const early=$('#bs-navigation-surface');if(early)early.textContent=toy?'':`html,body${location.hostname==='space.bilibili.com'?'':',#app'}{background-color:${dark?'#161618':'#fafafa'}!important}`;native('surface',{dark});applyAudioBoost();watchVideoLoading();
  if(!PREFS.showChannels)setFloatingChannels($('.header-channel-fixed[data-bs-expanded=true]'),false);if(shadow)shadow.host.dataset.cornerHide=String(PREFS.cornerAutoHide!==false);
  if(CHROME_VIEW&&swipeOn)swipeTuck(PREFS.swipeBorderless!==false);
  applyFeedFilter();applyWallpaper();
  syncRoute();
  if(PAGE_VIEW&&pageKind()==='video'&&(PREFS.fixedPlaybackSpeed||fixedPlaybackVideo))syncVideoPlaybackRate();
  if(swipe)swipeApplyPreferences();else syncAccessibleCc();
  html.style.removeProperty('--bs-feed-columns');applyUiScale();
  const tint=/^#[0-9a-f]{6}$/i.test(PREFS.accent)?PREFS.accent:'#fb7299',base=dark?35:255,rgb=[1,3,5].map(i=>Math.round(base*.91+parseInt(tint.slice(i,i+2),16)*.09)),glass='rgba('+rgb.join(',')+','+(dark?.56:.68)+')';html.style.setProperty('--bs-glass',glass);root?.style.setProperty('--frost-tint',glass);root?.style.setProperty('--frost-control','rgba('+rgb.join(',')+','+(dark?.3:.45)+')');
  html.style.setProperty('--bs-progress',PREFS.progressColor);
  html.style.setProperty('--bs-progress-height',`${PREFS.progressHeight}px`);
  html.style.setProperty('--bs-progress-radius',`${PREFS.progressRadius}px`);
  if(root){root.dataset.mode=CHROME_VIEW?'chrome':CHROME_HOST?'content':'page';root.dataset.frost=String(!!PREFS.experimentalFrost);root.dataset.bounce=String(!!PREFS.experimentalBounce);root.style.setProperty('--accent',PREFS.accent);root.style.setProperty('--font',PREFS.font?'BiliDouyin,"Microsoft YaHei UI",sans-serif':'"Microsoft YaHei UI",sans-serif');root.dataset.theme=dark?'dark':'light';}
  if(PREFS.saveCommentImages!==true)closeCommentImageMenu?.();
  if(!PREFS.clipboardAutoOpen)shadow?.querySelector('#clipboard-video-prompt')?.remove();
  syncWheelInertia();applyHeaderPreferences();accountsController?.applyTheme();
  if(shadow){renderSettings();syncFeedFilter();}
  const launcher=$('#__bilibili_thread_ripper_launcher__');if(launcher)launcher.style.setProperty('display','none','important');
  scheduleScan();
}
function update(patch) {if(patch&&('srMode' in patch||'fiMode' in patch)&&srCompare?.gpu.native)endSrCompare();if(patch&&(patch.fiMode==='rife'||patch.fiMode==='flow')&&!('fiEngine' in patch))patch={...patch,fiEngine:patch.fiMode}; // 下次打开补帧还用这次选的方式
  if(patch&&'avatarFollowList' in patch)setTimeout(()=>refreshAccount(true),0);if(patch&&typeof patch.updateChannel==='string'&&patch.updateChannel!==PREFS.updateChannel)setTimeout(()=>native('updates',{action:'check'}),300);

  // Turning super-resolution or frame generation on leaves the original-size view (the enhancer restarts below with the
  // new settings); turning them off keeps it.
  const leavingOriginal=!!originalView&&['srMode','fiMode'].some(key=>key in patch&&patch[key]!=='off');
  if(leavingOriginal)endOriginal(false);
  const before=PREFS.srMode+PREFS.srScale+PREFS.srModel;
  const langBefore=uiLanguage();Object.assign(PREFS,patch);applyPreferences();native('config',{value:patch,revision:++revision,origin:VIEW_ID});
  if('language' in patch&&uiLanguage()!==langBefore){setLanguage(uiLanguage());if(!PREFS.languageChosen)update({languageChosen:true});}
  if(leavingOriginal||before!==PREFS.srMode+PREFS.srScale+PREFS.srModel||'fiMode' in patch)startEnhancer();
  if('downloader' in patch)mountVideoHome();
  if('showClock' in patch)scheduleHeaderClock();
  if('videoLinkButton' in patch||'videoLinkCompact' in patch)syncVideoLink();
  if('headerMessages' in patch){if(patch.headerMessages)refreshMessageUnread(true);else{messageRequest?.abort();messageRequest=null;}}
  // 显卡驱动超分靠内核启动参数打开（启动时按「NVIDIA RTX / 自动」决定），从别的模式换过来要重启才接得上
  const driverAtStart=['nvidia','auto'].includes(INITIAL.srMode);
  if((patch.srMode||patch.fiMode)&&PREFS.srMode==='nvidia'&&PREFS.fiMode!=='off')toast('补帧开着时 NVIDIA 超分不生效：补帧的画面是 Bili-Space 自己画的，驱动接不到。想同时用，超分选「自动」');
  else if(patch.srMode&&srActual()==='nvidia'&&hasNvidiaRtx()&&!driverAtStart)toast('NVIDIA 超分要重启 Bili-Space 以后才生效');
  else if(patch.srMode&&srActual()==='nvidia')toast(hasNvidiaRtx()?'NVIDIA 超分由显卡驱动来做：在 NVIDIA App 里打开「RTX 视频增强 → 超级分辨率」。想看效果，用「左右对比」':'没有检测到 NVIDIA RTX 显卡，NVIDIA 超分不会生效，可以改用「自动」');
  else if(patch.srMode&&ownSr())toast('警告：超分是测试功能，可能卡顿、闪烁或抖动；不保证画质提升，异常时请关闭。');if('fiMode' in patch||'fiFps' in patch)syncFiButton();if('srMode' in patch||'srModel' in patch||'fiMode' in patch)syncSrButton();
}

function clipboardVideoTarget(value){
  if(typeof value!=='string'||value.length>16384)return null;
  const text=value.trim();if(/^[Bb][Vv][A-Za-z0-9]{10}$/.test(text))return 'https://www.bilibili.com/video/BV'+text.slice(2);
  const match=text.match(/(?:https?:\/\/)?(?:(?:www\.|m\.)?bilibili\.com\/video\/[Bb][Vv][A-Za-z0-9]{10}(?=[/?#\s<>]|$)(?:[/?#][^\s<>]*)?|b23\.tv\/[A-Za-z0-9]+(?=[/?#\s<>]|$)(?:[/?#][^\s<>]*)?)/i);
  if(!match||match.index>0&&/[\w./@-]/.test(text[match.index-1]))return null;
  try{const url=new URL(/^https?:\/\//i.test(match[0])?match[0]:'https://'+match[0]);if(url.username||url.password||url.port)return null;
    if(url.hostname==='b23.tv')return 'https://b23.tv'+url.pathname;
    const id=url.pathname.match(/^\/video\/([Bb][Vv][A-Za-z0-9]{10})\/?$/);if(!id||!['www.bilibili.com','m.bilibili.com','bilibili.com'].includes(url.hostname))return null;
    const out=new URL('https://www.bilibili.com/video/BV'+id[1].slice(2));for(const key of ['p','t']){const v=url.searchParams.get(key);if(v&&/^\d+(\.\d+)?$/.test(v))out.searchParams.set(key,v);}return out.href;
  }catch{return null;}
}
function offerClipboardVideo(value){
  if(!shadow||!PREFS.clipboardAutoOpen)return false;
  const target=clipboardVideoTarget(value);if(!target)return false;
  let el=$('#clipboard-video-prompt',shadow);if(!el){el=document.createElement('section');el.id='clipboard-video-prompt';el.setAttribute('role','region');el.setAttribute('aria-label','剪贴板视频提示');el.innerHTML='<div role="status"><strong>检测到视频链接</strong><p>是否跳转观看？</p><small></small></div><div class="clipboard-actions"><button type="button" data-dismiss>暂不</button><button type="button" data-open>跳转观看</button></div>';shadow.append(el);$('[data-dismiss]',el).onclick=()=>el.remove();$('[data-open]',el).onclick=()=>{const url=el.dataset.url;el.remove();location.assign(url);};el.onkeydown=e=>{if(e.key==='Escape'){e.stopPropagation();el.remove();}};}
  el.dataset.url=target;$('small',el).textContent=new URL(target).pathname.split('/').filter(Boolean).pop();return true;
}

function toast(text){
  if(!shadow)return;
  const el=$('#toast',shadow);el.textContent=text;el.hidden=false;
  clearTimeout(toast.timer);toast.timer=setTimeout(()=>el.hidden=true,3800);
}
function diagnostic(text){native('diagnostic',{message:text});}

function markAds(scope=document){
  // An appended card can itself be an ad. Include it, not just its descendants.
  const matches=selector=>{
    const nodes=$$(selector,scope);
    if(scope.matches?.(selector))nodes.push(scope);
    return nodes;
  };
  const ads=new Set();
  // Never remove framework-owned nodes or infer ads from ordinary video/comment text.
  for(const node of matches(AD_SELECTOR)){
    if(node.closest('#bilibili-player,.bpx-player-video-area'))continue;
    const inner=node.closest(AD_CONTAINER)||node;
    ads.add(inner.closest('.feed-card')||inner.closest('.bili-feed-card,.floor-single-card')||inner);
  }
  for(const el of matches(AD_LABEL)){
    if(['广告','推广'].includes(el.textContent.trim())){
      const inner=el.closest(AD_CONTAINER),card=inner?.closest('.feed-card')||inner?.closest('.bili-feed-card,.floor-single-card')||inner;if(card)ads.add(card);
    }
  }
  // 首页推荐卡片的主链接指向 B 站以外的网站，就是广告（B 站自己的视频、直播、课程、专栏都在 bilibili.com / b23.tv 下）
  for(const card of matches('.bili-feed-card .bili-video-card,.feed-card .bili-video-card')){const a=card.querySelector('a.bili-video-card__image--link,a[href]');if(!a)continue;
    let host='';try{host=new URL(a.getAttribute('href'),location.href).hostname;}catch{}
    if(host&&!/(^|\.)(bilibili\.com|b23\.tv)$/.test(host))ads.add(card.closest('.feed-card')||card.closest('.bili-feed-card')||card);}
  // Reused cards may stop being ads. Leave unchanged markers alone to avoid invalidating their layout.
  for(const node of matches('[data-bs-ad=true]'))if(!ads.has(node))delete node.dataset.bsAd;
  for(const node of ads)setData(node,'bsAd','true');
}

// IANA root-zone list, bundled snapshot; no per-description DNS/network lookup.
const DESCRIPTION_TLDS=new Set("aaa aarp abb abbott abbvie abc able abogado abudhabi ac academy accenture accountant accountants aco actor ad ads adult ae aeg aero aetna af afl africa ag agakhan agency ai aig airbus airforce airtel akdn al alibaba alipay allfinanz allstate ally alsace alstom am amazon americanexpress americanfamily amex amfam amica amsterdam analytics android anquan anz ao aol apartments app apple aq aquarelle ar arab aramco archi army arpa art arte as asda asia associates at athleta attorney au auction audi audible audio auspost author auto autos aw aws ax axa az azure ba baby baidu banamex band bank bar barcelona barclaycard barclays barefoot bargains baseball basketball bauhaus bayern bb bbc bbt bbva bcg bcn bd be beats beauty beer berlin best bestbuy bet bf bg bh bharti bi bible bid bike bing bingo bio biz bj black blackfriday blockbuster blog bloomberg blue bm bms bmw bn bnpparibas bo boats boehringer bofa bom bond boo book booking bosch bostik boston bot boutique box br bradesco bridgestone broadway broker brother brussels bs bt build builders business buy buzz bv bw by bz bzh ca cab cafe cal call calvinklein cam camera camp canon capetown capital capitalone car caravan cards care career careers cars casa case cash casino cat catering catholic cba cbn cbre cc cd center ceo cern cf cfa cfd cg ch chanel channel charity chase chat cheap chintai christmas chrome church ci cipriani circle cisco citadel citi citic city ck cl claims cleaning click clinic clinique clothing cloud club clubmed cm cn co coach codes coffee college cologne com commbank community company compare computer comsec condos construction consulting contact contractors cooking cool coop corsica country coupon coupons courses cpa cr credit creditcard creditunion cricket crown crs cruise cruises cu cuisinella cv cw cx cy cymru cyou cz dad dance data date dating datsun day dclk dds de deal dealer deals degree delivery dell deloitte delta democrat dental dentist desi design dev dhl diamonds diet digital direct directory discount discover dish diy dj dk dm dnp do docs doctor dog domains dot download drive dtv dubai dupont durban dvag dvr dz earth eat ec eco edeka edu education ee eg email emerck energy engineer engineering enterprises epson equipment er ericsson erni es esq estate et eu eurovision eus events exchange expert exposed express extraspace fage fail fairwinds faith family fan fans farm farmers fashion fast fedex feedback ferrari ferrero fi fidelity fido film final finance financial fire firestone firmdale fish fishing fit fitness fj fk flickr flights flir florist flowers fly fm fo foo food football ford forex forsale forum foundation fox fr free fresenius frl frogans frontier ftr fujitsu fun fund furniture futbol fyi ga gal gallery gallo gallup game games gap garden gay gb gbiz gd gdn ge gea gent genting george gf gg ggee gh gi gift gifts gives giving gl glass gle global globo gm gmail gmbh gmo gmx gn godaddy gold goldpoint golf goodyear goog google gop got gov gp gq gr grainger graphics gratis green gripe grocery group gs gt gu gucci guge guide guitars guru gw gy hair hamburg hangout haus hbo hdfc hdfcbank health healthcare help helsinki here hermes hiphop hisamitsu hitachi hiv hk hkt hm hn hockey holdings holiday homedepot homegoods homes homesense honda horse hospital host hosting hot hotels hotmail house how hr hsbc ht hu hughes hyatt hyundai ibm icbc ice icu id ie ieee ifm ikano il im imamat imdb immo immobilien in inc industries infiniti info ing ink institute insurance insure int international intuit investments io ipiranga iq ir irish is ismaili ist istanbul it itau itv jaguar java jcb je jeep jetzt jewelry jio jll jm jmp jnj jo jobs joburg jot joy jp jpmorgan jprs juegos kaufen kddi ke kerryhotels kerryproperties kfh kg kh ki kia kids kim kindle kitchen kiwi km kn koeln komatsu kosher kp kpmg kpn kr krd kred kuokgroup kw ky kyoto kz la lacaixa lamborghini lamer land landrover lanxess lasalle lat latino latrobe law lawyer lb lc lds lease leclerc lefrak legal lego lexus lgbt li lidl life lifeinsurance lifestyle lighting like lilly limited limo lincoln link live living lk llc llp loan loans locker locus lol london lotte lotto love lpl lplfinancial lr ls lt ltd ltda lu lundbeck luxe luxury lv ly ma madrid maif maison makeup man management mango map market marketing markets marriott marshalls mattel mba mc mckinsey md me med media meet melbourne meme memorial men menu merck merckmsd mg mh miami microsoft mil mini mint mit mitsubishi mk ml mlb mls mm mma mn mo mobi mobile moda moe moi mom monash money monster mormon mortgage moscow moto motorcycles mov movie mp mq mr ms msd mt mtn mtr mu museum music mv mw mx my mz na nab nagoya name navy nba nc ne nec net netbank netflix network neustar new news next nextdirect nexus nf nfl ng ngo nhk ni nico nike nikon ninja nissan nissay nl no nokia norton now nowruz nowtv np nr nra nrw ntt nu nyc nz obi observer office okinawa olayan olayangroup ollo om omega one ong onl online ooo open oracle orange org organic origins osaka otsuka ott ovh pa page panasonic paris pars partners parts party pay pccw pe pet pf pfizer pg ph pharmacy phd philips phone photo photography photos physio pics pictet pictures pid pin ping pink pioneer pizza pk pl place play playstation plumbing plus pm pn pnc pohl poker politie porn post pr praxi press prime pro prod productions prof progressive promo properties property protection pru prudential ps pt pub pw pwc py qa qpon quebec quest racing radio re read realestate realtor realty recipes red redumbrella rehab reise reisen reit reliance ren rent rentals repair report republican rest restaurant review reviews rexroth rich richardli ricoh ril rio rip ro rocks rodeo rogers room rs rsvp ru rugby ruhr run rw rwe ryukyu sa saarland safe safety sakura sale salon samsclub samsung sandvik sandvikcoromant sanofi sap sarl sas save saxo sb sbi sbs sc scb schaeffler schmidt scholarships school schule schwarz science scot sd se search seat secure security seek select sener services seven sew sex sexy sfr sg sh shangrila sharp shell shia shiksha shoes shop shopping shouji show si silk sina singles site sj sk ski skin sky skype sl sling sm smart smile sn sncf so soccer social softbank software sohu solar solutions song sony soy spa space sport spot sr srl ss st stada staples star statebank statefarm stc stcgroup stockholm storage store stream studio study style su sucks supplies supply support surf surgery suzuki sv swatch swiss sx sy sydney systems sz tab taipei talk taobao target tatamotors tatar tattoo tax taxi tc tci td tdk team tech technology tel temasek tennis teva tf tg th thd theater theatre tiaa tickets tienda tips tires tirol tj tjmaxx tjx tk tkmaxx tl tm tmall tn to today tokyo tools top toray toshiba total tours town toyota toys tr trade trading training travel travelers travelersinsurance trust trv tt tube tui tunes tushu tv tvs tw tz ua ubank ubs ug uk unicom university uno uol ups us uy uz va vacations vana vanguard vc ve vegas ventures verisign versicherung vet vg vi viajes video vig viking villas vin vip virgin visa vision viva vivo vlaanderen vn vodka volvo vote voting voto voyage vu wales walmart walter wang wanggou watch watches weather weatherchannel web webcam weber website wed wedding weibo weir wf whoswho wien wiki williamhill win windows wine winners wme woodside work works world wow ws wtc wtf xbox xerox xihuan xin xn--11b4c3d xn--1ck2e1b xn--1qqw23a xn--2scrj9c xn--30rr7y xn--3bst00m xn--3ds443g xn--3e0b707e xn--3hcrj9c xn--3pxu8k xn--42c2d9a xn--45br5cyl xn--45brj9c xn--45q11c xn--4dbrk0ce xn--4gbrim xn--54b7fta0cc xn--55qw42g xn--55qx5d xn--5su34j936bgsg xn--5tzm5g xn--6frz82g xn--6qq986b3xl xn--80adxhks xn--80ao21a xn--80aqecdr1a xn--80asehdb xn--80aswg xn--8y0a063a xn--90a3ac xn--90ae xn--90ais xn--9dbq2a xn--9et52u xn--9krt00a xn--b4w605ferd xn--bck1b9a5dre4c xn--c1avg xn--c2br7g xn--cck2b3b xn--cckwcxetd xn--cg4bki xn--clchc0ea0b2g2a9gcd xn--czr694b xn--czrs0t xn--czru2d xn--d1acj3b xn--d1alf xn--e1a4c xn--eckvdtc9d xn--efvy88h xn--fct429k xn--fhbei xn--fiq228c5hs xn--fiq64b xn--fiqs8s xn--fiqz9s xn--fjq720a xn--flw351e xn--fpcrj9c3d xn--fzc2c9e2c xn--fzys8d69uvgm xn--g2xx48c xn--gckr3f0f xn--gecrj9c xn--gk3at1e xn--h2breg3eve xn--h2brj9c xn--h2brj9c8c xn--hxt814e xn--i1b6b1a6a2e xn--imr513n xn--io0a7i xn--j1aef xn--j1amh xn--j6w193g xn--jlq480n2rg xn--jvr189m xn--kcrx77d1x4a xn--kprw13d xn--kpry57d xn--kput3i xn--l1acc xn--lgbbat1ad8j xn--mgb9awbf xn--mgba3a3ejt xn--mgba3a4f16a xn--mgba7c0bbn0a xn--mgbaam7a8h xn--mgbab2bd xn--mgbah1a3hjkrd xn--mgbai9azgqp6j xn--mgbayh7gpa xn--mgbbh1a xn--mgbbh1a71e xn--mgbc0a9azcg xn--mgbca7dzdo xn--mgbcpq6gpa1a xn--mgberp4a5d4ar xn--mgbgu82a xn--mgbi4ecexp xn--mgbpl2fh xn--mgbt3dhd xn--mgbtx2b xn--mgbx4cd0ab xn--mix891f xn--mk1bu44c xn--mxtq1m xn--ngbc5azd xn--ngbe9e0a xn--ngbrx xn--node xn--nqv7f xn--nqv7fs00ema xn--nyqy26a xn--o3cw4h xn--ogbpf8fl xn--otu796d xn--p1acf xn--p1ai xn--pgbs0dh xn--pssy2u xn--q7ce6a xn--q9jyb4c xn--qcka1pmc xn--qxa6a xn--qxam xn--rhqv96g xn--rovu88b xn--rvc1e0am3e xn--s9brj9c xn--ses554g xn--t60b56a xn--tckwe xn--tiq49xqyj xn--unup4y xn--vermgensberater-ctb xn--vermgensberatung-pwb xn--vhquv xn--vuq861b xn--w4r85el8fhu5dnra xn--w4rs40l xn--wgbh1c xn--wgbl6a xn--xhq521b xn--xkc2al3hye2a xn--xkc2dl3a5ee0h xn--y9a3aq xn--yfro4i67o xn--ygbi2ammx xn--zfr164b xxx xyz yachts yahoo yamaxun yandex ye yodobashi yoga yokohama you youtube yt yun za zappos zara zero zip zm zone zuerich zw".split(' '));
function registeredDescriptionDomain(url){try{const host=new URL(url).hostname.toLowerCase();const labels=host.split('.');return labels.length>1&&labels.every(x=>x.length<=63&&/^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/.test(x))&&DESCRIPTION_TLDS.has(labels.at(-1));}catch{return false;}}
function cleanDescriptionUrl(raw){
  let text=raw.replace(/[。。，，；;！!？?、）)\]】》]+$/u,'');
  const m=text.match(/^(https?:\/\/)([^/?#]+)([\s\S]*)$/i);if(!m)return null;
  let host=m[2];
  // Clean mixed ASCII hostname labels only; retain real IDNs and Unicode paths/query.
  const repaired=host.split('.').map(label=>/[a-z0-9]/i.test(label)?label.replace(/[\p{Script=Han}\p{Extended_Pictographic}\u200d\ufe0e\ufe0f]/gu,''):label).join('.');
  if(/^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}(?::\d{1,5})?$/i.test(repaired))host=repaired;
  try{const url=new URL(m[1]+host+m[3]);if(!['http:','https:'].includes(url.protocol)||url.username||url.password)return null;return url.href;}catch{return null;}
}
function linkifyDescriptions(){
  const roots=$$('.basic-desc-info,.video-desc .desc-info-text,.video-desc-container .desc-info-text,#v_desc .info');
  if(roots.some(root=>pageAppPending(root)))return;
  for(const root of roots){
    // A sticker splitting a hostname is removed only when the following text completes a domain.
    for(const img of $$('img',root)){
      if(img.closest('a'))continue;const before=img.previousSibling,after=img.nextSibling;
      if(before?.nodeType!==3||after?.nodeType!==3)continue;
      const left=before.nodeValue.match(/https?:\/\/[^\s/?#]+$/i),right=after.nodeValue.match(/^[^\s<>"“”]+/u);if(!left||!right)continue;
      const candidate=left[0]+right[0],host=candidate.match(/^https?:\/\/([^/?#]+)/i)?.[1]?.replace(/[^\x00-\x7f]/gu,'');
      if(!host||!right[0].split(/[/?#]/)[0].includes('.')||!/^(?:[a-z0-9-]+\.)+[a-z]{2,63}(?::\d{1,5})?$/i.test(host))continue;
      const cleaned=cleanDescriptionUrl(candidate);if(!cleaned)continue;
      before.nodeValue=before.nodeValue.slice(0,left.index)+candidate;after.nodeValue=after.nodeValue.slice(right[0].length);img.remove();
    }
    const walker=document.createTreeWalker(root,NodeFilter.SHOW_TEXT,{acceptNode:n=>n.parentElement?.closest('a,script,style,button,textarea,[contenteditable=true]')?NodeFilter.FILTER_REJECT:NodeFilter.FILTER_ACCEPT});
    const nodes=[];while(walker.nextNode())nodes.push(walker.currentNode);
    for(const node of nodes){
      const text=node.nodeValue,pattern=/https?:\/\/[^\s<>"“”]+|(?<![a-z0-9_@.-])(?:(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?|(?:(?![a-z])[\p{L}\p{N}])(?:(?![a-z])[\p{L}\p{N}-]){0,62})\.)+(?:xn--[a-z0-9-]{1,59}|[a-z]{2,63}|vermögensberatung|vermögensberater|சிங்கப்பூர்|موريتانيا|السعودية|католик|الجزائر|العليان|پاکستان|البحرين|كاثوليك|இந்தியா|москва|онлайн|ファッション|भारतम्|ارامكو|امارات|الاردن|المغرب|ابوظبي|مليسيا|இலங்கை|فلسطين|ישראל|বাংলা|భారత్|भारोत|संगठन|ایران|بازار|بھارت|سودان|همراه|سورية|ഭാരതം|嘉里大酒店|ಭಾರತ|ଭାରତ|ভাৰত|ভারত|موقع|香格里拉|сайт|アマゾン|дети|ポイント|ලංකා|電訊盈科|クラウド|ભારત|भारत|عمان|بارت|ڀارت|عراق|شبكة|بيتك|组织机构|تونس|グーグル|ਭਾਰਤ|कॉम|セール|คอม|我爱你|қаз|срб|бел|קום|淡马锡|орг|नेट|ストア|мкд|كوم|中文网|ком|укр|亚马逊|飞利浦|мон|عرب|ไทย|рус|ລາວ|みんな|天主教|مصر|قطر|հայ|新加坡|佛山|慈善|集团|在线|한국|点看|八卦|公益|公司|网站|移动|联通|бг|时尚|微博|삼성|商标|商店|商城|ею|新闻|家電|中信|中国|中國|娱乐|谷歌|购物|通販|网店|餐厅|网络|香港|食品|台湾|台灣|手机|澳門|닷컴|政府|გე|机构|健康|招聘|рф|大拿|ευ|ελ|世界|書籍|网址|닷넷|コム|游戏|企业|信息|嘉里|广东|政务)(?![a-z0-9_@.-])(?:[\/?#][^\s<>"“”，。；;！？、]*)?/giu;let match,last=0,changed=false;const fragment=document.createDocumentFragment();
      while((match=pattern.exec(text))){const bare=!/^https?:\/\//i.test(match[0]),cleaned=cleanDescriptionUrl((bare?'https://':'')+match[0]);if(!cleaned||bare&&!registeredDescriptionDomain(cleaned))continue;const stripped=match[0].replace(/[。。，，；;！!？?、）)\]】》]+$/u,'');fragment.append(document.createTextNode(text.slice(last,match.index)));const a=document.createElement('a');a.href=cleaned;a.textContent=bare?stripped:cleaned;a.dataset.bsDescriptionLink='true';a.style.cssText='color:#00aeec!important;cursor:pointer;text-decoration:underline;overflow-wrap:anywhere';a.rel='noopener noreferrer';fragment.append(a);last=match.index+stripped.length;changed=true;}
      if(changed){fragment.append(document.createTextNode(text.slice(last)));node.replaceWith(fragment);}
    }
    for(const a of $$('a[href]',root)){
      if(a.dataset.bsExternalBound)continue;const cleaned=cleanDescriptionUrl(a.getAttribute('href')||'')||cleanDescriptionUrl(a.textContent.trim());if(!cleaned)continue;
      const labelUrl=cleanDescriptionUrl(a.textContent.trim());if(labelUrl&&a.textContent!==labelUrl)a.textContent=labelUrl;a.dataset.bsExternalBound='true';a.href=cleaned;a.style.setProperty('color','#00aeec','important');a.addEventListener('click',e=>{if(e.button!==0)return;e.preventDefault();e.stopImmediatePropagation();native('open-external',{url:a.href});},true);
    }
  }
}

/* Endless page animations (skeleton shimmers, spinners) keep the page redrawing every frame even where nobody can see
   them, such as the load-more placeholders below the fold; a shimmer that moves a background even restyles on the main
   thread each frame. They are paused while off screen and resume as soon as they come near the viewport, so what is
   visible never changes. */
// Each watched element's endless animations are remembered; they are listed again only once one of them has gone away.
const loopAnims=new WeakMap();
const loopList=t=>{let list=loopAnims.get(t);if(!list||list.some(a=>a.playState==='idle')){list=t.getAnimations({subtree:true}).filter(a=>a.effect?.getTiming?.().iterations===Infinity);loopAnims.set(t,list);}return list;};
const loopTargets=new Set();
const loopObserver=typeof IntersectionObserver!=='undefined'?new IntersectionObserver(entries=>{
  for(const e of entries){
    if(!loopTargets.has(e.target)||!e.target.isConnected)continue;
    for(const a of loopList(e.target)){
      if(e.isIntersecting){if(a.__bsPaused){a.__bsPaused=false;a.play();}}else if(a.playState==='running'){a.__bsPaused=true;a.pause();}
    }
  }
},{rootMargin:'200px'}):null;
function releaseDetachedLoops(records){
  if(!loopTargets.size||!records.some(record=>Array.prototype.some.call(record.removedNodes,node=>node.nodeType===1)))return;
  // Check the final DOM state so moving a watched node within the same mutation batch keeps it observed.
  for(const target of loopTargets){
    if(target.isConnected&&target.ownerDocument===document)continue;
    loopObserver.unobserve(target);
    loopTargets.delete(target);
    loopAnims.delete(target);
  }
}
function watchLoop(t){
  if(!loopObserver||!t?.getAnimations||!t.isConnected||loopTargets.has(t)||t.closest?.('#bili-space-root'))return;
  // Shimmers usually run on ::before/::after, which an element's own animation list leaves out without subtree.
  if(!loopList(t).length)return;
  loopTargets.add(t);loopObserver.observe(t);
}
// A sweep over every animation on the page catches the ones that started before this script; new ones announce themselves
// (animationstart below), so the sweep runs at most every few seconds instead of after every change to the page.
let loopSweepAt=-1e9;
function pauseOffscreenLoops(){
  if(!loopObserver||!document.getAnimations)return;const now=performance.now();if(now-loopSweepAt<4000)return;loopSweepAt=now;
  for(const a of document.getAnimations())if(a.effect?.getTiming?.().iterations===Infinity)watchLoop(a.effect.target);
}
// Every CSS animation announces its start, including ones that began before this script looked.
document.addEventListener('animationstart',e=>watchLoop(e.target),true);
window.addEventListener('load',()=>setTimeout(pauseOffscreenLoops,500),{once:true});
// Fullscreen motion is drawn by the host. The page tells it where the player sat before the jump (or sits after leaving)
// and when it has drawn at the new size. The request itself goes first, while the click or key still allows it.
let fullTarget=null,fullRect=null,fullRectAt=0,fullStartSent=false;
// The video area only (not the danmaku bar under it), which is what fills the screen in fullscreen.
// Tried in this order (a selector list would return whichever comes first in the page, i.e. the larger wrapper).
const fullArea=el=>{for(const q of ['.bpx-player-video-area','.bilibili-player-video-wrap','.bpx-player-video-wrap','video']){const found=el?.querySelector?.(q);if(found&&found.getBoundingClientRect().width>40)return found;}return el;};
// The video area in device pixels, plus the video's own size so the host can find the picture inside any black bars.
const fullBox=el=>{const r=fullArea(el).getBoundingClientRect(),s=devicePixelRatio||1,v=el?.querySelector?.('video');return [r.left*s,r.top*s,r.width*s,r.height*s,v?.videoWidth||0,v?.videoHeight||0];};
for(const name of ['requestFullscreen','webkitRequestFullscreen']){const original=Element.prototype[name];if(typeof original!=='function'||CHROME_VIEW)continue;
  Element.prototype[name]=function(...args){const result=Reflect.apply(original,this,args);try{if(!document.fullscreenElement){fullTarget=this;fullRect=fullBox(this);fullRectAt=Date.now();fullStartSent=true;native('fullscreen-start',{rect:fullRect});}}catch{}return result;};
}
// Tells the host once the page is really drawn at a given size and zoom (device pixels, device pixel ratio): after the
// matching resize, two frames, and - while a video plays - its next frame. Entering, it also says where the player was.
function fullReadyAt(width,height,ratio,entering){
  const right=()=>Math.abs(innerWidth*devicePixelRatio-width)<=2&&Math.abs(innerHeight*devicePixelRatio-height)<=2&&Math.abs(devicePixelRatio-ratio)<.02;let sent=false;
  const report=()=>{let rect=null;try{rect=entering?fullRect:null;}catch{}native('fullscreen-ready',{rect});};
  const fire=()=>{if(sent)return;sent=true;removeEventListener('resize',check);
    requestAnimationFrame(()=>requestAnimationFrame(()=>{const v=(entering?document.fullscreenElement:fullTarget)?.querySelector?.('video');
      if(!v||v.paused||!v.requestVideoFrameCallback){report();return;}let done=false;const go=()=>{if(!done){done=true;report();}};v.requestVideoFrameCallback(go);setTimeout(go,120);}));};
  const check=()=>{if(right())fire();};if(right())fire();else{addEventListener('resize',check);setTimeout(fire,400);}
}
// Leaving fullscreen, the browser draws the page's normal layout at once - a frame before the host can cover it. The
// player is pinned over the whole window in that same frame (danmaku bar tucked away), so that frame still looks like
// fullscreen; the host releases it once the window is back to its size.
let fullHold=null;
function holdPlayer(on){
  if(!on){if(!fullHold)return;clearTimeout(fullHold.timer);for(const [node,prop,value,priority] of fullHold.saved.reverse()){if(value)node.style.setProperty(prop,value,priority);else node.style.removeProperty(prop);}fullHold=null;return;}
  if(fullHold)return;const c=fullTarget?.isConnected?fullTarget:document.querySelector('.bpx-player-container');if(!c)return;
  const saved=[],keep=(node,prop,value)=>{saved.push([node,prop,node.style.getPropertyValue(prop),node.style.getPropertyPriority(prop)]);node.style.setProperty(prop,value,'important');};
  for(let a=c.parentElement;a&&a!==document.documentElement;a=a.parentElement){const s=getComputedStyle(a);if(s.position!=='static'&&s.zIndex!=='auto')keep(a,'z-index','2147483000');if(s.transform!=='none')keep(a,'transform','none');}
  for(const [prop,value] of [['position','fixed'],['inset','0'],['width','100vw'],['height','100vh'],['max-width','none'],['max-height','none'],['margin','0'],['z-index','2147483001'],['background','#000']])keep(c,prop,value);
  const bar=c.querySelector('.bpx-player-sending-area');if(bar)keep(bar,'display','none');
  fullHold={saved,timer:setTimeout(()=>holdPlayer(false),1500)};
}
document.addEventListener('fullscreenchange',()=>{
  if(CHROME_VIEW)return;const entering=!!document.fullscreenElement;
  if(!entering&&PREFS.experimentalFullscreenMotion&&!matchMedia('(prefers-reduced-motion: reduce)').matches)holdPlayer(true);
  if(entering&&!fullStartSent&&fullRect&&Date.now()-fullRectAt<3000){fullStartSent=true;native('fullscreen-start',{rect:fullRect});}
  if(!entering)fullStartSent=false;
});
// Only complete cards appended to an existing grid can skip the older cards.
// Replacements, partial updates and changes outside the grid need a full pass.
function appendedHomeCards(records){
  const cards=[];
  for(const record of records){
    const parent=record.target;
    if(record.type!=='childList'||record.removedNodes.length||!parent.closest?.('.bili-feed4-layout [data-bs-feed=grid]')||
       parent.closest(FEED_CARD+',.load-more-anchor,[data-bs-ad=true]'))return null;
    for(const node of record.addedNodes){
      if(node.nodeType!==1)continue;
      if(!node.matches(FEED_CARD))return null;
      cards.push(node);
    }
  }
  return cards.length?cards:null;
}
// The same target without spm_id_from. B站 also turns a protocol-relative link into an https one.
function withoutSpm(href){
  if(href==null)return null;
  let url;try{url=new URL(href,location.href);}catch{return href;}
  const query=url.search.slice(1).split('&').filter(part=>part&&!/^spm_id_from(=|$)/.test(part)).join('&');
  return url.origin+url.pathname+(query?'?'+query:'')+url.hash;
}
let queuedFeedCards=null;
function scheduleScan(cards=null){
  // A full scan takes priority over any number of incremental batches in this window.
  if(scanTimer){
    if(!cards)queuedFeedCards=null;
    else if(queuedFeedCards)for(const card of cards)queuedFeedCards.push(card);
    return;
  }
  queuedFeedCards=cards;
  scanTimer=setTimeout(()=>{
    scanTimer=0;
    const addedCards=queuedFeedCards;
    queuedFeedCards=null;
    pauseOffscreenLoops();
    syncRoute({addedCards});
    if(!homeFeedActive())markAds();
    linkifyDescriptions();cacheSpaceBackgrounds();applyAudioBoost();watchVideoLoading();syncAccessibleCc();mountRateMenu();const launcher=$('#__bilibili_thread_ripper_launcher__');if(launcher)launcher.style.setProperty('display','none','important');mountPlayerTools();if(PREFS.fiMode!=='off'&&(!interpolator||interpolator.video!==enhanceTarget()))startInterpolation();if(PREFS.srMode!=='off'&&(!gpu||gpu.video!==enhanceTarget()))startGpu();
  },180);
}

// Short wheel easing only: precision gestures retain the OS's own momentum.
// 左下角按钮的显示：鼠标在它们上面，或（同一个文档里有页面时）鼠标进到左下角 140×200 的范围
// 视频页的复制链接挂在中间品牌位左边、往左长；导航或展开的分区一长就会盖上去。按两者之间的空当限制它的宽度，太窄就藏起来
function fitVideoLink(){if(!CHROME_VIEW||!shadow)return;const lead=$('.brand-leading',shadow),link=$('.video-link',shadow),brand=$('.brand',shadow);if(!lead||!link||!brand)return;
  if(link.hidden){lead.style.maxWidth='';lead.style.visibility='';return;}
  const open=$('.back',shadow)?.getAttribute('aria-expanded')==='true';let right=0;
  for(const e of [$('.primary-nav',shadow),open&&$('#header-categories',shadow),$('.history-controls',shadow),$('.back',shadow)])if(e&&e.getClientRects().length){const r=e.getBoundingClientRect();if(r.width)right=Math.max(right,r.right);}
  const room=brand.getBoundingClientRect().left-12-right-16;lead.style.maxWidth=Math.max(0,room/(headerZoom()||1))+'px';lead.style.visibility=room<44?'hidden':'';}
// 顶栏这一层里别的脚本后来弹出的窗口（登录、人机验证）：一出现就重新上报可点区域，不然点击会落到下面的网页上，看起来像被吞了
function installForeignLayerWatch(){if(!CHROME_VIEW||!document.body)return;new MutationObserver(()=>reportChromeLayout()).observe(document.body,{childList:true,subtree:true,attributes:true,attributeFilter:['style','class','hidden']});}
function installVideoLinkFit(){if(!CHROME_VIEW)return;addEventListener('resize',fitVideoLink);setInterval(fitVideoLink,500);fitVideoLink();}
function installCornerReveal(){if(!shadow)return;const host=shadow.host;let timer;
  const show=on=>{clearTimeout(timer);if(on)host.setAttribute('data-corner','');else timer=setTimeout(()=>host.removeAttribute('data-corner'),600);};
  for(const el of [$('#settings-trigger',shadow),$('.upload',shadow),$('#feed-filter',shadow)])if(el){el.addEventListener('pointerenter',()=>show(true));el.addEventListener('pointerleave',()=>show(false));}
  window.__bsCornerShow=show;
  // 设置按钮在顶栏那一层，鼠标在网页上时顶栏收不到移动；网页层判断到了左下角就通过原生告诉顶栏层
  if(!CHROME_VIEW){let near=false;document.addEventListener('pointermove',e=>{const n=e.clientX<160&&e.clientY>innerHeight-220;if(n===near)return;near=n;show(n);if(CONTENT_VIEW)native('corner-reveal',{on:n});},{passive:true});document.documentElement.addEventListener('pointerleave',()=>{if(near){near=false;show(false);if(CONTENT_VIEW)native('corner-reveal',{on:false});}});}}
function setCornerReveal(on){window.__bsCornerShow?.(!!on);}
// 手机模式（安卓、iPhone 竖着用时）：页面按手机实际宽度排，顶栏一行、主导航放到底部标签栏
const MOBILE_SHELL_CSS=":host([data-mobile=true]) #chrome{display:flex!important;align-items:center;gap:8px;height:auto!important;min-height:52px;padding:calc(env(safe-area-inset-top,0px) + 6px) 12px 6px!important;box-sizing:border-box}:host([data-mobile=true]) :is(.window-actions,.lights,.history-controls,.brand,.header-clock,.video-link,.upload,#feed-filter,#feed-filter-panel,.favorites,.watchlater,#header-categories,.category-links){display:none!important}:host([data-mobile=true]) .header-left{flex:0 0 0;width:0;min-width:0;overflow:visible}:host([data-mobile=true]) .header-left>:not(.nav-lane){display:none!important}:host([data-mobile=true]) .account :is(button,a){height:36px!important;min-height:36px!important;padding:0 12px!important;font-size:13px!important;border-radius:18px!important}:host([data-mobile=true]) .header-right{flex:1;gap:4px;min-width:0}:host([data-mobile=true]) .search{flex:1;min-width:0;max-width:none!important;width:auto!important}:host([data-mobile=true]) :is(.messages,.account){min-width:44px;min-height:44px;display:grid;place-items:center}:host([data-mobile=true]) .nav-lane{position:fixed!important;left:0;right:0;bottom:0;height:calc(56px + env(safe-area-inset-bottom,0px));padding-bottom:env(safe-area-inset-bottom,0px);box-sizing:border-box;display:flex;align-items:stretch;transform:none!important;overflow:visible;background:var(--bg);background:color-mix(in srgb,var(--bg) 93%,transparent);backdrop-filter:blur(22px) saturate(160%);-webkit-backdrop-filter:blur(22px) saturate(160%);border-top:1px solid var(--line);z-index:5}:host([data-mobile=true]) .primary-nav{display:flex!important;flex:1;height:56px;margin-right:64px;transform:none!important;gap:0}:host([data-mobile=true]) .primary-nav a{flex:1;display:flex!important;flex-direction:column;align-items:center;justify-content:center;gap:3px;height:56px;padding:0!important;font-size:11px;font-weight:600;line-height:13px;letter-spacing:.2px;color:var(--muted)!important;background:none!important}:host([data-mobile=true]) .primary-nav a::before{content:'';width:24px;height:24px;background:currentColor;-webkit-mask:var(--tab-icon) center/contain no-repeat;mask:var(--tab-icon) center/contain no-repeat}:host([data-mobile=true]) .primary-nav a::after{display:none!important}:host([data-mobile=true]) .primary-nav a[aria-current=page]{color:var(--accent)!important}:host([data-mobile=true]) .primary-nav .route-refresh{display:none!important}:host([data-mobile=true]) .primary-nav .route-text{transform:none!important;opacity:1!important}:host([data-mobile=true]) .primary-nav a[data-route=home]{--tab-icon:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M3 10.5 12 3l9 7.5'/%3E%3Cpath d='M5 9.5V20h5v-6h4v6h5V9.5'/%3E%3C/svg%3E\")}:host([data-mobile=true]) .primary-nav a[data-route=swipe]{--tab-icon:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Crect x='6' y='3' width='12' height='18' rx='3'/%3E%3Cpath d='m10 10 2-2 2 2'/%3E%3Cpath d='m10 14 2 2 2-2'/%3E%3C/svg%3E\")}:host([data-mobile=true]) .primary-nav a[data-route=dynamic]{--tab-icon:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='9' cy='8' r='3.5'/%3E%3Cpath d='M2.5 20c.8-3.6 3.4-5.5 6.5-5.5s5.7 1.9 6.5 5.5'/%3E%3Cpath d='M16 4.5a3.5 3.5 0 0 1 0 7'/%3E%3Cpath d='M18.5 14.8c1.7.8 2.7 2.5 3 5.2'/%3E%3C/svg%3E\")}:host([data-mobile=true]) .primary-nav a[data-route=history]{--tab-icon:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='9'/%3E%3Cpath d='M12 7v5l3 2'/%3E%3C/svg%3E\")}:host([data-mobile=true]) #settings-trigger{position:fixed!important;right:0!important;left:auto!important;top:auto!important;bottom:calc(env(safe-area-inset-bottom,0px) + 3px)!important;width:64px!important;height:56px!important;margin:0!important;padding:0!important;font-size:11px!important;line-height:13px!important;border:0!important;border-radius:0!important;box-shadow:none!important;background:none!important;color:var(--muted)!important;display:flex!important;flex-direction:column;align-items:center;justify-content:center;gap:3px;z-index:6;transform:none!important}:host([data-mobile=true]) #settings-trigger>*:not(.tab-label){display:none!important}:host([data-mobile=true]) #settings-trigger>.tab-label{display:block!important;font-size:11px;font-weight:600;line-height:13px;letter-spacing:.2px}:host([data-mobile=true]) #settings-trigger::before{content:'';width:24px;height:24px;background:currentColor;-webkit-mask:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1'/%3E%3Ccircle cx='15' cy='6' r='2'/%3E%3Ccircle cx='9' cy='12' r='2'/%3E%3Ccircle cx='17' cy='18' r='2'/%3E%3C/svg%3E\") center/contain no-repeat;mask:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1'/%3E%3Ccircle cx='15' cy='6' r='2'/%3E%3Ccircle cx='9' cy='12' r='2'/%3E%3Ccircle cx='17' cy='18' r='2'/%3E%3C/svg%3E\") center/contain no-repeat}:host([data-mobile=true]) a.account:not(:has(img)){height:34px!important;min-height:34px!important;padding:0 12px!important;font-size:13px!important;font-weight:600!important;border-radius:17px!important}:host([data-mobile=true]) a.account img{width:32px!important;height:32px!important}:host([data-mobile=true]) .primary-nav a[data-route=home]{display:flex!important}:host([data-mobile=true][data-swipe]) .header-right{display:none!important}:host([data-mobile=true][data-swipe]) #chrome{min-height:0!important;height:0!important;padding:0!important;background:none!important;box-shadow:none!important}";
// 平板和电视：没有窗口可以最小化/关闭，去掉这几个按钮
const TOUCH_SHELL_CSS=":host(:is([data-device=tablet],[data-device=tv],[data-device=phone])) :is(.window-actions,.lights){display:none!important}:host([data-mobile=true]) #chrome{min-height:60px!important;padding:calc(env(safe-area-inset-top,0px) + 10px) 14px 10px!important;gap:8px!important}:host([data-mobile=true]) .header-right{gap:8px!important;align-items:center!important}:host([data-mobile=true]) .favorites-wrap{display:none!important}:host([data-mobile=true]) .search{height:40px!important;min-height:40px!important;border-radius:20px!important;margin:0!important}:host([data-mobile=true]) .search input{font-size:15px!important;height:40px!important;line-height:40px!important}:host([data-mobile=true]) .messages{width:40px!important;height:40px!important;min-width:40px!important;min-height:40px!important;margin:0!important;padding:0!important;border-radius:20px!important;background:rgba(127,127,127,.14)!important;display:grid!important;place-items:center!important}:host([data-mobile=true]) .messages svg{width:22px!important;height:22px!important}:host([data-mobile=true]) .account-wrap{margin:0!important}:host([data-mobile=true]) a.account:not(:has(img)){height:40px!important;min-height:40px!important;padding:0 16px!important;font-size:14px!important;font-weight:600!important;border-radius:20px!important;display:flex!important;align-items:center!important}:host([data-mobile=true]) a.account img{width:36px!important;height:36px!important}:host([data-mobile=true]) .nav-lane{height:calc(60px + env(safe-area-inset-bottom,0px))!important}:host([data-mobile=true]) .primary-nav{height:60px!important;margin-right:calc(20vw / var(--bs-ui-scale,1))!important}:host([data-mobile=true]) .primary-nav a{height:60px!important;min-height:0!important;max-height:60px!important;padding:0!important;margin:0!important;box-sizing:border-box!important;gap:4px!important;font-size:11px!important;line-height:13px!important;align-self:flex-start!important}:host([data-mobile=true]) .primary-nav .route-text{display:block!important;line-height:13px!important;height:13px!important;font-size:11px!important;font-weight:600!important;padding:0!important;margin:0!important}:host([data-mobile=true]) .primary-nav{align-items:flex-start!important}:host([data-mobile=true]) #settings-trigger{zoom:var(--bs-ui-scale,1);width:calc(20vw / var(--bs-ui-scale,1))!important;height:60px!important;bottom:calc(env(safe-area-inset-bottom,0px) / var(--bs-ui-scale,1))!important;gap:4px!important}:host([data-mobile=true]) #settings-trigger>.tab-label{font-size:11px!important;line-height:13px!important;font-weight:600!important}:host([data-mobile=true]) #settings>.dialog{margin:0!important;border-radius:0!important;padding-top:env(safe-area-inset-top,0px)!important}:host([data-device=tv]) #chrome{font-size:110%}";
const MOBILE_PAGE_CSS="html[data-bs-mobile=true] :is(body,#app,#i_cecream,.bili-feed4,.bili-feed4-layout,.bili-header,.bili-header__bar){min-width:0!important}html[data-bs-mobile=true]:root{--bs-header-height:calc(56px + env(safe-area-inset-top,0px))!important}html[data-bs-mobile=true] body{padding-bottom:calc(72px + env(safe-area-inset-bottom,0px))!important;-webkit-text-size-adjust:100%}html[data-bs-mobile=true] :is([data-bs-banner=true],.bili-header__channel,.header-channel,.channel-container,.home-card-blacklist-overlay,.palette-button-outer,.palette-button-wrap){display:none!important}html[data-bs-mobile=true][data-bs-page=home] .bili-feed4-layout{padding:8px 12px 0!important;margin:0!important;width:auto!important;max-width:none!important}html[data-bs-mobile=true][data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=grid]{gap:18px 12px!important}html[data-bs-mobile=true][data-bs-page=home][data-bs-ads=true] [data-bs-feed=card] :is(.bili-video-card__info--tit,.bili-video-card__info--tit a,.info-container .title,.info-container .title a,.info-container .title span){font-size:14px!important;line-height:1.4!important;font-weight:500!important}html[data-bs-mobile=true][data-bs-page=home][data-bs-ads=true] [data-bs-feed=card] :is(.bili-video-card__info--bottom,.bili-video-card__info--bottom *,.info-container .sub-title,.info-container .sub-title span){font-size:12px!important}html[data-bs-mobile=true][data-bs-page=home][data-bs-ads=true] [data-bs-feed=card] :is(.bili-video-card__stats,.bili-video-card__stats *){font-size:11px!important}html[data-bs-mobile=true][data-bs-page=home] :is(.bili-video-card__image,.bili-video-card__cover,.floor-card .cover-container){border-radius:10px!important;overflow:hidden}html[data-bs-mobile=true][data-bs-page=dynamic] :is(.bili-dyn-home--member,.bili-dyn-home--visitor){display:block!important;width:auto!important;max-width:none!important;margin:0!important;padding:8px 12px 0!important}html[data-bs-mobile=true][data-bs-page=dynamic] :is(aside.left,aside.right,.bili-dyn-sidebar,.bg,.bili-dyn-publishing,.bili-dyn-live-users){display:none!important}html[data-bs-mobile=true][data-bs-page=dynamic] main{width:auto!important;max-width:none!important;min-width:0!important;margin:0!important;flex:none!important}html[data-bs-mobile=true][data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__items{grid-template-columns:1fr!important;gap:12px!important}html[data-bs-mobile=true] #bs-swipe{top:0!important;bottom:calc(56px + env(safe-area-inset-bottom,0px))!important;height:auto!important}";
function deviceKind(){if(typeof RUNTIME==='undefined'||!['android','ios'].includes(RUNTIME.platform))return 'desktop';if(RUNTIME.device)return RUNTIME.device;return Math.min(innerWidth,screen.width||innerWidth)<600?'phone':'tablet';}
function applyMobile(){const device=deviceKind(),on=device==='phone';
  const html=document.documentElement;if(!html)return;html.dataset.bsMobile=String(on);html.dataset.bsDevice=device;if(shadow){shadow.host.dataset.mobile=String(on);shadow.host.dataset.device=device;}

  if(on&&!document.getElementById('bs-mobile-page')){const st=document.createElement('style');st.id='bs-mobile-page';st.textContent=MOBILE_PAGE_CSS;html.append(st);}
  if(on&&shadow&&!shadow.getElementById('bs-mobile-shell')){const st=document.createElement('style');st.id='bs-mobile-shell';st.textContent=MOBILE_SHELL_CSS;shadow.append(st);}
  // 平板/电视/手机的补充样式放在最后，盖过上面的手机样式
  if(device!=='desktop'&&shadow){let st=shadow.getElementById('bs-touch-shell');if(!st){st=document.createElement('style');st.id='bs-touch-shell';st.textContent=TOUCH_SHELL_CSS;}shadow.append(st);}
  // 底部标签栏里「设置」的文字：真正的文字元素，跟着界面语言翻译
  const trigger=shadow&&shadow.getElementById('settings-trigger');if(on&&trigger&&!trigger.querySelector('.tab-label')){const label=document.createElement('span');label.className='tab-label';label.hidden=true;label.textContent='设置';trigger.append(label);if(typeof translateTree==='function')translateTree(trigger);}}
// 电视：遥控器操作。顶栏左右切（首页、精选、动态、历史…），最左再按左展开分区；往下进视频列表，方向键按位置挑最近的，确认打开；
// 视频页左右快进快退、确认暂停、往上回顶栏、往下看推荐；精选里上下切条。返回键由原生处理（网页后退）。
function installTV(){if(deviceKind()!=='tv'||window.__bsTV)return;window.__bsTV=true;
  const ring=document.createElement('div');ring.id='bs-tv-focus';
  const st=document.createElement('style');st.textContent='#bs-tv-focus{position:fixed;z-index:2147483646;pointer-events:none;border:4px solid #fb7299;border-radius:14px;box-shadow:0 0 0 6px rgba(251,114,153,.28),0 10px 30px rgba(0,0,0,.35);transition:left .16s cubic-bezier(.23,1,.32,1),top .16s cubic-bezier(.23,1,.32,1),width .16s cubic-bezier(.23,1,.32,1),height .16s cubic-bezier(.23,1,.32,1),opacity .15s;opacity:0}#bs-tv-focus[data-on]{opacity:1}html[data-bs-device=tv] .bili-video-card[data-tv-focus]{transform:scale(1.04);transition:transform .16s cubic-bezier(.23,1,.32,1)}html[data-bs-device=tv]{cursor:none}';
  let cur=null,zone='header';
  const vis=e=>{if(!e||!e.isConnected)return false;const r=e.getBoundingClientRect();if(r.width<4||r.height<4)return false;const cs=getComputedStyle(e);return cs.visibility!=='hidden'&&cs.display!=='none'&&!e.closest('[inert],[hidden]');};
  const headerItems=()=>{if(!shadow)return [];const open=$('.back',shadow)?.getAttribute('aria-expanded')==='true';
    const nav=open?$$('#header-categories a',shadow).filter(a=>!a.hidden):$$('.primary-nav a',shadow).filter(vis);
    return [...nav,...[$('.search input',shadow)||$('.search',shadow),$('.messages',shadow),$('.account',shadow),$('#settings-trigger',shadow)].filter(vis)];};
  const pageItems=()=>{const kind=pageKind();
    if(kind==='home'){const cards=[...document.querySelectorAll('.bili-video-card,.floor-single-card,.feed-card')].filter(c=>!c.parentElement.closest('.bili-video-card,.feed-card')&&vis(c));if(cards.length)return cards;}
    if(document.getElementById('bs-swipe'))return [];
    return [...document.querySelectorAll('a[href],button,[role=button],input,textarea,[tabindex="0"]')].filter(e=>vis(e)&&!e.closest('.bili-video-card a~a,.bpx-player-container,#bs-tv-focus'));};
  const rectOf=e=>e.getBoundingClientRect();
  function show(e){if(cur&&cur.removeAttribute)cur.removeAttribute('data-tv-focus');cur=e;if(!e){ring.removeAttribute('data-on');return;}
    e.setAttribute('data-tv-focus','');if(zone==='page'){const r=rectOf(e);if(r.top<120||r.bottom>innerHeight-40)e.scrollIntoView({block:'center',behavior:'smooth'});}
    place();}
  function place(){if(!cur||!cur.isConnected){ring.removeAttribute('data-on');return;}const r=rectOf(cur),pad=6;Object.assign(ring.style,{left:r.left-pad+'px',top:r.top-pad+'px',width:r.width+pad*2+'px',height:r.height+pad*2+'px'});ring.setAttribute('data-on','');}
  // 按方向挑最近的：主方向距离 + 侧向偏移加权
  function nearest(list,from,dir){const a=rectOf(from),ax=a.left+a.width/2,ay=a.top+a.height/2;let best=null,score=Infinity;
    for(const e of list){if(e===from)continue;const b=rectOf(e),bx=b.left+b.width/2,by=b.top+b.height/2,dx=bx-ax,dy=by-ay;
      const main=dir==='right'?dx:dir==='left'?-dx:dir==='down'?dy:-dy,side=dir==='left'||dir==='right'?Math.abs(dy):Math.abs(dx);
      if(main<=8)continue;const sc=main+side*2.2;if(sc<score){score=sc;best=e;}}
    return best;}
  function activeRoute(){const items=headerItems();return items.find(a=>a.getAttribute('aria-current')==='page')||items[0];}
  function toHeader(){zone='header';show(activeRoute());}
  function toPage(){const items=pageItems();if(!items.length)return false;zone='page';const top=items.filter(e=>rectOf(e).bottom>0).sort((x,y)=>rectOf(x).top-rectOf(y).top||rectOf(x).left-rectOf(y).left)[0]||items[0];show(top);return true;}
  function activate(e){if(!e)return;if(e.matches?.('input,textarea')){e.focus();return;}
    const target=e.matches?.('.bili-video-card,.feed-card,.floor-single-card')?(e.querySelector('a[href*="/video/"],a[href*="/bangumi/"],a[href]')||e):e;
    // 新标签页的链接在电视上就在当前页打开
    if(target.tagName==='A'&&target.href&&/^https:/.test(target.href)&&target.target==='_blank'&&!target.closest('#chrome')){location.assign(target.href);return;}
    target.click();}
  const video=()=>document.querySelector('.bpx-player-container video,video');
  function playerKey(k){const v=video();if(!v)return false;
    if(k==='ArrowLeft'||k==='ArrowRight'){v.currentTime=Math.max(0,Math.min(v.duration||1e9,v.currentTime+(k==='ArrowRight'?10:-10)));return true;}
    if(k==='Enter'){if(v.paused)v.play().catch(()=>{});else v.pause();return true;}
    return false;}
  document.addEventListener('keydown',e=>{const k=e.key;if(!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown','Enter'].includes(k))return;
    const typing=document.activeElement?.matches?.('input,textarea')||shadow?.activeElement?.matches?.('input,textarea');
    if(typing&&(k==='ArrowLeft'||k==='ArrowRight'))return;
    if(!ring.isConnected){document.documentElement.append(st,ring);}
    // 精选：上下切条，左右快进，确认暂停
    if(swipe&&(zone!=='header'||swipe.layer.contains(document.activeElement))){
      if(swipeTyping(e))return;
      if(k==='Enter'&&!e.target.closest?.('button,a')){
        e.preventDefault();e.stopImmediatePropagation();if(!e.repeat)swipeTogglePlay();
      }
      return;
    }
    // 视频页：还没选中页面元素时，方向键和确认交给播放器
    if(pageKind()==='video'&&zone==='player'){e.preventDefault();e.stopPropagation();if(k==='ArrowUp'){toHeader();return;}if(k==='ArrowDown'){const p=document.querySelector('.bpx-player-container')||video(),next=p&&nearest(pageItems(),p,'down');if(next){zone='page';show(next);}else toPage();return;}playerKey(k);return;}
    e.preventDefault();e.stopPropagation();
    if(!cur||!cur.isConnected){if(zone==='page'&&toPage())return;toHeader();return;}
    if(k==='Enter'){activate(cur);return;}
    if(zone==='header'){const items=headerItems(),i=items.indexOf(cur);
      if(k==='ArrowRight'){if(i<items.length-1)show(items[i+1]);return;}
      if(k==='ArrowLeft'){if(i>0){show(items[i-1]);return;}const open=$('.back',shadow)?.getAttribute('aria-expanded')==='true';setCategories(!open,true);setTimeout(()=>{const h=headerItems();show(open?activeRoute():h[0]);},open?60:260);return;}
      if(k==='ArrowDown'){if(pageKind()==='video'&&video()){zone='player';show(document.querySelector('.bpx-player-container')||video());return;}if(document.getElementById('bs-swipe')){zone='swipe';show(document.getElementById('bs-swipe'));return;}toPage();return;}
      return;}
    const dir={ArrowLeft:'left',ArrowRight:'right',ArrowUp:'up',ArrowDown:'down'}[k];
    const next=nearest(pageItems(),cur,dir);
    if(next){show(next);return;}
    if(dir==='up'){if(pageKind()==='video'&&video()){zone='player';show(document.querySelector('.bpx-player-container')||video());return;}toHeader();return;}
    if(dir==='down')scrollBy({top:innerHeight*.6,behavior:'smooth'});},true);
  addEventListener('scroll',place,{passive:true});addEventListener('resize',place);
  // 页面换了（站内跳转）：重新从合适的地方开始
  let lastUrl=location.href;setInterval(()=>{if(location.href!==lastUrl){lastUrl=location.href;cur=null;zone=pageKind()==='video'?'player':'header';ring.removeAttribute('data-on');}else place();},400);
  if(pageKind()==='video')zone='player';}
// 首页预加载：鼠标在视频卡片上停 0.3 秒，就让客户端用后台备用页把这个视频先打开（不播放）；点进去直接显示，几乎不用等
// Let all page handlers run before deciding whether the dock should own this click.
// Waiting for NavigationStarting first issues a request in the old WebView.
function routeVideoClick(event){
  if(event.defaultPrevented||!event.cancelable||event.button!==0||event.ctrlKey||event.metaKey||event.shiftKey||event.altKey||
     !PAGE_VIEW||PREFS.videoDock===false||PREFS.officialVideoStyle||pipActive||fullActive||pageKind()==='video')return;
  const a=event.composedPath().find(node=>node?.matches?.('a[href]'));
  if(!a||a.hasAttribute('download')||(a.target&&!/^_(self|blank)$/i.test(a.target)))return;
  try{
    const target=new URL(a.href,location.href);
    if(target.origin!=='https://www.bilibili.com'||target.username||target.password||
       !/^\/(?:zh-Hans\/)?video\/BV[0-9A-Za-z]{10}\/?$/.test(target.pathname))return;
    if(!target.pathname.endsWith('/'))target.pathname+='/';
    if(target.href.length>4096||typeof window.chrome?.webview?.postMessage!=='function')return;
    native('navigate',{url:target.href});event.preventDefault();
  }catch{} // If the bridge is unavailable the normal link remains usable.
}
function installHomePrewarm(){
  if(!PAGE_VIEW||typeof RUNTIME==='undefined')return;
  if(RUNTIME.directVideo)addEventListener('click',routeVideoClick);
  let timer=0;
  const enabled=()=>PREFS.homePreload&&pageKind()==='home';
  const link=node=>node?.closest?.('.bili-video-card a[href*="/video/BV"],.feed-card a[href*="/video/BV"]');
  document.addEventListener('pointerover',e=>{
    if(!enabled())return;
    const a=link(e.target);if(!a||a===link(e.relatedTarget))return;
    clearTimeout(timer);
    const url=a.href,key=url.match(/\/video\/(BV[a-zA-Z0-9]{10})/)?.[1];
    // Only the host knows if the spare view accepted the request or has since released it.
    if(!key||prewarmStates.has(key))return;
    timer=setTimeout(()=>{
      if(enabled()&&a.isConnected&&a.href===url&&!prewarmStates.has(key))native('prewarm-video',{url});
    },300);
  },{passive:true});
  document.addEventListener('pointerout',e=>{
    const a=link(e.target);if(a&&a!==link(e.relatedTarget))clearTimeout(timer);
  },{passive:true});
}
function prewarmShown(){window.__bsPrewarmRelease?.();cardMorphIncomingShown();}
// 首页预加载的状态标记：开着「首页预加载」时，每个视频封面右上角一个小标记——还没缓存好是转圈，
// 已经在后台打开好（点进去直接显示）是绿色勾。状态由客户端在预加载开始、完成、释放时告诉页面。
const prewarmStates=new Map();
function prewarmState(key,state){if(!key)return;if(state==='none')prewarmStates.delete(key);else prewarmStates.set(key,state);syncPrewarmBadges();}
const PREWARM_CHECK='<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="#fff" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
function syncPrewarmBadges(){if(!PAGE_VIEW||pageKind()!=='home')return;const on=!!PREFS.homePreload;
  if(!on&&!$('.bs-pw-badge'))return;
  for(const card of document.querySelectorAll('.bili-feed4-layout .bili-video-card')){const cover=card.querySelector('.bili-video-card__image');if(!cover)continue;
    let badge=cover.querySelector(':scope>.bs-pw-badge');
    if(!on){badge?.remove();continue;}
    const bv=card.querySelector('a[href*="/video/BV"]')?.href.match(/BV[a-zA-Z0-9]{10}/)?.[0];if(!bv){badge?.remove();continue;}
    const state=prewarmStates.get(bv)||'idle';
    if(!badge){badge=document.createElement('span');badge.className='bs-pw-badge';cover.append(badge);}
    if(badge.dataset.state!==state){badge.dataset.state=state;badge.innerHTML=state==='ready'?PREWARM_CHECK:'';badge.title=state==='ready'?'已缓存，点开直接显示':state==='loading'?'正在缓存':'还没缓存';}}}

function installMobile(){applyMobile();let t;addEventListener('resize',()=>{clearTimeout(t);t=setTimeout(applyMobile,150);});}
// 长按快进：B 站播放器按住 → 键会切到 3 倍；按住期间它切到 3 倍时改成设置里的倍速，松开后由播放器自己恢复。
const playbackRatesBeforeLock=new WeakMap();
function syncFixedPlaybackRate(video,temporarilyHeld=false){
  if(!video||temporarilyHeld)return;
  if(PREFS.fixedPlaybackSpeed){
    if(!playbackRatesBeforeLock.has(video))playbackRatesBeforeLock.set(video,video.playbackRate);
    if(video.playbackRate!==2)video.playbackRate=2;
  }else if(playbackRatesBeforeLock.has(video)){
    video.playbackRate=playbackRatesBeforeLock.get(video);
    playbackRatesBeforeLock.delete(video);
  }
}
let fixedPlaybackVideo,holdingRight=false;
function syncVideoPlaybackRate(video=playbackVideo()){
  if(fixedPlaybackVideo&&fixedPlaybackVideo!==video){
    if(playbackRatesBeforeLock.has(fixedPlaybackVideo)){
      fixedPlaybackVideo.playbackRate=playbackRatesBeforeLock.get(fixedPlaybackVideo);
      playbackRatesBeforeLock.delete(fixedPlaybackVideo);
    }
  }
  fixedPlaybackVideo=PREFS.fixedPlaybackSpeed?video:null;
  syncFixedPlaybackRate(video,holdingRight&&PREFS.fixedPlaybackSpeed);
}
function releasePlaybackRight(){
  if(!holdingRight)return;
  holdingRight=false;
  if(PREFS.fixedPlaybackSpeed)setTimeout(()=>syncVideoPlaybackRate(),0);
}
document.addEventListener('keydown',e=>{if(e.key==='ArrowRight'&&!e.altKey&&!e.ctrlKey&&!e.metaKey&&!e.shiftKey&&!e.composedPath().some(el=>el.matches?.('input,textarea,select,[contenteditable]:not([contenteditable=false])')))holdingRight=true;},true);
document.addEventListener('keyup',e=>{if(e.key==='ArrowRight')releasePlaybackRight();},true);window.addEventListener('blur',releasePlaybackRight);
for(const type of ['loadedmetadata','playing','ratechange'])document.addEventListener(type,e=>{
  const v=e.target;if(!(v instanceof HTMLMediaElement))return;
  const want=(Number(PREFS.holdSpeed)||200)/100;
  if(type==='ratechange'&&holdingRight&&v.playbackRate===3&&want!==3)v.playbackRate=want;
  if((PREFS.fixedPlaybackSpeed||fixedPlaybackVideo)&&pageKind()==='video'&&v===playbackVideo())syncVideoPlaybackRate(v);
},true);
let removeWheelInertia;
function syncWheelInertia(){
  // 所有平台默认用系统自己的滚动；只有在设置里打开「滚轮惯性」才接管（Linux 以前强制开着，笔记本触控板滚不动也关不掉）
  const on=PREFS.wheelInertia===true&&!['android','ios'].includes(NATIVE_PLATFORM);
  if(on===!!removeWheelInertia)return;
  if(!on){removeWheelInertia();removeWheelInertia=null;return;}
  removeWheelInertia=installWheelInertia();
}
function installWheelInertia(){
  let motion,frame;
  const cancel=()=>{cancelAnimationFrame(frame);motion=null;};
  const reduced=matchMedia('(prefers-reduced-motion: reduce)');
  reduced.addEventListener('change',cancel);
  document.addEventListener('pointerdown',cancel,{passive:true});
  document.addEventListener('keydown',cancel,{passive:true});
  window.addEventListener('blur',cancel);
  // 跟着屏幕刷新走：每一帧按实际经过的时间把位置朝目标收拢（指数平滑），60/144/240Hz 都一样顺；
  // 连续滚动时只是把目标往前推，速度是连续的，不会每一格都从头起步（反馈：高刷屏上一顿一顿、割裂）。
  function tick(now){
    if(!motion)return;
    const m=motion;
    if(!m.el.isConnected||reduced.matches){cancel();return;}
    const dt=Math.min(64,Math.max(1,now-(m.last||now-16)));m.last=now;
    const k=1-Math.exp(-dt/75);m.pos+=(m.to-m.pos)*k;
    if(Math.abs(m.to-m.pos)<.5){m.el.scrollTo({top:m.to,behavior:'instant'});motion=null;return;}
    m.el.scrollTo({top:m.pos,behavior:'instant'});frame=requestAnimationFrame(tick);
  }
  function onWheel(e){
    if(e.defaultPrevented||!e.cancelable||e.ctrlKey||e.metaKey||e.shiftKey||reduced.matches||pipActive||fullActive){cancel();return;}
    const delta=e.deltaY,precision=e.deltaMode===0&&(Math.abs(delta)<40||Math.abs(delta-Math.round(delta))>.01||(e.wheelDeltaY&&Math.abs(e.wheelDeltaY+delta*3)<.01));
    if(!delta||Math.abs(e.deltaX)>Math.abs(delta)||precision){cancel();return;}
    const path=e.composedPath();
    if(path.some(el=>el?.matches?.('input,select,textarea,[contenteditable=true],.bpx-player-container,.bilibili-player'))){cancel();return;}
    const scrolling=document.scrollingElement;
    let el=path.find(el=>{
      if(!el?.matches||el===document.body||el===document.documentElement)return false;
      const css=getComputedStyle(el),limit=el.scrollHeight-el.clientHeight;
      return /auto|scroll/.test(css.overflowY)&&limit>1&&(delta>0?el.scrollTop<limit-1:el.scrollTop>1);
    })||scrolling;
    if(!el)return;
    const max=el.scrollHeight-el.clientHeight,from=el.scrollTop;
    const step=delta*(e.deltaMode===1?16:e.deltaMode===2?el.clientHeight:1);
    const previous=motion&&motion.el===el&&Math.sign(motion.to-from)===Math.sign(step)?motion.to:from;
    const to=Math.max(0,Math.min(max,previous+Math.max(-180,Math.min(180,step))));
    if(Math.abs(to-from)<.5)return;
    e.preventDefault();if(motion&&motion.el===el){motion.to=to;return;}cancel();motion={el,pos:from,to,last:0};frame=requestAnimationFrame(tick);
  }
  document.addEventListener('wheel',onWheel,{passive:false});
  return ()=>{
    cancel();
    document.removeEventListener('wheel',onWheel);
    document.removeEventListener('pointerdown',cancel);
    document.removeEventListener('keydown',cancel);
    window.removeEventListener('blur',cancel);
    reduced.removeEventListener?.('change',cancel);
  };
}

const SETTINGS_CSS=`
/* 右下角拖动改大小的把手：圆角放大以后斜杠落在圆角外面，只把图案藏掉，照样能拖 */
:host .dialog::-webkit-resizer{background:transparent}
:host .ob-card{border:0!important;box-shadow:0 30px 90px #0000008c,0 8px 24px #00000040!important}
:host([data-theme=light]) .ob-card{box-shadow:0 30px 90px #0000002e,0 8px 24px #0000001a!important}
:host .ob-ghost{border:0!important;background:color-mix(in srgb,var(--field) 70%,transparent)!important;box-shadow:0 1px 2px #00000029}
:host .ob-frame{border:0!important;box-shadow:0 1px 2px #00000033,0 10px 28px #00000040}
:host .ob-chip{border:0!important;background:color-mix(in srgb,var(--field) 55%,transparent)!important;box-shadow:0 1px 2px #0000002e,0 6px 16px #00000024}
:host .ob-chip[aria-pressed=true]{background:color-mix(in srgb,var(--accent) 18%,transparent)!important;color:var(--accent)!important}
:host .ob-choice{border:0!important;background:color-mix(in srgb,var(--field) 55%,transparent)!important;box-shadow:0 1px 2px #0000002e,0 8px 22px #00000026}
:host .ob-choice[aria-pressed=true]{background:color-mix(in srgb,var(--accent) 16%,transparent)!important;box-shadow:0 1px 2px #0000002e,0 8px 22px color-mix(in srgb,var(--accent) 22%,transparent)}
:host .ob-choice[aria-pressed=true] .ob-choice-label{color:var(--accent)}
:host .ob-art{display:grid;place-items:center;width:100%;aspect-ratio:3/2;border-radius:10px;background:color-mix(in srgb,var(--ink) 5%,transparent)}
:host .ob-art svg{width:78%;height:auto;fill:none;stroke:var(--muted);stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round}
:host .ob-art svg .f{fill:color-mix(in srgb,var(--accent) 30%,transparent);stroke:var(--accent)}
:host .ob-art svg .a{stroke:var(--accent)}
.ob-market{display:grid;place-items:center}.ob-market .ob-art{width:min(100%,380px)}
:host .ob-choice[aria-pressed=true] .ob-art svg{stroke:color-mix(in srgb,var(--accent) 70%,var(--muted))}

/* 设置面板（0.99.3 重排）：侧栏分组 + 分组卡片，仿系统设置。放在最后，盖过上面历次叠加的旧样式 */
:host .scrim#settings .dialog{grid-template-columns:calc(232px * var(--bs-settings-zoom,1)) minmax(0,1fr);border-radius:18px;overflow:hidden;border:0!important;box-shadow:0 30px 90px #0000008c,0 8px 24px #00000040!important}
:host([data-theme=light]) .scrim#settings .dialog{box-shadow:0 30px 90px #0000002e,0 8px 24px #0000001a!important}
:host .scrim#settings .dialog aside{display:flex;flex-direction:column;gap:0;padding:22px 12px 14px;background:color-mix(in srgb,var(--panel) 92%,var(--bg));border:0;box-shadow:inset -12px 0 24px -22px #00000059;min-height:0}
:host .scrim#settings .dialog aside h1{font-size:18px;font-weight:600;letter-spacing:-.2px;margin:0 8px 14px}
:host .scrim#settings #settings-query{margin:0 4px 6px;width:auto;height:34px;box-sizing:border-box;border-radius:9px;padding:0 12px;font-size:13px}
:host .scrim#settings .tabs{position:relative;display:block;flex:1 1 auto;min-height:0;overflow-y:auto;padding:0 2px 8px;margin:0;scrollbar-width:none}
/* 选中的底色是一块单独的板子，切换分页时滑过去 */
:host .scrim#settings .tab-pill{position:absolute;top:0;left:2px;right:2px;z-index:0;border-radius:8px;background:color-mix(in srgb,var(--accent) 16%,transparent);pointer-events:none;transition:transform 380ms cubic-bezier(.32,.72,0,1),height 380ms cubic-bezier(.32,.72,0,1)}
:host .scrim#settings .tab-section{margin:16px 10px 4px;font-size:11px;font-weight:600;letter-spacing:.3px;color:var(--muted);opacity:.85}
:host .scrim#settings .tab-section:first-child{margin-top:6px}
:host .scrim#settings .tabs button{display:flex;align-items:center;gap:10px;width:100%;height:34px;margin:1px 0;padding:0 10px;border-radius:8px;font-size:13.5px;color:var(--ink);background:none;position:relative;z-index:1;transition:color 200ms cubic-bezier(.32,.72,0,1)}
:host .scrim#settings .tabs button svg{width:18px;height:18px;flex:none;color:var(--muted)}
:host .scrim#settings .tabs button:hover{background:color-mix(in srgb,var(--ink) 6%,transparent)}
:host .scrim#settings .tabs button[aria-selected=true]{background:none;color:var(--accent);font-weight:600}
:host .scrim#settings .tabs:not(:has(.tab-pill)) button[aria-selected=true]{background:color-mix(in srgb,var(--accent) 16%,transparent)}
:host .scrim#settings .tabs button[aria-selected=true] svg{color:var(--accent)}
:host .scrim#settings .tabs button[hidden]{display:none}
:host .scrim#settings .aside-footer{flex:none;margin:8px 10px 0;padding-top:10px;border:0;font-size:11px;line-height:1.6;color:var(--muted)}
:host .scrim#settings .aside-footer b{display:block;color:var(--ink);font-weight:600}
:host .scrim#settings .dialog main{padding:26px 34px 22px;overflow-y:auto;min-height:0}
:host .scrim#settings #tab-content{max-width:720px}
:host .scrim#settings #tab-content>h2{font-size:22px;font-weight:600;letter-spacing:-.4px;margin:2px 0 18px}
:host .scrim#settings #tab-content>p.subtitle{margin:-10px 0 18px;font-size:12.5px;line-height:1.7;color:var(--muted);max-width:none}
:host .scrim#settings .set-group{margin:0 0 22px}
:host .scrim#settings .set-group>h3{margin:0 4px 8px;font-size:12px;font-weight:600;letter-spacing:.2px;color:var(--muted)}
:host .scrim#settings .set-card{border:0!important;border-radius:12px;background:color-mix(in srgb,var(--panel) 70%,var(--bg));box-shadow:0 1px 2px #00000033,0 8px 24px #00000038;overflow:hidden}
:host([data-theme=light]) .scrim#settings .set-card{background:var(--bg);box-shadow:0 1px 2px #0000000f,0 6px 20px #0000000f}
:host .scrim#settings .set-card>*{margin:0}
:host .scrim#settings .set-card>.row,:host .scrim#settings #tab-content>.row{display:flex;align-items:center;justify-content:space-between;gap:16px;min-height:50px;padding:10px 16px;border:0;box-sizing:border-box}
:host .scrim#settings .set-card>*+*{border-top:1px solid color-mix(in srgb,var(--line) 60%,transparent)!important} /* 卡片里行与行之间的分隔，不是外框 */
:host .scrim#settings #tab-content>.row+.row{border-top:1px solid var(--line)}
:host .scrim#settings .row>label,:host .scrim#settings .row>span:first-child{font-size:13.5px;line-height:1.4;color:var(--ink);font-weight:500}
:host .scrim#settings .row .hint{display:block;margin:2px 0 0;font-size:12px;line-height:1.5;font-weight:400;color:var(--muted);max-width:430px}
:host .scrim#settings .row select{max-width:220px;height:30px;padding:0 28px 0 10px;border-radius:8px;font-size:12.5px}
:host .scrim#settings .set-card>.themes{padding:14px 16px;gap:10px}
:host .scrim#settings .set-card>.preview{margin:14px 16px;border-radius:10px}
:host .scrim#settings .set-card>.actions{display:flex;flex-wrap:wrap;gap:8px;justify-content:flex-start;padding:10px 16px;margin:0}
:host .scrim#settings .set-card>.row.block-list{align-items:flex-start;padding-block:12px}
:host .scrim#settings main>.actions{margin:6px 0 0;padding:0;justify-content:flex-start;max-width:720px}
:host .scrim#settings #dismiss{top:20px;right:20px}
@media(max-width:760px){:host .scrim#settings .dialog{grid-template-columns:minmax(0,1fr);border-radius:0}:host .scrim#settings .dialog aside{box-shadow:0 8px 20px -14px #0006;padding:12px}:host .scrim#settings .tab-pill{display:none}:host .scrim#settings .tabs{display:flex;gap:4px;overflow-x:auto}:host .scrim#settings .tab-section,:host .scrim#settings .aside-footer{display:none}:host .scrim#settings .tabs button{width:auto;white-space:nowrap}:host .scrim#settings .dialog main{padding:20px 16px}}
`;
const pageCss = `
/* 第三方创作入口（花生、updream）：顶栏「投稿」弹窗里一份，个人空间「创作中心」卡片里一份；B 站换 class 也认得出链接地址 */
:is(.upload-creative-entry-list,.upload-creative-entry,.upload-section-creative),a:is([href*="huasheng.cn"],[href*="updream.cn"]){display:none!important}
html[data-bs-page=home] [data-bs-banner=true] .inner-logo{display:none!important}
html[data-bs-page=home] :is(.bili-header__channel,.channel-container){margin-block:0!important;padding-block:0!important;min-height:0!important}
html[data-bs-page=home] :is(.channel-fixed,.channel-fixed-container){top:var(--bs-header-height,58px)!important;margin-top:0!important}
/* 关注动态卡片: the followed feed is a grid of cards instead of one long column. */
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-home--member{width:auto!important;max-width:none!important;padding:0 28px!important;box-sizing:border-box;justify-content:center;gap:16px}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-home--member>main{flex:1 1 auto!important;width:auto!important;max-width:1680px!important;min-width:0!important;margin:0!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-home--member>aside.right{display:none!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__items{display:grid!important;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:14px!important;align-items:stretch!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item{margin:0!important;min-width:0;display:flex!important;flex-direction:column}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item :is(.bili-dyn-item,.bili-dyn-item__main,.bili-dyn-item__body,.bili-dyn-item__header,.bili-dyn-item__footer,.bili-dyn-content,.bili-dyn-content__orig,.bili-dyn-content__forw,.bili-dyn-card-video,.dyn-card-opus,.bili-album,.bili-dyn-card-live,.bili-dyn-card-pgc,.bili-dyn-card-common){width:auto!important;min-width:0!important;max-width:100%!important;box-sizing:border-box}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item>.bili-dyn-item{flex:1 1 auto;border-radius:14px!important;overflow:hidden;margin:0!important;transition:transform .2s cubic-bezier(.23,1,.32,1),box-shadow .2s}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item>.bili-dyn-item:hover{transform:translateY(-2px);box-shadow:0 10px 28px rgba(0,0,0,.14)}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__main{position:relative!important;padding:14px 14px 4px!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__avatar{position:absolute!important;left:10px;top:8px;width:48px!important;height:48px!important;transform:scale(.78);transform-origin:top left;padding:0!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__header,html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__body,html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__footer{margin-left:0!important;padding-left:0!important;width:auto!important;max-width:none!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__header{padding-left:46px!important;min-height:40px;margin-bottom:6px!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__ornament{display:none!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-content .bili-rich-text__content{display:-webkit-box!important;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video{flex-direction:column!important;height:auto!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__header{width:100%!important;height:auto!important;aspect-ratio:16/9;flex:none!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__cover{width:100%!important;height:100%!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__body{width:auto!important;padding:10px 4px 2px!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__desc{display:none!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__stat{position:static!important;margin-top:6px!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-card-video__title{position:static!important}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] :is(.bili-album,.dyn-card-opus__pics){max-height:280px;overflow:hidden;border-radius:10px}
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-item__footer{justify-content:space-around;margin-top:2px}
@media (prefers-reduced-motion:reduce){html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item>.bili-dyn-item{transition:none}}

html[data-bs-page=home][data-bs-theme] :is(.channel-link,.channel-link__right,.channel-items__left>a){border:0!important;box-shadow:0 3px 10px #00000018!important}
html[data-bs-page=home][data-bs-theme] :is(.channel-items__right>a,.channel-link__right){background:transparent!important;box-shadow:none!important;border:0!important}

html[data-bs-frost=true]{--bs-glass:rgba(35,35,40,.78);--bs-glass-shadow:0 7px 24px #0002}html[data-bs-frost=true][data-bs-theme=light]{--bs-glass:rgba(255,255,255,.8);--bs-glass-shadow:0 7px 24px #27273312}
html[data-bs-frost=true] :is(.bili-feed4-layout,.recommended-container_floor-aside) :is(.feed-card,.bili-video-card,.floor-single-card){border-color:transparent!important;border-radius:16px;background:var(--bs-glass)!important;box-shadow:var(--bs-glass-shadow);backdrop-filter:blur(14px) saturate(120%);-webkit-backdrop-filter:blur(14px) saturate(120%)}
html[data-bs-frost=true] :is(.bili-header__channel,.channel-container,.channel-floor,.channel-fixed,.channel-fixed-container,.channel-header){border-color:transparent!important;background:var(--bs-glass)!important;box-shadow:var(--bs-glass-shadow);backdrop-filter:blur(24px) saturate(140%);-webkit-backdrop-filter:blur(24px) saturate(140%)}
html[data-bs-frost=true] :is(.bili-header__channel,.channel-container,.channel-floor,.channel-fixed,.channel-fixed-container,.channel-header) :is(a,button){border-color:transparent!important;background:transparent!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
html[data-bs-frost=true] :is(.bili-header__channel,.channel-container,.channel-floor,.channel-fixed,.channel-fixed-container,.channel-header) :is(a,button):hover{background:#ffffff0d!important}
html[data-bs-frost=true] :is(.bili-feed4-layout,.recommended-container_floor-aside) .feed-card .bili-video-card{background:transparent!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;border-radius:0!important}html[data-bs-frost=true] :is(.bili-feed4-layout,.recommended-container_floor-aside) :is(.feed-card,.floor-single-card,.bili-video-card:not(.feed-card .bili-video-card)){padding:6px!important;box-sizing:border-box!important}html[data-bs-frost=true] :is(.bili-feed4-layout,.recommended-container_floor-aside) :is(.bili-video-card__image,.bili-video-card__cover,.bili-video-card__image--wrap){border-radius:10px!important;overflow:hidden!important}html[data-bs-frost=true] :is(.bili-feed4-layout,.recommended-container_floor-aside) .bili-video-card__info{padding:2px 4px 4px!important}
html[data-bs-frost=true] :is(button,.bs-player-tool){border-color:transparent!important;background:var(--bs-glass)!important;box-shadow:var(--bs-glass-shadow);backdrop-filter:blur(14px) saturate(120%);-webkit-backdrop-filter:blur(14px) saturate(120%)}
html[data-bs-frost=true] :is(.bpx-player-container,#bilibili-player) :is(button,.bs-player-tool){backdrop-filter:none!important;-webkit-backdrop-filter:none!important} /* 视频上面不用毛玻璃，见 installFullscreenTopBar */
@media(prefers-reduced-transparency:reduce){html[data-bs-frost=true] :is(button,.bs-player-tool,.feed-card,.bili-video-card,.floor-single-card){backdrop-filter:none;-webkit-backdrop-filter:none}}

@font-face{font-family:BiliDouyin;src:url("https://bili-space.local/fonts/DouyinSansBold.ttf") format("truetype"),local("DouyinSans Bold"),local("DOUYINSANSBOLD-GB"),local("抖音美好体 Bold");font-display:swap}
#bs-video-loading{position:fixed;inset:var(--bs-header-height,58px) 0 0;z-index:2147483000;pointer-events:none;display:grid;place-items:center;text-align:center;background:var(--bg1,#161618);color:var(--text1,#eeeef0);animation:bs-loading-in 120ms cubic-bezier(.23,1,.32,1) both}#bs-video-loading svg{width:56px;height:56px;color:var(--bs-accent,#fb7299);animation:bs-loading-spin 700ms cubic-bezier(.77,0,.175,1) infinite}#bs-video-loading.leaving{animation:bs-loading-out 120ms cubic-bezier(.23,1,.32,1) forwards;pointer-events:none}@keyframes bs-loading-in{from{opacity:0}to{opacity:1}}@keyframes bs-loading-out{to{opacity:0}}@keyframes bs-loading-spin{to{transform:rotate(360deg)}}@media(prefers-reduced-motion:reduce){#bs-video-loading,#bs-video-loading svg{animation:none!important}#bs-video-loading.leaving{opacity:0}}
#bs-card-morph,#bs-video-loading.bs-morph{position:fixed;inset:var(--bs-header-height,58px) 0 0;z-index:2147483000;pointer-events:none;overflow:hidden;color:var(--text1,#eeeef0)}#bs-video-loading.bs-morph{display:block;background:transparent;animation:none}#bs-video-loading.bs-morph.leaving{animation:none!important}#bs-card-morph .bs-cm-bg,#bs-video-loading.bs-morph .bs-cm-bg{position:absolute;inset:0;background:var(--bg1,#161618)}#bs-card-morph .bs-cm-cover,#bs-video-loading.bs-morph .bs-cm-cover{position:absolute;display:block;object-fit:cover;object-position:center;background:#1a1a1e;box-shadow:0 18px 50px rgba(0,0,0,.35);will-change:left,top,width,height}#bs-card-morph .bs-cm-spin,#bs-video-loading.bs-morph .bs-cm-spin{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);display:flex;flex-direction:column;align-items:center;gap:8px;padding:16px 22px;border-radius:16px;background:rgba(12,12,14,.55);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);opacity:0;transition:opacity .22s ease;text-align:center}#bs-card-morph.bs-cm-ready .bs-cm-spin,#bs-video-loading.bs-morph.bs-cm-ready .bs-cm-spin{opacity:1}#bs-card-morph.bs-cm-done .bs-cm-spin,#bs-video-loading.bs-morph.bs-cm-done .bs-cm-spin{opacity:0}#bs-card-morph .bs-cm-spin svg,#bs-video-loading.bs-morph .bs-cm-spin svg{width:44px;height:44px;color:var(--bs-accent,#fb7299);animation:bs-loading-spin 700ms cubic-bezier(.77,0,.175,1) infinite}#bs-card-morph .bs-cm-spin p,#bs-video-loading.bs-morph .bs-cm-spin p{margin:0;font-size:13px;line-height:1.4;color:#f4f4f6}@media(prefers-reduced-motion:reduce){#bs-card-morph .bs-cm-spin svg,#bs-video-loading.bs-morph .bs-cm-spin svg{animation:none}}
:root{--bs-accent:#fb7299;--bs-progress:#fb7299;--bs-progress-height:4px;--bs-progress-radius:6px;--bs-feed-columns:4;--bs-header-height:58px;scroll-padding-top:70px}
html[data-bs-font=true] body,html[data-bs-font=true] button,html[data-bs-font=true] input,html[data-bs-font=true] textarea{font-family:BiliDouyin,"Microsoft YaHei UI",sans-serif!important}
html[data-bs-theme=dark]{color-scheme:dark;--brand_blue_thin:rgba(0,174,236,.18);--graph_bg_thin_rgb:41,41,46;--graph_bg_regular_rgb:48,48,54;--graph_bg_thin_float:#29292e;--graph_bg_regular_float:#303036;--Ga1:#36363b;--Ga1_s:#36363b;--graph_weak:#4a4a52;--bg1:#161618;--bg2:#202023;--bg3:#29292e;--bg1_rgb:22,22,24;--bg2_rgb:32,32,35;--bg3_rgb:41,41,46;--bg1_float_rgb:32,32,35;--bg2_float_rgb:41,41,46;--bg3_float_rgb:51,51,56;--text1_rgb:238,238,240;--text2_rgb:176,176,184;--line_regular_rgb:48,48,52;--bg1_float:#202023;--bg2_float:#29292e;--bg3_float:#333338;--graph_bg_thin:#202023;--graph_bg_regular:#29292e;--graph_bg_thick:#333338;--text1:#eeeef0;--text2:#b0b0b8;--text3:#8a8a94;--text4:#73737e;--line_light:#27272c;--line_regular:#303034;--line_bold:#45454c}
html[data-bs-theme=dark] body{background:#161618!important;color:#eeeef0}
/* 首页卡片只排版、绘制看得见的：拖窗口改大小时，屏幕外的上百张卡片不用跟着重新排版 */
html[data-bs-page=home] .bili-feed4-layout :is(.feed-card,.bili-video-card,.floor-single-card){content-visibility:auto;contain-intrinsic-size:auto 300px}
/* 首页预加载状态标记：封面右上角，转圈 = 还没缓存，绿色勾 = 已缓存 */
html[data-bs-page=home] .bili-video-card__image{position:relative}
.bs-pw-badge{position:absolute;top:8px;right:8px;z-index:5;width:22px;height:22px;border-radius:50%;display:grid;place-items:center;pointer-events:none;background:rgba(0,0,0,.45);backdrop-filter:blur(6px);box-shadow:0 2px 6px rgba(0,0,0,.25)}
.bs-pw-badge[data-state=idle]::after{content:"";width:8px;height:8px;border-radius:50%;border:2px solid rgba(255,255,255,.7)}
.bs-pw-badge[data-state=loading]::after{content:"";width:12px;height:12px;border-radius:50%;border:2px solid rgba(255,255,255,.35);border-top-color:#fff;animation:bs-pw-spin .8s linear infinite}
.bs-pw-badge[data-state=ready]{background:#22c55e}
@keyframes bs-pw-spin{to{transform:rotate(360deg)}}
@media(prefers-reduced-motion:reduce){.bs-pw-badge[data-state=loading]::after{animation:none}}
/* 跳过恰饭片段的提示：跟客户端的播放器工具一个样子，全屏时也在 */
.bs-sponsor-pill{position:absolute;right:16px;bottom:84px;z-index:120;display:flex;align-items:center;gap:10px;padding:7px 8px 7px 14px;border-radius:8px;background:rgba(22,22,24,.92);box-shadow:0 0 0 1px rgba(255,255,255,.08),0 8px 24px rgba(0,0,0,.35);color:#f5f5f7;font-size:13px;font-weight:600;line-height:1;animation:bs-sponsor-in .28s cubic-bezier(.23,1,.32,1);transition:opacity .3s,transform .3s}
.bs-sponsor-pill.out{opacity:0;transform:translateY(6px)}
.bs-sponsor-pill button{font:inherit;border:0;border-radius:5px;padding:6px 12px;background:var(--bs-accent,#fb7299);color:#fff;cursor:pointer}
.bs-sponsor-pill button:hover{filter:brightness(1.08)}
@keyframes bs-sponsor-in{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion:reduce){.bs-sponsor-pill{animation:none;transition:none}}
/* 横幅图出来之前先垫上次的同一张图，底色用深色，不再闪一块浅灰 */
.bili-header__banner{background:var(--bs-banner,none) center/cover no-repeat,#161618!important}
html[data-bs-theme=light] .bili-header__banner{background:var(--bs-banner,none) center/cover no-repeat,#e3e5e7!important}
/* 首页右下角的版本号：15% 不透明，不挡点击 */
html[data-bs-page=home]:not([data-bs-chrome-view])::after{content:'Bili-Space ' attr(data-bs-ver);position:fixed;right:14px;bottom:10px;z-index:2147483000;font-size:12px;font-weight:600;color:currentColor;opacity:.15;pointer-events:none;letter-spacing:.02em}
/* 首页顶部横幅关掉：整块去掉，不留空 */
html[data-bs-page=home][data-bs-home-banner=false] .bili-header__banner{display:none!important}
/* 首页卡片过滤 */
html[data-bs-page=home] [data-bs-stuck=true]{display:none!important}
html[data-bs-page=home] [data-bs-filtered]{display:none!important}
html[data-bs-page=home][data-bs-watched=true] [data-bs-seen=true]{position:relative}
html[data-bs-page=home][data-bs-watched=true] [data-bs-seen=true]::after{content:'看过';position:absolute;top:8px;left:8px;z-index:3;padding:2px 7px;border-radius:6px;background:rgba(0,0,0,.62);color:#fff;font-size:12px;line-height:18px;pointer-events:none}
html[data-bs-page=home][data-bs-watched=true] [data-bs-seen=true] .v-img img{opacity:.62}
html[data-bs-page=home][data-bs-wallpaper=true]:root{background:none!important}
html[data-bs-page=home][data-bs-wallpaper=true]::before{content:'';position:fixed;inset:0;z-index:-1;background:linear-gradient(rgba(var(--bg1_rgb,250,250,250),var(--bs-wallpaper-dim,.45)),rgba(var(--bg1_rgb,250,250,250),var(--bs-wallpaper-dim,.45))),var(--bs-wallpaper) center/cover no-repeat;pointer-events:none}
html[data-bs-page=home][data-bs-wallpaper=true] :is(body,#app,.bili-header__channel){background:transparent!important}
#bs-live-block{flex:none;margin-right:10px;padding:4px 10px;border:1px solid rgba(128,128,128,.35);border-radius:6px;background:transparent;color:inherit;font:inherit;font-size:12px;line-height:16px;white-space:nowrap;cursor:pointer}#bs-live-block:hover{border-color:#fb7299;color:#fb7299}#bs-live-block[hidden]{display:none}
html[data-bs-page=home][data-bs-hide-live=true] .bili-feed4-layout :is(.bili-live-card,.floor-single-card,.feed-card,.bili-feed-card,.bili-video-card):has(a[href*="live.bilibili.com"]){display:none!important}
html[data-bs-page=home][data-bs-hide-bangumi=true] .bili-feed4-layout :is(.floor-single-card,.feed-card,.bili-feed-card,.bili-video-card):has(a[href*="/bangumi/"]){display:none!important}
html[data-bs-page=home][data-bs-hide-course=true] .bili-feed4-layout :is(.floor-single-card,.feed-card,.bili-feed-card,.bili-video-card):has(a[href*="/cheese/"]){display:none!important}
html[data-bs-page=home][data-bs-hide-manga=true] .bili-feed4-layout :is(.floor-single-card,.feed-card,.bili-feed-card,.bili-video-card):has(a[href*="manga.bilibili.com"]){display:none!important}
/* 动态页底下有一层浅色插画背景（.bg），深色模式下不会跟着变，去掉 */
html[data-bs-theme=dark][data-bs-page=dynamic] :is(.bg,.bgc,.bili-dyn-home__bg,.bili-dyn-home--member>.bg){background:#161618!important;background-image:none!important}
html[data-bs-theme=dark][data-bs-page=dynamic]{--Lb0:rgba(0,174,236,.12);--Lb1:rgba(0,174,236,.2);--Ga2_u:#36363b}
html[data-bs-theme=dark] :is(.bili-album__preview__picture,.bili-dyn-publishing-attachment-preview-info__cover){background-color:#29292e!important}
html[data-bs-theme=dark] :is(.bili-dyn-forward-publishing__editor.disabled,.bili-dyn-forward-publishing__action.disabled .bili-dyn-forward-publishing__action__btn,.bili-dyn-publishing__action.toarticle:hover){background-color:#303036!important}
/* 只给最底层上深色，且排除顶栏视图：顶栏 html 透明时 body 底色会铺满整个画布，把动态页整个盖黑（0.1.83 回归）。给 #app 里的容器刷不透明底色会盖住动态内容（0.1.81 回归：深色模式动态页一片黑） */
html[data-bs-theme=dark][data-bs-page=dynamic]:not([data-bs-chrome-view]),html[data-bs-theme=dark][data-bs-page=dynamic]:not([data-bs-chrome-view]) body{background-color:#161618!important;background-image:none!important}
html[data-bs-theme=dark][data-bs-page=dynamic]{--graph_bg_regular:#202023;--graph_bg_thin:#1b1b1e;--graph_bg_thick:#29292e;--bg1_float:#202023}
/* 发布框的标题和正文输入框被刷成页面底色，在卡片里成了两条黑块：改成透明，跟发布框同色 */
html[data-bs-theme=dark][data-bs-page=dynamic] .bili-dyn-publishing :is(.bili-dyn-publishing__title__input,.bili-rich-textarea__inner){background:transparent!important}
/* 卡片网格：外层格子是方角浅底，会从圆角卡片四角露出来；外层去底色，卡片自己用比页面亮一点的底色 */
html[data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item{background:transparent!important}
html[data-bs-theme=dark][data-bs-page=dynamic][data-bs-dyn-cards=true] .bili-dyn-list__item>.bili-dyn-item{background:#202023!important}
/* 右侧「回顶部」侧栏：按钮没出现时外壳还留着一块灰长方形 */
html[data-bs-page=dynamic] .bili-dyn-sidebar{background:transparent!important;box-shadow:none!important}
html[data-bs-page=dynamic] .bili-dyn-sidebar__btn{border-radius:12px!important;overflow:hidden}
html[data-bs-theme=dark][data-bs-page=dynamic] .bili-dyn-sidebar__btn{background:#202023!important}
/* Space backgrounds deliberately use negative layers; isolate them above the document surface. */
html[data-bs-page=space] #app{isolation:isolate;background-color:transparent!important}html[data-bs-page=space] .space-header{isolation:isolate;background-color:transparent!important}html[data-bs-page=space] .space-theme-bg{pointer-events:none}html[data-bs-page=space] .header-toutu{display:block!important}
html[data-bs-theme=light]{color-scheme:light;--bg1:#fafafa;--bg2:#f1f1f3;--text1:#202024;--text2:#67676e}
html,body{min-width:0!important;max-width:100%;overflow-x:clip}
html,body,body *{scrollbar-width:none!important}html::-webkit-scrollbar,body::-webkit-scrollbar,body *::-webkit-scrollbar{width:0!important;height:0!important;display:none!important}
body{padding-top:var(--bs-header-height)!important;margin:0!important}
#app,#i_cecream,.bili-layout,.bili-feed4-layout,.search-layout{min-width:0!important;max-width:100%!important}
.bili-header__bar,.mini-header,.international-header{display:none!important}
html:not([data-bs-page=home]) :is(.bili-header__banner,.bili-banner){display:none!important}
#biliMainHeader,#bili-header-container,#internationalHeader{display:none!important}
.bili-header{height:auto!important;min-height:0!important;background:none!important}
html[data-bs-page=home] [data-bs-banner-host=true]{display:block!important;position:static!important;height:auto!important;min-height:0!important;margin-top:0!important;padding-top:0!important;background:none!important}
html[data-bs-page=home] :is(#biliMainHeader,#bili-header-container,#internationalHeader)[data-bs-banner-host=true]{display:block!important}
html[data-bs-page=home] [data-bs-banner=true]{display:block!important;position:relative!important;inset:auto!important;height:clamp(100px,8vw,142px)!important;min-height:0!important;min-width:0!important;width:100%!important;overflow:hidden!important;margin:0!important;isolation:isolate}
html[data-bs-page=home] [data-bs-banner=true] :is(.banner-img,#bili-header-banner-img){position:absolute!important;inset:0!important;width:100%!important;height:100%!important}
html[data-bs-page=home] [data-bs-banner=true] :is(.banner-img,#bili-header-banner-img) img{width:100%!important;height:100%!important;object-fit:cover!important}
html[data-bs-page=home][data-bs-banner-underlap=true] body{padding-top:0!important}
html[data-bs-page=home][data-bs-banner-underlap=true] [data-bs-banner=true]{height:calc(clamp(100px,8vw,142px) + var(--bs-header-height,58px))!important}
html[data-bs-page=home][data-bs-banner-underlap=true] [data-bs-banner=true] .inner-logo{position:relative!important;top:var(--bs-header-height,58px)!important}
html[data-bs-page=home][data-bs-banner-underlap=true] .bs-banner-brand{top:calc(50% + var(--bs-header-height,58px)/2)!important}
[data-bs-motion=static] .banner-img{transform:translateX(var(--bs-banner-x,0px)) scale(1.025);transition:transform 160ms ease-out;will-change:transform}
.bs-banner-brand{position:absolute!important;left:50%!important;top:50%!important;transform:translate(-50%,-50%)!important;z-index:5;font:clamp(26px,2.5vw,38px)/1.2 BiliDouyin,sans-serif!important;letter-spacing:-1px;color:#fff!important;text-shadow:0 2px 12px #082c22,0 1px 3px #0009;text-decoration:none!important;white-space:nowrap;pointer-events:none!important}
.bs-banner-brand b{color:var(--bs-accent)!important;font-weight:400}
html[data-bs-ads=true] [data-bs-ad=true]{display:none!important}
/* 首页的格子有时是两层壳（.feed-card 里套 .bili-feed-card）：里层被当广告藏了，外层要一起藏，不然网格里空一格 */
html[data-bs-ads=true] .feed-card:has(>[data-bs-ad=true]){display:none!important}
html[data-bs-channels=false] :is(.bili-header__channel,.header-channel,.channel-container,.channel-floor,.channel-fixed,.channel-fixed-container,.channel-header){display:none!important}
html[data-bs-page=home] .header-channel{top:var(--bs-header-height,58px)!important}
html[data-bs-page=home] .header-channel .header-channel-fixed{transition:none!important}
html[data-bs-page=home] .header-channel .header-channel-fixed:not([data-bs-expanded=true]){--wrap-max-height:calc(var(--item-height) + var(--vertical-wrap-padding) * 2)!important}
html[data-bs-page=home] .header-channel .header-channel-fixed[data-bs-expanded=true]{--wrap-max-height:400px!important}
html[data-bs-page=home] .header-channel .header-channel-fixed-arrow-icon{transform:none!important}
html[data-bs-page=home] .header-channel .header-channel-fixed[data-bs-expanded=true] .header-channel-fixed-arrow-icon{transform:rotate(180deg)!important}
html[data-bs-page=home] .header-channel .header-channel-fixed[data-bs-expanded=true] .header-channel-fixed-list-center::after{max-height:var(--wrap-max-height)}
html[data-bs-page=home] .bili-feed4-layout{width:auto!important;margin-left:clamp(20px,3vw,48px)!important;margin-right:clamp(20px,3vw,48px)!important}
html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=grid]{display:grid!important;position:relative!important;grid-template-columns:repeat(var(--bs-feed-columns),minmax(0,1fr))!important;grid-template-rows:none!important;grid-template-areas:none!important;grid-auto-flow:row dense!important;grid-auto-rows:auto!important;gap:28px 20px!important;align-items:start!important;align-content:start!important;width:100%!important;min-width:0!important;max-width:100%!important;margin:0!important;padding:20px 0 0!important}
html[data-bs-page=home][data-bs-ads=true] [data-bs-feed=card][data-bs-empty=true]{display:none!important}
html[data-bs-page=home][data-bs-ads=true] .fixed-channel-shim{position:absolute!important;left:0!important;top:0!important;width:100%!important;height:0!important;min-height:0!important;margin:0!important;padding:0!important;pointer-events:none!important}
html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=wrapper]{display:contents!important}
html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=wrapper]::before,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=wrapper]::after{content:none!important}
/* Text follows the card's width: with more cards per row the covers shrink, and titles at a fixed 15px would crowd them. Full size from about 240px wide cards, smaller below, never under a readable floor. */html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card]{container-type:inline-size}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--tit,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--tit a{font-size:clamp(11px,6.25cqi,15px)!important;line-height:1.45!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--tit{min-height:0!important;height:auto!important;max-height:2.9em!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--bottom,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--bottom *{font-size:clamp(10px,5.4cqi,13px)!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__stats,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__stats *{font-size:clamp(10px,5.4cqi,13px)!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .title,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .title a,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .title span{font-size:clamp(11px,6.25cqi,15px)!important;line-height:1.45!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .title{display:-webkit-box!important;-webkit-box-orient:vertical!important;-webkit-line-clamp:2!important;overflow:hidden!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .sub-title,html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .info-container .sub-title span{font-size:clamp(10px,5.4cqi,13px)!important}html[data-bs-page=home][data-bs-ads=true] [data-bs-feed=card] .badge .floor-title{font-size:clamp(11px,6.25cqi,15px)!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--date{white-space:nowrap!important}@container (max-width:170px){html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__info--icon-text{display:none!important}html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card] .bili-video-card__stats--left .bili-video-card__stats--item:nth-child(2){display:none!important}}
html[data-bs-page=home]:is([data-bs-ads=true],[data-bs-fixed-feed=true]) [data-bs-feed=card]{position:relative!important;inset:auto!important;grid-area:auto!important;order:0!important;width:auto!important;min-width:0!important;max-width:100%!important;height:auto!important;min-height:0!important;margin:0!important;align-self:start!important}
html[data-bs-page=home][data-bs-ads=true] [data-bs-feed=grid] .load-more-anchor{opacity:0!important;pointer-events:none!important;display:block!important;position:absolute!important;bottom:0!important;left:0!important;width:100%!important;height:1px!important;overflow:hidden!important;margin:0!important}
html[data-bs-page=home][data-bs-ads=true] [data-bs-feed=grid][data-bs-prefetch=true] .load-more-anchor{bottom:min(140vh,80%)!important}
html[data-bs-page=home][data-bs-ads=true] [data-bs-ad=true]{display:none!important}
html[data-bs-page=home] :is(.bili-feed4-layout .container,.bili-feed4-layout .feed2){min-width:0!important}
html[data-bs-channels=false] :is(.bili-header__channel,.channel-container,.channel-floor){height:0!important;min-height:0!important;margin:0!important;padding:0!important}
html[data-bs-page=history] :is(.history-record,.history-container,.history-page,.history-wrap){margin-top:0!important;padding-top:20px!important}
html[data-bs-page=dynamic] :is(.bili-dyn-home--member,.bili-dyn-home--unlogin,.bili-dyn-home,.bili-dyn-home__center){margin-top:0!important;padding-top:16px!important}
html[data-bs-page=search] :is(.search-input,.search-wrap .search-block,.search-header .search-form){display:none!important}
html[data-bs-page=search] :is(.search-header,.search-layout,.search-page){padding-top:0!important;margin-top:0!important;min-width:0!important}
html[data-bs-page=search] .search-header{height:auto!important}
html[data-bs-page=search] .search-all-list{padding-top:18px!important}
html[data-bs-page=video] :is(.video-container-v1,.video-container,.video-container-v2,#viewbox_report){margin-top:0!important;padding-top:16px!important}

/* Video layout must shrink before document overflow is clipped. */
html[data-bs-page=video] :is(.video-container-v1,.video-container-v2)>.left-container{grid-column:1!important;grid-row:1!important}
html[data-bs-page=video] :is(.video-container-v1,.video-container-v2)>.right-container{grid-column:2!important;grid-row:1!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) .bpx-player-video-wrap{max-width:100%!important;min-width:0!important;width:100%!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) .bpx-player-video-wrap video{max-width:100%!important;object-fit:contain!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(#app,.video-detail){min-width:0!important;max-width:100%!important;width:100%!important;box-sizing:border-box!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(.video-container-v1,.video-container-v2){display:grid!important;grid-template-columns:minmax(0,1fr) minmax(240px,320px)!important;gap:24px!important;width:100%!important;max-width:1800px!important;min-width:0!important;box-sizing:border-box!important;padding-inline:clamp(12px,2vw,32px)!important;margin-inline:auto!important;left:auto!important;right:auto!important;transform:none!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(.left-container,.right-container){width:100%!important;max-width:100%!important;min-width:0!important;margin-inline:0!important;box-sizing:border-box!important}
html[data-bs-page=video] :is(.video-info-container,.video-title,.up-info-container,.video-desc-container,.video-toolbar-container,.video-toolbar-left,.video-toolbar-right){min-width:0!important;max-width:100%!important;box-sizing:border-box!important;overflow-wrap:anywhere}
html[data-bs-page=video] .video-title{white-space:normal!important;height:auto!important}
/* 标题换行以后变高，B 站给外层定死的高度装不下，播放量和发布时间那一行会被下面的播放器盖住（长标题、「播放全部」列表页） */
html[data-bs-page=video] :is(.video-info-container,.video-info-title,.video-info-title-inner){height:auto!important;min-height:0!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(#bilibili-player,#bilibili-player-wrap,#playerWrap,.bpx-player-container:not([data-screen=mini]):not(.bpx-state-mini):not(.bpx-state-miniscreen),.bpx-player-sending-bar){width:100%!important;max-width:100%!important;min-width:0!important;box-sizing:border-box!important}
/* Bilibili fixes the player wrapper's height for its own column width; once the client widens the column (a maximized
   window), the 16:9 player with its danmaku bar outgrows that height and the bar slides over the like/coin row. The
   wrappers take their height from their width instead and still grow to fit. They keep that height while the player
   floats (mini, web fullscreen) so the page does not jump; only the wide mode keeps Bilibili's own size. */
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(#playerWrap,#bilibili-player,.bpx-docker:not(.bpx-docker-minor)):not(:has(.bpx-player-container:is([data-screen=wide],[data-screen=web]))){height:auto!important;aspect-ratio:16/9}
/* Toy 作品页按整窗高度排版，减去顶栏的高度，底下才不会多滚出一截 */
html[data-bs-page=toy] :is(.toy-shell-stage,.toy-shell-stage>iframe,.toy-shell-sidebar){max-height:calc(100vh - var(--bs-header-height,68px))!important}
html[data-bs-page=toy] .toy-shell-stage{height:calc(100vh - var(--bs-header-height,68px))!important}
html[data-bs-page=toy] body:has(>.toy-shell-stage){height:100vh!important;min-height:0!important;box-sizing:border-box!important;overflow:hidden!important}
html[data-bs-page=toy] .toy-shell-sidebar{top:var(--bs-header-height,68px)!important}
/* 网页全屏：只留顶栏和视频。视频从顶栏下沿铺到窗口底，不压在顶栏下面，控制栏也不会掉到窗口外。 */
html[data-bs-page=video][data-bs-webfull=true]:not([data-bs-pip=true]):not([data-bs-full=true]){overflow:hidden!important}
html[data-bs-page=video][data-bs-webfull=true]:not([data-bs-pip=true]):not([data-bs-full=true]) .bpx-player-container:is([data-screen=web],[data-screen=webscreen]){position:fixed!important;inset:var(--bs-header-height,68px) 0 0 0!important;width:100%!important;max-width:none!important;height:calc(100vh - var(--bs-header-height,68px))!important;max-height:none!important;margin:0!important;transform:none!important;z-index:2147483000!important;background:#000}
html[data-bs-page=video][data-bs-webfull=true]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(#bili-space-video-bar,.fixed-sidenav-storage,.float-nav-exp,.palette-button-wrap,.bili-header){visibility:hidden!important}
/* 直播间网页全屏：页面把播放器（#fullscreen-container）和聊天栏钉在窗口最上面，顶栏会盖住播放器顶部和聊天栏的榜单；和视频页一样，让它们从顶栏下沿铺到窗口底。顶栏被收起（沉浸）时页面不用让。 */
html[data-bs-webfull=true]:not([data-bs-full=true]):not([data-bs-immersive=true]) body.player-full-win :is(#fullscreen-container,#aside-area-vm){top:var(--bs-header-height,68px)!important;height:calc(100vh - var(--bs-header-height,68px))!important}
/* 宽屏：标题一行在上，视频横跨两栏、整体居中，底边贴着窗口底；右栏的列表让到播放器下面（尺寸由 syncWideLayout 量出来）。 */
html[data-bs-page=video][data-bs-wide=true]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(.video-container-v1,.video-container-v2){max-width:var(--bs-wide-row)!important}
html[data-bs-page=video][data-bs-wide=true]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(#playerWrap,#bilibili-player,.bpx-docker:not(.bpx-docker-minor),.bpx-player-container[data-screen=wide]){height:var(--bs-wide-h)!important;min-height:0!important;max-height:none!important;aspect-ratio:auto!important}
html[data-bs-page=video][data-bs-wide=true]:not([data-bs-pip=true]):not([data-bs-full=true]) #playerWrap{width:var(--bs-wide-w)!important;max-width:none!important;position:relative;z-index:3}
html[data-bs-page=video][data-bs-wide=true]:not([data-bs-pip=true]):not([data-bs-full=true]) .right-container [data-bs-wide-after]{margin-top:var(--bs-wide-push)!important}
/* B 站自己也会给弹幕列表加一整个播放器高的上边距，两份叠起来右栏就空了一大截 */
html[data-bs-page=video][data-bs-wide=true]:not([data-bs-pip=true]):not([data-bs-full=true]) .right-container #danmukuBox{margin-top:0!important}
html[data-bs-page=video] .video-toolbar-container{flex-wrap:wrap!important;gap:12px!important}
/* Video comments tabs sit above the existing right column. Keep its layout and components in place. */
/* B 站的右栏整体 pointer-events:none，只有它自己的内层能点；我们放进去的标签和评论得自己开 */
#bili-space-comment-tabs,#bs-video-comments-panel{pointer-events:auto}
#bili-space-comment-tabs{display:flex;gap:16px;margin:0 0 12px;border-bottom:1px solid var(--line_regular,#bbb);color:var(--text1,inherit)}
#bili-space-comment-tabs>button{background:none;border:0;border-bottom:2px solid transparent;border-radius:0;color:inherit;cursor:pointer;padding:8px 12px;font:inherit}
#bili-space-comment-tabs>button[aria-selected=true]{border-bottom-color:var(--bs-accent);font-weight:600}
#bs-video-comments-panel[hidden],#bili-space-comment-tabs[data-tab=comments]~:not(#bs-video-comments-panel){display:none!important}
#bs-video-comments-panel{min-width:0;overflow-wrap:anywhere}
#bs-video-comments-panel #commentapp{box-sizing:border-box;width:100%;min-width:0;margin:0}
/* Keep each recommendation metric intact; wrap whole metrics, never the unit suffix. */
html[data-bs-page=video] .video-page-card-small .playinfo{display:flex!important;flex-wrap:wrap!important;justify-content:flex-start!important;column-gap:8px!important;row-gap:4px!important;height:auto!important;min-width:0!important;line-height:18px!important}
html[data-bs-page=video] .video-page-card-small .playinfo-item{display:inline-flex!important;align-items:center!important;justify-content:flex-start!important;gap:4px!important;padding:0!important;flex:0 0 auto!important;width:auto!important;min-width:max-content!important;max-width:none!important;height:auto!important;margin:0!important;white-space:nowrap!important;word-break:normal!important;overflow-wrap:normal!important}
html[data-bs-page=video] .video-page-card-small .playinfo-item span{margin:0!important;padding:0!important;width:auto!important;white-space:nowrap!important;word-break:normal!important;overflow-wrap:normal!important;flex-shrink:0!important}
html[data-bs-page=video] .video-page-card-small .playinfo-item :is(svg,i){margin:0!important;padding:0!important;flex-shrink:0!important}
/* Live cards use svg + anonymous text nodes, not playinfo-item wrappers. */
html[data-bs-page=video] .video-page-card-small .info:has(>.playinfo>svg.play){container:bs-rec-info / inline-size}
html[data-bs-page=video] .video-page-card-small .playinfo:has(>svg.play){display:grid!important;grid-template-columns:18px max-content 22px max-content!important;column-gap:4px!important;row-gap:4px!important;justify-content:start!important;align-items:center!important;white-space:nowrap!important;word-break:normal!important;overflow-wrap:normal!important}
html[data-bs-page=video] .video-page-card-small .playinfo>svg{margin:0!important;padding:0!important;align-self:center}
html[data-bs-page=video] .video-page-card-small .playinfo>svg.dm{margin-left:4px!important}
@container bs-rec-info (max-width:155px){html[data-bs-page=video] .video-page-card-small .playinfo:has(>svg.play){grid-template-columns:18px max-content!important}html[data-bs-page=video] .video-page-card-small .playinfo>svg.dm{margin-left:0!important}}
/* Opaque theme surface prevents the player's black canvas showing through this toolbar. */
html[data-bs-page=video] .video-toolbar-container{position:relative!important;isolation:isolate;z-index:2;background:var(--bg1,#fafafa)!important;box-shadow:none!important}
html[data-bs-page=video][data-bs-theme=light] :is(.video-toolbar-container,.video-toolbar-left,.video-toolbar-right){background:#fafafa!important;box-shadow:none!important}
html[data-bs-page=video][data-bs-theme=dark] .video-toolbar-container{background:#161618!important;box-shadow:none!important}
html[data-bs-page=video] .video-toolbar-container::before,html[data-bs-page=video] .video-toolbar-container::after{background:none!important;box-shadow:none!important}
html[data-bs-page=video] :is(#bilibili-player,#bilibili-player-wrap,#playerWrap,.bpx-player-container,.bpx-player-sending-bar,.bpx-player-sending-area){box-shadow:none!important;outline:none!important}
html[data-bs-page=video] :is(.video-toolbar-left,.video-toolbar-right){background-color:transparent!important}
html[data-bs-page=video] .bpx-player-dm-input{min-width:0!important;flex:1!important}
@media(max-width:1060px){
html[data-bs-page=video] :is(.video-container-v1,.video-container-v2)>.right-container{grid-column:1!important;grid-row:2!important}
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(.video-container-v1,.video-container-v2){grid-template-columns:minmax(0,1fr)!important;gap:20px!important}
html[data-bs-page=video] .right-container{position:static!important;inset:auto!important}
}


/* The website's scroll mini-player is not the full-width main player. */
html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) :is(.bpx-player-container[data-screen=mini],.bpx-player-container.bpx-state-mini,.bpx-player-container.bpx-state-miniscreen,.bilibili-player.mode-miniscreen){position:fixed!important;width:min(360px,calc(100vw - 32px))!important;max-width:calc(100vw - 32px)!important;min-width:0!important;height:auto!important;aspect-ratio:16/9!important;max-height:calc(100vh - 100px)!important;left:auto!important;right:20px!important;top:auto!important;bottom:24px!important;transform:none!important}
html[data-bs-page=video] :is([data-screen=mini],.bpx-state-mini,.bpx-state-miniscreen) .bpx-player-video-area{width:100%!important;height:100%!important;aspect-ratio:16/9}

html[data-bs-theme=dark] :is(.search-content,.search-layout,.search-header,.search-page,.history-record,.history-page,.bili-footer-overseas){background:#161618!important;color:var(--text1)!important}
html[data-bs-theme=dark] :is(.channel-link,.channel-link__right,.channel-items__left>a,.channel-items__right>a,.vui_button,.vui_button--default,.history-filter,.history-filter-bar,.filter-item,.filter-select,.vui_popover__content,.vui_select__dropdown,.vui_dropdown__menu,.bili-dyn-list__item,.bili-dyn-publishing,.bili-dyn-my-info,.bili-dyn-up-list,.bili-dyn-topic-box){background:#26262b!important;color:#d4d4dc!important;border-color:#38383f!important}
html[data-bs-theme=dark] :is(.vui_button--blue,.vui_button--primary,.vui_button--active,.filter-item.active){background:#35303a!important;color:#ff9fbb!important}
html[data-bs-theme=dark] :is(#bilibili-player,#bilibili-player-wrap,#playerWrap,.player-wrap,.player-container,.video-container-v1,.video-container-v2,.bpx-player-container,.bpx-player-video-wrap){box-shadow:none!important;outline:none!important;border-color:#303034!important}
html[data-bs-theme=dark] :is(#bilibili-player,.bpx-player-container,.bpx-player-video-wrap){background:#000!important}
html[data-bs-theme=dark] :is(.bpx-player-sending-bar,.bilibili-player-video-sendbar):not([data-screen=full] *):not([data-screen=web] *):not(html[data-bs-full=true] *){background:#202023!important;border-color:#303034!important;box-shadow:none!important}
html[data-bs-theme=dark] :is(.bpx-player-dm-wrap,.bpx-player-dm-input,.bilibili-player-video-danmaku-input,.bpx-player-sending-area):not([data-screen=full] *):not([data-screen=web] *):not(html[data-bs-full=true] *){background:#2c2c32!important;color:#eeeef0!important;border-color:#3b3b42!important}html.bs-tour-blur body{filter:blur(26px) saturate(1.15) brightness(.78);transition:filter .45s cubic-bezier(.32,.72,0,1);pointer-events:none}@media (prefers-reduced-motion:reduce){html.bs-tour-blur body{transition:none}}/* The viewer/danmaku count never spills over the danmaku switch, whatever width the player last measured. */.bpx-player-sending-bar .bpx-player-video-info{flex:0 1 auto!important;min-width:0!important;overflow:hidden!important;white-space:nowrap!important}.bpx-player-sending-bar :is(.bpx-player-dm-switch,.bpx-player-dm-setting){flex-shrink:0!important}
html[data-bs-theme=dark] :is(.bpx-player-dm-input input,.bpx-player-dm-input textarea){background:transparent!important;color:#eeeef0!important}
html[data-bs-theme=dark] :is(.roll-btn,.feed-roll-btn,.floor-single-card,.bili-live-card,.living-card,.vui_pagenation--btn,.vui_pagination--btn){background:#26262b!important;color:#d4d4dc!important;border-color:#38383f!important}
/* Original refresh panels retain their size; elevation replaces the outline. */
html[data-bs-theme] :is(.roll-btn,.feed-roll-btn),html[data-bs-theme][data-bs-page] .feed-roll-btn :is(button,.primary-btn,.roll-btn){border-radius:12px!important}html[data-bs-page=home] .feed-roll-btn{margin-top:44px!important}html[data-bs-hosted=true][data-bs-page=home] :is(.feed-roll-btn,.palette-button-wrap){visibility:hidden!important;pointer-events:none!important}.palette-button-wrap .watchlater-pip-button{display:none!important}.bpx-player-top-issue,.bpx-player-top-feedback,.bpx-player-ctrl-feedback,[class*=bpx-player-top-issue]{display:none!important}.bpx-player-top-logo,.bpx-player-video-logo,.bpx-player-top-left-logo{opacity:.35!important}html[data-bs-theme] :is(.roll-btn,.feed-roll-btn){border-color:transparent!important;outline:0!important;box-shadow:0 4px 14px rgba(0,0,0,.12),0 1px 3px rgba(0,0,0,.06)!important}
html[data-bs-theme][data-bs-page] .feed-roll-btn :is(button,.primary-btn,.roll-btn){border-color:transparent!important;outline:0!important;box-shadow:none!important}
html[data-bs-theme=dark] :is(.roll-btn,.feed-roll-btn){box-shadow:0 5px 18px rgba(0,0,0,.3),0 1px 4px rgba(0,0,0,.16)!important}
html[data-bs-page=home] :is(.feedback-btn,.customer-service-btn){display:none!important}

html[data-bs-page=messages] #message-pc-header{display:none!important;height:0!important;min-height:0!important}
html[data-bs-page=messages] .message-layout{width:calc(100% - 48px)!important;max-width:1440px!important;margin:16px auto!important;height:calc(100vh - var(--bs-header-height) - 32px)!important;min-height:0!important;border-radius:12px;overflow:hidden}
html[data-bs-page=messages][data-bs-theme=dark] :is(.message-bg,.message-bgc,#skeleton-bg){background:#161618!important;background-image:none!important}
html[data-bs-page=messages][data-bs-theme=dark] :is(#app,#message-pc-app,.message-main){background:#161618!important;color:var(--text1)!important}
html[data-bs-page=messages][data-bs-theme=dark] .message-aside{background:#202023!important;color:var(--text1)!important}
html[data-bs-page=messages][data-bs-theme=dark] :is(.message-header,.message-box-shadow){background:var(--bg2)!important;color:var(--text1)!important;box-shadow:none!important;border-color:var(--line_regular)!important}
html[data-bs-video-bar-wait=true] .left-container::before{content:'';display:block;flex:none;height:30px;margin:0 0 2px}html[data-bs-video-bar-wait=true] .left-container>:first-child{margin-top:0!important;padding-top:0!important}
.bs-video-bar{max-width:100%;flex-wrap:wrap;display:flex!important;align-items:center;gap:8px;width:fit-content;margin:0 0 10px;align-self:flex-start}.bs-video-bar{margin:0 0 2px!important}.bs-video-bar+*{margin-top:0!important;padding-top:0!important}/* Edges come from a soft shadow, not an outline. */.bs-video-home,.bs-video-download{border-color:transparent!important;background:var(--bg1,#fff)!important;box-shadow:0 1px 2px rgba(0,0,0,.06),0 3px 10px rgba(0,0,0,.08);transition:color 160ms cubic-bezier(.2,.8,.2,1),box-shadow 160ms cubic-bezier(.2,.8,.2,1),transform 160ms cubic-bezier(.32,.72,0,1)}html[data-bs-theme=dark] :is(.bs-video-home,.bs-video-download){background:#25252a!important;box-shadow:0 1px 2px rgba(0,0,0,.3),0 4px 14px rgba(0,0,0,.32)}.bs-video-home:hover,.bs-video-download:hover{border-color:transparent!important;box-shadow:0 2px 4px rgba(0,0,0,.1),0 6px 18px rgba(0,0,0,.14)}.bs-video-home:active{transform:scale(.97)}.bs-video-download:is([data-state=blocked],[data-state=busy],[data-state=done]){border-color:transparent!important}
.bs-download-progress{font-size:12px;line-height:20px;color:var(--text2,#67676e);font-variant-numeric:tabular-nums;overflow-wrap:anywhere;min-width:0}.bs-download-progress[hidden]{display:none!important}
.bs-video-home,.bs-video-download{display:inline-flex!important;align-items:center;gap:6px;width:fit-content;padding:4px 9px;border:1px solid var(--line_regular,#dedee3);border-radius:7px;color:var(--text2,#67676e)!important;font-size:12px;line-height:20px;text-decoration:none!important;background:var(--bg2,#f1f1f3);font-family:inherit;cursor:pointer;appearance:none;transition:color 160ms cubic-bezier(.2,.8,.2,1),border-color 160ms cubic-bezier(.2,.8,.2,1),opacity 160ms cubic-bezier(.2,.8,.2,1)}
.bs-video-home svg,.bs-video-download svg{width:15px;height:15px;flex-shrink:0}
.bs-video-home:hover,.bs-video-download:hover{color:var(--bs-accent,#fb7299)!important;border-color:var(--bs-accent,#fb7299)}
.bs-video-download:active{transform:scale(.98)}
.bs-video-download[data-state=busy]{color:var(--bs-accent,#fb7299)!important;border-color:var(--bs-accent,#fb7299);opacity:.7;cursor:progress}
.bs-video-download[data-state=done]{color:#2f9e63!important;border-color:#2f9e63}
.bs-video-download[data-state=blocked]{color:#c9812f!important;border-color:#c9812f}
.bs-video-bar[hidden],.bs-video-home[hidden],.bs-video-download[hidden]{display:none!important}
@media(min-width:1600px){:root{--bs-feed-columns:5}}
@media(max-width:1100px){:root{--bs-feed-columns:3}}
@media(max-width:800px){:root{--bs-feed-columns:2}}
@media(max-width:800px){:root{--bs-header-height:102px}}
.bpx-player-progress-schedule-current,.bpx-player-progress-schedule-current:before,.bilibili-player-video-progress-slider .bui-bar{background:var(--bs-progress)!important}
.bpx-player-progress-schedule,.bpx-player-progress-schedule-wrap{height:var(--bs-progress-height)!important;border-radius:var(--bs-progress-radius)!important}
.bpx-player-progress-schedule-current,.bpx-player-progress-schedule-buffer,.bpx-player-progress-schedule-total{border-radius:var(--bs-progress-radius)!important}
html[data-bs-thumb=false] .bpx-player-progress-schedule-current:before{display:none!important}
html[data-bs-always=true] .bpx-player-control-bottom{opacity:1!important;visibility:visible!important;transform:none!important}
html[data-bs-page=video] .bpx-player-ctrl-volume-box{height:160px!important;padding-block:10px!important}html[data-bs-page=video] .bpx-player-ctrl-volume-progress,html[data-bs-page=video] .bpx-player-ctrl-volume-progress .bui-area,html[data-bs-page=video] .bpx-player-ctrl-volume-progress .bui-track{height:110px!important;min-height:110px!important}html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) .bpx-player-container[data-screen=normal]{aspect-ratio:16/9!important;height:auto!important}html[data-bs-page=video]:not([data-bs-pip=true]):not([data-bs-full=true]) .bpx-player-container[data-screen=normal] .bpx-player-video-wrap{height:100%!important}
/* 首页两边留白：B 站自己是外边距加 60px 内边距，大窗口里两边各空出一百多像素 */
html[data-bs-page=home]:not([data-bs-feed-margin=auto]):not([data-bs-mobile=true]) .bili-feed4-layout{margin-left:0!important;margin-right:0!important;padding-left:var(--bs-feed-margin)!important;padding-right:var(--bs-feed-margin)!important;max-width:none!important;width:auto!important}
html[data-bs-blacklist=false] :is(.home-card-blacklist-overlay,.video-card-blacklist-overlay,.video-upinfo-blacklist-overlay,.bilibili-blacklist-btn){display:none!important}
html[data-bs-pip=true] body{padding:0!important;overflow:hidden!important;background:#000!important}
html[data-bs-pip=true] body *{visibility:hidden!important}
html[data-bs-pip=true] #__bilibili_thread_ripper_launcher__,html[data-bs-pip=true] #__bilibili_thread_ripper_error_notice__,html[data-bs-pip=true] #__bilibili_thread_ripper_settings_dialog__{display:none!important}
html[data-bs-pip=true] #bilibili-player,html[data-bs-pip=true] .bpx-player-container{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;z-index:2147483000!important;margin:0!important}
html[data-bs-pip=true] video,html[data-bs-pip=true] .bs-gpu-canvas,html[data-bs-pip=true] .bs-pip-controls,html[data-bs-pip=true] .bs-pip-controls *{visibility:visible!important}
html[data-bs-pip=true] .bpx-player-video-wrap{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important}
html[data-bs-pip=true] video{position:fixed!important;inset:0!important;object-fit:contain!important;width:100vw!important;height:100vh!important}
html[data-bs-pip=true] .bs-gpu-canvas{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important}
html[data-bs-full=true] body{padding-top:0!important}
.bs-gpu-canvas{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;pointer-events:none;z-index:2;background:#000}
.bs-player-tool{position:relative;display:inline-flex;align-items:center;align-self:center;height:var(--bs-player-height,32px);vertical-align:top;margin:0;top:var(--bs-player-offset,0px);flex:0 0 auto;color:var(--bs-player-color,#fff);font:inherit;opacity:var(--bs-player-opacity,1)}
.bs-player-tool button{font:inherit;color:inherit;background:none;border:0;cursor:pointer;display:inline-flex;align-items:center;justify-content:center;gap:3px;padding:0 5px;line-height:1;font-size:var(--bs-player-font,12px);height:100%;box-sizing:border-box;transform:none;vertical-align:middle;white-space:nowrap;opacity:1;transition:opacity 150ms}.bs-player-tool button:hover,.bs-player-tool button:focus-visible{opacity:1}.bs-player-tool button[aria-expanded=true]{opacity:1}
.bs-player-tool svg{width:16px;height:16px;display:block;flex-shrink:0}.bs-fi-canvas{z-index:3}
@media(max-width:620px){.bs-player-tool>button span{display:none}.bs-player-tool>button{padding:0 4px}}
.bs-sr-menu{position:absolute;bottom:calc(100% + 12px);right:0;width:248px;max-width:calc(100vw - 24px);max-height:min(380px,60vh);overflow:auto;background:var(--bs-player-menu-bg,rgba(21,21,21,.9));color:var(--bs-player-menu-color,#fff);padding:14px 16px;border:0;border-radius:var(--bs-player-menu-radius,4px);box-shadow:none;font-family:inherit;font-size:var(--bs-player-menu-font,12px);font-weight:400;line-height:1.6;z-index:50}
.bs-sr-menu[hidden]{display:none}
.bs-sr-menu label{display:flex;justify-content:space-between;align-items:center;gap:12px;margin:12px 0}
.bs-sr-menu select{background:#ffffff12;border:1px solid #ffffff26;border-radius:4px;padding:4px;color:inherit;color-scheme:dark;font:inherit}
.bs-sr-menu p{font-size:11px;color:#bdbdc8;margin:10px 0 0}
.bs-sr-menu output{display:block;color:inherit;opacity:.7;font-size:11px;margin-top:10px;overflow-wrap:anywhere}
.bs-pip-controls{position:fixed;bottom:12px;right:12px;z-index:2147483646;display:none;gap:6px;opacity:0;transition:opacity 150ms}
html[data-bs-pip=true] .bs-pip-controls{display:flex}
html[data-bs-pip=true] body:hover .bs-pip-controls,html[data-bs-pip=true] .bs-pip-controls:focus-within{opacity:1}
.bs-pip-controls button{background:#16161bd9;border:1px solid #ffffff40;color:#fff;border-radius:8px;padding:8px 12px;cursor:pointer}
button:focus-visible,a:focus-visible,select:focus-visible{outline:2px solid var(--bs-accent);outline-offset:3px}
@media(prefers-reduced-motion:reduce){.bs-pip-controls,html[data-bs-page=home][data-bs-banner-underlap=true] body{padding-top:0!important}
html[data-bs-page=home][data-bs-banner-underlap=true] [data-bs-banner=true]{height:calc(clamp(100px,8vw,142px) + var(--bs-header-height,58px))!important}
html[data-bs-page=home][data-bs-banner-underlap=true] [data-bs-banner=true] .inner-logo{position:relative!important;top:var(--bs-header-height,58px)!important}
html[data-bs-page=home][data-bs-banner-underlap=true] .bs-banner-brand{top:calc(50% + var(--bs-header-height,58px)/2)!important}
[data-bs-motion=static] .banner-img{transition:none!important;transform:none!important}}

#bs-pip-danmaku[hidden]{display:none!important}#bs-pip-danmaku{position:fixed;z-index:2147483002;overflow:hidden;pointer-events:none;visibility:hidden}html[data-bs-pip=true] #bs-pip-danmaku:not([hidden]),html[data-bs-pip=true] #bs-pip-danmaku:not([hidden]) *{visibility:visible!important}.bs-pip-comment{position:absolute;left:0;white-space:nowrap;font-family:BiliDouyin,"Microsoft YaHei",sans-serif;font-weight:600;line-height:1.35;text-shadow:1px 1px 2px #000,-1px -1px 2px #000;will-change:transform;pointer-events:none}
.bs-pip-controls button{width:36px;height:36px;padding:6px;display:grid;place-items:center}.bs-pip-controls svg{width:22px;height:22px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}.bs-pip-play svg{stroke-width:2.8}.pip-play-glyph{fill:currentColor;stroke:none;transform-origin:center;opacity:0;transform:scale(.75) rotate(-20deg)}.pip-pause-glyph{transform-origin:center;opacity:1;transform:scale(1)}.bs-pip-play[data-paused=true] .pip-play-glyph{opacity:1;transform:scale(1) rotate(0)}.bs-pip-play[data-paused=true] .pip-pause-glyph{opacity:0;transform:scale(.75)}.pip-play-glyph,.pip-pause-glyph{transition:opacity 160ms cubic-bezier(.23,1,.32,1),transform 180ms cubic-bezier(.23,1,.32,1)}
@media(prefers-reduced-motion:reduce){.pip-play-glyph,.pip-pause-glyph{transition:none!important}}
.bpx-player-ctrl-volume[data-bs-max-volume] .bui-track{position:relative;touch-action:none}.bpx-player-ctrl-volume[data-bs-max-volume] .bui-bar-normal{position:absolute!important;bottom:0!important;top:auto!important;transform:none!important;transform-origin:bottom}.bpx-player-ctrl-volume[data-bs-max-volume] .bui-thumb{position:absolute!important;top:auto!important;transform:translateY(50%)!important}.bpx-player-ctrl-volume[data-bs-dragging=true] .bpx-player-ctrl-volume-box{display:block!important;visibility:visible!important;opacity:1!important;pointer-events:auto!important}
`;

const shellCss=`
.search-panel{border:0!important;top:calc(100% + 4px)!important;transform-origin:50% 0;box-shadow:0 16px 40px #0004,0 4px 12px #0002!important}
.settings-group{margin:0 0 12px;padding:0;border:0}.settings-group>summary{display:flex;align-items:center;gap:10px;padding:16px 0;cursor:pointer;color:var(--ink);font-size:15px;font-weight:600;list-style:none}.settings-group>summary::-webkit-details-marker{display:none}.settings-group>summary::after{content:"⌄";margin-left:auto;color:var(--muted);font-size:16px}.settings-group[open]>summary::after{transform:rotate(180deg)}.settings-group>summary small{font-size:11px;font-weight:400;color:var(--muted)}.settings-group .section-label{display:none}.settings-group .row{min-height:54px;padding-block:12px}

:host{--frost-base:rgba(35,35,40,.76);--frost-shadow:0 8px 28px #0003;--frost-tint:color-mix(in srgb,var(--accent) 9%,var(--frost-base));--frost-filter:blur(18px) saturate(125%)}
:host([data-theme=light]){--frost-base:rgba(255,255,255,.78);--frost-shadow:0 8px 28px #29293418}
#clipboard-video-prompt{position:fixed;right:24px;bottom:24px;width:310px;max-width:calc(100vw - 32px);padding:20px;border:0;border-radius:20px;background:var(--frost-base);background:var(--frost-tint);color:var(--ink);box-shadow:var(--frost-shadow);backdrop-filter:var(--frost-filter);-webkit-backdrop-filter:var(--frost-filter);pointer-events:auto;z-index:50}
#clipboard-video-prompt strong{font-size:15px}#clipboard-video-prompt p{margin:7px 0;color:var(--muted)}#clipboard-video-prompt small{color:var(--muted);overflow-wrap:anywhere}.clipboard-actions{display:flex;justify-content:flex-end;gap:10px;margin-top:16px}.clipboard-actions button{border:0;border-radius:10px;padding:9px 14px;background:var(--frost-base);box-shadow:0 3px 10px #0001}.clipboard-actions [data-open]{color:var(--accent);font-weight:600}
:host([data-frost=true]) :is(button,.search,.account-card,.favorites-panel,.dialog,.upload,.messages,.favorites-toggle,.account){border-color:transparent!important;background:var(--frost-base)!important;background:var(--frost-tint)!important;background-image:none!important;box-shadow:var(--frost-shadow)!important;backdrop-filter:var(--frost-filter);-webkit-backdrop-filter:var(--frost-filter)}
:host([data-frost=true]) :is(button,.upload,.messages,.favorites,.chip){background:var(--frost-control,var(--frost-tint))!important;background-image:linear-gradient(140deg,#ffffff0a,transparent 70%)!important;border-color:transparent!important;backdrop-filter:var(--frost-filter);-webkit-backdrop-filter:var(--frost-filter)}
:host([data-frost=true]) #chrome .account-card :is(button,.account-switch){background:var(--frost-control,var(--frost-tint))!important;box-shadow:var(--frost-shadow)!important;backdrop-filter:var(--frost-filter)!important;-webkit-backdrop-filter:var(--frost-filter)!important}
:host([data-frost=true]) #chrome :is(.header-left,.header-right) > :is(button,a,input,.search),:host([data-frost=true]) #chrome :is(.nav-lane,.window-actions) :is(button,a),:host([data-frost=true]) #chrome .search input,:host([data-frost=true]) #chrome .account-wrap>.account,:host([data-frost=true]) #chrome .favorites-wrap>.favorites{border-color:transparent!important;background:transparent!important;background-image:none!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
:host([data-frost=true]) .lights .light.close{background:#ff5f57!important}:host([data-frost=true]) .lights .light.min{background:#febc2e!important}:host([data-frost=true]) .lights .light.max{background:#28c840!important}
:host([data-frost=true]) #chrome :is(.primary-nav a,.messages,.watchlater,.favorites,.account){color:var(--ink)}
:host([data-frost=true]) #chrome .search{border-radius:12px;background:#ffffff07!important;box-shadow:0 3px 14px #0000000a!important}
:host([data-frost=true]) #chrome :is(button,a):hover{background:#ffffff0a!important;border-radius:8px}
:host([data-frost=true]) #chrome{position:relative;background:transparent!important;box-shadow:0 8px 22px #00000008!important;isolation:isolate}
:host([data-frost=true]) #chrome::before{content:'';position:absolute;inset:0;z-index:-1;pointer-events:none;background:linear-gradient(to bottom,#ffffff0c,transparent),linear-gradient(to bottom,var(--frost-tint) 0%,var(--frost-tint) 70%,transparent 100%);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:var(--frost-filter);mask-image:linear-gradient(#000 0%,#000e 65%,#000a 85%,transparent 100%);-webkit-mask-image:linear-gradient(#000 0%,#000e 65%,#000a 85%,transparent 100%)}
@media(prefers-reduced-transparency:reduce){:host{--frost-base:var(--panel);--frost-filter:none}}
/* Corner buttons float over the page, so they keep a hairline edge even when frosted. */
:host :is(.upload,#feed-filter,#settings-trigger){border:1px solid #ffffff1f!important;box-shadow:0 1px 3px #0000004d,0 6px 18px #00000040!important}
:host([data-theme=light]) :is(.upload,#feed-filter,#settings-trigger){border-color:#0000001c!important;box-shadow:0 1px 3px #0000001f,0 6px 18px #0000001a!important}

:host{all:initial;font-family:var(--font,BiliDouyin,"Microsoft YaHei UI",sans-serif);color:#f5f5f7;--accent:#fb7299;--bg:#202023;--panel:#27272b;--ink:#f5f5f7;--muted:#adadb7;--line:#ffffff12;--field:#333338;position:fixed;inset:0;z-index:2147483646;pointer-events:none;font-size:14px}
:host{color-scheme:dark}:host([data-theme=light]){color-scheme:light;--bg:#f8f8fa;--panel:#fff;--ink:#25252a;--muted:#696973;--line:#00000012;--field:#ededf1;color:var(--ink)}
*{scrollbar-width:none!important}*::-webkit-scrollbar{width:0!important;height:0!important;display:none!important}
*{box-sizing:border-box}button,input,select{font:inherit}button,a,input,select{pointer-events:auto}button{cursor:pointer;color:inherit}button:active{transform:scale(.97)}button:focus-visible,a:focus-visible,input:focus-visible,select:focus-visible{outline:2px solid var(--accent);outline-offset:3px}[hidden]{display:none!important}
svg{width:20px;height:20px;vertical-align:middle}a{color:inherit;text-decoration:none}
header{height:var(--bs-header-height,58px);display:grid;grid-template-columns:minmax(0,1fr) auto minmax(0,1fr);align-items:center;gap:16px;padding:0 24px;background:var(--bg);color:var(--ink);border-bottom:1px solid var(--line);pointer-events:auto;user-select:none}
.video-home-top{position:absolute;left:0;top:50%;height:32px;width:64px;display:inline-flex;align-items:center;justify-content:flex-start;gap:8px;font-size:14px;font-weight:600;line-height:20px;white-space:nowrap;opacity:0;transform:translate(-8px,-50%);pointer-events:none;transition:opacity 180ms cubic-bezier(.23,1,.32,1),transform 240ms cubic-bezier(.23,1,.32,1)}.video-home-top[hidden]{display:none}.video-home-top svg{display:block;width:20px;height:20px;flex:0 0 20px;color:var(--accent)}.header-left[data-video=true] .video-home-top{opacity:1;transform:translate(0,-50%);pointer-events:auto}.header-left>.lights,.header-left>.history-controls,.header-left>.back,.header-left>.nav-lane{transition:transform 240ms cubic-bezier(.23,1,.32,1);transform:translateX(0)}/* Everything after the home button moves over together, the back/forward pair included, so the traffic lights never land on it. */.header-left[data-video=true]>.lights,.header-left[data-video=true]>.history-controls,.header-left[data-video=true]>.back,.header-left[data-video=true]>.nav-lane{transform:translateX(80px)}.header-left[data-video=true]{padding-right:80px;--header-home-shift:80px}@media(max-width:800px){.header-left[data-video=true]>.back{display:none}.header-left[data-video=true]{grid-column:1/-1}.header-left[data-video=true]~.brand{visibility:hidden}}@media(prefers-reduced-motion:reduce){.video-home-top,.header-left>.lights,.header-left>.history-controls,.header-left>.back,.header-left>.nav-lane{transition:none!important}}

.header-left nav a{padding:0 10px;border-radius:10px;min-width:48px;display:inline-flex;align-items:center;justify-content:center;height:32px;line-height:20px}.header-left>.lights{height:32px}.header-left[data-controls=windows]>.lights{display:none!important}.header-left[data-controls=windows]>.nav-lane{order:0}.header-left[data-controls=windows]>.back{order:0;margin-left:0}.window-actions{display:flex;gap:3px;align-items:center;margin-left:12px;padding-left:12px;border-left:1px solid var(--line);flex-shrink:0}.window-actions button{width:28px;height:32px;display:grid;place-items:center;border:0;border-radius:6px;background:transparent}.window-actions button:hover{background:var(--field)}.window-actions button:last-child:hover{background:#e55353;color:white}.window-actions svg{width:14px;height:14px;stroke:currentColor;stroke-width:1.5;fill:none;display:block}.header-left[data-controls=windows][data-video=true]>.history-controls,.header-left[data-controls=windows][data-video=true]>.back,.header-left[data-controls=windows][data-video=true]>.nav-lane{transform:translateX(0)}.header-left[data-controls=windows][data-video=true]{padding-right:0;--header-home-shift:0px}.header-left[data-controls=windows] .video-home-top{position:static;width:auto;gap:8px;padding-right:12px;border-right:1px solid var(--line);opacity:1;transform:none;pointer-events:auto}.header-left[data-controls=windows] .video-home-top svg{color:var(--accent)}.header-left[data-controls=windows][data-video=true] .primary-nav a[data-route=home]{display:none}.window-actions[hidden]{display:none!important}
.header-left{position:relative;grid-column:1;grid-row:1;display:flex;align-items:center;gap:16px;min-width:0;max-width:100%;height:100%}.header-right{grid-column:3;grid-row:1;display:flex;align-items:center;justify-content:flex-end;gap:14px;min-width:0;height:100%}
.back{flex-shrink:0}.nav-lane{position:relative;flex:1;min-width:0;height:100%;display:flex;align-items:center;overflow:hidden}.nav-lane .primary-nav{transition:transform 240ms cubic-bezier(0.23,1,0.32,1);will-change:transform}
.category-links{position:absolute;left:0;top:0;height:100%;width:var(--category-space,0px);display:flex;align-items:center;gap:6px;overflow-x:auto;overflow-y:hidden;scrollbar-width:none;mask-image:linear-gradient(90deg,#000 0,#000 calc(100% - 16px),transparent);opacity:0;transform:translateX(-12px);transition:opacity 180ms cubic-bezier(.2,.8,.2,1),transform 240ms cubic-bezier(0.23,1,0.32,1);pointer-events:none}.category-links::-webkit-scrollbar{display:none}
.category-links a{flex-shrink:0;font-size:15px;white-space:nowrap;color:var(--muted);padding:6px 8px}.category-links a:hover,.category-links a:focus-visible{color:var(--accent)}.header-left[data-categories=true] .category-links{opacity:1;transform:translateX(0);pointer-events:auto}.back{transition:transform 180ms cubic-bezier(.2,.8,.2,1)}.header-left[data-categories=true] .back{color:var(--accent);transform:translateX(var(--header-home-shift,0px))}.nav-lane.instant .primary-nav,.nav-lane.instant .category-links{transition:none}
.window-actions button>svg{grid-area:1/1;transform-origin:50% 50%}.window-actions .motion-ghost{pointer-events:none}
/* 最大化以后换成「还原」：前面的方框缩小挪到左下，后面那个方框的两条边从右上画出来；还原时倒着回去 */
.window-actions [data-window=maximize] .max-front{transition:x 360ms cubic-bezier(.32,.72,0,1),y 360ms cubic-bezier(.32,.72,0,1),width 360ms cubic-bezier(.32,.72,0,1),height 360ms cubic-bezier(.32,.72,0,1)}
.window-actions [data-window=maximize] .max-back{stroke-dasharray:1 1;stroke-dashoffset:1;opacity:0;transition:stroke-dashoffset 260ms cubic-bezier(.4,0,1,1),opacity 120ms linear 140ms}
.window-actions [data-window=maximize][data-maximized=true] .max-front{x:3px;y:5.5px;width:7.5px;height:7.5px}
.window-actions [data-window=maximize][data-maximized=true] .max-back{stroke-dashoffset:0;opacity:1;transition:stroke-dashoffset 420ms cubic-bezier(.32,.72,0,1) 120ms,opacity 80ms linear 120ms}
.window-actions [data-window=maximize][data-instant] :is(.max-front,.max-back){transition:none!important}
@media(prefers-reduced-motion:reduce){.window-actions [data-window=maximize] :is(.max-front,.max-back){transition:none!important}}
.back svg{transform:rotate(0deg);transition:transform 491ms cubic-bezier(.34,1.56,.64,1)}.back[aria-expanded=true] svg{transform:rotate(180deg)}.back[data-instant=true] svg{transition:none}@media(prefers-reduced-motion:reduce){.back svg{transition:none!important}}
.lights{display:flex;align-items:center;flex:0 0 auto;gap:9px;margin-right:0}.lights .light{display:block;flex:0 0 14px;width:14px;height:14px;min-width:14px;border:0;border-radius:50%;padding:0;position:relative;line-height:0;appearance:none}.light.close{background:#ff5f57}.light.min{background:#febc2e}.light.max{background:#28c840}.lights .light svg{display:block;position:absolute;inset:3px;width:8px;height:8px;fill:none;stroke:#111a;stroke-width:1.4;stroke-linecap:round;opacity:1;pointer-events:none;transition:opacity 150ms cubic-bezier(.2,.8,.2,1)}.lights:hover svg,.lights .light:focus-visible svg{opacity:1}
.lights .light:before{content:'';position:absolute;inset:-5px;border-radius:50%}
.video-link{display:inline-flex;align-items:center;gap:6px;flex:0 1 210px;min-width:36px;max-width:210px;height:32px;padding:0 9px;margin-left:auto;overflow:hidden;border:1px solid color-mix(in srgb,var(--muted) 45%,transparent);border-radius:7px;background:transparent;color:var(--muted);text-align:left;cursor:pointer}.video-link svg{width:15px;height:15px;flex:0 0 15px}.video-link-text{font:12px/18px Consolas,"Cascadia Mono",monospace;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0}.video-link:hover,.video-link[data-copied=true]{border-color:var(--accent);color:var(--accent)}.header-left[data-video=true]>.video-link{transform:translateX(80px)}.header-left[data-controls=windows][data-video=true]>.video-link{transform:none}.header-left:has(.video-link:not([hidden]))>.nav-lane{flex:0 1 auto}.header-left:has(.video-link:not([hidden])) .primary-nav{flex-shrink:0}.video-link:focus-visible{outline:2px solid var(--accent);outline-offset:3px}@media(max-width:1050px){.video-link{flex-basis:100px;max-width:100px}}@media(max-width:600px){.video-link{flex-basis:36px;max-width:36px}.video-link-text{display:none}}
.header-left[data-categories=true]>.nav-lane{flex:1 1 0!important;min-width:72px}.header-left[data-categories=true]>.video-link{flex:0 0 36px;max-width:36px}.header-left[data-categories=true]>.video-link .video-link-text{display:none}.category-empty{font-size:12px;white-space:nowrap;background:transparent;border:0;padding:6px;color:var(--muted)}
@media(max-width:1050px){.header-left>.nav-lane{transform:none!important}.header-left[data-video=true]{padding-left:80px;padding-right:0}.header-left[data-video=true]>.lights,.header-left[data-video=true]>.history-controls,.header-left[data-video=true]>.back,.header-left[data-video=true]>.nav-lane,.header-left[data-video=true]>.video-link{transform:none}.header-left[data-controls=windows][data-video=true]{padding-left:0}}
.brand{position:relative;display:inline-flex;align-items:center;grid-column:2;grid-row:1;justify-self:center;font-family:BiliDouyin,sans-serif;font-size:16px;white-space:nowrap;letter-spacing:-.5px}.brand-leading{position:absolute;right:calc(100% + 12px);display:flex;align-items:center;justify-content:flex-end;gap:10px;min-width:0;width:max-content;overflow:hidden}.brand-leading .video-link{margin:0;flex:0 1 180px;max-width:180px;min-width:32px;transform:none!important}.brand-leading[data-compact=true] .video-link{flex:0 0 32px;max-width:32px;padding-inline:7px}.brand-leading[data-compact=true] .video-link-text{display:none}.video-link[data-mini=true]{flex:0 0 32px;max-width:32px;min-width:32px;padding:0;justify-content:center;border-radius:9px}.video-link[data-mini=true] .video-link-text{display:none}.video-link[data-mini=true] svg{width:16px;height:16px;flex-basis:16px;transition:transform .2s cubic-bezier(.32,.72,0,1)}.video-link[data-mini=true]:hover svg{transform:rotate(-12deg)}.video-link[data-mini=true][data-copied=true] svg{transform:scale(1.12)}.brand-leading[data-clock-hidden=true] .header-clock{display:none}.header-clock{flex:0 0 auto;color:var(--muted);font:13px/32px BiliDouyin,"Microsoft YaHei UI",sans-serif;font-variant-numeric:tabular-nums;letter-spacing:.4px}.brand b{font-weight:400;color:var(--accent)}
nav{display:flex;flex-shrink:0;gap:4px;height:100%;align-items:center}nav a{font-size:14px;color:var(--muted);position:relative}nav a[aria-current=page]{color:var(--ink)}nav a[aria-current=page]:after{content:'';position:absolute;left:25%;right:25%;bottom:-10px;height:2px;border-radius:2px;background:var(--accent)}nav a:hover{color:var(--accent)}
.search{flex:1;margin-left:0;width:0;min-width:60px;max-width:380px;position:relative;transform-origin:100% 50%}.search[data-sized]{flex:0 0 auto;width:min(var(--search-width),40vw);max-width:none}/* A search box made wider than its half of the header takes the room from the left side; the logo moves over a little. */#chrome:has(.search[data-sized]){grid-template-columns:minmax(0,1fr) auto minmax(min-content,1fr)!important}.search-grip{position:absolute;left:-7px;top:0;bottom:0;width:12px;z-index:2;cursor:ew-resize;touch-action:none}.search-grip::after{content:'';position:absolute;left:5px;top:50%;width:3px;height:16px;margin-top:-8px;border-radius:2px;background:var(--muted);opacity:0;transform:scaleY(.6);transition:opacity .18s cubic-bezier(.2,.8,.2,1),transform .24s cubic-bezier(.32,.72,0,1),background .18s}/* The bar shows only on the grip itself and while dragging. */.search-grip:hover::after,.search[data-dragging] .search-grip::after{opacity:1;background:var(--accent);transform:scaleY(1.15)}.search[data-dragging]{cursor:ew-resize;user-select:none}.search[data-jelly]::before{content:'';position:absolute;inset:0;z-index:0;pointer-events:none;box-sizing:border-box;background:var(--jelly-bg);border:var(--jelly-border);border-radius:var(--jelly-radius);box-shadow:var(--jelly-shadow);transform:var(--jelly,none);transform-origin:100% 50%;will-change:transform}.search[data-jelly] input{position:relative;z-index:1;background:transparent!important;border-color:transparent!important;box-shadow:none!important}.search[data-jelly]>:is(button,.search-quip,.search-grip){z-index:2}.search[data-jelly]>:is(input,.search-quip,.search-grip){translate:var(--jelly-edge,0) 0}.search[data-jelly] input{clip-path:inset(0 0 0 0)}.search-quip{position:absolute;left:14px;right:38px;top:0;bottom:0;display:none;pointer-events:none;overflow:hidden;color:var(--muted);font-size:12px}.search-quip[data-on]{display:block}.search-quip>span{position:absolute;left:0;right:0;top:50%;height:20px;margin-top:-10px;line-height:20px;display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;will-change:transform,opacity,filter}.search-quip>.sq-trail{opacity:0}.search-quip>.sq-line{opacity:0}.search-quip>.sq-plain{-webkit-mask-image:linear-gradient(90deg,transparent 0 33%,#000 66% 100%);mask-image:linear-gradient(90deg,transparent 0 33%,#000 66% 100%);-webkit-mask-size:300% 100%;mask-size:300% 100%;-webkit-mask-position:100% 0;mask-position:100% 0}.search input{width:100%;border:1px solid var(--line);background:var(--field);color:var(--ink);border-radius:9px;padding:9px 36px 9px 13px;outline-offset:1px;font-size:12px}.search > button{position:absolute;right:7px;top:50%;translate:0 -50%;border:0;background:none;color:var(--muted);padding:4px}
.account-wrap{position:relative;flex:0 0 auto}.account-card{position:absolute;right:0;top:calc(100% + 10px);width:290px;max-width:calc(100vw - 32px);padding:18px;background:var(--bg);color:var(--ink);border:1px solid var(--line);border-radius:14px;box-shadow:0 12px 36px #0003;opacity:0;transform:translateY(-4px) scale(.98);transform-origin:top right;transition:opacity 180ms cubic-bezier(.23,1,.32,1),transform 180ms cubic-bezier(.23,1,.32,1);pointer-events:none}.account-card[data-open=true]{opacity:1;transform:translateY(0) scale(1);pointer-events:auto}.account-card[hidden]{display:none}.account-identity{display:flex;align-items:center;gap:12px}.account-card-head{display:flex;flex-wrap:wrap;align-items:center;gap:8px;min-width:0}.account-banner{height:100px;margin:-18px -18px 14px;overflow:hidden;border-radius:13px 13px 0 0;background:var(--field)}.account-banner[hidden],.account-portrait[hidden],.account-vip-label[hidden]{display:none}.account-banner img,.account-banner video{display:block;width:100%;height:100%;object-fit:cover}.account-portrait{position:relative;width:52px;height:52px;flex-shrink:0}.account-portrait .account-face{width:52px;height:52px;border-radius:50%;object-fit:cover}.account-vip-label{font-size:10px;background:#fb729918;color:#fb7299;border-radius:4px;padding:2px 5px}.account-portrait .account-pendant{position:absolute;inset:-9px;width:70px;height:70px;object-fit:contain;pointer-events:none}.account-portrait .account-vip-badge{position:absolute;right:-1px;bottom:-1px;width:17px;height:17px;object-fit:contain}.account-name{font-size:15px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0}.account-level{color:var(--accent);font-size:12px;flex-shrink:0}.account-stats{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px;margin-top:18px;text-align:center}.account-stats b{display:block;font-size:15px;overflow-wrap:anywhere}.account-stats span{font-size:12px;color:var(--muted)}.account-status{font-size:11px;color:var(--muted);line-height:1.5;margin:14px 0 0}@media(prefers-reduced-motion:reduce){.account-card{transition:none!important}}
.account{font-size:12px;color:var(--muted);white-space:nowrap;display:flex;align-items:center;justify-content:center;flex-shrink:0;min-width:30px;height:32px}.account{position:relative;overflow:visible!important}.account .account-face{width:30px;height:30px;display:block;border-radius:50%;object-fit:cover;border:1px solid var(--line)}.account[data-pending=true]{width:30px;min-width:30px;border-radius:50%;background:var(--field);border:1px solid var(--line);animation:bs-account-pending 1.4s ease-in-out infinite}.account[data-pending=true]::after{content:'';width:12px;height:12px;border-radius:50%;background:var(--muted);opacity:.45}@keyframes bs-account-pending{0%,100%{opacity:.55}50%{opacity:.9}}@media(prefers-reduced-motion:reduce){.account[data-pending=true]{animation:none}}.account .account-pendant{position:absolute;inset:-5px;width:40px;height:40px;object-fit:contain;pointer-events:none}.account .account-vip-badge{position:absolute;right:-2px;bottom:-2px;width:12px;height:12px;object-fit:contain;pointer-events:none}.upload{display:inline-flex;align-items:center;justify-content:center;flex-shrink:0;height:32px;padding:0 14px;border-radius:8px;background:#fb7299;color:#fff!important;font-size:13px;font-weight:500;line-height:20px}.upload:hover{background:#ff85a7}.upload:active{transform:scale(.97)}:is(.messages,.watchlater){position:relative;overflow:visible;display:flex;align-items:center;justify-content:center;width:32px;height:34px;flex-shrink:0;color:var(--muted);border-radius:8px}.watchlater[hidden]{display:none!important}.watchlater:hover{background:var(--field);color:var(--ink)}.watchlater :is(.wl-hour,.wl-minute){transform-box:view-box;transform-origin:12px 12.5px}@keyframes bs-watchlater-sweep{to{transform:rotate(360deg)}}@media (prefers-reduced-motion:reduce){.watchlater:hover :is(.wl-hour,.wl-minute){animation:none}}.message-unread{position:absolute;top:-2px;right:-6px;min-width:18px;height:18px;padding:0 4px;border:2px solid var(--bg);border-radius:10px;background:#f04452;color:#fff;font:600 10px/14px "Segoe UI",sans-serif;text-align:center;white-space:nowrap;pointer-events:none}.message-unread[data-kind=dot]{top:2px;right:1px;width:9px;min-width:9px;height:9px;padding:0;border-radius:50%}.messages:hover{background:var(--field);color:var(--ink)}.back{overflow:hidden;background:none;border:0;color:var(--muted);display:grid;place-items:center;width:26px;height:32px;line-height:0;padding:0}.back svg{display:block;width:20px;height:20px}
.search[aria-busy=true] > button svg{opacity:0}.search[aria-busy=true] > button:after{content:'';position:absolute;inset:6px;width:14px;height:14px;border:2px solid var(--line);border-top-color:var(--accent);border-radius:50%;animation:bs-search-spin .7s linear infinite}.search[aria-busy=true]:after{content:'';position:fixed;left:0;right:0;top:calc(var(--bs-header-height,58px) - 1px);height:2px;background:var(--accent);transform-origin:left;animation:bs-search-progress 1.2s ease-in-out infinite}
.search-panel{position:absolute;top:calc(100% + 9px);left:0;right:0;max-height:min(460px,calc(100vh - var(--bs-header-height,58px) - 24px));overflow:auto;overscroll-behavior:contain;background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:12px;padding:12px;box-shadow:0 12px 32px #0004;pointer-events:auto;text-align:left}.search-panel[hidden]{display:none}.search-panel h2{position:relative;display:flex;justify-content:space-between;align-items:center;gap:8px;margin:5px 0 9px;font-size:12px;color:var(--muted);font-weight:500}.search-panel p{font-size:12px;color:var(--muted);margin:12px 2px}.search-history-chips{display:flex;flex-wrap:wrap;gap:7px;margin-bottom:14px}.search-history-chip{display:inline-flex;align-items:center;max-width:100%;min-width:0;background:var(--field);border-radius:6px}.search-history-chip .search-choice{flex:0 1 auto!important;max-width:200px;padding:6px 8px!important;font-size:12px!important}.search-history-chip .search-remove{width:22px!important;height:24px!important;font-size:16px!important}.search-row{display:flex;align-items:center;min-width:0;border-radius:7px}.search-panel button{border:0;background:none;color:var(--ink);font:inherit;cursor:pointer}.search-panel .search-choice{flex:1;min-width:0;text-align:left;padding:9px 8px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:13px;border-radius:7px}.search-choice:hover,.search-choice.selected{background:var(--field);color:var(--accent)}.search-panel .search-remove{flex:none;width:28px;height:28px;color:var(--muted);font-size:19px;border-radius:6px}.search-remove:hover,.search-panel .search-clear:hover{color:var(--accent);background:var(--field)}.search-panel .search-clear{padding:3px 5px;color:var(--muted);font-size:11px}
.sr-only{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap}
@keyframes bs-search-spin{to{transform:rotate(360deg)}}@keyframes bs-search-progress{0%{transform:scaleX(.1)}70%{transform:scaleX(.85)}100%{transform:scaleX(1);opacity:.35}}
:host #settings-trigger[hidden]{display:none!important}:host([data-immersive]) #chrome{opacity:0!important;pointer-events:none!important;transition:opacity .22s cubic-bezier(.23,1,.32,1)!important}:host([data-immersive]) :is(#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top),:host([data-web-full]) :is(#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top),:host([data-swipe]) :is(#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top){opacity:0!important;transform:translateY(8px)!important;pointer-events:none!important}:host([data-swipe]) #chrome{transition:translate .34s cubic-bezier(.23,1,.32,1),opacity .22s ease}:host([data-swipe][data-swipe-tuck]) #chrome{translate:0 calc(-100% - 12px);opacity:0;pointer-events:none}@media (prefers-reduced-motion:reduce){:host([data-swipe]) #chrome{transition:opacity .15s}:host([data-swipe][data-swipe-tuck]) #chrome{translate:none}}:is(#settings-trigger,.upload,#feed-filter){transition:opacity .24s cubic-bezier(.32,.72,0,1),transform .24s cubic-bezier(.32,.72,0,1),scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}#settings-trigger{position:fixed;bottom:22px;left:20px;width:44px;height:44px;border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:13px;box-shadow:0 4px 18px #0002}
#settings-trigger svg{width:23px;height:23px}#settings-trigger circle,#settings-trigger path{stroke:currentColor}
.scrim{position:fixed;inset:0;background:#08080c80;display:grid;place-items:center;padding:40px;pointer-events:auto}
.dialog{width:min(940px,100%);height:min(660px,calc(100vh - 80px));min-height:260px;min-width:min(360px,100%);max-width:100%;max-height:100%;resize:both;display:grid;grid-template-columns:calc(210px * var(--bs-settings-zoom,1)) 1fr;background:var(--bg);color:var(--ink);border:1px solid var(--line);border-radius:18px;box-shadow:0 32px 100px #0006;overflow:hidden}#settings .dialog>:is(aside,main){zoom:var(--bs-settings-zoom,1)}
aside{border-right:1px solid var(--line);padding:28px 16px;display:flex;flex-direction:column;background:var(--panel);min-height:0;overflow:hidden}.eyebrow{font:10px/1.5 Consolas,monospace;letter-spacing:2px;color:var(--muted)}h1{font-size:21px;letter-spacing:-.5px;font-weight:400;margin:7px 10px 28px}.eyebrow{margin-left:10px}
.tabs{display:grid;gap:6px;flex:1 1 auto;overflow-y:auto;overscroll-behavior:contain;min-height:0;padding-right:4px;scrollbar-width:thin;scrollbar-color:var(--line) transparent}.tabs button{display:flex;align-items:center;gap:10px;width:100%;text-align:left;border:0;background:none;border-radius:9px;padding:11px 12px;color:var(--muted);font-size:13px}.tabs button[aria-selected=true]{background:var(--field);color:var(--ink)}.tabs button[aria-selected=true] svg{color:var(--accent)}.aside-footer{margin-top:auto;padding:10px;color:var(--muted);font-size:11px;line-height:1.8}.aside-footer b{display:block;color:var(--ink);font-weight:400;font-size:12px}
#settings-query{width:100%;min-width:0;box-sizing:border-box;background:var(--field);color:var(--ink);border:1px solid var(--line);border-radius:8px;padding:9px 10px;font:inherit;font-size:12px;margin-bottom:8px}#settings-query:focus-visible{outline:2px solid var(--accent);outline-offset:2px}#settings-search-status{margin:0 0 8px;color:var(--muted);font-size:11px;line-height:1.5}#settings-search-status:empty{display:none}.settings-matches{min-height:0;max-height:min(360px,40vh);overflow:auto;display:grid;gap:4px}.settings-egg span{color:var(--accent)}.settings-match{display:flex;flex-direction:column;gap:4px;text-align:left;padding:10px;border:0;border-radius:8px;background:transparent;color:var(--ink);font:inherit;font-size:12px;cursor:pointer;overflow-wrap:anywhere}.settings-match:hover,.settings-match:focus-visible{background:var(--field);outline:2px solid var(--accent);outline-offset:-2px}.settings-match small{color:var(--muted);font-size:10px}
main{padding:34px 36px;overflow:auto;position:relative;scrollbar-width:thin;scrollbar-color:var(--muted) var(--bg)}#dismiss{position:absolute;right:22px;top:22px;background:var(--field);color:var(--muted);border:0;width:28px;height:28px;border-radius:50%;font:20px/1 sans-serif}
.mc-bar{display:flex;align-items:center;gap:12px;margin:0 0 14px}.mc-bar input{flex:1;min-width:0;height:36px;padding:0 12px;border:1px solid var(--line);border-radius:9px;background:var(--bg);color:var(--ink);font:inherit;font-size:13px;outline:0}.mc-bar input:focus{border-color:var(--accent)}.mc-bar .status{flex:none;font-size:12px;color:var(--muted)}.mc-row{display:block;padding:12px 10px;border-bottom:1px solid var(--line);color:inherit;text-decoration:none}a.mc-row:hover{background:color-mix(in srgb,var(--ink) 5%,transparent);border-radius:9px}.mc-row p{margin:0 0 5px;font-size:14px;line-height:1.55;white-space:pre-wrap;overflow-wrap:anywhere;display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}.mc-row small{font-size:12px;color:var(--muted)}.mc-empty{padding:40px 0;text-align:center;color:var(--muted);font-size:13px}h2{font-size:23px;font-weight:400;letter-spacing:-.5px;margin:0 0 6px}p.subtitle{font-size:12px;color:var(--muted);margin:0 0 25px;line-height:1.8;max-width:90%}.section-label{font-size:10px;color:var(--muted);letter-spacing:1px;margin:25px 0 11px}
.themes{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}.theme{background:none;border:1px solid var(--line);border-radius:10px;padding:8px 8px 10px;text-align:left;font-size:12px}.theme[aria-pressed=true]{border-color:var(--accent)}.theme span{display:block;padding:9px 3px 0}.mini{height:68px;border-radius:5px;background:#fafafa;display:flex;padding:9px;gap:7px}.mini.dark{background:#151517}.mini.auto{background:linear-gradient(90deg,#fafafa 50%,#151517 50%)}.mini i{width:17%;background:#92929e35;border-radius:3px}.mini em{flex:1;background:#92929e25;border-radius:3px;margin-top:13px;position:relative}.mini em:before{content:'';position:absolute;top:-13px;left:0;width:40%;height:6px;border-radius:3px;background:#92929e35}
.row{display:flex;align-items:center;justify-content:space-between;gap:18px;padding:17px 0;border-bottom:1px solid var(--line);min-height:66px}.row label,.row .label{font-size:13px}.hint{display:block;font-size:11px;color:var(--muted);line-height:1.7;margin-top:4px;max-width:370px}.row select{background:var(--field);color:var(--ink);border:1px solid var(--line);border-radius:7px;padding:7px 10px;font-size:12px}
input[type=checkbox]{appearance:none;width:34px;height:20px;border-radius:12px;background:#77778070;position:relative;cursor:pointer;flex-shrink:0;margin:0}input[type=checkbox]:before{content:'';width:14px;height:14px;position:absolute;top:3px;left:3px;border-radius:50%;background:#fff;transition:transform 130ms ease-out}input[type=checkbox]:checked{background:var(--accent)}input[type=checkbox]:checked:before{transform:translateX(14px)}input[type=color]{width:34px;height:28px;cursor:pointer;border:1px solid var(--line);border-radius:6px;background:var(--field);padding:3px}
input[type=range]{width:130px;accent-color:var(--accent)}.range{display:flex;align-items:center;gap:10px}.range output{font:11px Consolas,monospace;width:36px;color:var(--muted)}
.preview{height:88px;background:#111113;border-radius:10px;margin-top:18px;position:relative;color:#fff;overflow:hidden}.preview:before{content:'进度条预览';position:absolute;left:18px;top:14px;font-size:11px;color:#c0c0c8}.track{height:var(--height);position:absolute;bottom:20px;left:18px;right:18px;background:#ffffff25;border-radius:var(--radius)}.buffer{position:absolute;inset:0 20% 0 0;background:#ffffff30;border-radius:inherit}.played{position:absolute;inset:0 42% 0 0;background:var(--progress);border-radius:inherit}.thumb{position:absolute;right:0;top:50%;width:10px;height:10px;background:var(--progress);border-radius:50%;transform:translate(50%,-50%)}
.note{padding:12px 15px;background:var(--field);border-radius:8px;color:var(--muted);font-size:11px;line-height:1.9;margin-top:20px}.note strong{color:var(--ink);font-weight:400}.link{background:none;border:0;padding:0;color:var(--accent);font-size:12px}.actions{display:flex;gap:20px;align-items:center;margin-top:22px}
#settings .dialog .compact-tab .row{min-height:46px;padding-block:8px;gap:14px}#settings .dialog .compact-tab .actions{margin:8px 0 4px}#settings .dialog .compact-tab .section-label{margin:16px 0 2px;padding-top:0}#settings .dialog .compact-tab #plugins44-panel .hint{margin:4px 0}.compact-tab h2{margin-bottom:6px}.compact-tab input:disabled{opacity:.55;cursor:not-allowed}#plugins44-panel .hint:empty{display:none}
#plugins44-panel .actions{margin-top:12px;flex-wrap:wrap;gap:14px}#plugins44-panel .primary{border:0;border-radius:9px;padding:8px 14px;background:var(--accent);color:#fff;font-size:12px;font-weight:600;cursor:pointer;box-shadow:0 3px 10px color-mix(in srgb,var(--accent) 28%,transparent)}#plugins44-panel .primary:active{scale:.97}#plugins44-panel .plugin-card{margin:12px 0;padding:2px 16px 12px;border-radius:12px;background:var(--field);box-shadow:0 2px 10px #0000000d}#plugins44-panel .plugin-card .row{border-bottom-color:color-mix(in srgb,var(--line) 70%,transparent)}#plugins44-panel .plugin-card .row:last-of-type{border-bottom:0}#plugins44-panel .plugin-setting{min-height:48px;padding-block:10px}#plugins44-panel .plugin-error{color:#e5484d}#plugins44-panel .link.danger{color:#e5484d}#plugins44-panel .plugin-tabs{position:relative;display:grid;grid-template-columns:repeat(3,1fr);margin:10px 0 14px;padding:3px;border-radius:12px;background:var(--field)}#plugins44-panel .plugin-tabs::before{content:'';position:absolute;inset:3px auto 3px 3px;width:calc((100% - 6px)/3);border-radius:9px;background:var(--panel);box-shadow:0 2px 8px #0002;transform:translateX(calc(var(--at,0)*100%))}#plugins44-panel .plugin-tabs.moving::before{animation:plugin-tab .28s cubic-bezier(.2,.8,.2,1)}#plugins44-panel .plugin-tabs button{position:relative;border:0;background:none;color:var(--muted);padding:8px 6px;font-size:12px;font-weight:600;cursor:pointer;border-radius:9px}#plugins44-panel .plugin-tabs [aria-selected=true]{color:var(--ink)}#plugins44-panel .plugin-tabs button:focus-visible{outline:2px solid var(--accent);outline-offset:-2px}#plugins44-panel .from-right{animation:plugin-right .28s cubic-bezier(.2,.8,.2,1)}#plugins44-panel .from-left{animation:plugin-left .28s cubic-bezier(.2,.8,.2,1)}@keyframes plugin-tab{from{transform:translateX(calc(var(--from,0)*100%))}}@keyframes plugin-right{from{opacity:0;transform:translateX(22px)}}@keyframes plugin-left{from{opacity:0;transform:translateX(-22px)}}@media(prefers-reduced-motion:reduce){#plugins44-panel .plugin-tabs.moving::before,#plugins44-panel .from-right,#plugins44-panel .from-left{animation:none}}#plugins44-panel .market-bar{display:flex;gap:10px}#plugins44-panel .market-bar input{flex:1;min-width:0}#plugins44-panel :is(.market-bar,.market-report,.plugin-form) :is(input,select,textarea){box-sizing:border-box;border:0;border-radius:10px;padding:9px 12px;background:var(--field);color:var(--ink);font:inherit;font-size:12px}#plugins44-panel :is(.market-report,.plugin-form) :is(input,select,textarea){background:var(--panel)}#plugins44-panel :is(.market-bar,.market-report,.plugin-form) :is(input,select,textarea):focus-visible{outline:2px solid var(--accent);outline-offset:0}#plugins44-panel .market-card{padding:14px 16px}#plugins44-panel .market-head,#plugins44-panel .market-foot{display:flex;align-items:center;justify-content:space-between;gap:12px}#plugins44-panel .market-title{display:flex;align-items:baseline;gap:8px;min-width:0;overflow-wrap:anywhere}#plugins44-panel .market-title strong{font-size:14px}#plugins44-panel .market-title .hint,#plugins44-panel .market-head>.hint{flex:none;margin:0}#plugins44-panel .market-head .primary{flex:none}#plugins44-panel .primary:disabled{opacity:.55;cursor:default}#plugins44-panel .market-text{margin:6px 0 8px;font-size:12px;line-height:1.6;overflow-wrap:anywhere}#plugins44-panel .market-report{display:flex;gap:10px;margin-top:10px}#plugins44-panel .market-report input{flex:1;min-width:0}#plugins44-panel .plugin-form{display:grid;gap:12px;padding:16px}#plugins44-panel .plugin-form label{display:grid;gap:6px;font-size:12px;font-weight:600}#plugins44-panel .plugin-form textarea{resize:vertical;font-weight:400;line-height:1.6}#plugins44-panel .plugin-form .actions{margin:0}.status{font-size:11px;color:var(--muted)}#toast{position:fixed;left:50%;bottom:28px;transform:translateX(-50%);background:var(--panel);color:var(--ink);padding:13px 22px;border-radius:10px;border:1px solid var(--line);box-shadow:0 8px 32px #0003;max-width:80vw;font-size:12px;pointer-events:auto}
.chip-actions{display:flex;gap:18px;margin:0 0 16px}.chip-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px}.chip{display:flex;align-items:center;gap:10px;padding:11px 12px;border:1px solid var(--line);border-radius:10px;font-size:13px;cursor:pointer;background:var(--panel);pointer-events:auto}.chip input{margin:0;pointer-events:auto}.chip:has(input:checked){border-color:var(--accent);background:color-mix(in srgb,var(--accent) 14%,transparent)}
@media(max-width:1050px){.chip-grid{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media(max-width:1050px){nav{gap:14px}.header-left,.header-right{gap:12px}header{gap:12px}.dialog{grid-template-columns:calc(170px * var(--bs-settings-zoom,1)) 1fr}main{padding:30px 25px}}
@media(max-width:800px){header{grid-template-rows:58px 44px;column-gap:10px;row-gap:0;padding:0 16px}.header-right{grid-column:1/-1;grid-row:2}.header-left nav{flex-shrink:1;min-width:0;overflow-x:auto;scrollbar-width:none}.header-left nav a{flex-shrink:0}.search{max-width:none;min-width:96px}.lights{margin-right:0}}
@media(max-width:1050px){.nav-lane{overflow:visible}.category-links{position:fixed;top:var(--bs-header-height,58px);left:16px;width:calc(100vw - 32px);height:auto;max-height:220px;overflow:auto;display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:4px 12px;padding:16px 20px;background:var(--bg);border:1px solid var(--line);border-radius:0 0 12px 12px;box-shadow:0 12px 28px #0003;mask-image:none;transform:translateY(-8px)}.header-left[data-categories=true] .category-links{transform:translateY(0)}.nav-lane .primary-nav{transform:none!important}}
@media(max-width:620px){.scrim{padding:12px}.dialog{grid-template-columns:minmax(0,1fr);grid-template-rows:auto minmax(0,1fr);height:calc(100vh - 24px);width:100%;min-height:0}.dialog aside{padding:10px;min-height:0}.dialog aside h1,.dialog aside .eyebrow,.dialog .aside-footer{display:none}.dialog .tabs{display:flex;overflow:auto;gap:4px}.dialog .tabs button{width:auto;white-space:nowrap;padding:10px;font-size:12px}.dialog main{padding:24px 18px}.dialog #dismiss{right:8px;top:4px;width:22px;height:22px}.chip-grid{grid-template-columns:repeat(2,minmax(0,1fr))}header{column-gap:8px;padding:0 12px}.header-left,.header-right{gap:8px}.lights{gap:6px}nav{gap:10px}nav a{font-size:12px}.search{min-width:70px}.account{max-width:38px;overflow:hidden;font-size:10px}}
.dialog[data-compact=true]{grid-template-columns:minmax(0,1fr);grid-template-rows:auto minmax(0,1fr)}.dialog[data-compact=true] aside{padding:10px;min-height:0}.dialog[data-compact=true] aside h1,.dialog[data-compact=true] aside .eyebrow,.dialog[data-compact=true] .aside-footer{display:none}.dialog[data-compact=true] .settings-matches{max-height:180px}.dialog[data-compact=true] .tabs{display:flex;overflow:auto;gap:4px}.dialog[data-compact=true] .tabs button{width:auto;white-space:nowrap;padding:10px;font-size:12px}.dialog[data-compact=true] main{padding:24px 18px}.dialog[data-compact=true] .chip-grid{grid-template-columns:repeat(2,minmax(0,1fr))}
@media(max-height:480px){.scrim{padding:12px}.dialog{height:calc(100vh - 24px);min-height:0}.dialog aside{padding:12px}.dialog .aside-footer,.dialog aside h1,.dialog aside .eyebrow{display:none}.dialog main{padding:24px 18px}}
.update-notice-layer{position:fixed;inset:0;z-index:120;display:grid;place-items:center;padding:24px;background:rgba(0,0,0,.24);pointer-events:auto}.update-notice{width:min(460px,100%);padding:28px;border-radius:20px;border:1px solid var(--line);background:var(--bg);color:var(--ink);box-shadow:0 24px 70px #0003}.update-notice h2{font-size:21px;margin:0 0 16px}.update-notice ul{padding-left:20px;max-height:220px;overflow:auto;font-size:13px;line-height:1.8;color:var(--muted)}.update-notice .actions{display:flex;justify-content:flex-end;gap:10px;margin-top:22px;flex-wrap:wrap}.update-primary{border:0;border-radius:8px;background:var(--accent);color:white;padding:9px 16px;font-size:13px}.update-notice .link{border:1px solid var(--line);border-radius:8px;padding:8px 12px;background:transparent}.fb-layer{position:fixed;inset:0;z-index:135;display:grid;place-items:center;padding:24px;background:rgba(10,10,14,.36);pointer-events:auto}.fb-card{width:min(520px,100%);max-height:calc(100vh - 48px);overflow:auto;box-sizing:border-box;display:grid;gap:16px;padding:24px 26px 22px;border-radius:20px;border:1px solid var(--line);background:var(--bg);color:var(--ink);box-shadow:0 30px 80px rgba(0,0,0,.28)}.fb-card header{display:flex;align-items:center;justify-content:space-between;padding:0!important;margin:0!important;border:0!important;background:none!important}.fb-card h2{margin:0;font-size:20px;font-weight:600;letter-spacing:-.2px}.fb-close{width:32px;height:32px;display:grid;place-items:center;border:0;border-radius:10px;background:transparent;color:var(--muted);cursor:pointer}.fb-close:hover{background:var(--field);color:var(--ink)}.fb-close svg{width:16px;height:16px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round}.fb-kinds{display:flex;gap:8px}.fb-kinds button{flex:1;height:36px;border:1px solid var(--line);border-radius:10px;background:transparent;color:var(--ink);font:inherit;font-size:13px;cursor:pointer;transition:border-color .2s,background .2s,color .2s}.fb-kinds button:hover{background:var(--field)}.fb-kinds [aria-checked=true]{border-color:var(--accent);background:var(--field);color:var(--accent)}.fb-field{display:grid;gap:6px;font-size:13px}.fb-field>span{color:var(--muted)}.fb-field small{color:var(--muted);font-size:12px}.fb-count{justify-self:end}.fb-field textarea,.fb-field input{width:100%;box-sizing:border-box;padding:10px 12px;border:1px solid var(--line);border-radius:12px;background:var(--field);color:var(--ink);font:inherit;font-size:14px;line-height:1.6;resize:vertical;outline:0;transition:border-color .2s}.fb-field textarea{min-height:120px}.fb-field :is(textarea,input):focus{border-color:var(--accent)}.fb-check{display:flex;gap:8px;align-items:flex-start;font-size:12px;color:var(--muted);cursor:pointer}.fb-check input{accent-color:var(--accent);margin-top:2px}.fb-status{margin:0;min-height:18px;font-size:13px;color:var(--muted)}.fb-status[data-tone=error]{color:#e5484d}.fb-card footer{display:flex;justify-content:flex-end;gap:10px}.fb-card footer button{height:38px;padding:0 18px;border-radius:10px;font:inherit;font-size:14px;cursor:pointer;transition:transform .2s cubic-bezier(.32,.72,0,1),opacity .2s}.fb-ghost{border:1px solid var(--line);background:transparent;color:var(--ink)}.fb-primary{border:0;background:var(--accent);color:#fff;font-weight:500}.fb-primary:disabled{opacity:.6;cursor:default}.fb-card footer button:active{transform:scale(.97)}.fb-card :is(button,input,textarea):focus-visible{outline:2px solid var(--accent);outline-offset:2px}@media (prefers-reduced-motion:reduce){.fb-card *{transition:none!important}}.wn-layer{position:fixed;inset:0;z-index:138;display:grid;place-items:center;padding:24px;background:rgba(10,10,14,.42);pointer-events:auto}.wn-card{width:min(720px,100%);max-height:calc(100vh - 48px);overflow:auto;box-sizing:border-box;display:grid;grid-template-columns:minmax(0,1fr);gap:16px;padding:22px 24px 20px;border-radius:22px;border:1px solid var(--line);background:var(--bg);color:var(--ink);box-shadow:0 30px 80px rgba(0,0,0,.3)}.wn-card header{display:flex;align-items:flex-start;justify-content:space-between;gap:12px;padding:0!important;margin:0!important;border:0!important;background:none!important}.wn-eyebrow{margin:0 0 4px;font-size:12px;color:var(--accent);font-weight:600;letter-spacing:.3px}.wn-card h2{margin:0;font-size:22px;font-weight:650;letter-spacing:-.3px}.wn-close{flex:none;width:32px;height:32px;display:grid;place-items:center;border:0;border-radius:10px;background:transparent;color:var(--muted);cursor:pointer}.wn-close:hover{background:var(--field);color:var(--ink)}.wn-close svg{width:16px;height:16px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round}.wn-stage{display:grid;grid-template-columns:minmax(0,1fr)}.wn-slide{grid-area:1/1;display:grid;grid-template-columns:minmax(0,1fr);min-width:0;gap:10px;align-content:start;visibility:hidden}.wn-slide.wn-show{visibility:visible}.wn-list{aspect-ratio:16/9;box-sizing:border-box;margin:0;padding:22px 26px;list-style:none;display:flex;flex-direction:column;justify-content:center;gap:14px;border-radius:14px;background:var(--field);border:1px solid var(--line)}.wn-list li{position:relative;padding-left:30px;font-size:14px;line-height:1.5;color:var(--ink)}.wn-list li::before{content:'';position:absolute;left:0;top:2px;width:18px;height:18px;border-radius:50%;background:color-mix(in srgb,var(--accent) 18%,transparent)}.wn-list li::after{content:'';position:absolute;left:6px;top:6px;width:6px;height:9px;border:solid var(--accent);border-width:0 2px 2px 0;transform:rotate(45deg)}.wn-media,.wn-list{width:min(100%,calc((100vh - 330px) * 16 / 9));margin-inline:auto}.wn-media{aspect-ratio:16/9;border-radius:14px;overflow:hidden;background:var(--field);border:1px solid var(--line)}.wn-media :is(img,video){width:100%;height:100%;object-fit:cover;display:block}.wn-slide h3{margin:6px 0 0;font-size:16px;font-weight:600}.wn-slide p{margin:0;font-size:13.5px;line-height:1.65;color:var(--muted)}.wn-card footer{display:flex;align-items:center;gap:10px}.wn-gap{flex:1}.wn-dots{display:flex;gap:6px}.wn-dots button{width:7px;height:7px;padding:0;border:0;border-radius:4px;background:var(--line);cursor:pointer;transition:width .3s cubic-bezier(.32,.72,0,1),background .2s}.wn-dots [aria-selected=true]{width:20px;background:var(--accent)}.wn-card footer :is(.wn-ghost,.wn-primary){height:36px;padding:0 18px;border-radius:10px;font:inherit;font-size:14px;cursor:pointer;transition:transform .2s cubic-bezier(.32,.72,0,1)}.wn-ghost{border:1px solid var(--line);background:transparent;color:var(--ink)}.share-card{width:min(520px,100%)}.lang-card{width:min(620px,100%)}.lang-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}.lang-grid button{height:46px;padding:0 16px;border-radius:12px;border:1px solid var(--line);background:transparent;color:var(--ink);font:inherit;font-size:15px;text-align:left;cursor:pointer;transition:background .18s,border-color .18s}.lang-grid button:hover{background:var(--field)}.lang-grid button[aria-checked=true]{border-color:var(--accent);background:color-mix(in srgb,var(--accent) 12%,transparent);color:var(--ink);font-weight:600}.share-lead{margin:0;color:var(--muted);font-size:14px;line-height:1.7}.share-text{margin:0;padding:12px 14px;border-radius:12px;background:var(--field);color:var(--ink);font-size:13px;line-height:1.7;user-select:text;word-break:break-all}.share-card [data-share=copy][data-done]{background:#2bb673}.news-text{white-space:pre-line;color:var(--ink)}.wn-primary{border:0;background:var(--accent);color:#fff;font-weight:500}.wn-card footer button:active{transform:scale(.97)}.wn-card :is(button):focus-visible{outline:2px solid var(--accent);outline-offset:2px}.cg-layer{position:fixed;inset:0;z-index:136;pointer-events:auto;background:rgba(6,6,10,.18);font:12px/1.35 'JetBrains Mono','Cascadia Mono',Consolas,'Microsoft YaHei UI',monospace;color:#e8e8ee}.cg-panel{position:absolute;width:190px;border-radius:6px;overflow:hidden;background:rgba(16,16,22,.9);border:1px solid rgba(255,255,255,.06);box-shadow:0 10px 30px rgba(0,0,0,.45);backdrop-filter:blur(10px)}.cg-title{display:flex;align-items:center;justify-content:space-between;height:26px;padding:0 10px;background:var(--accent);color:#fff;font-weight:700;letter-spacing:.3px;cursor:grab;user-select:none;margin:0!important;border:0!important}.cg-panel[data-dragging] .cg-title{cursor:grabbing}.cg-title small{opacity:.75;font-weight:500}.cg-body{max-height:min(60vh,520px);overflow:auto;scrollbar-width:thin}.cg-panel[data-folded] .cg-body{display:none}.cg-mod{position:relative;display:flex;align-items:center;justify-content:space-between;gap:8px;min-height:24px;padding:3px 10px;cursor:pointer;user-select:none;outline:0;transition:background .12s,color .12s}.cg-mod:hover,.cg-mod:focus-visible{background:rgba(255,255,255,.06)}.cg-mod[data-on=true]{color:var(--accent)}.cg-mod[data-on=true]::before{content:'';position:absolute;left:0;top:4px;bottom:4px;width:2px;border-radius:0 2px 2px 0;background:var(--accent)}.cg-name{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.cg-state{flex:none;color:#9a9aa6;font-size:11px}.cg-mod[data-open]::after{content:'';width:5px;height:5px;border:solid currentColor;border-width:0 1.5px 1.5px 0;transform:rotate(45deg);margin:-3px 0 0 2px;opacity:.6}.cg-detail{padding:4px 10px 8px 14px;background:rgba(255,255,255,.03);border-left:2px solid rgba(255,255,255,.08)}.cg-detail p{margin:2px 0 6px;color:#a6a6b2;font-size:11px;white-space:normal}.cg-options{display:flex;flex-wrap:wrap;gap:4px}.cg-options button{padding:2px 7px;border:1px solid rgba(255,255,255,.12);border-radius:4px;background:transparent;color:#d6d6de;font:inherit;font-size:11px;cursor:pointer}.cg-options [aria-pressed=true]{border-color:var(--accent);color:var(--accent)}.cg-range{display:flex;align-items:center;gap:6px}.cg-range input{flex:1;min-width:0;accent-color:var(--accent)}.cg-range output{flex:none;color:#d6d6de;font-size:11px}.cg-hint{position:absolute;left:50%;bottom:14px;transform:translateX(-50%);margin:0;padding:4px 10px;border-radius:4px;background:rgba(16,16,22,.85);color:#9a9aa6;font-size:11px;white-space:nowrap;pointer-events:none}.cg-classic{position:absolute;right:16px;bottom:12px;padding:4px 10px;border:1px solid rgba(255,255,255,.14);border-radius:4px;background:rgba(16,16,22,.85);color:#d6d6de;font:inherit;cursor:pointer}.cg-classic:hover{border-color:var(--accent);color:var(--accent)}.ob-layer{position:fixed;inset:0;z-index:140;display:grid;place-items:center;padding:24px;background:rgba(10,10,14,.32);pointer-events:auto}@supports (backdrop-filter:blur(1px)){.ob-layer{backdrop-filter:blur(26px) saturate(1.15)}}.ob-card{position:relative;width:min(940px,100%);height:min(600px,calc(100vh - 48px));display:grid;grid-template-rows:auto minmax(0,1fr) auto;gap:20px;padding:28px 32px 24px;border-radius:20px;border:1px solid var(--line);background:var(--bg);color:var(--ink);box-shadow:0 30px 80px rgba(0,0,0,.3);overflow:hidden;will-change:transform}.ob-progress{display:flex;gap:6px}.ob-progress i{height:4px;width:22px;border-radius:2px;background:var(--line);transition:background .36s cubic-bezier(.2,.8,.2,1),width .42s cubic-bezier(.32,.72,0,1)}.ob-progress i.ob-done{background:var(--accent);width:34px}.ob-stage{position:relative;min-height:0}.ob-step{position:absolute;inset:0;display:none;grid-template-columns:minmax(0,.8fr) minmax(0,1.2fr);gap:40px;align-items:center;outline:0}.ob-step.ob-show{display:grid}.ob-step.ob-final{grid-template-columns:1fr}.ob-copy{min-width:0}.ob-center{text-align:center;justify-self:center;max-width:460px}.ob-eyebrow{margin:0 0 10px;font-size:12px;font-weight:600;letter-spacing:.06em;color:var(--accent)}.ob-card h2{margin:0 0 12px;font-size:30px;line-height:1.2;font-weight:700;letter-spacing:-.01em}.ob-body{margin:0;font-size:15px;line-height:1.7;color:var(--muted);max-width:30em}.ob-points{margin:20px 0 0;padding:0;list-style:none;display:grid;gap:10px}.ob-points li{position:relative;padding-left:18px;font-size:14px;line-height:1.5}.ob-points li::before{content:'';position:absolute;left:0;top:.55em;width:7px;height:7px;border-radius:50%;background:var(--accent)}.ob-visual{min-width:0}.ob-gallery{margin:0;display:grid;gap:10px}.ob-frame{position:relative;aspect-ratio:16/10;border-radius:12px;border:1px solid var(--line);overflow:hidden;background:var(--field)}.ob-frame img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;object-position:top left;opacity:0;transform:scale(1.03);transition:opacity .7s cubic-bezier(.2,.8,.2,1),transform 5s linear}.ob-frame img.ob-on{opacity:1;transform:none}.ob-gallery figcaption{display:flex;gap:10px;align-items:baseline;font-size:13px;min-height:20px}.ob-gallery figcaption b{font-weight:600}.ob-gallery figcaption span{color:var(--muted)}.ob-dots{display:flex;gap:6px}.ob-dots button{width:8px;height:8px;padding:0;border:0;border-radius:4px;background:var(--line);cursor:pointer;transition:width .36s cubic-bezier(.32,.72,0,1),background .2s}.ob-dots button[aria-selected=true]{width:22px;background:var(--accent)}.ob-choices{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:14px}.ob-choices.ob-two{grid-template-columns:repeat(2,minmax(0,1fr))}.ob-card .ob-choice{display:grid;justify-items:center;gap:12px;padding:14px;border:1.5px solid var(--line);border-radius:16px;background:transparent;color:var(--ink);font:inherit;cursor:pointer;scale:none!important;transition:border-color .24s,background .24s,transform .24s cubic-bezier(.32,.72,0,1)}.ob-card .ob-choice:hover{background:var(--field)}.ob-card .ob-choice:active{transform:scale(.98)}.ob-card .ob-choice[aria-pressed=true]{border-color:var(--accent);background:var(--field)}.ob-choice-label{font-size:14px;font-weight:500}.ob-mock{position:relative;display:block;width:100%;aspect-ratio:4/3;border-radius:10px;border:1px solid var(--line);overflow:hidden}.ob-mock b{position:absolute;inset:0 0 auto;height:18%}.ob-mock em{position:absolute;top:28%;width:38%;height:28%;border-radius:4px}.ob-mock em+em{left:auto;right:8%}.ob-mock em:first-of-type{left:8%}.ob-light{background:#f4f5f7}.ob-light b{background:#fff}.ob-light em{background:#e4e6ea}.ob-dark{background:#17171a}.ob-dark b{background:#232327}.ob-dark em{background:#2c2c32}.ob-system{background:linear-gradient(90deg,#f4f5f7 50%,#17171a 50%)}.ob-system b{background:linear-gradient(90deg,#fff 50%,#232327 50%)}.ob-system em:first-of-type{background:#e4e6ea}.ob-system em+em{background:#2c2c32}.ob-accent-stage{display:grid;gap:22px}.ob-accent-preview{display:grid;gap:18px;padding:22px;border-radius:16px;border:1px solid var(--line);background:var(--field)}.ob-tabs{display:flex;gap:22px;font-size:15px;color:var(--muted)}.ob-tab-on{color:var(--ink);font-weight:600;box-shadow:inset 0 -3px 0 var(--accent);padding-bottom:6px;transition:box-shadow .3s}.ob-bar{height:6px;border-radius:3px;background:var(--line);overflow:hidden}.ob-bar i{display:block;width:62%;height:100%;border-radius:3px;background:var(--accent);transition:background .3s}.ob-preview-row{display:flex;align-items:center;justify-content:space-between}.ob-fake-button{padding:8px 18px;border-radius:9px;background:var(--accent);color:#fff;font-size:13px;transition:background .3s}.ob-fake-switch{position:relative;width:44px;height:26px;border-radius:13px;background:var(--accent);transition:background .3s}.ob-fake-switch i{position:absolute;top:3px;right:3px;width:20px;height:20px;border-radius:50%;background:#fff}.ob-swatches{display:flex;gap:12px;flex-wrap:wrap}.ob-card .ob-swatch{width:36px;height:36px;padding:0;border-radius:50%;border:0;background:var(--c);cursor:pointer;scale:none!important;box-shadow:0 0 0 3px var(--bg),0 0 0 3px transparent;transition:box-shadow .24s,transform .24s cubic-bezier(.32,.72,0,1)}.ob-card .ob-swatch:hover{transform:scale(1.08)}.ob-card .ob-swatch[aria-pressed=true]{box-shadow:0 0 0 3px var(--bg),0 0 0 5px var(--c)}.ob-sample{display:grid;place-items:center;width:100%;aspect-ratio:4/3;border-radius:10px;background:var(--field);font-style:normal;font-size:26px;line-height:1.35;font-weight:700}.ob-demo{display:grid;place-items:center;width:100%;aspect-ratio:4/3;border-radius:10px;background:var(--field);font-style:normal;font-size:14px}.ob-demo span{padding:9px 22px;border-radius:10px;background:var(--accent);color:#fff;font-size:14px;font-weight:500}.ob-choice:hover .ob-demo-bounce span{animation:ob-bounce .52s cubic-bezier(.3,1.5,.5,1)}@keyframes ob-bounce{0%{transform:scale(1)}40%{transform:scale(1.06)}70%{transform:scale(.98)}100%{transform:scale(1)}}.ob-zoom-stage{display:grid;gap:22px}.ob-zoom-preview{display:flex;align-items:center;justify-content:space-between;gap:16px;padding:18px 20px;border-radius:16px;border:1px solid var(--line);background:var(--field);zoom:var(--z,1)}.ob-zoom-preview b{display:block;font-size:14px}.ob-zoom-preview small{display:block;margin-top:3px;font-size:12px;color:var(--muted)}.ob-zoom-preview .ob-fake-switch{flex:none}.ob-range{display:flex;align-items:center;gap:12px;font-size:13px;color:var(--muted)}.ob-range input{flex:1;accent-color:var(--accent)}.ob-range output{width:44px;text-align:right;font-variant-numeric:tabular-nums}.ob-chips{display:flex;flex-wrap:wrap;gap:10px;align-content:center}.ob-card .ob-chip{height:40px;padding:0 16px;border-radius:20px;border:1.5px solid var(--line);background:transparent;color:var(--muted);font:inherit;font-size:14px;cursor:pointer;scale:none!important;transition:border-color .24s,background .24s,color .24s}.ob-card .ob-chip[aria-pressed=true]{border-color:var(--accent);color:var(--ink);background:var(--field)}.ob-choices.ob-four{grid-template-columns:repeat(4,minmax(0,1fr))}.ob-grid{display:grid;grid-template-columns:repeat(var(--n),1fr);gap:4px;width:100%;aspect-ratio:4/3;padding:10px;box-sizing:border-box;border-radius:10px;background:var(--field)}.ob-grid b{border-radius:3px;background:var(--line)}.ob-page-preview{display:grid;gap:6px;padding:18px 20px;border-radius:16px;border:1px solid var(--line);background:var(--field);zoom:var(--p,1)}.ob-page-preview b{font-size:15px}.ob-page-preview small{font-size:12px;color:var(--muted)}.ob-icon{display:grid;place-items:center;width:100%;aspect-ratio:4/3;border-radius:10px;background:var(--field);font-style:normal;font-size:34px;color:var(--accent)}.ob-icon.ob-muted{color:var(--muted)}.ob-wave{display:flex;align-items:center;justify-content:center;gap:8px;width:100%;aspect-ratio:4/3;border-radius:10px;background:var(--field)}.ob-wave b{width:10px;border-radius:5px;background:var(--accent)}.ob-wave b:nth-child(1){height:20%}.ob-wave b:nth-child(2){height:70%}.ob-wave b:nth-child(3){height:30%}.ob-wave b:nth-child(4){height:85%}.ob-wave b:nth-child(5){height:15%}.ob-wave.ob-even b{height:42%!important}.ob-check{width:68px;height:68px;margin:0 auto 18px;border-radius:50%;display:grid;place-items:center;background:var(--accent)}.ob-check svg{width:34px;height:34px;fill:none;stroke:#fff;stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:24;stroke-dashoffset:24}.ob-final.ob-show .ob-check svg{animation:ob-draw .6s .3s cubic-bezier(.32,.72,0,1) forwards}@keyframes ob-draw{to{stroke-dashoffset:0}}.ob-foot{display:flex;align-items:center;gap:10px}.ob-gap{flex:1}.ob-card .ob-primary,.ob-card .ob-ghost{height:40px;padding:0 20px;border-radius:10px;font:inherit;font-size:14px;font-weight:500;cursor:pointer;scale:none!important;transition:background .2s,transform .16s cubic-bezier(.2,.8,.2,1)}.ob-card .ob-primary{border:0;background:var(--accent);color:#fff}.ob-card .ob-ghost{border:1px solid var(--line);background:transparent;color:var(--ink)}.ob-card .ob-primary:active,.ob-card .ob-ghost:active{transform:scale(.97)}.ob-card :is(button,input):focus-visible{outline:2px solid var(--accent);outline-offset:3px}@media (max-width:760px){.ob-card{padding:22px 20px 18px;height:calc(100vh - 32px)}.ob-step{grid-template-columns:1fr;align-content:start;overflow:auto;gap:20px}.ob-card h2{font-size:24px}.ob-choices{grid-template-columns:repeat(2,minmax(0,1fr))}}@media (prefers-reduced-motion:reduce){.ob-frame img,.ob-progress i,.ob-dots button,.ob-choice,.ob-swatch{transition:none}.ob-check svg{animation:none!important;stroke-dashoffset:0}.ob-choice:hover .ob-demo-bounce span{animation:none}}
@media(prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
.dialog main{--settings-close-top:34px;--settings-close-right:36px}.dialog #dismiss{top:calc(var(--settings-close-top) + .8px);right:var(--settings-close-right);width:28px;height:28px;padding:0;display:grid;place-items:center;line-height:0}.dialog #dismiss svg{display:block;width:16px;height:16px}
@media(max-width:1050px){.dialog main{--settings-close-top:30px;--settings-close-right:25px}}@media(max-width:620px),(max-height:480px){.dialog main{--settings-close-top:24px;--settings-close-right:18px}}.dialog[data-compact=true] main{--settings-close-top:24px;--settings-close-right:18px}
/* Compact, aligned header actions; account management uses an unboxed symbol. */
.header-right{gap:10px}.header-right :is(.favorites-wrap,.account-wrap){height:36px;display:flex;align-items:center;flex:0 0 36px}.header-right :is(.favorites,.messages,.watchlater,.account){width:36px;height:36px;min-width:36px;display:grid;place-items:center}.header-right :is(.favorites,.messages,.watchlater){padding:0;line-height:0}.header-right :is(.favorites,.messages,.watchlater)>svg{display:block;width:22px;height:22px;flex:none}.header-right .account .account-face{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:30px;height:30px}.header-right .account .account-pendant{inset:auto;left:50%;top:50%;transform:translate(-50%,-50%);width:40px;height:40px}.header-right .account .account-vip-badge{right:0;bottom:0}
:host([data-frost]) #chrome #account-card .account-switch{background:transparent!important;background-image:none!important;box-shadow:none!important;border:0!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;color:var(--muted)}:host([data-frost]) #chrome #account-card .account-switch:hover{color:var(--accent)}
/* Soft, borderless surfaces; transparent borders retain the existing control geometry. */
:host{--elevation-control:0 3px 10px #0003,0 0 9px #ffffff06;--elevation-panel:0 18px 48px #0005,0 0 22px #ffffff04;--surface-sheen:linear-gradient(#ffffff03,#ffffff03)}
:host([data-theme=light]){--elevation-control:0 3px 12px #2020270c,0 0 8px #ffffff80;--elevation-panel:0 18px 48px #20202720,0 0 20px #ffffff70;--surface-sheen:linear-gradient(#ffffff04,#ffffff04)}
:is(.dialog,.account-card,.favorites-panel,.search-panel,.account-manager){border-color:transparent!important}
:is(.dialog,.account-card,.favorites-panel,.search-panel){box-shadow:var(--elevation-panel)!important;background-image:var(--surface-sheen)}
:is(#settings-trigger,.upload,.account-switch,.account-manager-actions button,.video-link,.chip,.theme,.search input,#settings-query,.dialog select,.favorites-retry,.favorites-more){border-color:transparent!important;box-shadow:var(--elevation-control)!important;background-image:var(--surface-sheen)}
:is(.dialog aside,.favorites-folders,.favorites-heading,.account-manager,.dialog .row,.dialog .section-label,.window-actions){border-color:transparent!important}
.theme[aria-pressed=true] span{color:var(--accent);font-weight:600}
#chrome{border-bottom-color:transparent!important;box-shadow:0 5px 16px #00000010}

`;

const icon = (name) => {
  if(name==='sparkles')return ICON_SPARKLES;
  const more={header:'<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"/><path d="M3.5 9h17"/>',home:'<path d="M4 11 12 4.5 20 11"/><path d="M6.5 9.5V19h11V9.5"/>',play:'<circle cx="12" cy="12" r="8.5"/><path d="m10.2 8.6 5.2 3.4-5.2 3.4Z"/>',video:'<rect x="3" y="5.5" width="13" height="13" rx="2.5"/><path d="m16 10 5-3v10l-5-3"/>',community:'<path d="M4.5 6.5h15v9h-8l-4 3v-3h-3Z"/><path d="M8 10h8M8 12.5h5"/>',categories:'<rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.5"/>',blocklist:'<circle cx="12" cy="12" r="8.5"/><path d="m6 6 12 12"/>',mycomments:'<path d="M5 5.5h14a1.5 1.5 0 0 1 1.5 1.5v8a1.5 1.5 0 0 1-1.5 1.5H10l-4.5 3.5v-3.5H5A1.5 1.5 0 0 1 3.5 15V7A1.5 1.5 0 0 1 5 5.5Z"/>',window:'<rect x="3.5" y="5" width="17" height="14" rx="2.5"/><path d="M3.5 9h17"/>',general:'<path d="M4 7h9M17 7h3M4 12h3M11 12h9M4 17h11M19 17h1"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="17" r="2"/>',downloads:'<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5M5 19.5h14"/>',network:'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.4 2.6 3.5 5.4 3.5 8.5s-1.1 5.9-3.5 8.5c-2.4-2.6-3.5-5.4-3.5-8.5s1.1-5.9 3.5-8.5Z"/>',plugins:'<path d="m12 3.5 7.5 4.25v8.5L12 20.5l-7.5-4.25v-8.5Z"/><path d="M4.5 7.75 12 12l7.5-4.25M12 12v8.5"/>',feedback:'<rect x="3.5" y="5.5" width="17" height="13" rx="2"/><path d="m4 7 8 6 8-6"/>',about:'<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8h.01"/>',developer:'<path d="m8.5 8-4 4 4 4M15.5 8l4 4-4 4M13.5 6l-3 12"/>'};
  if(more[name])return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${more[name]}</svg>`;
  const paths={appearance:'<circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 0 0 16Z" fill="currentColor"/>',progress:'<path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="2"/><circle cx="16" cy="17" r="2"/>',clean:'<path d="m12 3 8 4v5c0 5-8 9-8 9s-8-4-8-9V7Z"/><path d="m8 12 3 3 5-6"/>',play:'<path d="m9 5 11 7-11 7Z"/>',plugins:'<path d="M8 3v5M16 3v5M5 8h14v4a7 7 0 0 1-14 0ZM12 19v3"/>',search:'<circle cx="10" cy="10" r="6"/><path d="m15 15 5 5"/>'};
  return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">${paths[name]||paths.play}</svg>`;
};
let proxyInfo=typeof RUNTIME==='undefined'?{}:{...RUNTIME};
function proxyState(next){
  if(next&&typeof next==='object')proxyInfo={...proxyInfo,...next};
  const el=shadow&&$('#proxy-status',shadow);
  if(el)el.textContent=proxyLine();
  const select=shadow&&$('#proxy-node',shadow);
  if(select&&Array.isArray(proxyInfo.nodes))fillProxyNodes(select);
}
// Text from outside the client (proxy node names and messages from a subscription) must never become markup.
const escapeHtml=value=>String(value??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function proxyLine(){
  if(proxyInfo.running)return `运行中 · 127.0.0.1:${proxyInfo.port||'—'} · 节点 ${proxyInfo.node||'自动'}${proxyInfo.message?' · '+proxyInfo.message:''}`;
  return proxyInfo.enabled?'已开启但未运行：'+(proxyInfo.message||'等待重启'):(proxyInfo.message||'已关闭，直连');
}
function proxyStatus(text){if(typeof RUNTIME!=='undefined')RUNTIME.proxyStatus=text;proxyInfo.message=text;proxyState();}
function fillProxyNodes(select){
  const nodes=Array.isArray(proxyInfo.nodes)?proxyInfo.nodes:[];
  const current=proxyInfo.node||PREFS.proxyNode||'';
  select.replaceChildren();
  if(!nodes.length){
    const option=document.createElement('option');option.value='';option.textContent='暂无节点';select.append(option);
  }else for(const name of nodes){
    const option=document.createElement('option');option.value=name;option.textContent=name;if(name===current)option.selected=true;select.append(option);
  }
  select.disabled=!nodes.length||!proxyInfo.running;
}
async function checkProxyRegion(){
  const out=shadow&&$('#proxy-region',shadow);if(!out)return;
  out.textContent='正在检测当前出口…';
  try{
    const response=await fetch('https://api.bilibili.com/x/web-interface/zone',{cache:'no-store'});
    const json=await response.json(),data=json.data||{};
    if(!response.ok||json.code!==0)throw Error('接口返回 '+json.code);
    const mainland=['中国','中国大陆'].includes(data.country);
    out.textContent=`当前出口：${data.country||'未知'}${data.city?' · '+data.city:''}${data.addr?' · '+data.addr:''} — ${mainland?'大陆出口；是否能播放仍受版权、账号权限等限制':'不能解锁“仅限中国大陆”的番剧'}`;
  }catch(e){out.textContent='检测失败：'+e.message+'（直连也可能被网站拒绝）';}
}
const tabs={appearance:['外观','appearance'],header:['顶栏','header'],home:['首页','home'],play:['播放','play'],video:['视频页','video'],community:['弹幕与观看记录','community'],clean:['页面净化','clean'],categories:['分区选择','categories'],blocklist:['拉黑管理','blocklist'],mycomments:['我的评论','mycomments'],window:['窗口','window'],general:['通用','general'],downloads:['下载任务','downloads'],network:['网络代理','network'],plugins:['扩展插件','plugins'],feedback:['反馈','feedback'],about:['关于与更新','about'],developer:['开发者','developer']};
// 侧栏按用途分组，组名是小标题
const TAB_SECTIONS=[['个性化',['appearance','header','home']],['播放',['play','video','community']],['内容',['clean','categories','blocklist','mycomments']],['窗口与工具',['window','general','downloads','network','plugins']],['支持',['feedback','about','developer']]];
// 这几页共用一份「个性化」内容，按分组拆到各自的页里（organizeSettings）
const LOOK_TABS=['appearance','home','window','general'];
if(NATIVE_PLATFORM!=='windows'){for(const tab of ['downloads','network','plugins'])delete tabs[tab];}

const toggle=(key,title,hint)=>`<div class="row"><label for="pref-${key}">${title}${hint?`<span class="hint">${hint}</span>`:''}</label><input id="pref-${key}" data-pref="${key}" type="checkbox" ${PREFS[key]?'checked':''}></div>`;
const range=(key,title,min,max,unit)=>`<div class="row"><label for="pref-${key}">${title}</label><div class="range"><input id="pref-${key}" type="range" data-pref="${key}" min="${min}" max="${max}" value="${PREFS[key]}"><output>${PREFS[key]}${unit}</output></div></div>`;
let clientUpdate={status:'idle',message:'尚未检查更新'};
let updateNoticeVersion='';
function confirmFullscreenMotion(input){
  if(!shadow||$('#motion-confirm',shadow))return;
  const previous=input||shadow.activeElement,layer=document.createElement('div');layer.id='motion-confirm';layer.className='update-notice-layer';
  layer.innerHTML='<section class="update-notice" role="alertdialog" aria-modal="true" aria-labelledby="motion-confirm-title" aria-describedby="motion-confirm-description"><h2 id="motion-confirm-title">开启实验性全屏动画？</h2><p id="motion-confirm-description">进出全屏时，视频会从原来的位置放大到全屏、退出时缩回原位。这个功能仍在测试：在部分电脑上或快速切换时，可能出现闪烁、画面跳动或动画不触发。随时可以在这里关闭。</p><div class="actions"><button type="button" id="motion-confirm-cancel" class="link">取消</button><button type="button" id="motion-confirm-apply" class="update-primary">仍然开启</button></div></section>';
  const close=()=>{layer.remove();previous?.focus?.();};
  $('#motion-confirm-cancel',layer).onclick=close;
  $('#motion-confirm-apply',layer).onclick=()=>{if(!layer.isConnected)return;close();update({experimentalFullscreenMotion:true});if(input)input.checked=true;};
  layer.addEventListener('click',event=>{if(event.target===layer)close();});
  layer.addEventListener('keydown',event=>{
    if(event.isComposing)return;
    if(event.key==='Escape'){event.preventDefault();event.stopPropagation();close();}
    if(event.key==='Tab'){event.preventDefault();event.stopPropagation();const buttons=$$('button',layer),i=buttons.indexOf(shadow.activeElement);buttons[(i+(event.shiftKey?-1:1)+buttons.length)%buttons.length].focus();}
  });
  shadow.append(layer);$('#motion-confirm-cancel',layer).focus();
}
// 任务管理器归组：先试 10 秒，画面正常并点了「保留」才写进设置；黑屏时什么都不用点，到点自己恢复
function tryTaskGroup(input){
  if(!shadow||$('#task-group-trial',shadow))return;if(input)input.checked=false;
  const layer=document.createElement('div');layer.id='task-group-trial';layer.className='update-notice-layer';let left=10;
  layer.innerHTML='<section class="update-notice" role="alertdialog" aria-modal="true" aria-labelledby="task-group-title" aria-describedby="task-group-text"><h2 id="task-group-title">画面正常吗？</h2><p id="task-group-text">WebView2 已经归到 Bili-Space 名下。个别电脑上画面可能变黑，什么都不用点，<b id="task-group-left">10</b> 秒后会自动恢复。</p><div class="actions"><button type="button" id="task-group-undo" class="link">恢复</button><button type="button" id="task-group-keep" class="update-primary">正常，保留</button></div></section>';
  const finish=keep=>{clearInterval(timer);layer.remove();reportChromeLayout();if(keep){update({taskGroup:true});if(input?.isConnected)input.checked=true;toast('已保留');}else native('task-group-trial',{on:false});};
  const timer=setInterval(()=>{left--;if(left<=0){finish(false);return;}$('#task-group-left',layer).textContent=String(left);},1000);
  $('#task-group-undo',layer).onclick=()=>finish(false);$('#task-group-keep',layer).onclick=()=>finish(true);
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();finish(false);}});
  shadow.append(layer);reportChromeLayout();native('task-group-trial',{on:true});$('#task-group-undo',layer).focus();
}
function showResetConfirmation(){
  if(!shadow||$('#reset-confirm',shadow))return;
  const previous=$('#reset',shadow)||shadow.activeElement,layer=document.createElement('div');layer.id='reset-confirm';layer.className='update-notice-layer';
  layer.innerHTML='<section class="update-notice" role="alertdialog" aria-modal="true" aria-labelledby="reset-confirm-title" aria-describedby="reset-confirm-description"><h2 id="reset-confirm-title">恢复默认设置？</h2><p id="reset-confirm-description">将重置主题、布局与播放偏好。</p><div class="actions"><button type="button" id="reset-confirm-cancel" class="link">取消</button><button type="button" id="reset-confirm-apply" class="update-primary">恢复默认</button></div></section>';
  const close=()=>{layer.remove();previous?.focus?.();};
  $('#reset-confirm-cancel',layer).onclick=close;
  $('#reset-confirm-apply',layer).onclick=()=>{if(!layer.isConnected)return;close();update({...DEFAULTS,categorySelection:DEFAULTS.categorySelection.slice(),onboardingSeen:true,onboarding10Seen:true,marketGuideSeen:true,lastWebSeen:true,whatsNewSeen:PREFS.whatsNewSeen});window.BiliCommunity44?.resetSettings();toast('已恢复默认设置');};
  layer.addEventListener('click',event=>{if(event.target===layer)close();});
  layer.addEventListener('keydown',event=>{
    if(event.isComposing)return;
    if(event.key==='Escape'){event.preventDefault();event.stopPropagation();close();}
    if(event.key==='Tab'){event.preventDefault();event.stopPropagation();const buttons=$$('button',layer),i=buttons.indexOf(shadow.activeElement);buttons[(i+(event.shiftKey?-1:1)+buttons.length)%buttons.length].focus();}
  });
  shadow.append(layer);$('#reset-confirm-cancel',layer).focus();
}
function showUpdateNotice(value){
  // Under the header layer the notice opens there, once; the page's hidden copy of the client stays quiet.
  if(CONTENT_VIEW||!shadow||!value.prompt||!value.available||value.ignored||value.required||value.version===updateNoticeVersion||$('#update-notice',shadow))return;
  updateNoticeVersion=value.version;const previous=shadow.activeElement,layer=document.createElement('div');layer.className='update-notice-layer';layer.id='update-notice';
  const dialog=document.createElement('section');dialog.className='update-notice';dialog.setAttribute('role','alertdialog');dialog.setAttribute('aria-modal','true');dialog.setAttribute('aria-labelledby','update-notice-title');
  const title=document.createElement('h2');title.id='update-notice-title';title.textContent='新版本 '+String(value.version||'')+' 已下载好';
  const notes=document.createElement('ul');for(const line of value.changelog||[]){const li=document.createElement('li');li.textContent=String(line);notes.append(li);}
  const actions=document.createElement('div');actions.className='actions';const close=()=>{layer.remove();previous?.focus?.();};
  // 稍后 (and Esc) leaves it to be installed when the client is next quit; nothing restarts on its own.
  const later=()=>{native('updates',{action:'later'});close();toast('退出客户端时自动安装，下次打开就是新版本');};
  const action=(label,kind,run)=>{const b=document.createElement('button');b.type='button';b.className=kind;b.textContent=label;b.onclick=run;actions.append(b);return b;};
  action('忽略此版本','link',()=>{native('updates',{action:'ignore'});close();});action('稍后','link',later);
  const primary=action('现在重启更新','update-primary',()=>{close();currentTab='about';openSettings();native('updates',{action:'install'});});
  dialog.append(title,notes,actions);layer.append(dialog);shadow.append(layer);primary.focus();
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();later();}else if(e.key==='Tab'){const buttons=$$('button',layer),i=buttons.indexOf(shadow.activeElement),next=(i+(e.shiftKey?-1:1)+buttons.length)%buttons.length;e.preventDefault();buttons[next].focus();}});
  native('updates',{action:'notice-shown',version:value.version});
}
// ---- Welcome tour: a showcase, then one setting per page with a live preview, then the way into Personalization.
// Shown once: a first install gets "欢迎", an update from an older version gets "大翻新" (and may keep everything as it is).
const ONBOARDING_SHOTS=[
  ['current-home.webp','全新的首页','顶栏、分区和推荐流重新设计，切换和展开都更跟手'],
  ['player.webp','专注的视频页','播放器、弹幕和推荐排得更清楚，看视频不被打扰'],
  ['pip.webp','画中画','缩成小窗边看边做别的事，弹幕也一起跟着'],
  ['settings-1.0.webp','重新排过的设置','按用途分好组，每一页分成几张卡片，找起来更快'],
  ['danmaku-list.webp','弹幕列表','看这个视频的全部弹幕，搜索、跳转、点赞都在这里']
];
const ONBOARDING_ACCENTS=[['#fb7299','B站粉'],['#00aeec','天蓝'],['#20b486','青绿'],['#8b6cf5','藕紫'],['#ff8a3d','橘橙'],['#e5484d','朱红']];
let onboardingTimer,onboardingTries=0;
function onboardingAsset(name){return (typeof RUNTIME!=='undefined'&&['macos','linux','ios'].includes(RUNTIME.platform)?'bili-space://assets/':'https://bili-space.local/')+'onboarding/'+name;}
// While the welcome tour is open the page behind it is blurred and dimmed (the tour lives in the header view, which
// cannot blur another view); closing it lets the blur go slowly so the configured client comes into view.
function tourBackdrop(on){if(CHROME_VIEW)return;const html=document.documentElement;if(on){html.classList.add('bs-tour-blur');return;}
  if(!html.classList.contains('bs-tour-blur'))return;html.classList.remove('bs-tour-blur');
  // An explicit animation, so the blur always runs down rather than snapping off.
  if(!matchMedia('(prefers-reduced-motion: reduce)').matches&&document.body)document.body.animate([{filter:'blur(26px) saturate(1.15) brightness(.78)'},{filter:'blur(0px) saturate(1) brightness(1)'}],{duration:1100,easing:'cubic-bezier(.32,.72,0,1)'});}
// 1.0 的大翻新：以前看过引导的老用户也再看一次（onboarding10Seen），里面加上了大翻新之后才有的选项
const onboardingDone=()=>!!PREFS.onboardingSeen&&!!PREFS.onboarding10Seen;
function scheduleOnboarding(delay=900){
  if(onboardingDone()||CONTENT_VIEW||typeof RUNTIME==='undefined')return;
  clearTimeout(onboardingTimer);onboardingTimer=setTimeout(()=>{
    if(onboardingDone()||!shadow||$('#onboarding',shadow))return;
    const page=String((CHROME_VIEW?chromeLocation:location.href)||'');
    const busy=!PREFS.languageChosen||$('#language-pick',shadow)||document.visibilityState!=='visible'||!/^https:\/\/[^/]*bilibili\.com\//.test(page)||$('#update-notice',shadow)||$('#settings:not([hidden])',shadow);
    if(busy){if(++onboardingTries<300)scheduleOnboarding(1000);return;}
    showOnboarding();
  },delay);
}
// Feedback: opened from the tray menu or Settings → About. The note goes to the project site, which mails it to the
// developer; an address is optional and only there so the developer can answer.
const FEEDBACK_KINDS=[['bug','遇到问题'],['idea','功能建议'],['other','其他']];
let feedbackBusy=false;
// 上次异常退出：打开反馈窗，把错误信息先填进去，用户补一句、点发送才会发出去
function offerCrashReport(info){if(!CHROME_VIEW||!info)return;const when=info.time?new Date(info.time*1000).toLocaleString():'';
  const text='客户端上次异常退出了。当时在做什么（比如刚启动、弹出了什么窗口）：\n\n\n—— 以下是自动附带的错误信息 ——\n'+[info.what,'阶段：'+info.stage,'版本：'+info.version,info.os,when].filter(Boolean).join('\n');
  try{localStorage.setItem('bs-feedback-draft',JSON.stringify({kind:'bug',text:text.slice(0,3900)}));}catch{}
  openFeedback();toast('客户端上次异常退出了，可以把错误信息发给开发者');}
function openFeedback(){
  if(!CHROME_VIEW||!shadow)return;if($('#feedback',shadow)){$('#feedback textarea',shadow)?.focus();return;}
  closeSettings();const previous=shadow.activeElement,layer=document.createElement('div');layer.id='feedback';layer.className='fb-layer';
  let draft={};try{draft=JSON.parse(localStorage.getItem('bs-feedback-draft')||'{}');}catch{}
  layer.innerHTML=`<form class="fb-card" role="dialog" aria-modal="true" aria-labelledby="fb-title" novalidate>
<header><h2 id="fb-title">反馈</h2><button type="button" class="fb-close" data-fb="close" aria-label="关闭"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></header>
<div class="fb-kinds" role="radiogroup" aria-label="类型">${FEEDBACK_KINDS.map(([v,t])=>`<button type="button" role="radio" data-kind="${v}" aria-checked="${(draft.kind||'bug')===v}">${t}</button>`).join('')}</div>
<label class="fb-field"><span>想说的话</span><textarea name="text" rows="6" maxlength="4000" required placeholder="遇到了什么、在哪个页面、怎么操作会出现……写得越具体越好">${escapeHtml(draft.text||'')}</textarea><small class="fb-count"></small></label>
<label class="fb-field"><span>邮箱（可选）</span><input name="email" type="email" maxlength="254" autocomplete="email" placeholder="name@example.com" value="${escapeHtml(draft.email||'')}"><small>不填也能提交，但开发者就没法回复你。</small></label>
<label class="fb-check"><input type="checkbox" name="diag" checked><span>附带版本号和系统信息（不含账号、Cookie 和浏览记录）</span></label>
<p class="fb-status" role="status" aria-live="polite"></p>
<footer><button type="button" class="fb-ghost" data-fb="close">取消</button><button type="submit" class="fb-primary">提交反馈</button></footer></form>`;
  shadow.append(layer);reportChromeLayout();
  const form=$('form',layer),text=$('textarea',form),email=$('input[name=email]',form),diag=$('input[name=diag]',form),count=$('.fb-count',form),status=$('.fb-status',form),send=$('.fb-primary',form);
  const kind=()=>$('[aria-checked=true]',form)?.dataset.kind||'other';
  const save=()=>{try{localStorage.setItem('bs-feedback-draft',JSON.stringify({kind:kind(),text:text.value,email:email.value}));}catch{}};
  const counted=()=>{count.textContent=`${text.value.length} / 4000`;};counted();
  const say=(message,tone='')=>{status.dataset.tone=tone;status.textContent=message;};
  // Both addresses unreachable: the note can still leave by hand.
  const offerCopy=()=>{if($('.fb-copy',form))return;const b=document.createElement('button');b.type='button';b.className='fb-ghost fb-copy';b.textContent='复制反馈内容';
    b.onclick=()=>{const kindLabel=FEEDBACK_KINDS.find(([v])=>v===kind())?.[1]||'';const textOut=['【Bili-Space 反馈 · '+kindLabel+' · v'+APP_META.version+'】',text.value.trim(),email.value.trim()?'邮箱：'+email.value.trim():''].filter(Boolean).join('\n');
      navigator.clipboard.writeText(textOut).then(()=>toast('已复制，可以粘贴发给开发者'),()=>toast('复制失败，请手动选中文字复制'));};
    $('footer',form).prepend(b);};
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches;
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:220,easing:'ease-out'});form.animate([{opacity:0,transform:'translateY(12px) scale(.98)'},{opacity:1,transform:'none'}],{duration:360,easing:'cubic-bezier(.32,.72,0,1)'});}
  const close=()=>{if(!layer.isConnected||layer.dataset.closing)return;layer.dataset.closing='1';const done=()=>{layer.remove();reportChromeLayout();previous?.focus?.();};
    if(still)done();else{form.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.98)'}],{duration:200,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:240,easing:'ease-in',fill:'forwards'}).onfinish=done;}};
  layer.addEventListener('click',e=>{if(e.target===layer||e.target.closest('[data-fb=close]')){close();return;}const k=e.target.closest('[data-kind]');if(k){$$('[data-kind]',form).forEach(b=>b.setAttribute('aria-checked',String(b===k)));save();}});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.stopPropagation();close();}});
  form.addEventListener('input',()=>{counted();save();say('');});
  form.addEventListener('submit',e=>{e.preventDefault();if(feedbackBusy)return;
    const note=text.value.trim(),mail=email.value.trim();
    if(note.length<4){say('再多写几个字吧。','error');text.focus();return;}
    if(mail&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)){say('邮箱格式好像不对，也可以留空。','error');email.focus();return;}
    feedbackBusy=true;send.disabled=true;send.textContent='正在发送…';say('');
    feedbackDone=result=>{feedbackBusy=false;send.disabled=false;send.textContent='提交反馈';
      if(result?.ok){try{localStorage.removeItem('bs-feedback-draft');}catch{}close();toast(mail?'已收到，开发者会通过邮箱回复你':'已收到，谢谢你的反馈');}
      else if(result?.message==='offline'){say('连不上反馈服务器。可以复制内容，换个方式发给开发者。','error');offerCopy();}
      else say(result?.message||'发送失败，请稍后再试。内容已保留。','error');};
    native('feedback',{kind:kind(),text:note,email:mail,diag:diag.checked,page:diag.checked?pageKind(chromeLocation||location):''});});
  requestAnimationFrame(()=>text.focus());
}
let feedbackDone=null;
function feedbackResult(result){if(!CHROME_VIEW)return;const done=feedbackDone;feedbackDone=null;done?.(result);}
// What's new: each release ships assets/whats-new/whats-new.json (and its pictures or clips) for its own version. The
// first launch of that version shows it once, after the welcome tour if that is still to come; Settings → About can
// show it again. Pages turn with the buttons, the dots or ←/→; × and Esc close it.
let whatsNewTimer=0,whatsNewTries=0;
// 不走缓存：更新后 WebView 缓存里可能还是上个版本的公告文件，读到旧版本号就会被当成「这版没有公告」直接跳过
function loadWhatsNew(){return fetch(localAsset('whats-new/whats-new.json'),{cache:'no-store'}).then(r=>r.ok?r.json():null).catch(()=>null);}
function scheduleWhatsNew(delay=1200){
  return; // 更新公告不再自动弹出（用户反馈每次更新都弹太烦）；版本号改成首页右下角淡淡显示
  if(CONTENT_VIEW||typeof RUNTIME==='undefined'||PREFS.whatsNewSeen===APP_META.version)return;
  clearTimeout(whatsNewTimer);whatsNewTimer=setTimeout(async()=>{
    if(PREFS.whatsNewSeen===APP_META.version||!shadow||$('#whats-new',shadow))return;
    const page=String((CHROME_VIEW?chromeLocation:location.href)||'');
    const busy=farewellDue()||!PREFS.languageChosen||$('#language-pick',shadow)||!onboardingDone()||$('#onboarding',shadow)||document.visibilityState!=='visible'||!/^https:\/\/[^/]*bilibili\.com\//.test(page)||$('#update-notice',shadow)||$('#settings:not([hidden])',shadow)||$('#feedback',shadow);
    if(busy){if(++whatsNewTries<300)scheduleWhatsNew(1000);return;}
    const data=await loadWhatsNew();
    // 读不到或版本对不上（还是旧文件）：这次先不弹，也不记成已读，过一会儿再试；只有这版确实没有公告内容才记成已读
    if(!data||data.version!==APP_META.version){if(++whatsNewTries<300)scheduleWhatsNew(3000);return;}
    if(!Array.isArray(data.slides)||!data.slides.length){update({whatsNewSeen:APP_META.version});scheduleShare();return;}
    showWhatsNew(data);
  },delay);
}
async function openWhatsNew(){const data=await loadWhatsNew();if(data?.slides?.length)showWhatsNew(data);else toast('这个版本没有更新公告');}
function showWhatsNew(data){
  if(!CHROME_VIEW||!shadow||$('#whats-new',shadow))return;
  const slides=data.slides.slice(0,12),last=slides.length-1,still=matchMedia('(prefers-reduced-motion: reduce)').matches;
  const media=item=>{const src=item.media?localAsset('whats-new/'+String(item.media).replace(/[^\w.-]/g,'')):'';if(!src)return '';
    return /\.(mp4|webm)$/i.test(src)?`<video src="${src}" muted loop playsinline preload="auto" aria-hidden="true"></video>`:`<img src="${src}" alt="" draggable="false">`;};
  const layer=document.createElement('div');layer.id='whats-new';layer.className='wn-layer';const previous=shadow.activeElement;
  layer.innerHTML=`<section class="wn-card" role="dialog" aria-modal="true" aria-labelledby="wn-title">
<header><div><p class="wn-eyebrow">${escapeHtml(data.eyebrow||('Bili-Space '+APP_META.version))}</p><h2 id="wn-title">${escapeHtml(data.title||'更新了什么')}</h2></div><button type="button" class="wn-close" data-wn="close" aria-label="关闭"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></header>
<div class="wn-stage">${slides.map((item,i)=>`<article class="wn-slide${i?'':' wn-show'}" data-slide="${i}" aria-hidden="${i?'true':'false'}">${media(item)?`<div class="wn-media">${media(item)}</div>`:Array.isArray(item.items)?`<ul class="wn-list">${item.items.slice(0,8).map(x=>`<li>${escapeHtml(x)}</li>`).join('')}</ul>`:''}<h3>${escapeHtml(item.title||'')}</h3>${item.text?`<p>${escapeHtml(item.text)}</p>`:''}</article>`).join('')}</div>
<footer><div class="wn-dots" role="tablist" aria-label="页面">${slides.map((_,i)=>`<button type="button" role="tab" data-wn-dot="${i}" aria-label="第 ${i+1} 页" aria-selected="${!i}"></button>`).join('')}</div><span class="wn-gap"></span><button type="button" class="wn-ghost" data-wn="back" hidden>上一页</button><button type="button" class="wn-primary" data-wn="next">${last?'下一页':'知道了'}</button></footer></section>`;
  shadow.append(layer);reportChromeLayout();
  const card=$('.wn-card',layer),items=$$('.wn-slide',layer),dots=$$('[data-wn-dot]',layer),back=$('[data-wn=back]',layer),next=$('[data-wn=next]',layer);
  let step=0,motions=[];
  const playMedia=()=>items.forEach((el,i)=>{const v=$('video',el);if(!v)return;if(i===step){v.currentTime=0;v.play().catch(()=>{});}else v.pause();});
  const render=()=>{dots.forEach((d,i)=>d.setAttribute('aria-selected',String(i===step)));back.hidden=step===0;next.textContent=step===last?'知道了':'下一页';items.forEach((el,i)=>el.setAttribute('aria-hidden',String(i!==step)));playMedia();};
  const go=to=>{
    if(to===step||to<0||to>last)return;const from=items[step],into=items[to],dir=to>step?1:-1;
    motions.forEach(m=>m.finish());motions=[];into.getAnimations({subtree:true}).forEach(m=>{if(!(m instanceof CSSAnimation))m.cancel();});
    step=to;into.classList.add('wn-show');render();
    if(still){from.classList.remove('wn-show');return;}
    const out=from.animate([{opacity:1,transform:'none'},{opacity:0,transform:`translateX(${-28*dir}px)`}],{duration:220,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});
    out.finished.then(()=>{if(items[step]!==from)from.classList.remove('wn-show');out.cancel();},()=>{});motions.push(out);
    [...into.children].forEach((part,k)=>motions.push(part.animate([{opacity:0,transform:`translateX(${36*dir}px)`},{opacity:1,transform:'none'}],{duration:440,delay:70+k*50,easing:'cubic-bezier(.32,.72,0,1)',fill:'backwards'})));
  };
  let closed=false;
  const close=()=>{if(closed)return;closed=true;update({whatsNewSeen:APP_META.version});scheduleShare();items.forEach(el=>$('video',el)?.pause());
    const done=()=>{layer.remove();reportChromeLayout();previous?.focus?.();};
    if(still)done();else{card.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.97)'}],{duration:220,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:280,easing:'ease-in',fill:'forwards'}).onfinish=done;}};
  layer.addEventListener('click',e=>{if(e.target===layer){close();return;}const a=e.target.closest('[data-wn]')?.dataset.wn;
    if(a==='close')close();else if(a==='back')go(step-1);else if(a==='next'){if(step<last)go(step+1);else close();}
    const dot=e.target.closest('[data-wn-dot]');if(dot)go(Number(dot.dataset.wnDot));});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close();}
    else if(e.key==='ArrowRight'){e.preventDefault();go(step+1);}else if(e.key==='ArrowLeft'){e.preventDefault();go(step-1);}
    else if(e.key==='Tab'){const f=$$('button:not([hidden])',card);const i=f.indexOf(shadow.activeElement);e.preventDefault();f[(i+(e.shiftKey?-1:1)+f.length)%f.length]?.focus();}});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:240,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(14px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:'cubic-bezier(.32,.72,0,1)'});}
  render();requestAnimationFrame(()=>next.focus({preventScroll:true}));
}
// Share: on a fresh install and on each new version, after the what's-new, one card asks to pass Bili-Space on to a
// friend (the copied text carries the download link). Shown once per version; Settings → About opens it any time.
const SHARE_TEXT='推荐一个 B 站电脑客户端 Bili-Space：保留官方播放器和弹幕，界面更清爽，还有内置下载、无边框画中画、200% 音量和一大堆自定义。免费下载：https://bili.gvqi.top';
let shareTimer=0;
function scheduleShare(delay=700){
  return; // 更新后不再弹「分享给一个朋友」（用户反馈每次更新都弹，太打扰）
  if(!CHROME_VIEW||PREFS.shareSeen===APP_META.version||PREFS.shareSeen==='never')return;
  clearTimeout(shareTimer);shareTimer=setTimeout(()=>{
    if(PREFS.shareSeen===APP_META.version||PREFS.shareSeen==='never'||!shadow)return;
    if(farewellDue()||$('#language-pick',shadow)||$('#whats-new',shadow)||$('#onboarding',shadow)||$('#settings:not([hidden])',shadow)||$('#feedback',shadow)||document.visibilityState!=='visible'){scheduleShare(1500);return;}
    showShare();
  },delay);
}
// The client copies the text (the same SHARE_TEXT, kept in main.cpp) and answers through shareCopied.
function shareCopied(ok){const b=shadow&&$('#share-card [data-share=copy]',shadow);if(!b)return;b.textContent=ok?'已复制，去发给好友吧':'复制失败，请手动选中上面的文字';if(ok)b.dataset.done='true';}
function showShare(){
  if(!CHROME_VIEW||!shadow||$('#share-card',shadow))return;
  if(PREFS.shareSeen!=='never')update({shareSeen:APP_META.version});
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches,previous=shadow.activeElement;
  const layer=document.createElement('div');layer.id='share-card';layer.className='wn-layer';
  layer.innerHTML=`<section class="wn-card share-card" role="dialog" aria-modal="true" aria-labelledby="share-title">
<header><div><p class="wn-eyebrow">喜欢 Bili-Space 吗</p><h2 id="share-title">分享给一个朋友吧</h2></div><button type="button" class="wn-close" data-share="close" aria-label="关闭"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></header>
<p class="share-lead">Bili-Space 是作者一个人在业余时间做的，没有广告，也不收费。你的一次分享，就是继续更新下去的最大动力。</p>
<blockquote class="share-text">${escapeHtml(SHARE_TEXT)}</blockquote>
<footer><button type="button" class="wn-ghost" data-share="star">去 GitHub 点个星</button><span class="wn-gap"></span><button type="button" class="wn-ghost" data-share="never">不再显示</button><button type="button" class="wn-ghost" data-share="close">以后再说</button><button type="button" class="wn-primary" data-share="copy">复制分享文案</button></footer></section>`;
  shadow.append(layer);reportChromeLayout();
  const card=$('.wn-card',layer),copy=$('[data-share=copy]',layer);let closed=false;
  const close=()=>{if(closed)return;closed=true;const done=()=>{layer.remove();reportChromeLayout();previous?.focus?.();};
    if(still)done();else{card.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.97)'}],{duration:220,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:260,easing:'ease-in',fill:'forwards'}).onfinish=done;}};
  layer.addEventListener('click',e=>{if(e.target===layer){close();return;}const a=e.target.closest('[data-share]')?.dataset.share;
    if(a==='close')close();
    else if(a==='never'){update({shareSeen:'never'});close();}
    else if(a==='star')native('open-external',{url:'https://github.com/GuqiGG/Bili-Space'});
    else if(a==='copy')native('copy-share');});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close();}
    else if(e.key==='Tab'){const f=$$('button',card);const i=f.indexOf(shadow.activeElement);e.preventDefault();f[(i+(e.shiftKey?-1:1)+f.length)%f.length]?.focus();}});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:240,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(14px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:'cubic-bezier(.32,.72,0,1)'});}
  requestAnimationFrame(()=>copy.focus({preventScroll:true}));
}
// Announcements from bili.gvqi.top/news (fetched by the client): each unseen item that fits this version, platform and
// date shows once, when nothing else is on screen. Text is escaped; links open in the default browser.
let newsItems=[],newsTimer=0;
function newerOrSame(a,b){const x=String(a).split('.').map(Number),y=String(b).split('.').map(Number);for(let i=0;i<Math.max(x.length,y.length);i++){const p=x[i]||0,q=y[i]||0;if(p!==q)return p>q;}return true;}
function acceptNews(items){if(!CHROME_VIEW||!Array.isArray(items))return;newsItems=items;scheduleNews(400);}
function pendingNews(){const seen=new Set(Array.isArray(PREFS.newsSeen)?PREFS.newsSeen:[]),today=new Date().toISOString().slice(0,10),platform=NATIVE_PLATFORM||'windows';
  return newsItems.find(n=>n&&!seen.has(n.id)&&(!n.minVersion||newerOrSame(APP_META.version,n.minVersion))&&(!n.maxVersion||newerOrSame(n.maxVersion,APP_META.version))&&(!n.until||today<=n.until)&&(!Array.isArray(n.platforms)||!n.platforms.length||n.platforms.includes(platform)));}
function scheduleNews(delay=1500){
  clearTimeout(newsTimer);newsTimer=setTimeout(()=>{
    const item=pendingNews();if(!item||!shadow||$('#news-card',shadow))return;
    if(farewellDue()||!PREFS.languageChosen||$('#language-pick',shadow)||!onboardingDone()||$('#onboarding',shadow)||$('#whats-new',shadow)||$('#share-card',shadow)||$('#settings:not([hidden])',shadow)||$('#feedback',shadow)||document.visibilityState!=='visible'){scheduleNews(3000);return;}
    showNews(item);
  },delay);
}
function showNews(item){
  update({newsSeen:[...(Array.isArray(PREFS.newsSeen)?PREFS.newsSeen:[]),item.id].slice(-100)});
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches,previous=shadow.activeElement;
  const layer=document.createElement('div');layer.id='news-card';layer.className='wn-layer';
  const link=item.link&&/^https:\/\//.test(item.link.url)?item.link:null;
  layer.innerHTML=`<section class="wn-card share-card" role="dialog" aria-modal="true" aria-labelledby="news-title">
<header><div><p class="wn-eyebrow">Bili-Space 公告</p><h2 id="news-title">${escapeHtml(item.title)}</h2></div><button type="button" class="wn-close" data-news="close" aria-label="关闭"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></header>
${item.text?`<p class="share-lead news-text">${escapeHtml(item.text)}</p>`:''}
<footer><span class="wn-gap"></span>${link?`<button type="button" class="wn-ghost" data-news="link">${escapeHtml(link.label||'查看详情')}</button>`:''}<button type="button" class="wn-primary" data-news="close">知道了</button></footer></section>`;
  shadow.append(layer);reportChromeLayout();
  const card=$('.wn-card',layer);let closed=false;
  const close=()=>{if(closed)return;closed=true;const done=()=>{layer.remove();reportChromeLayout();previous?.focus?.();scheduleNews();};
    if(still)done();else{card.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.97)'}],{duration:220,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:260,easing:'ease-in',fill:'forwards'}).onfinish=done;}};
  layer.addEventListener('click',e=>{if(e.target===layer){close();return;}const a=e.target.closest('[data-news]')?.dataset.news;
    if(a==='close')close();else if(a==='link'){native('open-external',{url:link.url});close();}});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close();}
    else if(e.key==='Tab'){const f=$$('button',card);const i=f.indexOf(shadow.activeElement);e.preventDefault();f[(i+(e.shiftKey?-1:1)+f.length)%f.length]?.focus();}});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:240,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(14px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:'cubic-bezier(.32,.72,0,1)'});}
  requestAnimationFrame(()=>$('.wn-primary',card)?.focus({preventScroll:true}));
}
function startNews(){if(!CHROME_VIEW)return;if(PREFS.officialVideoStyle)update({videoDock:false,officialVideoStyle:false});setTimeout(()=>native('crash-check'),4000);native('news');setInterval(()=>native('news'),3*3600*1000);}
// 精选: recommended videos one at a time over the home page, switched with the wheel, ↑/↓ or the side arrows, like the
// official desktop client's 精选. Each video is the real video page in a same-origin frame, reduced to its player, so
// Quality, danmaku and the account run in the original player. Only the next page is preloaded.
let swipe=null,memoryPressure=typeof RUNTIME!=='undefined'&&RUNTIME.memoryPressure===true;
function setMemoryPressure(low){
  if(memoryPressure===(low===true))return;
  memoryPressure=low===true;
  if(swipe)swipeEnsure();
}
swipeCurrentVideo=()=>swipe?swipeVideo(swipe.slots.get(swipe.index)):null;
const SWIPE_EASE='cubic-bezier(.32,.72,0,1)';
const swipeCookie=name=>(document.cookie.match(new RegExp('(?:^|;\\s*)'+name+'=([^;]+)'))||[])[1]||'';
const swipeCount=n=>{n=Number(n)||0;const lang=uiLanguage();if(!/^(zh|yue|lolcat)/.test(lang))try{return new Intl.NumberFormat(lang==='pt-BR'?'pt-BR':lang,{notation:'compact',maximumFractionDigits:1}).format(n);}catch{}return n>=1e8?(n/1e8).toFixed(1).replace(/\.0$/,'')+'亿':n>=1e4?(n/1e4).toFixed(1).replace(/\.0$/,'')+'万':String(n);};
async function swipeApi(url,body){
  const opt={credentials:'include'};
  if(body){opt.method='POST';opt.headers={'Content-Type':'application/x-www-form-urlencoded'};opt.body=new URLSearchParams({...body,csrf:swipeCookie('bili_jct')});}
  try{return await (await fetch(url,opt)).json();}catch{return null;}
}
function swipeMore(){
  const session=swipe;
  if(!session)return;
  if(!session.loading){
    const page=++session.page;
    session.loading=swipeApi(`https://api.bilibili.com/x/web-interface/index/top/feed/rcmd?ps=12&fresh_type=4&fresh_idx=${page}&fresh_idx_1h=${page}&brush=${page}`).then(j=>{
      const items=(j?.data?.item||[]).filter(it=>it.goto==='av'&&it.bvid);return typeof feedFilter==='undefined'?items:feedFilter.keep(items,{follow:false});
    }).then(items=>{
      if(swipe!==session)return;
      for(const it of items){if(it.goto!=='av'||!it.bvid||it.business_info||session.seen.has(it.bvid))continue;session.seen.add(it.bvid);session.list.push({bvid:it.bvid,aid:it.id,title:it.title,pic:it.pic,owner:it.owner||{},stat:it.stat||{}});}
      if(session.slots.size)swipeEnsure();
    }).finally(()=>{session.loading=null;}).then(()=>{
      // 过滤得太狠时一页可能一条不剩，接着要，最多连要 6 页
      if(swipe!==session||session.list.length>session.index+2||(session.dry=(session.dry||0)+1)>6)return;return swipeMore();
    }).then(()=>{session.dry=0;});
  }
  return session.loading;
}
// Bilibili's own toolbar icons (the video page's like, coin, favourite and share), and a reply bubble drawn to match.
const SWIPE_ACTIONS=[
  ['like','点赞（长按一键三连）',36,'M9.77234 30.8573V11.7471H7.54573C5.50932 11.7471 3.85742 13.3931 3.85742 15.425V27.1794C3.85742 29.2112 5.50932 30.8573 7.54573 30.8573H9.77234ZM11.9902 30.8573V11.7054C14.9897 10.627 16.6942 7.8853 17.1055 3.33591C17.2666 1.55463 18.9633 0.814421 20.5803 1.59505C22.1847 2.36964 23.243 4.32583 23.243 6.93947C23.243 8.50265 23.0478 10.1054 22.6582 11.7471H29.7324C31.7739 11.7471 33.4289 13.402 33.4289 15.4435C33.4289 15.7416 33.3928 16.0386 33.3215 16.328L30.9883 25.7957C30.2558 28.7683 27.5894 30.8573 24.528 30.8573H11.9911H11.9902Z'],
  ['coin','投币',28,'M14.045 25.5454C7.69377 25.5454 2.54504 20.3967 2.54504 14.0454C2.54504 7.69413 7.69377 2.54541 14.045 2.54541C20.3963 2.54541 25.545 7.69413 25.545 14.0454C25.545 17.0954 24.3334 20.0205 22.1768 22.1771C20.0201 24.3338 17.095 25.5454 14.045 25.5454ZM9.66202 6.81624H18.2761C18.825 6.81624 19.27 7.22183 19.27 7.72216C19.27 8.22248 18.825 8.62807 18.2761 8.62807H14.95V10.2903C17.989 10.4444 20.3766 12.9487 20.3855 15.9916V17.1995C20.3854 17.6997 19.9799 18.1052 19.4796 18.1052C18.9793 18.1052 18.5738 17.6997 18.5737 17.1995V15.9916C18.5667 13.9478 16.9882 12.2535 14.95 12.1022V20.5574C14.95 21.0577 14.5444 21.4633 14.0441 21.4633C13.5437 21.4633 13.1382 21.0577 13.1382 20.5574V12.1022C11.1 12.2535 9.52148 13.9478 9.51448 15.9916V17.1995C9.5144 17.6997 9.10883 18.1052 8.60856 18.1052C8.1083 18.1052 7.70273 17.6997 7.70265 17.1995V15.9916C7.71158 12.9487 10.0992 10.4444 13.1382 10.2903V8.62807H9.66202C9.11309 8.62807 8.66809 8.22248 8.66809 7.72216C8.66809 7.22183 9.11309 6.81624 9.66202 6.81624Z'],
  ['fav','收藏',28,'M19.8071 9.26152C18.7438 9.09915 17.7624 8.36846 17.3534 7.39421L15.4723 3.4972C14.8998 2.1982 13.1004 2.1982 12.4461 3.4972L10.6468 7.39421C10.1561 8.36846 9.25639 9.09915 8.19315 9.26152L3.94016 9.91102C2.63155 10.0734 2.05904 11.6972 3.04049 12.6714L6.23023 15.9189C6.96632 16.6496 7.29348 17.705 7.1299 18.7605L6.39381 23.307C6.14844 24.6872 7.62063 25.6614 8.84745 25.0119L12.4461 23.0634C13.4276 22.4951 14.6544 22.4951 15.6359 23.0634L19.2345 25.0119C20.4614 25.6614 21.8518 24.6872 21.6882 23.307L20.8703 18.7605C20.7051 17.705 21.0339 16.6496 21.77 15.9189L24.9597 12.6714C25.9412 11.6972 25.3687 10.0734 24.06 9.91102L19.8071 9.26152Z'],
  ['share','分享',28,'M12.6058 10.3326V5.44359C12.6058 4.64632 13.2718 4 14.0934 4C14.4423 4 14.78 4.11895 15.0476 4.33606L25.3847 12.7221C26.112 13.3121 26.2087 14.3626 25.6007 15.0684C25.5352 15.1443 25.463 15.2144 25.3847 15.2779L15.0476 23.6639C14.4173 24.1753 13.4791 24.094 12.9521 23.4823C12.7283 23.2226 12.6058 22.8949 12.6058 22.5564V18.053C7.59502 18.053 5.37116 19.9116 2.57197 23.5251C2.47607 23.6489 2.00031 23.7769 2.00031 23.2122C2.00031 16.2165 3.90102 10.3326 12.6058 10.3326Z'],
  ['reply','评论',28,'M6 3.5h16a3.5 3.5 0 0 1 3.5 3.5v10.5a3.5 3.5 0 0 1-3.5 3.5h-9.2l-5.6 4.1c-.66.48-1.6.01-1.6-.81V21A3.5 3.5 0 0 1 2.5 17.5V7A3.5 3.5 0 0 1 6 3.5Z']];
// The video page's own celebration animations (SVGA files) play over the buttons, with the page's own SVGA player
// (which only accepts a container made by its own document; it sizes and centres its canvas itself).
const SWIPE_SVGA_URLS={heart:'https://s1.hdslb.com/bfs/seed/jinkela/short/config/like_heart.svga',thumb:'https://s1.hdslb.com/bfs/seed/jinkela/short/config/like_thumb.svga',fireworks:'https://i0.hdslb.com/bfs/activity-plat/static/20210531/d10a0e2254670a43c49fc027b914ec9e/firework.svga'};
let swipeSvgaFiles=null;
function swipeSvgaKit(){
  const slot=swipe?.slots.get(swipe.index);let w,d;try{w=slot?.frame.contentWindow;d=slot?.frame.contentDocument;}catch{return null;}
  if(!w?.SVGA)return null;
  // The base like, coin and favourite animations ship inside the page's toolbar component.
  if(!swipeSvgaFiles&&d){let el=d.querySelector('.video-toolbar-left');while(el&&!el.__vue__)el=el.parentElement;
    for(let vm=el?.__vue__,k=0;vm&&k<8;vm=vm.$parent,k++){const x=vm.$data;if(x?.likeBase&&x.coinBase&&x.favBase){swipeSvgaFiles={like:x.likeBase,coin:x.coinBase,fav:x.favBase};break;}}}
  return {SVGA:w.SVGA,doc:d,files:{...SWIPE_SVGA_URLS,...swipeSvgaFiles}};
}
function swipeSvga(button,name,place='center'){
  if(swipeStill())return;const kit=swipeSvgaKit(),src=kit?.files[name];if(!src)return;
  const box=kit.doc.createElement('div');box.className='bs-swipe-svga '+place;$('.bs-swipe-icon',button).append(box);
  try{const player=new kit.SVGA.Player(box);player.loops=1;player.clearsAfterStop=true;player.onFinished(()=>box.remove());
    new kit.SVGA.Parser(box).load(src,item=>{if(!box.isConnected)return;player.setVideoItem(item);player.startAnimation();},()=>box.remove());}catch{box.remove();}
  setTimeout(()=>box.remove(),5000);
}
function swipePop(button){if(swipeStill())return;$('.bs-swipe-icon>svg:last-of-type',button)?.animate([{transform:'scale(1)'},{transform:'scale(.78)',offset:.3},{transform:'scale(1.18)',offset:.7},{transform:'scale(1)'}],{duration:420,easing:'cubic-bezier(.2,.8,.2,1)'});}
// Holding the like button fills a ring round like, coin and favourite, then sends 一键三连 like the video page does.
function swipeHold(e){
  const b=e.target.closest?.('[data-swipe=like]');if(!b||e.button!==0||!swipe)return;
  const actions=$('.bs-swipe-actions',swipe.ui);clearTimeout(swipe.holdTimer);
  swipe.holdTimer=setTimeout(()=>{actions.classList.add('charging');swipe.holdTimer=setTimeout(()=>{actions.classList.remove('charging');swipe.suppressClick=true;swipeTriple();},1300);},220);
  const stop=()=>{clearTimeout(swipe?.holdTimer);actions.classList.remove('charging');removeEventListener('pointerup',stop,true);b.removeEventListener('pointerleave',stop);};
  addEventListener('pointerup',stop,true);b.addEventListener('pointerleave',stop);
}
async function swipeTriple(){
  const item=swipe?.list[swipe.index];if(!item)return;if(!swipeCookie('DedeUserID')){toast('请先登录 B站');return;}
  const j=await swipeApi('https://api.bilibili.com/x/web-interface/archive/like/triple',{aid:item.aid});if(!swipe)return;
  if(j?.code!==0){toast(j?.message||'三连失败');return;}
  const d=j.data||{},ui=swipe.ui;
  for(const [k,ok] of [['like',d.like],['coin',d.coin],['fav',d.fav]]){if(!ok)continue;const b=$(`[data-swipe=${k}]`,ui);swipeMark(item,k,true);swipePop(b);swipeSvga(b,k);}
  if(d.like&&d.coin&&d.fav)swipeSvga($('[data-swipe=coin]',ui),'fireworks','top');
}
const SWIPE_FRAME_CSS=`html,body{overflow:hidden!important;background:#000!important}body *{visibility:hidden!important}
#bilibili-player,#bilibili-player *{visibility:visible!important}
#bilibili-player{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;margin:0!important;z-index:2147483646!important}
#bilibili-player .bpx-player-container,#bilibili-player .bpx-player-primary-area{width:100%!important;height:100%!important}
#bilibili-player .bpx-player-container{box-shadow:none!important}
/* 预加载的视频停在屏幕外，B 站以为页面滚过了播放器，会切进它自己的小窗：画面往左上偏、能被拖走，播放和暂停两个图标叠在中间。精选里不要小窗。 */
#bilibili-player .bpx-player-container[data-screen=mini]{position:relative!important;inset:auto!important;border-radius:0!important}
#bilibili-player [class*=bpx-player-mini-]{display:none!important}
.bs-gpu-canvas{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;pointer-events:none;z-index:2;background:#000}
.bpx-player-ending-panel,.bpx-player-ending-wrap,.bpx-player-toast-auto{display:none!important}
.bpx-player-sending-area,.bpx-player-control-wrap,.bpx-player-shadow-progress-area,.bpx-player-top-wrap,.bpx-player-dialog-wrap{display:none!important}
#bilibili-player .bpx-player-video-area{height:100%!important;width:100%!important}
#bilibili-player .bpx-player-video-wrap{width:100%!important;height:100%!important;left:0!important;right:0!important;margin:0!important;transform:none!important}
#bilibili-player .bpx-player-video-wrap video{width:100%!important;height:100%!important;object-fit:contain!important;left:0!important}
.bpx-player-state-wrap{display:none!important}
#bilibili-player{transform-origin:0 50%;transition:transform .46s cubic-bezier(.32,.72,0,1)}
html.bs-swipe-comments #bilibili-player{transform:scale(var(--bs-ck,.7))}
#commentapp,#commentapp *{visibility:visible!important}
#commentapp{position:fixed!important;top:0!important;right:0!important;bottom:0!important;left:auto!important;width:var(--bs-cw,400px)!important;max-width:none!important;margin:0!important;padding:16px 20px 24px 20px!important;box-sizing:border-box!important;overflow-y:auto!important;overscroll-behavior:contain;background:var(--bg1,#fff)!important;z-index:2147483647!important;transform:translateX(100%);transition:transform .46s cubic-bezier(.32,.72,0,1);scrollbar-width:thin}
html.bs-swipe-comments #commentapp{transform:none}
body>:is(bili-photoswipe,bili-modal,bili-comment-picture-goods-overlay,bili-comments-webview,bili-emoji-picker,bili-comment-menu,bili-popover,bili-tooltip),body>:is(bili-photoswipe,bili-modal,bili-comment-picture-goods-overlay,bili-comments-webview,bili-emoji-picker,bili-comment-menu,bili-popover,bili-tooltip) *{visibility:visible!important}
body>:is(bili-photoswipe,bili-modal,bili-comment-picture-goods-overlay,bili-comments-webview){position:fixed;z-index:2147483647!important}
#commentapp{font-family:var(--bs-cfont)!important}
.bpx-player-state-wrap{left:50%!important;top:50%!important;right:auto!important;bottom:auto!important;transform:translate(-50%,-50%) scale(1.25)!important;pointer-events:none!important}
.bpx-player-container:not(.bpx-state-paused) .bpx-player-state-wrap{display:none!important}
/* B 站自己的暂停类会和视频真实状态对不上（预加载时被直接暂停过），所以只在视频真的停着时才给看暂停图标 */
html:not(.bs-really-paused) .bpx-player-state-wrap{display:none!important}`;
const ACCESSIBLE_CC_CSS=`
.bs-cc-picker:not([hidden]){position:absolute;top:52px;left:12px;z-index:72;display:flex;align-items:center;color:#fff;background:#171719ed;border:1px solid #fff8;border-radius:8px;font:600 14px/1.4 system-ui,sans-serif}
.bs-cc-picker span{padding-inline-start:8px;pointer-events:none}
.bs-cc-picker select{max-width:150px;min-height:36px;padding:0 6px;color:inherit;background:none;border:0;border-radius:0 8px 8px 0;font:inherit;color-scheme:dark}
.bs-cc-picker select:focus-visible{outline:2px solid #fff;outline-offset:2px}
.bs-cc-picker select:disabled{opacity:1;color:#ddd}
.bs-cc-picker[hidden]{display:none!important}`;
let accessibleCc;
// Inspect only the official subtitle panel, ignoring its collapsed popup and Featured's hidden toolbar.
function officialCcAvailable(item,panel){
  for(let el=item;el&&el!==panel;el=el.parentElement){
    if(el.matches('.bpx-player-ctrl-subtitle-box'))break;
    if(el.matches('[hidden],[disabled],[aria-disabled="true"]')||el.style.display==='none')return false;
  }
  return !!item;
}
function officialCcChoices(panel){
  if(!panel)return {choices:[],current:''};
  const active=item=>item.matches('.bpx-state-active');
  const choices=[];
  const off=panel.querySelector('.bpx-player-ctrl-subtitle-close-switch');
  const canClose=officialCcAvailable(off,panel);
  if(canClose)choices.push({value:'off',label:'关闭字幕',item:off,active:active(off)});
  for(const item of panel.querySelectorAll('.bpx-player-ctrl-subtitle-major-inner .bpx-player-ctrl-subtitle-language-item[data-lan]')){
    const label=item.querySelector('.bpx-player-ctrl-subtitle-language-item-text')?.textContent.trim();
    if(label&&officialCcAvailable(item,panel))choices.push({value:'track:'+item.dataset.lan,label,item,active:active(item)});
  }
  if(!choices.some(choice=>choice.value!=='off'))return {choices:[],current:''};
  return {choices,current:choices.find(choice=>choice.active)?.value||''};
}
function renderAccessibleCc(cc){
  const {select,panel}=cc;
  const {choices,current}=officialCcChoices(panel);
  const options=choices.length?choices:[{value:'',label:'暂无字幕'}];
  if(choices.length&&!current&&!choices.some(choice=>choice.value==='off')){
    options.unshift({value:'',label:'字幕（CC）'});
  }
  const signature=JSON.stringify(options.map(({value,label})=>[value,label]));
  if(cc.signature!==signature){
    cc.signature=signature;
    select.replaceChildren(...options.map(({value,label})=>{
      const option=select.ownerDocument.createElement('option');
      option.value=value;option.textContent=label;
      if(value.startsWith('track:'))option.dataset.i18nSkip='';
      option.disabled=value==='';
      return option;
    }));
  }
  select.disabled=!choices.length;
  const value=current||(choices.some(choice=>choice.value==='off')?'off':'');
  if(select.value!==value)select.value=value;
}
function syncAccessibleCc(slot=swipe?.slots.get(swipe.index)){
  const enabled=PAGE_VIEW&&PREFS.accessibleCc===true;
  const doc=enabled?(swipe?slot?.doc:pageKind()==='video'?document:null):null;
  const root=doc?.querySelector('#bilibili-player');
  const player=root?.querySelector('.bpx-player-container')||root;
  if(accessibleCc?.player!==player){
    accessibleCc?.observer.disconnect();accessibleCc?.element.remove();accessibleCc=null;
  }
  if(!player)return;
  if(!accessibleCc){
    if(!doc.getElementById('bs-cc-style')){
      const style=doc.createElement('style');style.id='bs-cc-style';style.textContent=ACCESSIBLE_CC_CSS;
      doc.head?.append(style);
    }
    const element=doc.createElement('div');element.className='bs-cc-picker';
    element.innerHTML='<span aria-hidden="true">CC</span><select aria-label="字幕（CC）"></select>';
    const select=element.querySelector('select');
    const cc=accessibleCc={player,element,select,observer:new MutationObserver(()=>renderAccessibleCc(cc))};
    select.addEventListener('change',()=>{
      const panel=player.querySelector('.bpx-player-ctrl-subtitle');
      if(cc.panel===panel)officialCcChoices(panel).choices.find(choice=>choice.value===select.value)?.item.click();
      syncAccessibleCc();
    });
    for(const type of ['keydown','keyup','keypress'])select.addEventListener(type,event=>{
      if(!event.ctrlKey&&!event.altKey&&!event.metaKey)event.stopPropagation();
    });
    player.append(element);watchI18n(select);
  }
  const cc=accessibleCc,panel=player.querySelector('.bpx-player-ctrl-subtitle');
  const hidden=!!swipe?.layer.classList.contains('clean');
  if(cc.element.hidden!==hidden)cc.element.hidden=hidden;
  if(cc.panel===panel)return;
  cc.observer.disconnect();cc.panel=panel;
  if(panel)cc.observer.observe(panel,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['class','style','hidden','disabled','aria-disabled','data-lan']});
  renderAccessibleCc(cc);
}
function swipeQualityOptions(doc){
  return [...doc.querySelectorAll('.bpx-player-ctrl-quality-menu-item[data-value]')].flatMap(item=>{
    const value=item.getAttribute('data-value'),label=item.textContent.trim();
    if(!/^\d+$/.test(value)||!label||item.matches('[disabled],[aria-disabled="true"],.bpx-player-ctrl-quality-menu-item-disabled'))return [];
    return [{item,value,label}];
  });
}
function swipeSyncQuality(slot){
  const select=$('.bs-swipe-quality',swipe.ui),enabled=PREFS.swipeQualityControls===true;
  select.hidden=!enabled;
  if(!enabled&&!swipe.dataSaver)return;
  const options=slot.doc?swipeQualityOptions(slot.doc):[];
  let current='';
  try{current=String(slot.frame.contentWindow.player?.getQuality?.()?.newQ??'');}catch{}
  if(swipe.dataSaver&&!slot.saverApplied){
    const low=options.filter(({value})=>Number(value)>0&&Number(value)<=32).sort((a,b)=>Number(b.value)-Number(a.value))[0];
    if(low){slot.saverApplied=true;if(current!==low.value)low.item.click();}
  }
  if(!enabled)return;
  select.disabled=!options.length;
  if(select.disabled){if(select.options.length!==1||select.options[0].value!=='')select.replaceChildren(new Option('清晰度',''));}
  else if(select.options.length!==options.length||options.some(({value,label},i)=>select.options[i]?.value!==value||select.options[i]?.text!==label)){
    select.replaceChildren(...options.map(({value,label})=>new Option(label,value)));
  }
  const active=options.find(({item})=>item.matches('.bpx-player-ctrl-quality-menu-item-active,[aria-selected="true"],.bpx-state-active'));
  const selected=options.find(({value})=>value===current)||active;
  if(selected&&select.value!==selected.value)select.value=selected.value;
}
function swipeCloseQuality(){
  const select=$('.bs-swipe-quality',swipe.ui);
  if(document.activeElement===select)swipe.layer.focus({preventScroll:true});
}
function swipeVideo(slot){try{return slot?.frame.contentDocument?.querySelector('#bilibili-player video,video')||null;}catch{return null;}}
function swipeSlot(i){
  const item=swipe.list[i],el=document.createElement('div');el.className='bs-swipe-slot';
  el.innerHTML=`<img class="bs-swipe-cover" alt="" referrerpolicy="no-referrer" src="${escapeHtml((item.pic||'').replace(/^http:/,'https:'))}@1280w_720h_1c.webp"><div class="bs-swipe-wait">${ICON_TV}<p>你感兴趣的视频都在 B 站</p></div>`;
  const frame=document.createElement('iframe');frame.allow='autoplay; fullscreen; picture-in-picture; clipboard-write';frame.setAttribute('allowfullscreen','');
  frame.src=`https://www.bilibili.com/video/${item.bvid}/`;el.append(frame);
  const slot={i,el,frame,ready:false,styled:false,wired:false};
  // A click can focus the frame as soon as it loads, before the player polling tick.
  const wire=()=>{
    let doc;try{doc=frame.contentDocument;}catch{return;}
    if(!doc?.documentElement||doc.location.href==='about:blank')return;
    if(slot.doc!==doc){slot.doc=doc;slot.styled=false;slot.wired=false;slot.saverApplied=false;
      // The page's own autoplay stays paused until the preloaded slot becomes current.
      try{const proto=frame.contentWindow.HTMLMediaElement.prototype,play=proto.play;proto.play=function(){return swipe&&swipe.slots.get(swipe.index)!==slot?Promise.resolve():play.call(this);};
      doc.addEventListener('play',()=>{if(swipe?.away&&swipe.slots.get(swipe.index)===slot){swipe.resumeOnShow=true;setTimeout(()=>swipePlay(slot,false));}},true);}catch{}
    }
    if(!slot.wired&&doc.body){slot.wired=true;swipeWireFrame(slot,frame.contentWindow,doc);}
    return doc;
  };
  frame.addEventListener('load',wire);
  // Until the page is reduced to its player and showing a picture, the cover stands in.
  slot.timer=setInterval(()=>{
    // Hidden, ready pages do not need DOM polling. The next video only needs an occasional check.
    if(slot.ready&&slot.wired&&swipe){
      if(swipe.away)return;
      if(swipe.slots.get(swipe.index)!==slot&&(slot.idle=(slot.idle||0)+1)%4)return;
    }
    const doc=wire();if(!doc)return;
    if(!slot.styled&&doc.head){const s=doc.createElement('style');s.id='bs-swipe-frame';s.textContent=SWIPE_FRAME_CSS;doc.head.append(s);slot.styled=true;}
    else if(slot.styled&&!doc.getElementById('bs-swipe-frame')&&doc.head){const s=doc.createElement('style');s.id='bs-swipe-frame';s.textContent=SWIPE_FRAME_CSS;doc.head.append(s);}
    const current=swipe?.slots.get(swipe.index)===slot;
    if(current){swipeSyncQuality(slot);syncAccessibleCc(slot);}
    const v=swipeVideo(slot);if(!v)return;
    if(!v.dataset.bsSwipe){
      v.dataset.bsSwipe='1';
      const syncRate=()=>{if(swipe?.slots.get(swipe.index)===slot)syncFixedPlaybackRate(v,swipeKeyHeld===v);};
      for(const type of ['loadedmetadata','playing','ratechange'])v.addEventListener(type,syncRate);
      syncRate();v.addEventListener('ended',()=>{if(swipe&&swipe.slots.get(swipe.index)===slot)swipeGo(1);});v.addEventListener('play',()=>{if(swipe&&swipe.slots.get(swipe.index)!==slot)v.pause();});{const mark=()=>doc.documentElement.classList.toggle('bs-really-paused',v.paused&&!v.ended);for(const t of ['play','playing','pause','emptied','loadstart'])v.addEventListener(t,mark);mark();}}
    if(swipe.slots.get(swipe.index)===slot)swipeLeaveMini(slot);
    if(swipe.slots.get(swipe.index)===slot){if(!v.paused)markIfWatched(item.bvid,v);swipeProgress();swipeSyncDanmakuToggle();if(swipe.comments&&(slot.tick=(slot.tick||0)+1)%4===0){swipeStyleComments(doc);filterComments(doc.querySelector('#commentapp bili-comments'));}}
    if(swipe.slots.get(swipe.index)!==slot){if(!v.paused)v.pause();slot.preloaded=true;}
    else if(!slot.started&&v.readyState>=2){
      slot.started=true;
      if(Number.isFinite(item.resumeAt)&&item.resumeAt>0&&item.resumeAt<v.duration)v.currentTime=item.resumeAt;
      else if(slot.preloaded&&v.currentTime<3)v.currentTime=0;
      swipePlay(slot,true);
      if(PREFS.fiMode!=='off'||ownSr())startEnhancer();
    }
    if(!slot.ready&&v.readyState>=2&&slot.styled){slot.ready=true;el.classList.add('ready');}
  },120);
  return slot;
}
// 样式只管住画面；小窗状态里 B 站还会收起弹幕和字幕，所以轮到这一条时把播放器请回普通模式（它偶尔会再切一次，隔一秒再看）。
function swipeLeaveMini(slot){
  const win=slot.frame.contentWindow,box=slot.doc?.querySelector('.bpx-player-container'),now=performance.now();
  if(box?.dataset.screen!=='mini'||now-(slot.miniAt||0)<1000)return;
  slot.miniAt=now;try{win.player?.requestStatue?.(0);}catch{}
}
// 手机和平板上手指上下一划就换视频（往上是下一条），轻点还是暂停/播放；评论区里、按钮和输入框上的手势不管。
function swipeTouch(target,skip){let y0=null,x0=0,at=0;
  target.addEventListener('touchstart',e=>{if(e.touches.length!==1||skip(e)){y0=null;return;}y0=e.touches[0].clientY;x0=e.touches[0].clientX;at=performance.now();},{passive:true,capture:true});
  target.addEventListener('touchmove',e=>{if(y0!==null&&e.cancelable)e.preventDefault();},{passive:false,capture:true});
  target.addEventListener('touchend',e=>{if(y0===null)return;const p=e.changedTouches[0],dy=p.clientY-y0,dx=p.clientX-x0;y0=null;
    if(Math.abs(dy)>60&&Math.abs(dy)>Math.abs(dx)*1.5&&performance.now()-at<900){if(e.cancelable)e.preventDefault();swipeGo(dy<0?1:-1);}},{passive:false,capture:true});}
// Wheel, ↑/↓ and Esc reach the frame first; they switch videos instead of scrolling the hidden page or changing volume.
function swipeWireFrame(slot,win,doc){
  installCommentImageMenu(doc,()=>!!swipe?.comments&&swipe.slots.get(swipe.index)===slot);
  const inPanel=e=>!!swipe?.comments&&e.composedPath().some(n=>n.id==='commentapp');
  for(const t of ['pointermove','pointerdown','keydown'])doc.addEventListener(t,()=>{if(swipe?.slots.get(swipe.index)===slot)swipeWake();},{passive:true,capture:true});
  doc.addEventListener('click',e=>{if(e.button!==0||swipe?.slots.get(swipe.index)!==slot||!e.target?.closest?.('.bpx-player-video-area')||inPanel(e))return;e.preventDefault();e.stopImmediatePropagation();swipeTogglePlay();},true);
  win.addEventListener('wheel',e=>{if(inPanel(e)||e.target?.closest?.('.bs-cc-picker')||swipe?.slots.get(swipe.index)!==slot)return;e.preventDefault();swipeWake();swipeWheel(e);},{passive:false,capture:true});
  swipeTouch(doc,e=>inPanel(e)||swipe?.slots.get(swipe.index)!==slot||swipeTyping(e));
  win.addEventListener('keydown',e=>{
    if(swipe?.slots.get(swipe.index)===slot)swipeHandleKey(e,inPanel(e),doc.fullscreenElement);
  },true);
  win.addEventListener('keyup',e=>{
    if(swipe?.slots.get(swipe.index)===slot)swipeReleaseKey(e,inPanel(e));
  },true);
  win.addEventListener('blur',()=>{if(swipe?.slots.get(swipe.index)===slot)swipeEndSeek('page');});
}
function swipeWheel(e){if(!swipe||Math.abs(e.deltaY)<20)return;const now=performance.now();if(now-swipe.wheelAt<480)return;swipe.wheelAt=now;swipeGo(e.deltaY>0?1:-1);}
// Each preloaded frame is a whole video page; resizing them on every step of a window drag made dragging crawl. They keep
// their size (in px) until the drag has stopped for a moment; only the current one stretches with the window.
function swipeFreeze(){if(!swipe)return;swipe.layer.style.setProperty('--bs-fw',innerWidth+'px');swipe.layer.style.setProperty('--bs-fh',innerHeight+'px');}
function swipeResized(){if(!swipe)return;clearTimeout(swipe.resizeTimer);swipe.resizeTimer=setTimeout(swipeFreeze,350);}
// Pages off screen are parked (not rendered, so their players and animations do no drawing work); the one sliding in is
// unparked before the slide, the one sliding out is parked after it.
function swipePark(){if(!swipe||swipe.moving)return;for(const [i,slot] of swipe.slots)slot.el.classList.toggle('parked',i!==swipe.index);}
function swipePlace(animate){
  for(const [i,slot] of swipe.slots){slot.el.classList.toggle('current',i===swipe.index);slot.frame.tabIndex=i===swipe.index?0:-1;if(i===swipe.index)slot.el.classList.remove('parked');const y=(i-swipe.index)*100;slot.el.style.transition=animate?`transform .46s ${SWIPE_EASE}`:'none';slot.el.style.transform=`translate3d(0,${y}%,0)`;}
}
async function swipeGo(step){
  const session=swipe;if(!session||session.moving)return;
  const from=session.index,to=from+step;if(to<0)return;
  if(to>=session.list.length-4&&(!session.dataSaver||to>=session.list.length))swipeMore();
  if(to>=session.list.length){await session.loading;if(swipe!==session||session.moving||session.index!==from||to>=session.list.length)return;}
  const old=session.slots.get(from),ov=swipeVideo(old);
  if(session.comments)swipeComments(false);
  swipeEndSeek();swipeCloseQuality();
  if(document.activeElement===old?.frame&&document.hasFocus())session.layer.focus({preventScroll:true});
  if(old)old.frame.tabIndex=-1;
  const quality=$('.bs-swipe-quality',session.ui);quality.disabled=true;quality.replaceChildren(new Option('清晰度',''));
  session.moving=true;session.outgoing=from;
  if(ov){if(Number.isFinite(ov.currentTime)&&!ov.ended)session.list[from].resumeAt=ov.currentTime;else delete session.list[from].resumeAt;if(!ov.paused)ov.pause();}
  session.index=to;
  swipeEnsure();swipeApplyPreferences();swipeRenderInfo();
  const finish=()=>{if(swipe!==session)return;session.moving=false;session.outgoing=null;swipeEnsure();swipePark();const cur=session.slots.get(to);if(cur?.ready)swipePlay(cur,true);};
  if(swipeStill()){swipePlace(false);finish();}
  else requestAnimationFrame(()=>{if(swipe!==session)return;swipePlace(true);setTimeout(finish,470);});
}
// Keep at most two full pages: current + next, or current + outgoing during the slide.
function swipeEnsure(){
  const session=swipe,{index,slots,dataSaver,away,moving,outgoing}=session;
  const indices=[index];
  if(!dataSaver&&!away&&!document.hidden&&!memoryPressure){
    const neighbour=moving?outgoing:index+1;
    if(neighbour!=null&&neighbour>=0&&neighbour<session.list.length)indices.push(neighbour);
  }
  for(const [i,slot] of slots){
    if(indices.includes(i))continue;
    swipeDropSlot(slot);slots.delete(i);
  }
  for(const i of indices){if(i<0||i>=session.list.length||slots.has(i))continue;const s=swipeSlot(i);s.frame.tabIndex=i===index?0:-1;s.el.style.transform=`translate3d(0,${(i-index)*100}%,0)`;if(i!==index&&!session.moving)s.el.classList.add('parked');session.track.append(s.el);slots.set(i,s);}
}
function swipeDropSlot(slot){
  if(gpu&&gpu.video===swipeVideo(slot)){gpu.stop();gpu=interpolator=null;}
  clearInterval(slot.timer);slot.el.remove();
}
function swipeApplyPreferences(){
  if(!swipe)return;
  const saver=PREFS.swipeDataSaver===true;
  if(swipe.dataSaver!==saver){
    swipe.dataSaver=saver;
    swipeEnsure();
    const slot=swipe.slots.get(swipe.index);if(slot)slot.saverApplied=false;
  }
  const slot=swipe.slots.get(swipe.index),enabled=PREFS.swipeQualityControls===true;
  if(!enabled)swipeCloseQuality();
  $('.bs-swipe-quality',swipe.ui).hidden=!enabled;
  if(slot)swipeSyncQuality(slot);
  syncAccessibleCc(slot);
  const video=swipeVideo(slot);if(video)syncFixedPlaybackRate(video,swipeKeyHeld===video);
}
async function swipeRenderInfo(){
  const item=swipe.list[swipe.index];if(!item)return;const ui=swipe.ui,token=item.bvid;ui.dataset.bvid=token;
  const o=item.owner,s=item.stat;
  $('.bs-swipe-owner',ui).innerHTML=`<img alt="" referrerpolicy="no-referrer" src="${escapeHtml((o.face||'').replace(/^http:/,'https:'))}@80w_80h_1c.webp"><div><p><b>${escapeHtml(o.name||'')}</b><button type="button" data-swipe="follow" class="bs-swipe-follow">+ 关注</button></p><small class="bs-swipe-fans"></small></div>`;
  $('.bs-swipe-title',ui).innerHTML=`<span>${escapeHtml(item.title||'')}</span><button type="button" data-swipe="more" aria-label="展开简介"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m7 10 5 5 5-5"/></svg></button>`;
  $('.bs-swipe-desc',ui).textContent='';ui.classList.remove('expanded');$('.bs-swipe-season',ui).hidden=true;
  item.counts||={like:s.like,coin:s.coin,fav:s.favorite,share:s.share,reply:s.reply??s.danmaku};
  for(const k of Object.keys(item.counts)){const b=$(`[data-swipe=${k}]`,ui);b.classList.toggle('on',!!item.on?.[k]);swipeShowCount(item,k);}
  $('.bs-swipe-follow',ui).hidden=!!item.following;
  const [view,rel]=await Promise.all([swipeApi('https://api.bilibili.com/x/web-interface/view?bvid='+token),swipeApi('https://api.bilibili.com/x/web-interface/archive/relation?bvid='+token)]);
  if(!swipe||ui.dataset.bvid!==token)return;
  const d=view?.data;if(d){item.aid=d.aid;item.mid=d.owner?.mid;const st=d.stat||{};item.likes=st.like;
    if(!item.touched)item.counts={like:st.like,coin:st.coin,fav:st.favorite,share:st.share,reply:st.reply};for(const k of Object.keys(item.counts))swipeShowCount(item,k);
    $('.bs-swipe-desc',ui).textContent=d.desc||'';
    if(d.ugc_season){const sea=$('.bs-swipe-season',ui);sea.hidden=false;sea.textContent=`合集 · ${d.ugc_season.title} · ${d.ugc_season.ep_count||''} 个视频 ›`;}
    const card=await swipeApi('https://api.bilibili.com/x/web-interface/card?mid='+d.owner.mid);
    if(swipe&&ui.dataset.bvid===token&&card?.data){$('.bs-swipe-fans',ui).textContent=`${swipeCount(card.data.follower)}粉丝 · ${swipeCount(card.data.like_num)}点赞`;if(card.data.following&&!item.touched){item.following=true;$('.bs-swipe-follow',ui).hidden=true;}}}
  if(!swipe||swipe.ui!==ui||ui.dataset.bvid!==token)return;
  const r=rel?.data;if(r&&!item.touched){item.on={like:!!r.like,coin:!!r.coin,fav:!!r.favorite};for(const k of ['like','coin','fav'])$(`[data-swipe=${k}]`,ui).classList.toggle('on',item.on[k]);if(r.attention){item.following=true;$('.bs-swipe-follow',ui).hidden=true;}}
}
function swipeShowCount(item,k){const b=swipe&&$(`[data-swipe=${k}] small`,swipe.ui);if(b&&swipe.list[swipe.index]===item){const v=item.counts?.[k];b.textContent=v!=null?swipeCount(v):'';}}
function swipeMark(item,k,on){item.touched=true;item.on||={};if(!!item.on[k]===on)return;item.on[k]=on;if(item.counts?.[k]!=null)item.counts[k]+=on?1:-1;
  if(swipe?.list[swipe.index]===item){const b=$(`[data-swipe=${k}]`,swipe.ui);b.classList.toggle('on',on);swipeShowCount(item,k);}}
async function swipeAction(kind,button){
  const item=swipe?.list[swipe.index];if(!item)return;
  if(kind==='reply'||kind==='comments-close'){swipeComments(kind==='reply'?undefined:false);return;}
  if(kind==='detail'||kind==='season'){const v=swipeVideo(swipe.slots.get(swipe.index));if(v)v.pause();location.href=`https://www.bilibili.com/video/${item.bvid}/`;return;}
  if(kind==='share'){native('copy-video-link',{url:`https://www.bilibili.com/video/${item.bvid}`});swipePop(button);toast('已复制视频链接');return;}
  if(kind==='more'){swipeToggleMore();return;}
  if(kind==='nope'){swipeNope(button,item);return;}
  if(kind==='dm-toggle'){swipeDanmakuToggle(button);return;}
  if(kind==='clean'){const on=!swipe.layer.classList.contains('clean');swipe.layer.classList.toggle('clean',on);button.setAttribute('aria-pressed',String(on));syncAccessibleCc();swipePop(button);swipeWake();return;}
  if(!swipeCookie('DedeUserID')){toast('请先登录 B站');return;}
  const aid=item.aid,fail=j=>{toast(j?.message||'操作失败，请稍后再试');};let j;
  if(kind==='like'){const on=!item.on?.like;swipeMark(item,'like',on);swipePop(button);if(on){const n=item.counts?.like??0;swipeSvga(button,n>=1e3?'thumb':n>=100?'heart':'like',n>=100?'top':'center');}
    j=await swipeApi('https://api.bilibili.com/x/web-interface/archive/like',{aid,like:on?1:2});if(j?.code!==0){swipeMark(item,'like',!on);fail(j);}}
  else if(kind==='coin'){if(item.on?.coin){toast('这个视频已经投过币了');return;}swipeMark(item,'coin',true);swipePop(button);swipeSvga(button,'coin');
    j=await swipeApi('https://api.bilibili.com/x/web-interface/coin/add',{aid,multiply:1,select_like:0});if(j?.code!==0){swipeMark(item,'coin',false);fail(j);}}
  else if(kind==='fav'){const on=!item.on?.fav;swipeMark(item,'fav',on);swipePop(button);if(on)swipeSvga(button,'fav');
    const list=await swipeApi(`https://api.bilibili.com/x/v3/fav/folder/created/list-all?type=2&rid=${aid}&up_mid=${swipeCookie('DedeUserID')}`);const folders=list?.data?.list||[];
    if(!folders.length){swipeMark(item,'fav',!on);toast('没有找到收藏夹');return;}
    const ids=on?[folders[0].id]:folders.filter(f=>f.fav_state).map(f=>f.id);
    j=await swipeApi('https://api.bilibili.com/x/v3/fav/resource/deal',{rid:aid,type:2,[on?'add_media_ids':'del_media_ids']:ids.join(',')});if(j?.code!==0){swipeMark(item,'fav',!on);fail(j);}}
  else if(kind==='follow'){if(!item.mid)return;item.touched=true;item.following=true;button.hidden=true;
    j=await swipeApi('https://api.bilibili.com/x/relation/modify',{fid:item.mid,act:1,re_src:11});if(j?.code!==0){item.following=false;if(swipe?.list[swipe.index]===item)button.hidden=false;fail(j);}}
}
// 「不想看」：只在本机屏蔽这条视频或这个 UP 主，不动账号；最后一项才是真的拉黑。选完直接换下一条。
function swipeNope(button,item){
  const old=$('.bs-swipe-nope',swipe.ui);if(old){old.remove();return;}
  const menu=document.createElement('div');menu.className='bs-swipe-nope';menu.setAttribute('role','menu');const name=item.owner?.name||'',session=swipe;
  const leave=()=>{menu.remove();session.layer.removeEventListener('pointerdown',outside,true);},outside=e=>{if(!menu.contains(e.target)&&!button.contains(e.target))leave();};
  const skip=async drop=>{leave();if(swipe!==session||session.moving)return;const at=session.index;
    // 后面已经排好、甚至预加载好的同一个 UP 也要撤掉
    for(const [i,slot] of session.slots)if(i>at){swipeDropSlot(slot);session.slots.delete(i);}
    session.list=session.list.filter((x,i)=>i<=at||!drop(x));if(session.list.length<=at+1)await swipeMore();swipeGo(1);};
  const row=(label,run)=>{const b=document.createElement('button');b.type='button';b.setAttribute('role','menuitem');b.textContent=label;b.onclick=e=>{e.stopPropagation();run();};menu.append(b);};
  const blockLocal=()=>{const ups=PREFS.feedBlockUps||[];if(name&&!ups.includes(name))update({feedBlockUps:[...ups,name].slice(-300)});};
  row('不看这个视频',()=>{feedFilter.hide(item.bvid);toast('以后不再推荐这个视频');skip(()=>false);});
  if(name){row('不看这个 UP 主',()=>{blockLocal();toast(`不再推荐 ${name}，可以在「页面净化」里恢复`);skip(x=>x.owner?.name===name);});
    row('拉黑 UP 主',async()=>{if(!swipeCookie('DedeUserID')){toast('请先登录 B站');return;}const mid=item.owner?.mid||item.mid,j=await swipeApi('https://api.bilibili.com/x/relation/modify',{fid:mid,act:5,re_src:11});
      if(j?.code!==0&&j?.code!==22120){toast(j?.message||'操作失败，请稍后再试');return;}blockLocal();toast(`已拉黑 ${name}`);skip(x=>x.owner?.name===name);});}
  swipe.ui.append(menu);session.layer.addEventListener('pointerdown',outside,true);menu.querySelector('button').focus({preventScroll:true});
}
async function openSwipe(){
  // 安卓、Mac、iOS 没有单独的顶栏层，页面和顶栏在同一个文档里，精选也要能开
  if(swipe||!PAGE_VIEW||pageKind()!=='home')return;
  const layer=document.createElement('div');layer.id='bs-swipe';layer.tabIndex=-1;layer.setAttribute('role','region');layer.setAttribute('aria-label','精选');
  layer.innerHTML=`<div class="bs-swipe-track"></div>
<div class="bs-swipe-chead"><button type="button" data-swipe="comments-close" aria-label="关闭评论"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></div>
<div class="bs-swipe-ui">
 <div class="bs-swipe-edge"></div><div class="bs-swipe-peek"><i></i></div>
 <button type="button" class="bs-swipe-detail" data-swipe="detail">详情页 ›</button>
 <select class="bs-swipe-quality" aria-label="清晰度" hidden disabled><option value="">清晰度</option></select>
 <div class="bs-swipe-shade"></div><div class="bs-swipe-nav"><button type="button" data-swipe="prev" aria-label="上一个"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 15 6-6 6 6"/></svg></button><button type="button" data-swipe="next" aria-label="下一个"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg></button></div>
 <form class="bs-swipe-dm" autocomplete="off"><button type="button" data-swipe="dm-toggle" class="bs-swipe-dm-toggle" aria-pressed="true" aria-label="弹幕开关">弹</button><input maxlength="100" placeholder="发个友善的弹幕见证当下" aria-label="发弹幕"><button type="submit" class="bs-swipe-dm-send">发送</button></form>
 <div class="bs-swipe-progress" role="slider" aria-label="播放进度" aria-valuemin="0" aria-valuemax="100" tabindex="-1"><i></i><b></b><span></span></div>
 <div class="bs-swipe-info"><div class="bs-swipe-owner"></div><p class="bs-swipe-title"></p><p class="bs-swipe-desc"></p><button type="button" class="bs-swipe-season" data-swipe="season" hidden></button></div>
 <div class="bs-swipe-actions">${SWIPE_ACTIONS.map(([k,l,box,d])=>`<button type="button" data-swipe="${k}" aria-label="${l}"><span class="bs-swipe-icon">${k==='like'||k==='coin'||k==='fav'?'<svg class="bs-swipe-ring" viewBox="0 0 48 48" aria-hidden="true"><circle cx="24" cy="24" r="22"/></svg>':''}<svg viewBox="0 0 ${box} ${box}" aria-hidden="true"><path fill-rule="evenodd" clip-rule="evenodd" d="${d}"/></svg></span><small></small></button>`).join('')}<button type="button" data-swipe="nope" aria-label="不想看" aria-haspopup="menu"><span class="bs-swipe-icon"><svg viewBox="0 0 28 28" aria-hidden="true"><path fill-rule="evenodd" clip-rule="evenodd" d="M14 2.6a11.4 11.4 0 1 0 0 22.8 11.4 11.4 0 0 0 0-22.8ZM5.4 14a8.6 8.6 0 0 1 13.7-6.9L7.1 19.1A8.5 8.5 0 0 1 5.4 14Zm3.5 6.9L20.9 8.9A8.6 8.6 0 0 1 8.9 20.9Z"/></svg></span><small>不想看</small></button><button type="button" data-swipe="clean" class="bs-swipe-clean" aria-pressed="false" aria-label="清屏"><span class="bs-swipe-icon"><svg class="bs-swipe-eye" viewBox="0 0 24 24" aria-hidden="true"><path class="bs-eye-open" d="M12 4.5C7 4.5 2.73 7.61 1 12c1.73 4.39 6 7.5 11 7.5s9.27-3.11 11-7.5c-1.73-4.39-6-7.5-11-7.5ZM12 17c-2.76 0-5-2.24-5-5s2.24-5 5-5 5 2.24 5 5-2.24 5-5 5Zm0-8c-1.66 0-3 1.34-3 3s1.34 3 3 3 3-1.34 3-3-1.34-3-3-3Z"/><path class="bs-eye-shut" d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7ZM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27ZM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2Zm4.31-.78 3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01Z"/></svg></span><small>清屏</small></button></div>
</div>`;
  if(!document.getElementById('bs-swipe-style')){const st=document.createElement('style');st.id='bs-swipe-style';st.textContent=SWIPE_CSS;(document.head||document.documentElement).append(st);}
  const homeScroll=scrollY;document.documentElement.append(layer);document.documentElement.dataset.bsSwipe='true';shadow?.host.setAttribute('data-swipe','');if(PAGE_VIEW&&!CHROME_HOST&&shadow)for(const a of $$('.primary-nav a[data-route]',shadow))a.dataset.route==='swipe'?a.setAttribute('aria-current','page'):a.removeAttribute('aria-current');
  const session={layer,track:$('.bs-swipe-track',layer),ui:$('.bs-swipe-ui',layer),list:[],seen:new Set(),page:0,index:0,slots:new Map(),wheelAt:-Infinity,moving:false,loading:null,dataSaver:PREFS.swipeDataSaver===true,away:document.hidden||playbackSuspended,homeScroll};
  swipe=session;$('.bs-swipe-quality',layer).hidden=PREFS.swipeQualityControls!==true;
  layer.focus({preventScroll:true});native('swipe-state',{on:true});
  layer.addEventListener('wheel',e=>{if(e.target.closest?.('.bs-swipe-quality'))return;e.preventDefault();swipeWheel(e);},{passive:false});
  $('.bs-swipe-quality',layer).addEventListener('change',e=>{
    const slot=swipe===session?session.slots.get(session.index):null;
    const option=slot?.doc&&swipeQualityOptions(slot.doc).find(({value})=>value===e.target.value);
    if(option){slot.saverApplied=true;option.item.click();}
  });
  layer.addEventListener('pointerdown',e=>{
    if(!swipeTyping(e)&&!e.target.closest?.('.bs-swipe-progress'))layer.focus({preventScroll:true});
    swipeHold(e);
  });
  swipeTouch(layer,e=>e.composedPath().some(n=>n.nodeType===1&&(n.matches('button,input,select,textarea,form,.bs-swipe-progress')||n.id==='commentapp')));
  layer.addEventListener('mousedown',e=>{if(e.target.closest?.('button'))e.preventDefault();});
  for(const t of ['pointermove','pointerdown','wheel','keydown'])layer.addEventListener(t,swipeWake,{passive:true});swipeWake();
  $('.bs-swipe-dm',layer).addEventListener('submit',swipeDanmakuSend);$('.bs-swipe-dm input',layer).addEventListener('keydown',e=>{if(e.key==='Escape'){e.stopPropagation();e.target.blur();}});
  swipeWireProgress($('.bs-swipe-progress',layer));
  for(const z of layer.querySelectorAll('.bs-swipe-edge,.bs-swipe-peek'))z.addEventListener('pointerenter',()=>native('swipe-header',{show:true}));
  layer.addEventListener('click',e=>{const b=e.target.closest('[data-swipe]');if(!b||swipe!==session)return;if(swipe.suppressClick){swipe.suppressClick=false;return;}const k=b.dataset.swipe;if(k==='prev')swipeGo(-1);else if(k==='next')swipeGo(1);else swipeAction(k,b);});
  if(!swipeStill())layer.animate([{opacity:0},{opacity:1}],{duration:260,easing:'ease-out'});
  await swipeMore();if(swipe!==session)return;
  if(!swipe.list.length){toast('暂时拿不到推荐，请稍后再试');closeSwipe();return;}
  swipeFreeze();addEventListener('resize',swipeResized);
  swipeEnsure();swipePlace(false);swipePark();swipeRenderInfo();
}
function swipeStill(){return matchMedia('(prefers-reduced-motion: reduce)').matches;}
// Play and pause go through the page's own player, so its state (and the centre mark) matches the picture; the bare
// element is the fallback.
function swipePlay(slot,on){const v=swipeVideo(slot);if(!v)return;if(on&&(document.hidden||swipe?.away)){if(swipe)swipe.resumeOnShow=true;return;}let p;try{p=slot.frame.contentWindow?.player;}catch{}
  try{if(p?.play&&p?.pause){on?p.play():p.pause();return;}}catch{}if(on)v.play().catch(()=>{});else v.pause();}
function swipeTogglePlay(){const slot=swipe?.slots.get(swipe.index),v=slot&&swipeVideo(slot);if(!v)return;swipePlay(slot,v.paused);}
function swipeToggleMore(){
  const ui=swipe.ui,info=$('.bs-swipe-info',ui),desc=$('.bs-swipe-desc',ui),open=!ui.classList.contains('expanded');
  info.getAnimations().forEach(a=>a.cancel());desc.getAnimations().forEach(a=>a.cancel());
  if(swipeStill()){ui.classList.toggle('expanded',open);return;}
  const from=info.offsetHeight;ui.classList.toggle('expanded',open);const to=info.offsetHeight;
  const chevron=$('.bs-swipe-title button',ui);if(!open){ui.classList.add('expanded');if(chevron)chevron.style.transform='none';}
  info.style.overflow='hidden';
  const grow=info.animate([{height:from+'px'},{height:to+'px'}],{duration:open?420:340,easing:SWIPE_EASE});
  if(open)desc.animate([{opacity:0,transform:'translateY(10px)'},{opacity:1,transform:'none'}],{duration:360,delay:90,easing:'cubic-bezier(.23,1,.32,1)',fill:'backwards'});
  else desc.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(6px)'}],{duration:200,easing:'ease-in',fill:'forwards'});
  grow.onfinish=grow.oncancel=()=>{info.style.overflow='';if(chevron)chevron.style.transform='';if(!open){ui.classList.remove('expanded');desc.getAnimations().forEach(a=>a.cancel());}};
}
// Everything over the video fades after 3 s without the pointer moving (not while it rests on a control, the danmaku box
// has focus, comments are open or a long press is charging); 清屏 keeps it hidden, apart from its own button, until pressed again.
function swipeWake(){if(!swipe)return;swipe.layer.classList.remove('idle');clearTimeout(swipe.idleTimer);swipe.idleTimer=setTimeout(swipeIdle,3000);}
function swipeIdle(){
  if(!swipe)return;const l=swipe.layer;
  if(swipe.comments||l.querySelector('.bs-swipe-ui :is(button,select,form,.bs-swipe-progress,.bs-swipe-info):hover,.bs-swipe-dm:focus-within,.bs-swipe-quality:focus,.charging')){swipe.idleTimer=setTimeout(swipeIdle,1000);return;}
  l.classList.add('idle');
}
// The comment section is built from nested shadow roots; one sheet is adopted into each of them as they appear.
const SWIPE_COMMENT_CSS=`*{font-family:var(--bs-cfont)!important}
#navbar{display:none!important}
:host(bili-comments-header-renderer) #commentbox{margin:0 46px 0 0!important}
:host(bili-comment-action-buttons-renderer) :is(#pubdate,#reply){white-space:nowrap!important}
:host(bili-comment-renderer) #body{padding-left:56px!important}
:host(bili-comment-renderer) #user-avatar{left:0!important}
:host(bili-comment-renderer) #content{font-size:16px!important;line-height:1.6!important}
:host(bili-comment-thread-renderer) #div{margin-left:56px!important}
:host(bili-comment-box) #user-avatar{width:auto!important;margin-right:14px!important;justify-content:flex-start!important}
:host(bili-comment-box) .tool-btn{width:34px!important;height:30px!important}
:host(bili-comment-box) #pub button{height:34px!important;min-width:72px!important;font-size:16px!important;border-radius:8px!important}
:host(bili-comment-box) #optional{font-size:13px!important}
:host(bili-comment-rich-textarea) #input{font-size:15px!important;line-height:1.6!important}`;
function swipeCommentFont(d){
  if(PREFS.font&&!d.getElementById('bs-swipe-font')){const st=d.createElement('style');st.id='bs-swipe-font';st.textContent='@font-face{font-family:BiliDouyin;src:url("https://bili-space.local/fonts/DouyinSansBold.ttf") format("truetype")}';d.head?.append(st);}
  d.querySelector('#commentapp')?.style.setProperty('--bs-cfont',PREFS.font?'BiliDouyin,"Microsoft YaHei UI",sans-serif':'"Microsoft YaHei UI","PingFang SC",sans-serif');
}
function swipeStyleComments(d){
  const w=d.defaultView,root=d.querySelector('#commentapp bili-comments');if(!w||!root)return;
  let sheet=d.bsSwipeCommentSheet;if(!sheet){try{sheet=new w.CSSStyleSheet();sheet.replaceSync(SWIPE_COMMENT_CSS);d.bsSwipeCommentSheet=sheet;}catch{return;}}
  const walk=host=>{const sr=host.shadowRoot;if(!sr)return;if(!sr.adoptedStyleSheets.includes(sheet))sr.adoptedStyleSheets=[...sr.adoptedStyleSheets,sheet];for(const el of sr.querySelectorAll('*'))if(el.shadowRoot)walk(el);};
  walk(root);
}
// 精选的视频在 iframe 里，客户端脚本不进 iframe，评论区一直是 B 站的浅色：把顶层的深色变量照搬进去。
function swipeCommentTheme(d){const root=d.documentElement,dark=document.documentElement.dataset.bsTheme==='dark';root.dataset.bsTheme=dark?'dark':'light';root.classList.toggle('night-mode',dark);root.classList.toggle('bili_dark',dark);
  if(d.getElementById('bs-swipe-theme'))return;let css='';for(const sh of document.styleSheets){let rules;try{rules=sh.cssRules}catch{continue}for(const r of rules)if(r.selectorText&&/^html\[data-bs-theme="?dark"?\]$/.test(r.selectorText))css+=r.cssText;}
  css+='html[data-bs-theme=dark] #commentapp{color:#eeeef0}';const st=d.createElement('style');st.id='bs-swipe-theme';st.textContent=css;(d.head||root).append(st);}
// 评论 opens the video page's own comment section as a panel from the right; the video scales down to the space left.
function swipeComments(open){
  closeCommentImageMenu?.();
  if(!swipe)return;open=open??!swipe.comments;const item=swipe.list[swipe.index],d=swipeFrameDoc();
  if(open&&!d?.querySelector('#commentapp')){location.href=`https://www.bilibili.com/video/${item.bvid}/#comment`;return;}
  if(!open&&document.activeElement===swipe.slots.get(swipe.index)?.frame&&d?.activeElement?.closest('#commentapp'))swipe.layer.focus({preventScroll:true});
  swipe.comments=open;const width=Math.round(Math.min(460,Math.max(360,innerWidth*.3)));
  swipe.layer.style.setProperty('--bs-cw',width+'px');swipe.layer.classList.toggle('comments',open);
  if(d){const root=d.documentElement,look=d.defaultView.getComputedStyle(root);root.style.setProperty('--bs-cw',width+'px');root.style.setProperty('--bs-ck',String((innerWidth-width)/innerWidth));root.classList.toggle('bs-swipe-comments',open);
    swipeCommentFont(d);swipeCommentTheme(d);if(open){swipeStyleComments(d);filterComments(d.querySelector('#commentapp bili-comments'));}
    swipe.layer.style.setProperty('--bs-ctext',look.getPropertyValue('--text1').trim()||'#18191c');swipe.layer.style.setProperty('--bs-cbg',look.getPropertyValue('--bg1').trim()||'#fff');}
  $('[data-swipe=reply]',swipe.ui)?.classList.toggle('on',open);
}
// The page's own sending box stays hidden; ours fills it and presses its send button, so the danmaku appears at once.
function swipeFrameDoc(){try{return swipe?.slots.get(swipe.index)?.frame.contentDocument||null;}catch{return null;}}
function swipeDanmakuSend(e){
  e.preventDefault();const input=$('input',e.currentTarget),text=input.value.trim();if(!text)return;
  if(!swipeCookie('DedeUserID')){toast('请先登录 B站');return;}
  const d=swipeFrameDoc(),box=d?.querySelector('.bpx-player-dm-input'),send=d?.querySelector('.bpx-player-dm-btn-send');if(!box||!send){toast('操作失败，请稍后再试');return;}
  const w=d.defaultView;w.Object.getOwnPropertyDescriptor(w.HTMLInputElement.prototype,'value').set.call(box,text);box.dispatchEvent(new w.Event('input',{bubbles:true}));
  send.click();input.value='';
}
function swipeDanmakuToggle(button){const sw=swipeFrameDoc()?.querySelector('.bpx-player-dm-switch input');if(!sw)return;sw.click();setTimeout(()=>button.setAttribute('aria-pressed',String(!!sw.checked)),60);}
function swipeSyncDanmakuToggle(){const sw=swipeFrameDoc()?.querySelector('.bpx-player-dm-switch input'),b=swipe&&$('.bs-swipe-dm-toggle',swipe.ui);if(sw&&b)b.setAttribute('aria-pressed',String(!!sw.checked));}
function swipeProgress(){
  if(!swipe)return;const bar=$('.bs-swipe-progress',swipe.ui),v=swipeVideo(swipe.slots.get(swipe.index));if(!bar)return;
  const d=v&&isFinite(v.duration)?v.duration:0,t=swipe.seeking??(v?.currentTime||0),r=d?Math.min(1,t/d):0;
  bar.style.setProperty('--p',r);bar.setAttribute('aria-valuenow',String(Math.round(r*100)));
  const fmt=x=>{x=Math.max(0,Math.floor(x));const h=Math.floor(x/3600),m=Math.floor(x%3600/60),sec=String(x%60).padStart(2,'0');return h?`${h}:${String(m).padStart(2,'0')}:${sec}`:`${m}:${sec}`;};
  $('span',bar).textContent=d?`${fmt(t)} / ${fmt(d)}`:'';
}
function swipeWireProgress(bar){
  const at=e=>{const r=bar.getBoundingClientRect();return Math.min(1,Math.max(0,(e.clientX-r.left)/r.width));};
  bar.addEventListener('pointerdown',e=>{const v=swipeVideo(swipe.slots.get(swipe.index));if(!v||!isFinite(v.duration))return;e.preventDefault();bar.setPointerCapture(e.pointerId);bar.classList.add('dragging');swipe.seeking=at(e)*v.duration;swipeProgress();
    const move=ev=>{swipe.seeking=at(ev)*v.duration;swipeProgress();};
    const up=ev=>{bar.removeEventListener('pointermove',move);bar.removeEventListener('pointerup',up);bar.removeEventListener('pointercancel',up);bar.classList.remove('dragging');if(swipe){v.currentTime=at(ev)*v.duration;swipe.seeking=null;swipeProgress();}};
    bar.addEventListener('pointermove',move);bar.addEventListener('pointerup',up);bar.addEventListener('pointercancel',up);});
}
function closeSwipe(){
  if(swipe)closeCommentImageMenu?.();
  if(!swipe)return;const s=swipe;swipeEndSeek();swipe=null;removeEventListener('resize',swipeResized);clearTimeout(s.resizeTimer);clearTimeout(s.idleTimer);clearTimeout(s.holdTimer);for(const slot of s.slots.values())swipeDropSlot(slot);s.slots.clear();syncAccessibleCc();
  delete document.documentElement.dataset.bsSwipe;shadow?.host.removeAttribute('data-swipe');if(PAGE_VIEW&&!CHROME_HOST&&shadow)for(const a of $$('.primary-nav a[data-route]',shadow))a.dataset.route==='home'?a.setAttribute('aria-current','page'):a.removeAttribute('aria-current');scrollTo(0,s.homeScroll||0);native('swipe-state',{on:false});
  if(location.hash==='#swipe')history.replaceState(history.state,'',location.pathname+location.search);
  const done=()=>s.layer.remove();if(swipeStill())done();else s.layer.animate([{opacity:1},{opacity:0}],{duration:200,easing:'ease-in',fill:'forwards'}).onfinish=done;
}
// 精选 behind a video tab (or a minimized window) used to keep its video playing: two videos at once, and the hidden
// page spent about a third of the main thread on it. Its videos sit in frames, which the tab switch's pause never
// reached, and a view hidden by the host still reports itself visible; the host's tabHidden/tabShown calls drive it.
// Away while another tab is shown or the page is hidden; the two are tracked apart because a view hidden by the host can
// still get a 'visible' event during the switch, which must not count as coming back.
function swipeAway(){if(!swipe)return;const away=!!(swipe.tabAway||document.hidden||playbackSuspended);if(away===!!swipe.away)return;swipe.away=away;swipe.layer.dataset.away=String(away);swipeEnsure();const slot=swipe.slots.get(swipe.index),v=slot&&swipeVideo(slot);if(!v)return;
  if(away){swipeEndSeek();if(!v.paused){swipe.resumeOnShow=true;swipePlay(slot,false);}}else if(swipe.resumeOnShow){swipe.resumeOnShow=false;swipePlay(slot,true);}}
document.addEventListener('visibilitychange',()=>swipeAway());
function syncSwipeHash(){if(!PAGE_VIEW)return;if(location.hash==='#swipe'&&pageKind()==='home')openSwipe();else if(swipe&&location.hash!=='#swipe')closeSwipe();}
// ↑/↓ switch videos. ←/→ seek 5 seconds, while holding → temporarily speeds up the same video.
let swipeKeyPending=null,swipeKeyHeld=null,swipeKeyRate=1;
function swipeSeek(d){const v=swipeCurrentVideo();if(!v)return;v.currentTime=Math.max(0,Math.min((v.duration||1e9)-.2,v.currentTime+d));}
function swipeTyping(e){
  return e.composedPath().some(node=>node.nodeType===1&&(node.isContentEditable||node.matches(
    'input,textarea,select,[contenteditable]:not([contenteditable="false"]),[role="textbox"],[role="combobox"],[role="listbox"],[role="slider"],[role="spinbutton"]')));
}
const swipeArrows=['ArrowUp','ArrowDown','ArrowLeft','ArrowRight'];
function swipeKeyFiltered(e){return e.defaultPrevented||e.isComposing||e.keyCode===229||e.ctrlKey||e.altKey||e.metaKey||e.shiftKey||swipeTyping(e);}
function swipeEndSeek(source){
  if(source&&source!==swipeKeyPending)return;
  swipeKeyPending=null;
  const held=swipeKeyHeld;if(!held)return;
  swipeKeyHeld=null;held.playbackRate=swipeKeyRate;syncFixedPlaybackRate(held);
}
function swipeHandleKey(e,inPanel=false,fullscreen=document.fullscreenElement){
  if(!swipe||swipe.away||swipeKeyFiltered(e))return false;
  const {key}=e;
  if(inPanel&&key!=='Escape'||key==='Escape'&&!swipe.comments&&fullscreen)return false;
  if(!swipeArrows.includes(key)&&key!==' '&&key!=='Escape')return false;
  if(key===' '&&e.composedPath().some(n=>n.matches?.('button,[role="button"]')))return false;
  e.preventDefault();e.stopImmediatePropagation();applySwipeKey(key,e.repeat,'page');
  return true;
}
function applySwipeKey(key,repeat,source){
  swipeWake();
  if(key==='Escape'){if(swipe.comments)swipeComments(false);else closeSwipe();}
  else if(key===' '){if(!repeat)swipeTogglePlay();}
  else if(key==='ArrowUp'||key==='ArrowDown'){if(!repeat)swipeGo(key==='ArrowDown'?1:-1);}
  else if(key==='ArrowLeft')swipeSeek(-5);
  else if(!repeat){swipeEndSeek();swipeKeyPending=source;}
  else if(swipeKeyPending===source&&!swipeKeyHeld){
    const v=swipeCurrentVideo();if(v){swipeKeyHeld=v;swipeKeyRate=v.playbackRate;v.playbackRate=(Number(PREFS.holdSpeed)||200)/100;}
  }
}
function swipeReleaseKey(e,inPanel=false){
  if(e.key!=='ArrowRight'||swipeKeyPending!=='page')return;
  const accepted=!inPanel&&!swipeKeyFiltered(e);
  if(accepted){e.preventDefault();e.stopImmediatePropagation();}
  finishSwipeRight('page',accepted);
}
function finishSwipeRight(source,accepted){
  if(swipeKeyPending!==source)return;
  const seek=accepted&&!swipeKeyHeld;
  swipeEndSeek(source);if(seek)swipeSeek(5);
}
function swipeChromeKey(key,action,repeat){
  if(!CONTENT_VIEW||!swipe||swipe.away)return;
  if(action==='cancel'){swipeEndSeek('chrome');return;}
  if(!swipeArrows.includes(key))return;
  if(action==='down')applySwipeKey(key,repeat,'chrome');
  else if(action==='up'&&key==='ArrowRight')finishSwipeRight('chrome',true);
}
document.addEventListener('keydown',e=>{
  if(!swipe||swipe.away||swipeHandleKey(e)||e.defaultPrevented||e.isComposing||e.keyCode===229||swipeTyping(e)||e.ctrlKey||e.altKey||e.metaKey)return;
  if([' ','ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Escape','Shift','Control','Alt','Meta','Tab'].includes(e.key))return;
  const doc=swipeFrameDoc();if(!doc)return;
  try{(doc.querySelector('.bpx-player-container')||doc).dispatchEvent(new KeyboardEvent('keydown',{key:e.key,code:e.code,keyCode:e.keyCode,which:e.which,shiftKey:e.shiftKey,bubbles:true,cancelable:true}));}catch{}
},true);
document.addEventListener('keyup',e=>swipeReleaseKey(e),true);
window.addEventListener('blur',()=>swipeEndSeek('page'));
// The header's 精选 link takes the route indicator while the feed is open.
// While the feed is open the header tucks away; the grip at the top (or the very top edge) brings it back, and it
// tucks again once the pointer leaves it with nothing of its own open.
var swipeOn=false,swipeTucked=false,swipeTuckTimer=0;
function setSwipeActive(on){if(!CHROME_VIEW||!shadow)return;swipeOn=!!on;shadow.host.toggleAttribute('data-swipe',swipeOn);
  const c=$('#chrome',shadow);if(c&&!c.dataset.swipeWired){c.dataset.swipeWired='1';c.addEventListener('pointerenter',()=>clearTimeout(swipeTuckTimer));c.addEventListener('pointerleave',()=>swipeTuckSoon(450));}
  swipeTuck(swipeOn&&PREFS.swipeBorderless!==false);}
function swipeTuck(on){clearTimeout(swipeTuckTimer);swipeTucked=on;shadow.host.toggleAttribute('data-swipe-tuck',on);reportChromeLayout();}
function swipeHeaderMenuOpen(){return $('.back',shadow)?.getAttribute('aria-expanded')==='true'||['#search-panel','#favorites-panel','#account-card','#messages-menu','.account-manager'].some(q=>{
  const el=$(q,shadow);if(!el||el.hidden)return false;const look=getComputedStyle(el);
  return look.display!=='none'&&look.visibility!=='hidden'&&look.opacity!=='0'&&look.pointerEvents!=='none';
});}
function swipeHeaderBusy(){return swipeHeaderMenuOpen()||!!shadow.activeElement?.closest?.('#chrome input')||$('#chrome',shadow)?.matches(':hover');}
function swipeTuckSoon(ms){clearTimeout(swipeTuckTimer);if(PREFS.swipeBorderless===false)return;swipeTuckTimer=setTimeout(()=>{if(!swipeOn)return;if(swipeHeaderBusy())swipeTuckSoon(600);else swipeTuck(true);},ms);}
function revealSwipeHeader(){if(!CHROME_VIEW||!swipeOn)return;if(swipeTucked)swipeTuck(false);swipeTuckSoon(1600);}
const SWIPE_CSS=`/* The home page under the feed is not seen: without boxes its scripts' measurements cost nothing while the window is resized. */
html[data-bs-swipe=true] body{display:none!important}
html[data-bs-swipe-borderless=false]:not([data-bs-mobile=true]) #bs-swipe{top:var(--bs-header-height,68px)!important}
#bs-swipe{position:fixed;inset:0;z-index:2147483000;background:#000;overflow:clip;color:#fff;font-family:inherit}
#bs-swipe .bs-swipe-track{position:absolute;inset:0}
#bs-swipe .bs-swipe-slot{position:absolute;inset:0;background:#000;will-change:transform}
#bs-swipe .bs-swipe-slot.parked{content-visibility:hidden}
#bs-swipe .bs-swipe-cover{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;filter:blur(18px) brightness(.55);transform:scale(1.08)}
#bs-swipe .bs-swipe-wait{position:absolute;inset:0;display:grid;place-content:center;justify-items:center;gap:10px;color:rgba(255,255,255,.75);font-size:13px}
#bs-swipe .bs-swipe-wait svg{width:44px;height:44px}
#bs-swipe iframe{position:absolute;left:0;top:0;width:var(--bs-fw,100%);height:var(--bs-fh,100%);border:0;opacity:0;transition:opacity .25s ease}
#bs-swipe .bs-swipe-slot.ready iframe{opacity:1}#bs-swipe .bs-swipe-slot.current iframe{width:100%;height:100%}#bs-swipe .bs-swipe-slot:not(.current.ready) iframe{pointer-events:none}#bs-swipe .bs-swipe-slot.ready .bs-swipe-wait{display:none}
#bs-swipe .bs-swipe-ui{position:absolute;inset:0;pointer-events:none;transition:right .46s cubic-bezier(.32,.72,0,1)}
#bs-swipe.comments .bs-swipe-ui{right:var(--bs-cw,400px)}
#bs-swipe .bs-swipe-chead{position:absolute;top:12px;right:14px;z-index:1;color:var(--bs-ctext,#18191c);transform:translateX(calc(var(--bs-cw,400px) + 14px));transition:transform .46s cubic-bezier(.32,.72,0,1)}
#bs-swipe.comments .bs-swipe-chead{transform:none}
#bs-swipe .bs-swipe-chead button{width:32px;height:32px;display:grid;place-items:center;border:0;border-radius:8px;background:rgba(128,128,128,.12);color:inherit;cursor:pointer;transition:background-color .15s}
#bs-swipe .bs-swipe-chead button:hover{background:rgba(128,128,128,.24)}
#bs-swipe .bs-swipe-chead svg{width:16px;height:16px;fill:none;stroke:currentColor;stroke-width:2.2;stroke-linecap:round}
#bs-swipe .bs-swipe-ui button{pointer-events:auto;font:inherit;color:#fff;cursor:pointer}
#bs-swipe .bs-swipe-edge{position:absolute;top:0;left:0;right:0;height:6px;pointer-events:auto}
#bs-swipe .bs-swipe-peek{position:absolute;top:0;left:50%;width:min(360px,40%);height:26px;transform:translateX(-50%);display:flex;justify-content:center;pointer-events:auto}
#bs-swipe .bs-swipe-peek i{margin-top:8px;width:40px;height:5px;border-radius:3px;background:rgba(255,255,255,.4);box-shadow:0 1px 4px rgba(0,0,0,.35);transition:width .28s cubic-bezier(.23,1,.32,1),background-color .2s,transform .28s cubic-bezier(.23,1,.32,1)}
#bs-swipe .bs-swipe-peek:hover i{width:64px;background:rgba(255,255,255,.85);transform:translateY(2px)}
#bs-swipe .bs-swipe-detail{position:absolute;top:18px;right:16px;padding:6px 12px;border:0;border-radius:999px;background:rgba(0,0,0,.45);font-size:13px}
#bs-swipe .bs-swipe-quality{position:absolute;top:18px;right:110px;max-width:148px;padding:5px 10px;border:1px solid #fff4;border-radius:999px;background:#171719d9;color:#fff;font:inherit;font-size:13px;pointer-events:auto;color-scheme:dark}
#bs-swipe .bs-swipe-quality:disabled{opacity:.6}
#bs-swipe .bs-swipe-nav{position:absolute;right:18px;top:42%;transform:translateY(-50%);display:grid;gap:8px}
#bs-swipe .bs-swipe-nav button{width:36px;height:36px;display:grid;place-items:center;border:0;border-radius:50%;background:rgba(0,0,0,.4);transition:background .18s,transform .18s}#bs-swipe .bs-swipe-nav svg{width:20px;height:20px;fill:none;stroke:#fff;stroke-width:2.2;stroke-linecap:round;stroke-linejoin:round}
#bs-swipe .bs-swipe-shade{position:absolute;left:0;right:0;bottom:0;height:260px;background:linear-gradient(to top,rgba(0,0,0,.62),rgba(0,0,0,0))}
#bs-swipe .bs-swipe-dm{position:absolute;left:50%;bottom:30px;width:clamp(240px,28vw,440px);height:32px;transform:translateX(-50%);display:flex;align-items:center;gap:6px;padding:0 3px 0 4px;border-radius:8px;background:rgba(24,25,28,.62);box-shadow:inset 0 0 0 1px rgba(255,255,255,.16);pointer-events:auto;transition:background-color .2s,box-shadow .2s,opacity .3s ease,visibility 0s}
#bs-swipe .bs-swipe-dm:focus-within{background:rgba(0,0,0,.55);box-shadow:inset 0 0 0 1px rgba(255,255,255,.35)}
#bs-swipe .bs-swipe-dm input{flex:1;min-width:0;height:100%;border:0;outline:0;background:none;color:#fff;font:inherit;font-size:13px}#bs-swipe .bs-swipe-dm input::placeholder{color:rgba(255,255,255,.62)}
#bs-swipe .bs-swipe-dm-toggle{flex:none;width:24px;height:24px;display:grid;place-items:center;border:0;border-radius:6px;background:rgba(255,255,255,.18);font-size:13px!important;font-weight:600;transition:background-color .2s,opacity .2s}
#bs-swipe .bs-swipe-dm-toggle[aria-pressed=true]{background:#00aeec}#bs-swipe .bs-swipe-dm-toggle[aria-pressed=false]{opacity:.6}
#bs-swipe .bs-swipe-dm-send{flex:none;height:26px;padding:0 12px;border:0;border-radius:6px;background:#00aeec;font-size:13px!important;transition:filter .15s,transform .15s}#bs-swipe .bs-swipe-dm-send:hover{filter:brightness(1.1)}#bs-swipe .bs-swipe-dm-send:active{transform:scale(.95)}
#bs-swipe .bs-swipe-progress{--p:0;position:absolute;left:0;right:0;bottom:0;height:14px;pointer-events:auto;cursor:pointer;touch-action:none}
#bs-swipe .bs-swipe-progress::before,#bs-swipe .bs-swipe-progress i{content:'';position:absolute;left:0;bottom:0;height:3px;transition:height .18s cubic-bezier(.23,1,.32,1)}
#bs-swipe .bs-swipe-progress::before{right:0;background:rgba(255,255,255,.22)}#bs-swipe .bs-swipe-progress i{width:calc(var(--p)*100%);background:#00aeec}
#bs-swipe .bs-swipe-progress b{position:absolute;bottom:-3.5px;left:calc(var(--p)*100%);width:12px;height:12px;margin-left:-6px;border-radius:50%;background:#fff;box-shadow:0 1px 4px rgba(0,0,0,.4);transform:scale(0);transition:transform .18s cubic-bezier(.23,1,.32,1)}
#bs-swipe .bs-swipe-progress span{position:absolute;right:16px;bottom:12px;font-size:12px;font-variant-numeric:tabular-nums;text-shadow:0 1px 2px rgba(0,0,0,.6);opacity:0;transition:opacity .18s}
#bs-swipe .bs-swipe-progress:is(:hover,.dragging)::before,#bs-swipe .bs-swipe-progress:is(:hover,.dragging) i{height:6px}#bs-swipe .bs-swipe-progress:is(:hover,.dragging) b{transform:scale(1)}#bs-swipe .bs-swipe-progress:is(:hover,.dragging) span{opacity:1}
#bs-swipe .bs-swipe-nav button:hover{background:rgba(0,0,0,.65)}#bs-swipe .bs-swipe-nav button:active{transform:scale(.92)}
#bs-swipe .bs-swipe-info{position:absolute;left:20px;bottom:24px;max-width:min(520px,calc(50% - 14vw - 40px));text-shadow:0 1px 3px rgba(0,0,0,.6)}
#bs-swipe .bs-swipe-owner{display:flex;align-items:center;gap:10px;margin-bottom:8px}
#bs-swipe .bs-swipe-owner img{width:40px;height:40px;border-radius:50%;object-fit:cover}
#bs-swipe .bs-swipe-owner p{margin:0;display:flex;align-items:center;gap:8px;font-size:15px}
#bs-swipe .bs-swipe-owner small{font-size:12px;color:rgba(255,255,255,.8)}
#bs-swipe .bs-swipe-follow{padding:3px 10px;border:0;border-radius:6px;background:#fb7299;font-size:12px;text-shadow:none}
#bs-swipe .bs-swipe-title{margin:0;display:flex;gap:6px;align-items:flex-start;font-size:15px;font-weight:600;line-height:1.45}
#bs-swipe .bs-swipe-title span{display:-webkit-box;-webkit-line-clamp:1;-webkit-box-orient:vertical;overflow:hidden}
#bs-swipe .bs-swipe-title button{flex:none;width:22px;height:22px;margin-top:-.5px;display:grid;place-items:center;border:0;border-radius:50%;padding:0;background:rgba(255,255,255,.18);transition:transform .42s cubic-bezier(.32,.72,0,1),background-color .15s}
#bs-swipe .bs-swipe-title button:hover{background:rgba(255,255,255,.3)}
#bs-swipe .bs-swipe-title svg{width:16px;height:16px;fill:none;stroke:#fff;stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round}
#bs-swipe .bs-swipe-desc{display:none;margin:6px 0 0;font-size:13px;line-height:1.55;color:rgba(255,255,255,.85);max-height:9em;overflow:auto;white-space:pre-wrap;pointer-events:auto}
#bs-swipe .expanded .bs-swipe-title span{-webkit-line-clamp:4}#bs-swipe .expanded .bs-swipe-desc{display:block}#bs-swipe .expanded .bs-swipe-title button{transform:rotate(180deg)}
#bs-swipe .bs-swipe-season{margin-top:8px;padding:4px 10px;border:0;border-radius:6px;background:rgba(255,255,255,.14);font-size:12px}
#bs-swipe .bs-swipe-actions{position:absolute;right:24px;bottom:24px;display:flex;gap:22px}
#bs-swipe.comments .bs-swipe-dm{left:auto;right:24px;bottom:96px;transform:none;width:min(300px,calc(100% - 48px))}#bs-swipe.comments .bs-swipe-info{max-width:calc(100% - 380px)}#bs-swipe.comments .bs-swipe-actions{gap:14px}
@media (max-width:1000px){#bs-swipe .bs-swipe-dm{left:auto;right:24px;bottom:96px;transform:none;width:300px}#bs-swipe .bs-swipe-info{max-width:calc(100% - 380px)}#bs-swipe .bs-swipe-actions{gap:14px}}
#bs-swipe .bs-swipe-actions button{display:grid;justify-items:center;gap:3px;min-width:40px;border:0;background:none;padding:0;user-select:none;-webkit-user-select:none;touch-action:none}
#bs-swipe .bs-swipe-icon{position:relative;display:grid;place-items:center;width:40px;height:40px;transition:transform .16s cubic-bezier(.23,1,.32,1)}
#bs-swipe .bs-swipe-actions button:hover .bs-swipe-icon{transform:scale(1.08)}#bs-swipe .bs-swipe-actions button:active .bs-swipe-icon{transform:scale(.9)}
#bs-swipe .bs-swipe-icon>svg:last-of-type{width:32px;height:32px;fill:#fff;filter:drop-shadow(0 1px 2px rgba(0,0,0,.45));transition:fill .2s}
#bs-swipe .bs-swipe-actions button.on .bs-swipe-icon>svg:last-of-type{fill:#00aeec}
#bs-swipe .bs-swipe-actions small{font-size:13px;font-weight:600;line-height:1;text-shadow:0 1px 2px rgba(0,0,0,.6);font-variant-numeric:tabular-nums}
#bs-swipe .bs-swipe-ring{position:absolute;inset:-4px;width:48px;height:48px;transform:rotate(-90deg);opacity:0;pointer-events:none;fill:none;stroke:#00aeec;stroke-width:3;stroke-linecap:round;stroke-dasharray:138.3;stroke-dashoffset:138.3;transition:opacity .15s}
#bs-swipe .charging .bs-swipe-ring{opacity:1;animation:bs-swipe-ring 1.3s linear forwards}
#bs-swipe .charging :is([data-swipe=like],[data-swipe=coin],[data-swipe=fav]) .bs-swipe-icon>svg:last-of-type{fill:#00aeec;animation:bs-swipe-shake .5s ease-in-out infinite}
#bs-swipe .bs-swipe-nope{position:absolute;right:24px;bottom:100px;z-index:3;display:grid;min-width:150px;padding:6px;border-radius:12px;background:#27272bf2;box-shadow:0 14px 40px #0006;pointer-events:auto;transform-origin:80% 100%;animation:bs-nope-in .22s cubic-bezier(.32,.72,0,1)}
#bs-swipe .bs-swipe-nope button{padding:9px 12px;border:0;border-radius:8px;background:none;text-align:left;font-size:13px}#bs-swipe .bs-swipe-nope button:is(:hover,:focus-visible){background:#ffffff17;outline:0}
@keyframes bs-nope-in{from{opacity:0;transform:scale(.94) translateY(6px)}}
@keyframes bs-swipe-ring{to{stroke-dashoffset:0}}
@keyframes bs-swipe-shake{0%,100%{transform:rotate(0)}25%{transform:rotate(-8deg)}75%{transform:rotate(8deg)}}
#bs-swipe .bs-swipe-svga{position:absolute;z-index:2;pointer-events:none}
#bs-swipe .bs-swipe-svga.center{width:92px;height:92px;left:calc(50% - 46px);top:calc(50% - 46px)}
#bs-swipe .bs-swipe-svga.top{width:120px;height:120px;left:calc(50% - 60px);bottom:calc(50% - 6px)}
#bs-swipe .bs-swipe-ui>:is(.bs-swipe-detail,.bs-swipe-nav,.bs-swipe-shade,.bs-swipe-info,.bs-swipe-progress,.bs-swipe-actions),#bs-swipe .bs-swipe-actions>button{transition:opacity .3s ease,visibility 0s}
#bs-swipe.idle .bs-swipe-ui>:is(.bs-swipe-detail,.bs-swipe-quality,.bs-swipe-nav,.bs-swipe-shade,.bs-swipe-info,.bs-swipe-progress,.bs-swipe-actions,.bs-swipe-dm),
#bs-swipe.clean .bs-swipe-ui>:is(.bs-swipe-detail,.bs-swipe-quality,.bs-swipe-nav,.bs-swipe-shade,.bs-swipe-info,.bs-swipe-progress,.bs-swipe-dm),
#bs-swipe.clean .bs-swipe-actions>button:not(.bs-swipe-clean){opacity:0!important;visibility:hidden!important;transition:opacity .3s ease,visibility 0s .3s!important}
#bs-swipe.idle .bs-swipe-peek i{opacity:0}
#bs-swipe .bs-swipe-clean .bs-eye-shut,#bs-swipe .bs-swipe-clean[aria-pressed=true] .bs-eye-open{display:none}#bs-swipe .bs-swipe-clean[aria-pressed=true] .bs-eye-shut{display:inline}
@media (prefers-reduced-motion:reduce){#bs-swipe :is(.bs-swipe-ui,.bs-swipe-chead){transition:none}#bs-swipe .charging .bs-swipe-icon>svg{animation:none!important}#bs-swipe .bs-swipe-peek i{transition:none}}
@media (prefers-reduced-motion:reduce){#bs-swipe .bs-swipe-slot{transition:none!important}}`;
// 评论屏蔽: comment threads and replies whose author is on the list, or whose text has a blocked word, are hidden. The
// comment section is nested shadow roots of custom elements that carry their reply data, so it is walked, not queried.
function commentBlockActive(){return !!PREFS.commentBlock&&((PREFS.commentBlockUsers||[]).length||(PREFS.commentBlockWords||[]).length);}
function commentBlocked(d){if(!d)return false;const name=d.member?.uname||'',text=d.content?.message||'';return (PREFS.commentBlockUsers||[]).includes(name)||(PREFS.commentBlockWords||[]).some(w=>w&&text.includes(w));}
function filterComments(host){
  if(!host?.shadowRoot)return;const on=commentBlockActive();
  const walk=root=>{for(const el of root.querySelectorAll('*')){
      if(el.localName==='bili-comment-thread-renderer'||el.localName==='bili-comment-reply-renderer'){const hide=on&&commentBlocked(el.data);
        if(hide&&!el.dataset.bsBlocked){el.dataset.bsBlocked='1';el.style.setProperty('display','none','important');}
        else if(!hide&&el.dataset.bsBlocked){delete el.dataset.bsBlocked;el.style.removeProperty('display');}}
      if(el.shadowRoot)walk(el.shadowRoot);}};
  walk(host.shadowRoot);
}
// ---- 评论树（commentTree，默认开）：像 YouTube 那样，回复按「回复谁」挂到那条下面再缩进一级，用线连起来 ----
// B 站的回复本来是平铺的一列，「回复 @某人」只是文字。每条回复的数据里有 parent（回复的是哪一条），据此排成树。
// 只用 CSS 的 order 调顺序、用伪元素画线，不挪 B 站自己的节点（它的渲染器会按自己的顺序复用节点）。
// 尺寸来自实测：楼主头像 40px、中心在楼左边 40px；回复整体缩进 80px，回复头像 24px、中心在回复顶部往下 23px。
const TREE_INDENT=32,TREE_ROOT_X=-40,TREE_AVATAR_Y=23;
// 最多缩进几层（设置里可改，1 到 6，默认 3），再深的按最深一层显示
const treeMax=()=>Math.min(6,Math.max(1,Math.round(Number(PREFS.commentTreeDepth)||3)));
// 不透明的固定颜色：半透明的线在不同影子层里取到的文字颜色不一样，叠在一起还会变深，接缝处深一块浅一块
const TREE_LINE='var(--bs-tree-line,#3c3c44)';
const TREE_CSS_THREAD=`#comment[data-bs-tree]{display:block;position:relative} /* 楼主评论的宿主默认是行内元素，竖线按行内框定位会是负高度、根本画不出来 */#comment[data-bs-tree]::after{content:'';position:absolute;left:39px;top:66px;bottom:-1px;width:0;border-left:2px solid ${TREE_LINE};pointer-events:none} /* 竖线、拐弯都用边框画：边框粗细浏览器统一取整，缩放下几段才一样粗 */`;
const TREE_CSS_REPLIES=`#expander-contents[data-bs-tree]{display:flex;flex-direction:column}
#expander-contents[data-bs-tree]>bili-comment-reply-renderer{position:relative;margin-left:var(--bs-indent,0px)}
#expander-contents[data-bs-tree]>#expander-footer{order:999999} /* 分页条也在回复容器里，排在最后 */
#expander-footer[data-bs-tree]{position:relative}
#expander-footer[data-bs-tree]::before{content:'';position:absolute;pointer-events:none;left:-41px;top:0;height:12px;width:35px;border-left:2px solid ${TREE_LINE};border-bottom:2px solid ${TREE_LINE};border-bottom-left-radius:10px;box-sizing:border-box}`;
// 每条回复自己的影子里：拐弯挂在头像上（表情图把一行撑高时头像会往下挪），往上伸到回复顶部为止，超出的部分裁掉
const TREE_CSS_REPLY=`:host([data-bs-tree]){clip-path:inset(-1px -4000px -4000px -4000px)} /* 上下各多 1 像素：110% 缩放时每条回复的边界落在小数像素上，不重叠就会露缝 */
#bs-tree-rails{position:absolute;inset:-1px 0;pointer-events:none;z-index:-1}#bs-tree-rails>i{position:absolute;bottom:0;width:0;border-left:2px solid ${TREE_LINE}}
:host(:not([data-bs-tree])) #bs-tree-rails{display:none}
:host([data-bs-tree]) #user-avatar::before{content:'';position:absolute;pointer-events:none;right:calc(100% + 4px);bottom:calc(50% - 1px);height:var(--bs-elbow-height,400px);width:var(--bs-elbow-width);border-left:2px solid ${TREE_LINE};border-bottom:2px solid ${TREE_LINE};border-bottom-left-radius:12px;box-sizing:border-box}`;
// 侧边评论栏窄，回复又一层层往里缩：时间、点赞数、「回复」都不许折行，也不许被压扁（以前只管住了时间，压力全落到点赞数上，
// 数字被压成一字一行、「回复」被挤出去，反馈）。一行放不下时时间单独占一行，按钮排到下面。评论树关着时也一样要管
const COMMENT_BUTTONS_CSS=`:host{container-type:inline-size;width:100%;flex-wrap:wrap;row-gap:4px}
:host>*,#like,#dislike,#reply,#pubdate{white-space:nowrap!important;flex-shrink:0!important;overflow-wrap:normal!important}
@container (max-width:270px){#pubdate{flex:0 0 100%!important}#pubdate~#like{margin-left:0!important}}`;
const treeSheets=new WeakMap(),treeSigs=new WeakMap();
function treeSheet(doc,kind){let s=treeSheets.get(doc);if(!s){const w=doc.defaultView;s={thread:new w.CSSStyleSheet(),replies:new w.CSSStyleSheet(),reply:new w.CSSStyleSheet(),buttons:new w.CSSStyleSheet()};s.thread.replaceSync(TREE_CSS_THREAD);s.replies.replaceSync(TREE_CSS_REPLIES);s.reply.replaceSync(TREE_CSS_REPLY);s.buttons.replaceSync(COMMENT_BUTTONS_CSS);treeSheets.set(doc,s);}return s[kind];}
function treeAdopt(root,sheet,on){const has=root.adoptedStyleSheets.includes(sheet);if(on&&!has)root.adoptedStyleSheets=[...root.adoptedStyleSheets,sheet];else if(!on&&has)root.adoptedStyleSheets=root.adoptedStyleSheets.filter(x=>x!==sheet);}
const treeFlag=(el,on)=>{if(!el)return;if(on)el.setAttribute('data-bs-tree','');else el.removeAttribute('data-bs-tree');};
function treeRails(r,rails){const root=r.shadowRoot;if(!root)return;let box=root.getElementById?.('bs-tree-rails')||root.querySelector('#bs-tree-rails');
  if(!rails){box?.remove();return;}
  if(!box){box=r.ownerDocument.createElement('div');box.id='bs-tree-rails';box.setAttribute('aria-hidden','true');root.append(box);}
  box.replaceChildren(...rails.map(([x,y])=>{const d=r.ownerDocument.createElement('i');d.style.cssText=`left:${x}px;top:${y}px`;return d;}));}
const TREE_PROPS=['order','--bs-indent','--bs-elbow-left','--bs-elbow-width','--bs-elbow-height'];
// 第 k 层（从 1 开始）回复的拐弯从哪一列出来：第 1 层从楼主头像，往下每层从上一层回复的头像中心（以回复区左边为 0）
const treeColumn=k=>k===1?TREE_ROOT_X:(k-2)*TREE_INDENT+12;
// 给一楼的回复排树：返回每条回复的显示顺序、缩进和要画的线（纯计算，测试直接调它）
// 先按父子关系深度优先排好顺序，超过三级的按第三级显示；线按「显示出来的层级」画：
// 一条回复后面（在出现更浅的一级之前）还有同一级的，这一列的竖线就一直连下去，不会在压平的那几层断开。
function commentTreeLayout(items,footerShown,TREE_MAX=treeMax()){
  const ids=new Set(items.map(x=>String(x.rpid))),kids=new Map(),list=[],seen=new Set();
  for(const x of items){const p=String(x.parent??''),key=ids.has(p)&&p!==String(x.rpid)?p:'root';if(!kids.has(key))kids.set(key,[]);kids.get(key).push(x);}
  const visit=(key,depth)=>{for(const x of kids.get(key)||[]){const id=String(x.rpid);if(seen.has(id))continue;seen.add(id);list.push({id,depth:Math.min(depth,TREE_MAX)});visit(id,depth+1);}};
  visit('root',1);for(const x of items)if(!seen.has(String(x.rpid)))list.push({id:String(x.rpid),depth:1});
  if(footerShown)list.push({id:null,depth:1}); // 分页条接在最后，算第一级
  // continues[i][k]：第 i 条之后、出现比 k 浅的一级之前，还有没有第 k 级的
  const out=new Map(),n=list.length,more=Array.from({length:TREE_MAX+1},()=>false);const continues=new Array(n);
  for(let i=n-1;i>=0;i--){continues[i]=more.slice();const d=list[i].depth;more[d]=true;for(let k=d+1;k<=TREE_MAX;k++)more[k]=false;}
  list.forEach((x,i)=>{if(!x.id)return;const d=x.depth,left=(d-1)*TREE_INDENT,col=treeColumn(d),rails=[];
    for(let k=1;k<=d;k++)if(continues[i][k])rails.push([treeColumn(k),0]);
    if(i+1<n&&list[i+1].depth===d+1)rails.push([treeColumn(d+1),TREE_AVATAR_Y+12]);
    // 这一列的竖线本来就穿过这条回复时，拐弯只画弯角：两条竖线叠在一起，缩放下各自取整会差 1 像素，看着变粗、错开一格（反馈）
    out.set(x.id,{order:i,depth:d,left,elbowLeft:col-1-left,elbowWidth:-4-(col-1-left),elbowShort:!!continues[i][d],rails});});
  return out;
}
function layoutCommentTree(host){
  const sr=host?.shadowRoot;if(!sr)return;const on=!!PREFS.commentTree,doc=host.ownerDocument;
  for(const thread of sr.querySelectorAll('bili-comment-thread-renderer')){const ts=thread.shadowRoot;if(!ts)continue;
    const comment=ts.querySelector('#comment'),rs=ts.querySelector('bili-comment-replies-renderer')?.shadowRoot;
    const contents=rs?.querySelector('#expander-contents'),footer=rs?.querySelector('#expander-footer');
    const replies=contents?[...contents.children].filter(e=>e.localName==='bili-comment-reply-renderer'&&e.data):[];
    const footerShown=!!footer&&!!footer.textContent.trim();
    // 楼主那条的时间在侧边栏里也会折成两行，跟回复一起管
    const buttons=[comment,...replies].map(r=>r?.shadowRoot?.querySelector('bili-comment-action-buttons-renderer')).filter(b=>b?.shadowRoot);
    const sig=on+'|'+treeMax()+'|'+replies.map(r=>r.data.rpid+':'+r.data.parent).join(',')+'|'+footerShown+'|'+buttons.length;
    if(treeSigs.get(thread)===sig)continue;treeSigs.set(thread,sig);
    treeAdopt(ts,treeSheet(doc,'thread'),on);if(rs)treeAdopt(rs,treeSheet(doc,'replies'),on);
    treeFlag(comment,on&&replies.length>0);treeFlag(contents,on&&replies.length>0);treeFlag(footer,on&&replies.length>0&&footerShown);
    for(const r of replies){if(r.shadowRoot)treeAdopt(r.shadowRoot,treeSheet(doc,'reply'),on);treeFlag(r,on);}
    for(const b of buttons)treeAdopt(b.shadowRoot,treeSheet(doc,'buttons'),true);
    if(!on||!replies.length){for(const r of replies){for(const k of TREE_PROPS)r.style.removeProperty(k);treeRails(r,null);}continue;}
    const layout=commentTreeLayout(replies.map(r=>({rpid:r.data.rpid,parent:r.data.parent})),footerShown);
    for(const r of replies){const t=layout.get(String(r.data.rpid));if(!t)continue;
      // 竖线用 2 像素的左边框画，跟楼主那条、拐弯一样粗：以前用背景渐变画，125%、133% 缩放下会糊成两个半像素，
      // 接在楼主那条下面就显得变粗、错开一格（反馈）
      treeRails(r,t.rails.map(([x,y])=>[x-t.left-1,y]));
      r.style.order=String(t.order);r.style.setProperty('--bs-indent',t.left+'px');r.style.setProperty('--bs-elbow-left',t.elbowLeft+'px');r.style.setProperty('--bs-elbow-width',t.elbowWidth+'px');r.style.setProperty('--bs-elbow-height',t.elbowShort?'14px':'400px');
}
  }
}
if(!CHROME_VIEW)setInterval(()=>{for(const host of document.querySelectorAll('bili-comments'))layoutCommentTree(host);},700);
const VIDEO_COMMENT_LAYOUT='(max-width: 1060px)';
let videoCommentsTabs,videoCommentsMedia;
function removeVideoCommentsTabs(){
  if(!videoCommentsTabs)return;
  const {comments,placeholder,panel,bar}=videoCommentsTabs;
  if(comments.parentNode===panel&&placeholder.parentNode){
    if(comments.isConnected&&placeholder.isConnected&&typeof placeholder.parentNode.moveBefore==='function')placeholder.parentNode.moveBefore(comments,placeholder);
    else placeholder.before(comments);
  }
  placeholder.remove();bar.remove();panel.remove();videoCommentsTabs=null;
}
function syncVideoCommentsTabs(kind=pageKind()){
  if(!PAGE_VIEW||PREFS.videoCommentsTabs!==true||kind!=='video'){removeVideoCommentsTabs();return;}
  if(!videoCommentsMedia){
    videoCommentsMedia=matchMedia(VIDEO_COMMENT_LAYOUT);
    videoCommentsMedia.addEventListener('change',()=>syncVideoCommentsTabs());
  }
  if(videoCommentsMedia.matches){removeVideoCommentsTabs();return;}
  const layout=document.querySelector('.video-container-v1,.video-container-v2,.video-container');if(pageAppPending(layout))return;
  const left=layout?.querySelector(':scope > .left-container'),right=layout?.querySelector(':scope > .right-container');
  const state=videoCommentsTabs;
  // If the site mounted a new comment area or replaced a column, use its new component.
  const incoming=left?.querySelector('#commentapp');
  if(state&&(state.right!==right||!state.placeholder.isConnected||!state.panel.isConnected||state.comments.parentNode!==state.panel||incoming)){
    if(incoming)state.placeholder.remove();
    removeVideoCommentsTabs();
  }
  if(videoCommentsTabs){videoCommentsTabs.syncHash();return;}
  const comments=incoming||left?.querySelector('#commentapp');
  if(!right||!comments)return;
  const placeholder=document.createComment('Bili-Space comment position');
  comments.before(placeholder);
  const bar=document.createElement('div'),panel=document.createElement('div');
  bar.id='bili-space-comment-tabs';bar.setAttribute('role','tablist');bar.setAttribute('aria-label','视频右栏');
  bar.innerHTML='<button type="button" role="tab" id="bs-video-intro-tab">简介</button><button type="button" role="tab" id="bs-video-comments-tab" aria-controls="bs-video-comments-panel">评论</button>';
  panel.id='bs-video-comments-panel';panel.setAttribute('role','tabpanel');panel.setAttribute('aria-labelledby','bs-video-comments-tab');panel.tabIndex=0;
  right.prepend(bar,panel);
  if(typeof panel.moveBefore==='function')panel.moveBefore(comments,null);
  else panel.append(comments);
  const tabs=[...bar.children];
  const select=index=>{
    panel.hidden=index!==1;bar.dataset.tab=index===1?'comments':'intro';
    tabs.forEach((tab,i)=>{tab.setAttribute('aria-selected',String(index===i));tab.tabIndex=index===i?0:-1;});
  };
  tabs.forEach((tab,i)=>tab.addEventListener('click',()=>select(i)));
  bar.addEventListener('keydown',e=>{
    if(!tabs.includes(e.target)||!['ArrowLeft','ArrowRight','Home','End'].includes(e.key))return;
    e.preventDefault();e.stopPropagation();
    const i=e.key==='Home'?0:e.key==='End'?1:1-tabs.indexOf(e.target);select(i);tabs[i].focus();
  });
  let hash;
  const syncHash=()=>{if(hash===location.hash)return;hash=location.hash;if(/^#(?:comment|reply)/i.test(hash))select(1);};
  videoCommentsTabs={comments,placeholder,panel,bar,right,syncHash};
  select(0);syncHash();watchI18n(bar);
}

const COMMENT_IMAGE_PATH=/^\/bfs\/(?:new_dyn|album|comment)\/[\w./-]+\.(?:avif|webp|jpe?g|png|gif|bmp)(?:@[^/?#]*)?$/i;
function commentImageUrl(event){
  const path=event.composedPath();
  const image=path.find(el=>el?.tagName==='IMG');
  if(!image||!path.some(el=>el?.id==='commentapp'||el?.localName==='bili-comments'||el?.localName==='bili-photoswipe'))return '';
  try{
    const url=new URL(image.currentSrc||image.src,image.ownerDocument.baseURI);
    if(!/^https?:$/.test(url.protocol)||url.username||url.password||url.port||!/^i\d+\.hdslb\.com$/i.test(url.hostname)||!COMMENT_IMAGE_PATH.test(url.pathname))return '';
    return 'https://'+url.hostname+url.pathname.split('@')[0];
  }catch{return '';}
}
const postCommentImageSave=(()=>{
  try{const view=window.chrome.webview;return view.postMessage.bind(view);}catch{return null;}
})();
let closeCommentImageMenu;
function installCommentImageMenu(doc,isActive=()=>true){
  if(NATIVE_PLATFORM!=='windows')return;
  doc.addEventListener('contextmenu',e=>{
    closeCommentImageMenu?.();
    if(PREFS.saveCommentImages!==true||!isActive()||e.defaultPrevented)return;
    const url=commentImageUrl(e);if(!url)return;
    e.preventDefault();e.stopImmediatePropagation();
    const win=doc.defaultView,focus=doc.activeElement;
    const menu=doc.createElement('div');menu.id='bili-space-comment-image-menu';menu.setAttribute('popover','manual');
    menu.style.cssText='position:fixed;inset:auto;margin:0;padding:0;border:0;background:transparent;overflow:visible;z-index:2147483647';
    const button=doc.createElement('button');button.type='button';button.textContent=translateText('保存图片…');
    button.style.cssText='display:block;text-align:left;cursor:pointer;color:var(--text1,#161618);background:var(--bg1,#fafafa);border:1px solid var(--line_regular,#909399);border-radius:8px;padding:9px 14px;font:inherit;box-shadow:0 4px 16px #0004;visibility:visible';
    menu.append(button);doc.documentElement.append(menu);
    try{menu.showPopover?.();}catch{}
    const left=Math.max(0,Math.min(e.clientX,win.innerWidth-menu.offsetWidth-4));
    const top=Math.max(0,Math.min(e.clientY,win.innerHeight-menu.offsetHeight-4));
    menu.style.left=left+'px';menu.style.top=top+'px';
    const controller=new AbortController();
    const options={capture:true,signal:controller.signal};
    const close=(restore=false)=>{controller.abort();menu.remove();closeCommentImageMenu=null;if(restore&&focus?.isConnected)focus.focus({preventScroll:true});};
    closeCommentImageMenu=close;
    button.addEventListener('click',event=>{
      close(true);
      if(event.isTrusted&&e.isTrusted&&PREFS.saveCommentImages===true&&isActive()&&typeof PLUGIN_TOKEN==='string')postCommentImageSave?.({type:'save-comment-image',url,token:PLUGIN_TOKEN});
    });
    doc.addEventListener('pointerdown',event=>{if(!event.composedPath().includes(menu))close();},options);
    win.addEventListener('scroll',()=>close(),options);
    win.addEventListener('resize',()=>close(),options);
    win.addEventListener('blur',()=>close(),options);
    doc.addEventListener('keydown',event=>{if(event.key==='Escape'||event.key==='Tab'){event.preventDefault();event.stopImmediatePropagation();close(true);}},options);
    button.focus({preventScroll:true});
  },true);
}

let commentBlockWasOn=false;
if(CONTENT_VIEW)setInterval(()=>{const on=!!commentBlockActive();if(!on&&!commentBlockWasOn)return;commentBlockWasOn=on;for(const host of document.querySelectorAll('bili-comments'))filterComments(host);},800);
// UP 主更新通知: the header layer (always alive, signed in) checks the followed-video feed every four minutes and hands
// new uploads to the native card at the bottom right of the screen. The first look only sets the baseline.
async function upFeed(){
  let j;try{j=await (await fetch('https://api.bilibili.com/x/polymer/web-dynamic/v1/feed/all?timezone_offset=-480&type=video&page=1',{credentials:'include'})).json();}catch{return [];}
  return (j?.data?.items||[]).map(it=>{const a=it.modules?.module_author||{},v=it.modules?.module_dynamic?.major?.archive||{};return {bvid:v.bvid,title:v.title,cover:v.cover,name:a.name,face:a.face,ts:Number(a.pub_ts)||0};}).filter(x=>x.bvid&&x.ts);
}
function upNotifyPayload(items){const dark=PREFS.theme==='dark'||(PREFS.theme==='system'&&matchMedia('(prefers-color-scheme: dark)').matches);return {items,dark,accent:PREFS.accent};}
async function checkUpUpdates(){
  if(!CHROME_VIEW||!PREFS.upNotify)return;const uid=(document.cookie.match(/(?:^|;\s*)DedeUserID=(\d+)/)||[])[1];if(!uid)return;
  const items=await upFeed();if(!items.length)return;
  const key='bs-up-seen-'+uid;let seen=0;try{seen=Number(localStorage.getItem(key))||0;}catch{}
  const newest=Math.max(...items.map(x=>x.ts));try{localStorage.setItem(key,String(Math.max(seen,newest)));}catch{}
  if(!seen)return;
  const fresh=items.filter(x=>x.ts>seen&&Date.now()/1000-x.ts<6*3600).sort((a,b)=>b.ts-a.ts).slice(0,3);
  if(fresh.length)native('up-notify',upNotifyPayload(fresh));
}
async function testUpNotify(){const items=(await upFeed()).slice(0,2);if(items.length)native('up-notify',upNotifyPayload(items));return items.length;}
if(CHROME_VIEW){setTimeout(checkUpUpdates,45000);setInterval(checkUpUpdates,4*60*1000);}
// 视频线路 (CDN choice): the thread ripper already downloads from several of Bilibili's video servers at once; this picks
// which ones, through its own settings (its mode and customHosts, kept in the GM "sync" value). The hosts are the ones the
// thread ripper itself knows. Latency is the time to the first reply from each server's root (it answers at once, without a
// video), the best available measure before a video is open. Changes reach newly opened videos.
const CDN_NODES=[['upos-sz-mirrorali.bilivideo.com','阿里云'],['upos-sz-mirrorcos.bilivideo.com','腾讯云'],['upos-sz-mirrorcoso1.bilivideo.com','腾讯云 2'],['upos-sz-mirrorhw.bilivideo.com','华为云'],['upos-sz-mirrorbd.bilivideo.com','百度云'],['upos-sz-mirrorbos.bilivideo.com','百度智能云 BOS'],['upos-sz-mirror08c.bilivideo.com','08c'],['upos-sz-mirror14b.bilivideo.com','14b'],['upos-sz-estgoss.bilivideo.com','estgoss'],['upos-sz-mirroraliov.bilivideo.com','阿里云 · 海外'],['upos-sz-mirrorcosov.bilivideo.com','腾讯云 · 海外'],['cn-hk-eq-01-01.bilivideo.com','香港 01'],['cn-hk-eq-01-03.bilivideo.com','香港 03']];
let cdnLatency={};
function btrSync(){let v;try{v=typeof gmValues!=='undefined'?gmValues.sync:GM_INITIAL?.sync;}catch{}if(typeof v==='string')try{v=JSON.parse(v);}catch{v=null;}return v&&typeof v==='object'?v:{};}
function saveBtrSync(patch){const next={...btrSync(),...patch};GM.setValue('sync',JSON.stringify(next));return next;}
function cdnRows(){
  // 「自动」按这台电脑实测的首字节时间和速度给所有节点排序（含 B 站给出的原始地址）；没亲手选过的旧默认「大陆」也算自动。
  const b=btrSync(),mode=['overseas','custom','auto'].includes(b.mode)?b.mode:b.mode==='mainland'&&b.modeChosen===true?'mainland':'auto',chosen=new Set(Array.isArray(b.customHosts)?b.customHosts:[]);
  const nodes=[...CDN_NODES].sort((x,y)=>(cdnLatency[x[0]]??1e9)-(cdnLatency[y[0]]??1e9));
  return `<div class="section-label">视频线路</div><div class="row"><label for="cdn-mode">下载视频用的服务器<span class="hint">线程撕裂者会同时从这些 B站服务器下载，重新打开视频后生效</span></label><select id="cdn-mode" style="max-width:220px">${[['auto','自动 · 按实测最快'],['mainland','自动 · 大陆节点'],['overseas','自动 · 海外节点'],['custom','指定节点']].map(([v,t])=>`<option value="${v}" ${v===mode?'selected':''}>${t}</option>`).join('')}</select></div>`+
    `<div id="cdn-custom" ${mode==='custom'?'':'hidden'}>${nodes.map(([h,n])=>{const ms=cdnLatency[h];return `<div class="row"><label for="cdn-${h}">${escapeHtml(n)}<span class="hint">${h}</span></label><span class="status" style="margin-left:auto;margin-right:12px">${ms==null?'':ms<0?'超时':ms+' ms'}</span><input id="cdn-${h}" type="checkbox" data-cdn-host="${h}" ${chosen.has(h)?'checked':''}></div>`;}).join('')}</div>`+
    `<div class="actions"><button id="cdn-test" class="link">测速</button>${mode==='custom'?'<button id="cdn-fastest" class="link">选最快的 3 个</button>':''}<span class="status" id="cdn-status"></span></div>`;
}
async function cdnProbe(host){
  let best=-1;for(let i=0;i<3;i++){const ctl=new AbortController(),t=setTimeout(()=>ctl.abort(),3000),start=performance.now();
    try{await fetch(`https://${host}/?bs-probe=${Date.now()}${i}`,{mode:'no-cors',cache:'no-store',signal:ctl.signal,credentials:'omit',referrerPolicy:'no-referrer'});const ms=Math.round(performance.now()-start);if(best<0||ms<best)best=ms;}catch{}clearTimeout(t);}
  return best;
}
async function cdnTest(){
  const line=shadow&&$('#cdn-status',shadow);if(line)line.textContent='正在测速…';
  const results=await Promise.all(CDN_NODES.map(async([h])=>[h,await cdnProbe(h)]));cdnLatency=Object.fromEntries(results);
  if(shadow&&$('#cdn-mode',shadow))renderSettings();
  const ok=results.filter(([,ms])=>ms>=0).sort((a,b)=>a[1]-b[1]);
  toast(ok.length?`测速完成，最快的是 ${CDN_NODES.find(n=>n[0]===ok[0][0])[1]}（${ok[0][1]} ms）`:'所有节点都没有响应');
  return results;
}

// 引导里 1.0 新加的几页：大翻新（0.1.62）之后才有的功能。插图是线条画，跟着强调色
const OB_ART={
 dock:'<svg viewBox="0 0 96 64"><rect x="4" y="6" width="88" height="52" rx="6"/><rect x="10" y="13" width="54" height="38" rx="3" class="f"/><rect x="70" y="13" width="16" height="10" rx="2"/><rect x="70" y="27" width="16" height="10" rx="2"/><rect x="70" y="41" width="16" height="10" rx="2"/></svg>',
 inline:'<svg viewBox="0 0 96 64"><rect x="4" y="6" width="88" height="52" rx="6"/><rect x="12" y="13" width="72" height="30" rx="3" class="f"/><path d="M12 50h44M12 55h28"/></svg>',
 tree:'<svg viewBox="0 0 96 64"><circle cx="14" cy="12" r="5" class="f"/><path d="M24 10h50M24 15h34"/><path d="M14 18v30M14 30q0 4 4 4h8M14 48q0 4 4 4h8"/><circle cx="32" cy="34" r="4"/><path d="M40 32h40M40 36h24"/><circle cx="32" cy="52" r="4"/><path d="M40 50h36M40 54h20"/></svg>',
 flat:'<svg viewBox="0 0 96 64"><circle cx="14" cy="12" r="5" class="f"/><path d="M24 10h50M24 15h34"/><circle cx="14" cy="32" r="5"/><path d="M24 30h50M24 35h30"/><circle cx="14" cy="52" r="5"/><path d="M24 50h44M24 55h26"/></svg>',
 fast:'<svg viewBox="0 0 96 64"><rect x="14" y="8" width="68" height="40" rx="5"/><path d="m42 19 15 9-15 9Z" class="f"/><path d="M26 56h44"/><path d="M26 56h30" class="a"/></svg>',
 slow:'<svg viewBox="0 0 96 64"><rect x="14" y="8" width="68" height="40" rx="5"/><circle cx="48" cy="28" r="9"/><path d="M48 22v6l4 3"/><path d="M26 56h44"/></svg>',
 skip:'<svg viewBox="0 0 96 64"><path d="M8 40h80"/><path d="M34 40h28" class="a"/><path d="M34 26q14-14 28 0" class="a"/><path d="m58 21 4 5-6 1" class="a"/><circle cx="20" cy="40" r="4" class="f"/></svg>',
 keep:'<svg viewBox="0 0 96 64"><path d="M8 40h80"/><path d="M34 40h28" class="a"/><circle cx="20" cy="40" r="4" class="f"/></svg>',
 market:'<svg viewBox="0 0 96 64"><rect x="4" y="5" width="88" height="54" rx="6"/><rect x="11" y="12" width="46" height="8" rx="4"/><rect x="11" y="26" width="22" height="26" rx="4" class="f"/><rect x="37" y="26" width="22" height="26" rx="4"/><rect x="63" y="26" width="22" height="26" rx="4"/><path d="M22 32v10m-5-5 5 5 5-5M17 47h10" class="a"/></svg>',
 light:'<svg viewBox="0 0 96 64"><rect x="10" y="10" width="20" height="44" rx="3" class="f"/><rect x="38" y="10" width="20" height="44" rx="3"/><rect x="66" y="10" width="20" height="44" rx="3"/></svg>',
 many:'<svg viewBox="0 0 96 64"><rect x="8" y="10" width="14" height="44" rx="3" class="f"/><rect x="26" y="10" width="14" height="44" rx="3" class="f"/><rect x="44" y="10" width="14" height="44" rx="3" class="f"/><rect x="62" y="10" width="14" height="44" rx="3"/><rect x="80" y="10" width="8" height="44" rx="3"/></svg>'};
const obArt=name=>`<i class="ob-art">${OB_ART[name]}</i>`;
function ONBOARDING_NEW_PAGES(choice,copy){
  const pick=(key,value,label,art)=>choice('data-pref-choice',`${key}:${JSON.stringify(value)}`,PREFS[key]===value,obArt(art),label);
  const windows=NATIVE_PLATFORM==='windows',pages=[];
  if(windows)pages.push(copy('视频坞','点开的视频放在哪','放进视频坞，可以边看边逛，在几个视频之间切换；也可以像网页版一样，直接在当前页面播放。')+
    `<div class="ob-visual ob-choices ob-two">${pick('videoDock',true,'放进视频坞','dock')}${pick('videoDock',false,'在当前页面播放','inline')}</div>`);
  pages.push(copy('评论树','回复要不要排成树','评论树把每条回复放到它回复的那条下面，往里缩一级，用线连起来，能看出谁在回复谁。')+
    `<div class="ob-visual ob-choices ob-two">${pick('commentTree',true,'评论树','tree')}${pick('commentTree',false,'平铺一列','flat')}</div>`);
  pages.push(copy('推荐','首页推荐筛一遍','点一下打开或关掉。更多条件，比如最低播放量和屏蔽词，在首页左下角的过滤按钮里。')+
    `<div class="ob-visual ob-chips">${[['feedOnlyFollow','只看关注'],['feedHideWatched','不推荐看过的'],['watchedBadge','标记看过的视频']].map(([key,label])=>`<button type="button" class="ob-chip" data-pref-toggle="${key}" aria-pressed="${key==='watchedBadge'?PREFS[key]!==false:!!PREFS[key]}">${label}</button>`).join('')}</div>`);
  if(windows)pages.push(copy('首页预加载','鼠标停一下就先打开','鼠标停在首页的视频上时，后台先把它打开，点进去马上就能播。会多用一点流量。')+
    `<div class="ob-visual ob-choices ob-two">${pick('homePreload',true,'先打开','fast')}${pick('homePreload',false,'点了再打开','slow')}</div>`);
  pages.push(copy('跳过恰饭','自动跳过广告片段','播到 UP 主的恰饭片段时自动跳过，跳过后可以点「撤销」看回去。只发送视频编号哈希的前 4 位。')+
    `<div class="ob-visual ob-choices ob-two">${pick('sponsorCommunityLookup',true,'自动跳过','skip')}${pick('sponsorCommunityLookup',false,'照常播放','keep')}</div>`);
  if(windows)pages.push(copy('插件市场','缺什么，去市场里找','别人写好的插件，点一下就能装：换外观、加功能都有。在 设置 → 扩展 → 插件市场。')+
    `<div class="ob-visual ob-market">${obArt('market')}</div>`);
  if(windows)pages.push(copy('省内存','内存紧的话省着用','不提前准备视频页，最多同时留下 3 个视频，所以打开视频会慢一点。')+
    `<div class="ob-visual ob-choices ob-two">${pick('memorySaver',true,'省内存','light')}${pick('memorySaver',false,'打开更快','many')}</div>`);
  return pages;
}
function showOnboarding(){
  const renewed=!(typeof RUNTIME!=='undefined'&&RUNTIME.firstRun);
  const still=matchMedia('(prefers-reduced-motion: reduce)').matches,EASE='cubic-bezier(.32,.72,0,1)';
  const previous=shadow.activeElement,layer=document.createElement('div');layer.id='onboarding';layer.className='ob-layer';
  const card=document.createElement('section');card.className='ob-card';card.setAttribute('role','dialog');card.setAttribute('aria-modal','true');
  const zoom=Number(PREFS.settingsZoom)||100;
  const choice=(attr,value,pressed,inner,label)=>`<button type="button" class="ob-choice" ${attr}="${value}" aria-pressed="${pressed}">${inner}<span class="ob-choice-label">${label}</span></button>`;
  const copy=(eyebrow,title,body,extra='')=>`<div class="ob-copy"><p class="ob-eyebrow">${eyebrow}</p><h2>${title}</h2><p class="ob-body">${body}</p>${extra}</div>`;
  const pages=[
    copy(renewed?APP_META.version+' · 大翻新':'欢迎',renewed?'Bili-Space 1.0':'欢迎使用 Bili-Space',
      renewed?'1.0 来了。设置重新排了一遍，又多了评论树、弹幕列表和首页过滤。先看看有哪些变化，再把新加的几项一起设好。':'一个更安静、更顺手的 B 站桌面客户端。花半分钟，把它调成你喜欢的样子。',
      renewed?`<ul class="ob-points"><li>设置按用途重新分组，找起来更快</li><li>评论树和弹幕列表，回复和弹幕都看得更清楚</li><li>首页推荐可以按关注、播放量和时长筛</li></ul>`:'')+
    `<figure class="ob-gallery ob-visual"><div class="ob-frame">${ONBOARDING_SHOTS.map(([f,t],i)=>`<img src="${onboardingAsset(f)}" alt="${t}" decoding="async" class="${i?'':'ob-on'}">`).join('')}</div>
     <figcaption><b>${ONBOARDING_SHOTS[0][1]}</b><span>${ONBOARDING_SHOTS[0][2]}</span></figcaption>
     <div class="ob-dots" role="tablist" aria-label="界面展示">${ONBOARDING_SHOTS.map(([,t],i)=>`<button type="button" role="tab" aria-label="${t}" aria-selected="${!i}" data-shot="${i}"></button>`).join('')}</div></figure>`,
    copy('主题','选一个主题','深色看久了不累眼，浅色更清爽。跟随系统会随 Windows 的设置自动切换。')+
    `<div class="ob-visual ob-choices">${[['light','浅色'],['dark','深色'],['system','跟随系统']].map(([id,t])=>choice('data-theme-choice',id,PREFS.theme===id,`<i class="ob-mock ob-${id}"><b></b><em></em><em></em></i>`,t)).join('')}</div>`,
    copy('强调色','挑一个强调色','按钮、进度条、选中的标签和开关都会用它。')+
    `<div class="ob-visual ob-accent-stage"><div class="ob-accent-preview" aria-hidden="true"><div class="ob-tabs"><span class="ob-tab-on">首页</span><span>动态</span><span>历史</span></div><div class="ob-bar"><i></i></div><div class="ob-preview-row"><span class="ob-fake-button">关注</span><span class="ob-fake-switch"><i></i></span></div></div>
     <div class="ob-swatches">${ONBOARDING_ACCENTS.map(([c,n])=>`<button type="button" class="ob-swatch" data-accent="${c}" style="--c:${c}" aria-label="${n}" title="${n}" aria-pressed="${PREFS.accent===c}"></button>`).join('')}</div></div>`,
    copy('字体','选一种字体','抖音美好体更圆润耐看，系统字体更紧凑。只影响客户端自己的界面。')+
    `<div class="ob-visual ob-choices ob-two">${choice('data-font-choice','true',!!PREFS.font,'<i class="ob-sample" style="font-family:BiliDouyin,sans-serif">看视频<br>更舒服</i>','抖音美好体')}${choice('data-font-choice','false',!PREFS.font,'<i class="ob-sample" style="font-family:\'Microsoft YaHei UI\',sans-serif">看视频<br>更舒服</i>','系统字体')}</div>`,
    copy('动效','按钮要不要弹一下','弹性按钮会在鼠标移上去时轻轻弹一下。把鼠标放到左边的按钮上试试。')+
    `<div class="ob-visual ob-choices ob-two">${choice('data-bounce-choice','true',!!PREFS.experimentalBounce,'<i class="ob-demo ob-demo-bounce"><span>移上来</span></i>','弹性')}${choice('data-bounce-choice','false',!PREFS.experimentalBounce,'<i class="ob-demo"><span>移上来</span></i>','安静')}</div>`,
    copy('顶栏','顶栏放哪些按钮','点一下切换显示或隐藏，以后在「个性化 → 顶栏」里还能调顺序以外的更多细节。')+
    `<div class="ob-visual ob-chips">${HEADER_ITEMS.map(([key,label])=>`<button type="button" class="ob-chip" data-pref-toggle="${key}" aria-pressed="${PREFS[key]!==false}">${label}</button>`).join('')}</div>`,
    copy('首页','首页每行放几个视频','自动会随窗口宽度变化；固定数量时，窗口变宽也至少放这么多。')+
    `<div class="ob-visual ob-choices ob-four">${[[0,'自动'],[4,'4 个'],[5,'5 个'],[6,'6 个']].map(([n,t])=>choice('data-pref-choice',`feedColumns:${n}`,Number(PREFS.feedColumns)===n,`<i class="ob-grid" style="--n:${n||4}">${'<b></b>'.repeat((n||4)*2)}</i>`,t)).join('')}</div>`,
    copy('页面缩放','页面里的字大一点','B 站页面整体放大或缩小。最大化和全屏时客户端还会自动放大，这里调的是基础大小。')+
    `<div class="ob-visual ob-zoom-stage"><div class="ob-page-preview" style="--p:${(Number(PREFS.zoom)||100)/100}" aria-hidden="true"><b>【4K】城市夜景延时摄影</b><small>UP 主 · 3.2 万播放 · 2 小时前</small></div>
     <div class="ob-range"><span>小</span><input type="range" min="75" max="150" step="5" value="${Number(PREFS.zoom)||100}" data-ob-page-zoom aria-label="页面缩放"><span>大</span><output>${Number(PREFS.zoom)||100}%</output></div></div>`,
    copy('字号','设置界面的字号','觉得设置里的字太小就拉大一点，只影响设置窗口。')+
    `<div class="ob-visual ob-zoom-stage"><div class="ob-zoom-preview" style="--z:${zoom/100}" aria-hidden="true"><div><b>弹性按钮</b><small>鼠标移到客户端按钮上时轻轻弹一下</small></div><span class="ob-fake-switch ob-on"><i></i></span></div>
     <div class="ob-range"><span>小</span><input type="range" min="80" max="160" step="5" value="${zoom}" data-ob-zoom aria-label="设置界面字号"><span>大</span><output>${zoom}%</output></div></div>`,
    copy('页面净化','要不要屏蔽广告','屏蔽首页和视频页里的推广卡片、广告位，推荐流更干净。')+
    `<div class="ob-visual ob-choices ob-two">${choice('data-pref-choice','hideAds:true',PREFS.hideAds!==false,'<i class="ob-icon">✓</i>','屏蔽广告')}${choice('data-pref-choice','hideAds:false',PREFS.hideAds===false,'<i class="ob-icon ob-muted">—</i>','保留原样')}</div>`,
    copy('声音','让每个视频音量差不多','声音平衡会把特别响和特别小声的视频拉到接近的音量，切换视频不用再调音量。')+
    `<div class="ob-visual ob-choices ob-two">${choice('data-pref-choice','soundBalance:true',PREFS.soundBalance!==false,'<i class="ob-wave ob-even"><b></b><b></b><b></b><b></b><b></b></i>','开启平衡')}${choice('data-pref-choice','soundBalance:false',PREFS.soundBalance===false,'<i class="ob-wave"><b></b><b></b><b></b><b></b><b></b></i>','保持原声')}</div>`,
    ...ONBOARDING_NEW_PAGES(choice,copy),
    copy('关闭窗口','点关闭按钮时','最小化到托盘可以继续在后台收到消息和更新；直接退出会完全关掉客户端。')+
    `<div class="ob-visual ob-choices ob-two">${choice('data-pref-choice','closeAction:=tray',PREFS.closeAction!=='exit','<i class="ob-icon">⌄</i>','最小化到托盘')}${choice('data-pref-choice','closeAction:=exit',PREFS.closeAction==='exit','<i class="ob-icon">×</i>','直接退出')}</div>`,
    `<div class="ob-copy ob-center"><div class="ob-check" aria-hidden="true"><svg viewBox="0 0 24 24"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg></div><p class="ob-eyebrow">完成</p><h2>一切就绪</h2>
     <p class="ob-body">更多选项都在设置里，按外观、首页、播放、视频页分好了组，慢慢调。</p></div>`
  ];
  const last=pages.length-1;
  card.innerHTML=`<div class="ob-progress" aria-hidden="true">${pages.map(()=>'<i></i>').join('')}</div>
<div class="ob-stage">${pages.map((html,i)=>`<div class="ob-step${i?'':' ob-show'}${i===last?' ob-final':''}" data-step="${i}" tabindex="-1">${html}</div>`).join('')}</div>
<footer class="ob-foot"><button type="button" class="ob-ghost" data-ob="skip">${renewed?'还是现在好':'跳过'}</button><span class="ob-gap"></span><button type="button" class="ob-ghost" data-ob="back" hidden>上一步</button><button type="button" class="ob-ghost" data-ob="finish" hidden>开始使用</button><button type="button" class="ob-primary" data-ob="next">开始设置</button></footer>`;
  layer.append(card);shadow.append(layer);native('tour-backdrop',{on:true});
  const steps=$$('.ob-step',card),bars=$$('.ob-progress i',card),next=$('[data-ob=next]',card),back=$('[data-ob=back]',card),skip=$('[data-ob=skip]',card),finish=$('[data-ob=finish]',card);
  let step=0,motions=[];
  // Gallery: crossfades every 4.5 s, pauses while the pointer is on it; the dots pick a shot.
  const shots=$$('.ob-frame img',card),dots=$$('.ob-dots button',card),caption=$('figcaption',card);let shot=0,cycle=0;
  const showShot=i=>{shot=(i+shots.length)%shots.length;shots.forEach((im,k)=>im.classList.toggle('ob-on',k===shot));dots.forEach((d,k)=>d.setAttribute('aria-selected',String(k===shot)));caption.firstChild.textContent=ONBOARDING_SHOTS[shot][1];caption.lastChild.textContent=ONBOARDING_SHOTS[shot][2];};
  const play=()=>{clearInterval(cycle);if(!still&&step===0)cycle=setInterval(()=>showShot(shot+1),4500);};
  dots.forEach(d=>d.addEventListener('click',()=>{showShot(Number(d.dataset.shot));play();}));
  const gallery=$('.ob-gallery',card);gallery.addEventListener('pointerenter',()=>clearInterval(cycle));gallery.addEventListener('pointerleave',play);play();
  const render=()=>{bars.forEach((b,i)=>b.classList.toggle('ob-done',i<=step));back.hidden=step===0;skip.hidden=step===last;finish.hidden=step!==last;
    next.textContent=step===0?'开始设置':step===last?'打开设置':'下一步';card.setAttribute('aria-label',$('h2',steps[step])?.textContent||'');};
  // One page out, the next in: they slide a little in the reading direction and cross-fade; the new page's copy and
  // visual arrive a beat apart. Only transform and opacity move. A new turn finishes the previous one at once.
  const go=to=>{
    if(to===step||to<0||to>last)return;const from=steps[step],into=steps[to],dir=to>step?1:-1;
    motions.forEach(m=>m.finish());motions=[];steps.forEach(x=>{if(x!==from)x.classList.remove('ob-show');});
    // A page that left earlier may still hold its exit pose; clear the script motions (CSS ones restart on display).
    into.getAnimations({subtree:true}).forEach(m=>{if(!(m instanceof CSSAnimation))m.cancel();});
    step=to;if(steps[step].querySelector('.ob-market')&&!PREFS.marketGuideSeen)update({marketGuideSeen:true});render();play();into.classList.add('ob-show');
    if(still){from.classList.remove('ob-show');}
    else{
      const out=from.animate([{opacity:1,transform:'none'},{opacity:0,transform:`translateX(${-36*dir}px)`}],{duration:240,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});
      out.finished.then(()=>{if(steps[step]!==from)from.classList.remove('ob-show');out.cancel();},()=>{});motions.push(out);
      for(const [k,part] of [...into.children].entries())motions.push(part.animate([{opacity:0,transform:`translateX(${44*dir}px)`},{opacity:1,transform:'none'}],{duration:420,delay:90+k*60,easing:EASE,fill:'backwards'}));
    }
    into.focus({preventScroll:true});
  };
  let closed=false;
  const close=openPersonal=>{if(closed)return;closed=true;clearInterval(cycle);update({onboardingSeen:true,onboarding10Seen:true});scheduleWhatsNew(1600);native('tour-backdrop',{on:false});
    const done=()=>{layer.remove();if(openPersonal){currentTab='appearance';openSettings();}else previous?.focus?.();};
    // The card leaves first; the veil over the client then lifts slowly while the page behind un-blurs.
    if(still)done();else{card.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(8px) scale(.96)'}],{duration:260,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'});layer.animate([{opacity:1},{opacity:0}],{duration:900,delay:120,easing:'cubic-bezier(.32,.72,0,1)',fill:'forwards'}).onfinish=done;}};
  const press=(selector,chosen)=>$$(selector,card).forEach(b=>b.setAttribute('aria-pressed',String(b===chosen)));
  card.addEventListener('click',e=>{const action=e.target.closest('[data-ob]')?.dataset.ob;
    if(action==='next'){if(step<last)go(step+1);else close(true);}
    else if(action==='back')go(step-1);
    else if(action==='skip'||action==='finish'){close(false);if(action==='skip'&&renewed)toast('已保留你现在的设置');}
    const theme=e.target.closest('[data-theme-choice]');if(theme){update({theme:theme.dataset.themeChoice});press('[data-theme-choice]',theme);}
    const swatch=e.target.closest('[data-accent]');if(swatch){update({accent:swatch.dataset.accent,progressColor:swatch.dataset.accent});press('[data-accent]',swatch);}
    const font=e.target.closest('[data-font-choice]');if(font){update({font:font.dataset.fontChoice==='true'});press('[data-font-choice]',font);}
    const bounce=e.target.closest('[data-bounce-choice]');if(bounce){update({experimentalBounce:bounce.dataset.bounceChoice==='true'});press('[data-bounce-choice]',bounce);}
    const pick=e.target.closest('[data-pref-choice]');if(pick){const [key,raw]=pick.dataset.prefChoice.split(/:(.*)/s);update({[key]:raw.startsWith('=')?raw.slice(1):JSON.parse(raw)});$$('[data-pref-choice]',card).filter(b=>b.dataset.prefChoice.startsWith(key+':')).forEach(b=>b.setAttribute('aria-pressed',String(b===pick)));}
    const toggle=e.target.closest('[data-pref-toggle]');if(toggle){const on=toggle.getAttribute('aria-pressed')!=='true';toggle.setAttribute('aria-pressed',String(on));update({[toggle.dataset.prefToggle]:on});}});
  card.addEventListener('input',e=>{if(e.target.matches('[data-ob-page-zoom]')){const v=Number(e.target.value);e.target.parentElement.querySelector('output').textContent=v+'%';$('.ob-page-preview',card).style.setProperty('--p',String(v/100));return;}if(!e.target.matches('[data-ob-zoom]'))return;const v=Number(e.target.value);e.target.parentElement.querySelector('output').textContent=v+'%';$('.ob-zoom-preview',card).style.setProperty('--z',String(v/100));});
  card.addEventListener('change',e=>{if(e.target.matches('[data-ob-zoom]'))update({settingsZoom:Number(e.target.value)});if(e.target.matches('[data-ob-page-zoom]'))update({zoom:Number(e.target.value)});});
  layer.addEventListener('keydown',e=>{if(e.isComposing)return;
    if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close(false);}
    else if((e.key==='ArrowRight'||e.key==='ArrowLeft')&&!e.target.matches?.('input')){e.preventDefault();go(step+(e.key==='ArrowRight'?1:-1));}
    else if(e.key==='Tab'){const items=$$('button:not([hidden]),input',steps[step]).concat($$('.ob-foot button:not([hidden])',card));e.preventDefault();e.stopPropagation();if(!items.length)return;const i=items.indexOf(shadow.activeElement);items[(i+(e.shiftKey?-1:1)+items.length)%items.length].focus();}});
  render();
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:260,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(16px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:EASE});
    [...steps[0].children].forEach((part,k)=>part.animate([{opacity:0,transform:'translateY(10px)'},{opacity:1,transform:'none'}],{duration:440,delay:120+k*80,easing:EASE,fill:'backwards'}));}
  steps[0].focus({preventScroll:true});
}
function renderUpdatePanel(){
  if(!shadow)return;const line=$('#client-update-status',shadow);if(!line)return;
  $('#app-version',shadow).textContent=APP_META.version;$('#app-author',shadow).textContent=APP_META.author;
  line.textContent=clientUpdate.message||'';$('#update-version',shadow).textContent=clientUpdate.available?'新版本 '+clientUpdate.version:'';
  const list=$('#update-notes',shadow);list.replaceChildren(...(clientUpdate.changelog||[]).map(text=>{const li=document.createElement('li');li.textContent=String(text);return li;}));
  $$('[data-update=check],[data-update=download],[data-update=install]',shadow).forEach(b=>b.disabled=!!clientUpdate.busy);
  $('[data-update=download]',shadow).hidden=!clientUpdate.available||!!clientUpdate.ready;
  $('[data-update=ignore]',shadow).hidden=!clientUpdate.available||!!clientUpdate.required||!!clientUpdate.ignored;
  $('[data-update=install]',shadow).hidden=!clientUpdate.ready;
}
function acceptUpdateStatus(value){
  clientUpdate={...value};renderUpdatePanel();showUpdateNotice(value);
  const trigger=$('#settings-trigger',shadow);if(trigger){trigger.dataset.updateAvailable=String(!!value.available&&!value.ignored);trigger.title=value.available&&!value.ignored?'发现新版本 · 客户端设置':'客户端设置 · Ctrl+,';}
}
// Super-resolution and frame interpolation need WebGPU on Windows 10/11; elsewhere they are forced off, so their rows are left out.
function withoutVideoAi(html){if(NATIVE_PLATFORM==='windows'&&!(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7))return html;
  const t=document.createElement('template');t.innerHTML=html;t.content.querySelector('.note[role=note]')?.remove();
  for(const id of ['srMode','srModel','srScale','fiMode','fiFps'])t.content.querySelector('#pref-'+id)?.closest('.row')?.remove();
  t.content.querySelector('#fi-status')?.remove();
  const box=document.createElement('div');box.append(t.content);return box.innerHTML;}
const ASSEMBLED=['appearance','header','home','play','video','clean','window','general'];
function tabContent(tab=currentTab){
  if(!ASSEMBLED.includes(tab))return rawTabContent(tab);
  return `<h2>${tabs[tab][0]}</h2>`+['appearance','play','clean'].map(t=>rawTabContent(t).replace(/^<h2>[^<]*<\/h2>/,'')).join('');
}
function rawTabContent(tab){
  if(tab==='downloads')return '<h2>下载任务</h2><div class="row"><label for="pref-downloadConnections">下载连接数</label><select id="pref-downloadConnections" data-pref="downloadConnections"><option value="1">1 · 单连接</option><option value="4">4</option><option value="8">8</option><option value="16">16</option><option value="32">32 · 默认</option><option value="64">64</option></select></div><div id="downloads44-panel" tabindex="-1" data-setting-keywords="下载 任务队列 多P 合集 暂停 继续 断点续传"></div>';
  if(tab==='mycomments')return `<h2>我的评论</h2><p class="subtitle">B站没有「我发过的评论」列表。这里会记下你在客户端里发的，再从收到的赞和回复里找回以前的；从来没人互动过的旧评论找不回来。记录只存在这台设备上。</p><div class="mc-bar"><input id="mc-query" type="search" placeholder="搜评论内容或视频标题" aria-label="搜索我的评论" autocomplete="off" spellcheck="false"><span class="status" id="mc-status" role="status"></span></div><div id="mc-list" data-setting-keywords="历史评论 评论记录 我发过的评论"></div>`;
  if(tab==='blocklist')return '<h2>拉黑管理</h2><div id="blacklist44-panel" tabindex="-1" data-setting-keywords="拉黑 黑名单 取消拉黑 UP主"></div>';
  if(tab==='community')return '<h2>观看记录</h2><div id="community44-panel" tabindex="-1" data-setting-keywords="观看统计 周报 订阅提醒"></div>';
  if(tab==='feedback')return `<h2>反馈</h2><p class="subtitle">遇到问题、想要新功能，都可以直接告诉开发者。</p><div class="row"><label>写一条反馈<span class="hint">邮箱可以不填，但是不填开发者就没法回复你。反馈不会附带账号、Cookie 和浏览记录</span></label><button id="feedback-open" class="link" type="button">写反馈</button></div><div class="note">也可以在托盘图标的右键菜单里选「反馈问题…」。</div>`;
  if(tab==='developer')return `<h2>开发者</h2><p class="subtitle">给想调试客户端、写插件或者帮忙查问题的人用。日志里没有账号和 Cookie。</p>${toggle('devMode','开发者模式','关掉后这一页会隐藏，开发者工具和 F12 也会关闭')}
<div class="section-label">开发者工具</div><div class="actions"><button class="link" data-dev="devtools">当前页面的开发者工具</button><button class="link" data-dev="devtools-header">顶栏和设置的开发者工具</button><button class="link" data-dev="reload-all">重新载入所有页面</button><button class="link" data-dev="open-folder">打开数据文件夹</button></div><div class="note">开着开发者模式时也可以按 F12 或 Ctrl+Shift+I。</div>
<div class="section-label">运行日志</div><div class="actions"><button class="link" data-dev="log">刷新</button><label class="dev-auto"><input type="checkbox" id="dev-log-auto"> 自动刷新</label><button class="link" data-dev-copy>复制</button><button class="link" data-dev="clear-log">清空</button></div><pre id="dev-log" class="dev-log" tabindex="0">正在读取日志…</pre>`;
  if(tab==='about')return `<h2>Bili-Space</h2><div class="row"><span>版本号</span><strong id="app-version" style="cursor:default;user-select:none"></strong></div><div class="row"><span>作者</span><strong id="app-author"></strong></div><p class="subtitle">更新从 bili.gvqi.top 下载</p><div class="section-label">更新 / UPDATES</div><div class="row"><label for="pref-updateChannel">更新通道<span class="hint">稳定版只更新大版本，最新版每一个版本都会更新</span></label><select id="pref-updateChannel" data-pref="updateChannel"><option value="latest">最新版</option><option value="stable">稳定版</option></select></div><p id="client-update-status" role="status" aria-live="polite"></p><strong id="update-version"></strong><ul id="update-notes"></ul><div class="actions"><button class="link" data-update="check">检查更新</button><button class="link" data-update="download" hidden>下载更新</button><button class="link" data-update="ignore" hidden>忽略此版本</button><button class="link" data-update="install" hidden>安装并重启</button><button class="link" data-update="log">查看检查日志</button><button class="link" id="whats-new-open">查看更新公告</button><button class="link" id="share-open">分享 Bili-Space</button></div><div class="note">下载完成后可在此安装并重启，保留登录和设置。</div>`;

  if(tab==='categories'){
    const total=CATEGORIES.length,chosen=PREFS.categorySelection.length;
    return `<h2>分区</h2><p class="subtitle">已选 ${chosen} / ${total}</p><div class="chip-actions"><button class="link" id="category-default">推荐 8 个</button><button class="link" id="category-all">全选</button><button class="link" id="category-none">全不选</button></div><div class="chip-grid">${CATEGORIES.map(([label],i)=>`<label class="chip"><input id="category-${i}" type="checkbox" data-category="${i}" ${PREFS.categorySelection.includes(i)?'checked':''}><span>${label}</span></label>`).join('')}</div>`;
  }
  if(tab==='network'){
    const on=Boolean(proxyInfo.running||PREFS.proxy);
    return `<h2>网络代理</h2><p class="subtitle">用 Mihomo 代理，只代理客户端自己的流量</p><div class="row"><label for="proxy-switch">代理开关<span class="hint">改完要重启客户端才生效</span></label><input id="proxy-switch" type="checkbox" data-action="proxy-toggle" ${on?'checked':''}></div><div class="note" id="proxy-status">${escapeHtml(proxyLine())}</div><div class="row"><label for="proxy-node">当前节点</label><select id="proxy-node" aria-label="代理节点"></select></div>${toggle('proxyAll','全局代理','客户端的所有流量都走代理')}<div class="actions"><button class="link" id="proxy-free">用内置免费节点</button><button class="link" id="proxy-import">导入 Clash 配置…</button><button class="link" id="proxy-check">检测出口地区</button></div><div class="note" id="proxy-region">尚未检测</div><div class="note">节点出口需符合番剧授权地区。免费节点来源不受信任，请勿用于敏感账户。</div>`;
  }
  if(tab==='header')return `<h2>顶部栏</h2>${HEADER_ITEMS.map(([key,label])=>toggle(key,label,'')).join('')}<div class="actions"><button id="header-reset" class="link">恢复顶部默认布局</button></div>`;
  if(LOOK_TABS.includes(tab))return `<h2>${tabs[tab][0]}</h2><div class="row"><label for="pref-language">语言 · Language</label><select id="pref-language" data-pref="language" data-i18n-skip>${LANGUAGES.map(([k,n])=>`<option value="${k}">${escapeHtml(n)}</option>`).join('')}</select></div><div class="section-label">顶部栏与投稿</div>${HEADER_ITEMS.map(([key,label])=>toggle(key,label,'')).join('')}<div class="actions"><button id="header-reset" class="link">恢复顶部默认布局</button></div>${toggle('showChannels','显示网页分区导航栏','B站网页自己的那一排分区，比如动态、热门、番剧')}${toggle('avatarFollowList','点头像进关注列表','关掉后点头像会进个人空间。开着时也能从头像卡片进个人空间')+toggle('logoAutoHide','自动隐藏 Logo','只在首页显示 Logo，其他页面不显示')+toggle('blacklistButtons','显示拉黑按钮','在首页卡片和视频页的 UP 主名字旁边显示「拉黑」按钮')+toggle('cornerAutoHide','左下角按钮半透明','投稿、过滤和设置按钮平时半透明，鼠标移过去才变清楚')+`<div class="row"><label>首页壁纸<span class="hint">换成自己的图片，只存在这台设备上</span></label><span class="row-buttons"><button type="button" class="link" id="wallpaper-pick" data-pref="wallpaper">${PREFS.wallpaper?'换一张':'选择图片'}</button>${PREFS.wallpaper?'<button type="button" class="link" id="wallpaper-clear">恢复默认</button>':''}</span></div><div class="row"><label for="pref-wallpaperDim">壁纸遮罩<span class="hint">遮罩越深，壁纸上的文字越清楚</span></label><select id="pref-wallpaperDim" data-pref="wallpaperDim">${[0,15,30,45,60,75].map(n=>`<option value="${n}">${n}%</option>`).join('')}</select></div>`+toggle('memorySaver','省内存模式','不提前准备视频页，最多同时留下 3 个视频，所以打开视频会慢一点')+(WINDOWS_NATIVE_PIP?toggle('taskGroup','任务管理器归到一起（实验性）','让 Windows 11 的任务管理器把 WebView2 算在 Bili-Space 下面，能直接看到总内存'):'')}<div class="row"><label for="pref-feedColumns">首页每行最少视频数<span class="hint">窗口变宽时，每行还会自动多放几个</span></label><select id="pref-feedColumns" data-pref="feedColumns"><option value="0">自动适应窗口</option>${[2,3,4,5,6,7,8].map(n=>`<option value="${n}">至少 ${n} 个</option>`).join('')}</select></div><div class="row"><label for="pref-feedFixedColumns">首页每行固定视频数<span class="hint">每行固定放这么多个，卡片大小跟着窗口变；设了它，「每行最少视频数」就不起作用</span></label><select id="pref-feedFixedColumns" data-pref="feedFixedColumns"><option value="0">随窗口调整</option>${[2,3,4,5,6,7,8].map(n=>`<option value="${n}">${n} 个</option>`).join('')}</select></div><div class="row"><label for="pref-feedMargin">首页两边留白<span class="hint">推荐视频两边空出来的宽度</span></label><select id="pref-feedMargin" data-pref="feedMargin">${[['auto','默认'],['64','宽松'],['32','适中'],['16','紧凑'],['8','最窄']].map(([v,t])=>`<option value="${v}">${t}${v==='auto'?'':' · '+v+'px'}</option>`).join('')}</select></div>${toggle('trafficLights','使用红绿灯窗口按钮','')}${toggle('showClock','显示时间','在顶栏 Logo 的左边显示当前时间')}${toggle('videoLinkButton','视频页显示复制链接','在顶栏显示当前视频的链接，点一下就复制')}${toggle('videoLinkCompact','复制链接变小','只显示一个链接图标，不显示网址')}<div class="row"><label for="pref-watchlaterOpen">稍后再看的视频<span class="hint">从稍后再看里打开视频时</span></label><select id="pref-watchlaterOpen" data-pref="watchlaterOpen"><option value="list">保留稍后再看列表</option><option value="video">跳转到普通视频页</option></select></div>${NATIVE_PLATFORM==='windows'?toggle('videoDock','视频坞','点开的视频放进视频坞，可以边看边逛，也能在几个视频之间切换。关掉后视频直接在当前页面播放，多视频切换和首页预加载也会一起关掉'):''}${WINDOWS_NATIVE_PIP?toggle('nativePip','系统画中画','视频用系统的小窗浮在最上面，主窗口照常可以用'):''}${toggle('pipDanmaku','画中画弹幕','')}${range('pipDanmakuMinWidth','弹幕显示最小宽度',320,1200,'px')}<div class="row"><label for="pref-closeAction">关闭窗口 / Ctrl+W</label><select id="pref-closeAction" data-pref="closeAction"><option value="tray">隐藏到托盘</option><option value="exit">直接退出</option></select></div>${NATIVE_PLATFORM==='windows'?toggle('bossHotkey','老板键','按 Alt+Q 隐藏或恢复窗口'): ''}<div class="row"><label for="pref-videoLoadingMode">加载动画结束时机</label><select id="pref-videoLoadingMode" data-pref="videoLoadingMode"><option value="page">页面就绪</option><option value="video">视频画面就绪</option></select></div>${toggle('clipboardAutoOpen','剪贴板视频提示','复制了 BV 号或视频链接时，问你要不要打开')}${toggle('upNotify','UP 主更新通知','关注的 UP 主发新视频时，在屏幕右下角提醒')}${toggle('dynamicCards','关注动态卡片','动态页排成一格一格的卡片，一屏能看到更多条')}${toggle('swipeBorderless','精选无边框','看精选时顶栏自动收起，鼠标移到窗口顶部才出来。关掉后顶栏一直显示，视频排在顶栏下面')}${toggle('swipeQualityControls','精选清晰度按钮','在精选视频上显示清晰度选择')}${toggle('swipeDataSaver','精选省流模式','只加载正在看的这一条，清晰度用 480P 或更低')}${toggle('experimentalFrost','测试版磨砂','按钮和首页卡片变成磨砂玻璃的样子，颜色跟着主题和强调色变')}${toggle('experimentalBounce','弹性按钮','鼠标移到客户端按钮上时轻轻弹一下')}${!['android','ios'].includes(NATIVE_PLATFORM)?toggle('wheelInertia','滚轮惯性','打开后滚轮滚动会慢慢停下；关闭时用系统自己的滚动'):''}${toggle('experimentalFullscreenMotion','全屏动画（实验性）','进出全屏时，视频从原来的位置放大和缩回。还在测试，有时会闪一下')}<div class="section-label">主题 / APPEARANCE</div><div class="themes">${[['light','浅色'],['dark','深色'],['system','跟随系统']].map(([id,title])=>`<button class="theme" data-theme-choice="${id}" aria-pressed="${PREFS.theme===id}"><div class="mini ${id==='system'?'auto':id}"><i></i><em></em></div><span>${title}</span></button>`).join('')}</div><div class="row"><label for="pref-accent">强调色</label><input id="pref-accent" data-pref="accent" type="color" value="${PREFS.accent}"></div>${toggle('font','抖音美好体','')}${range('settingsZoom','设置界面字号',80,160,'%')}${range('zoom','窗口缩放',75,200,'%')}${toggle('autoZoom','最大化 / 全屏时自动放大','')}<div class="row"><label for="pref-autoZoomTarget">全屏放大档位<span class="hint">数值越小，界面越大</span></label><select id="pref-autoZoomTarget" data-pref="autoZoomTarget"><option value="1100">超大 · 1100</option><option value="1280">舒适 · 1280</option><option value="1440">标准 · 1440</option><option value="1600">紧凑 · 1600</option><option value="1920">更紧凑 · 1920</option><option value="2240">超紧凑 · 2240</option><option value="2560">最紧凑 · 2560</option></select></div>${tabContent('progress')}`;
  if(tab==='progress')return `<h2>进度条</h2><div class="preview" style="--height:${PREFS.progressHeight}px;--radius:${PREFS.progressRadius}px;--progress:${PREFS.progressColor}"><div class="track"><div class="buffer"></div><div class="played">${PREFS.progressThumb?'<i class="thumb"></i>':''}</div></div></div><div class="row"><label for="pref-progressColor">播放进度颜色</label><input id="pref-progressColor" data-pref="progressColor" type="color" value="${PREFS.progressColor}"></div>${range('progressHeight','进度条高度',1,12,'px')}${range('progressRadius','圆角',0,12,'px')}${toggle('progressThumb','显示拖动圆点','')}${toggle('progressAlways','始终显示播放控制条','')}`;
  if(tab==='clean')return `<h2>页面净化</h2>${toggle('hideAds','自动清理广告与运营推广','清掉首页轮播、赛事和下载入口，以及视频下方的横幅和右侧的推广卡片')}${NATIVE_PLATFORM==='windows'?toggle('slimPages','精简 B站页面','不加载埋点上报、广告采集和客户端用不到的脚本。刷新页面后生效'):''}${toggle('homeBanner','显示首页顶部横幅','关掉后整块去掉，下面的内容直接顶上来')}<h3>推荐过滤</h3>${toggle('feedOnlyFollow','首页只看关注','首页换成你关注的 UP 主的投稿，按发布时间排。需要登录')}${toggle('feedHideWatched','不推荐看过的','看了一分钟或看了一半就算看过')}${toggle('watchedBadge','标记看过的视频','首页封面左上角显示「看过」')}`+
    FEED_LIMITS.map(row=>feedLimit(...row)).join('')+
    `<div class="row block-list"><label for="feed-block-ups">不看这些 UP 主<span class="hint">一行一个昵称或 UID，首页和精选都不再出现</span></label><textarea id="feed-block-ups" data-block-list="feedBlockUps" rows="4" spellcheck="false" placeholder="一行一个昵称或 UID">${escapeHtml((PREFS.feedBlockUps||[]).join('\n'))}</textarea></div>`+
    `<div class="row block-list"><label for="feed-block-words">标题屏蔽词<span class="hint">一行一个，标题里出现就不推荐</span></label><textarea id="feed-block-words" data-block-list="feedBlockWords" rows="4" spellcheck="false" placeholder="一行一个词">${escapeHtml((PREFS.feedBlockWords||[]).join('\n'))}</textarea></div>`+
    `<h3>首页卡片过滤</h3>${toggle('feedHideLive','隐藏直播','首页推荐里的直播卡片')}${toggle('feedHideBangumi','隐藏番剧和影视','番剧、国创、电影、纪录片等卡片')}${toggle('feedHideCourse','隐藏课程','付费课程卡片')}${toggle('feedHideManga','隐藏漫画','漫画卡片')}<div class="actions"><button class="link" id="rescan">重新检查当前页面</button><span class="status" id="ad-count"></span></div>`+
    `<div class="section-label">评论区</div>${toggle('commentTree','评论树','每条回复放到它回复的那条下面，往里缩一级，用线连起来')}<div class="row"><label for="pref-commentTreeDepth">评论树层数<span class="hint">最多往里缩几层，再深的回复和最深一层对齐</span></label><select id="pref-commentTreeDepth" data-pref="commentTreeDepth">${[1,2,3,4,5,6].map(n=>`<option value="${n}">${n} 层</option>`).join('')}</select></div>${toggle('videoCommentsTabs','视频右栏显示评论标签','在视频页的右栏切换简介和评论')}${NATIVE_PLATFORM==='windows'?toggle('saveCommentImages','右键保存评论图片','在评论图片上右键，选择保存位置'):''}`+
    `<div class="section-label">评论屏蔽</div>${toggle('commentBlock','屏蔽评论','名单里的人发的评论，或者带屏蔽词的评论，都不显示。楼中楼的回复也算')}`+
    `<div class="row block-list"><label for="block-users">屏蔽用户名<span class="hint">一行一个，昵称完全一样才屏蔽</span></label><textarea id="block-users" data-block-list="commentBlockUsers" rows="4" spellcheck="false" placeholder="一行一个用户名">${escapeHtml((PREFS.commentBlockUsers||[]).join('\n'))}</textarea></div>`+
    `<div class="row block-list"><label for="block-words">屏蔽词<span class="hint">一行一个，评论里出现就屏蔽</span></label><textarea id="block-words" data-block-list="commentBlockWords" rows="4" spellcheck="false" placeholder="一行一个词">${escapeHtml((PREFS.commentBlockWords||[]).join('\n'))}</textarea></div>`;
  if(tab==='play')return withoutVideoAi(`<h2>播放</h2>${toggle('sponsorCommunityLookup','跳过恰饭片段','自动跳过视频里的广告片段，跳过后可以点「撤销」看回去。数据来自 BiliSkip，只发送视频编号哈希的前 4 位')}${toggle('sponsorSelfPromo','也跳过自我推广','UP 主推广自己的其他视频、店铺或粉丝群的片段。打开后要把视频编号发给原来的社区服务')}${toggle('highEnergy','前方高能提醒','根据「前方高能」「吓死」这类弹幕，找出视频里吓人的地方，在进度条上标黄，快到的时候提前 4 秒提醒，可以直接跳过。弹幕照常显示。播放器弹幕开关旁边的闪电按钮也能开关')}${toggle('dmSendStyleOn','记住发弹幕的样式','发弹幕时选过的字号、模式和颜色会记下来，换视频以后自动选回去')}${toggle('speedKeys','数字键切倍速','在视频页按 1 到 9，直接切到对应的倍速（按 2 就是 2 倍速）。在输入框里打字时不会触发')}${toggle('accessibleCc','提供易访问的字幕入口','在视频和精选里，可以用键盘选择字幕')}${toggle('fixedPlaybackSpeed','固定 2 倍速','视频和精选一直用 2 倍速播放。长按 → 键快进时，还是按「长按快进倍速」')}${toggle('soundBalance','声音平衡器','把不同视频的音量拉到差不多大')}<p id="sound-balance-status" class="hint"></p><div class="row"><label for="pref-volumeBoost">音量增益<span class="hint">调到 100% 以上，声音可能会破</span></label><input id="pref-volumeBoost" data-pref="volumeBoost" type="range" min="100" max="200" step="5" value="${PREFS.volumeBoost}"><output>${PREFS.volumeBoost}%</output></div>${toggle('homePreload','首页预加载','鼠标停在首页的视频上时，后台先把它打开，点进去马上就能播。会多用一点流量')}${toggle('hdrVideo','HDR 画质','和网页版一样，可以在播放器里选 HDR。如果 HDR 视频在你的显示器上发白，就关掉它，只看普通画质（4K 不受影响），重新打开视频后生效')}<div class="row"><label for="pref-holdSpeed">长按快进倍速<span class="hint">按住 → 键快进时的速度。B站网页版是 3 倍</span></label><select id="pref-holdSpeed" data-pref="holdSpeed">${[150,200,250,300,400].map(n=>`<option value="${n}">${n/100} 倍</option>`).join('')}</select></div><div class="note" role="note"><strong>⚠ 测试功能</strong><br>超分仍在测试，可能卡顿、闪烁或产生伪影。补帧已正式上线，也可以在播放器右下角清晰度左边一键开关。</div><div class="row"><label for="pref-srMode">超分辨率<span class="hint">用显卡把画面放大得更清楚。「自动」在 NVIDIA RTX 显卡上交给驱动的 RTX 视频超分，其他显卡用「性能」</span></label><select id="pref-srMode" data-pref="srMode"><option value="off">关闭</option><option value="auto">自动</option><option value="nvidia">NVIDIA RTX</option><option value="performance">性能</option><option value="quality">质量</option></select></div><div class="row"><label for="pref-srModel">超分模型<span class="hint">选「自动」时，番剧、国创和动画区用动画模型，其他视频用通用模型</span></label><select id="pref-srModel" data-pref="srModel"><option value="auto">自动识别</option><option value="anime">动画（Anime4K）</option><option value="general">通用</option></select></div><div class="row"><label for="pref-srScale">目标倍率</label><select id="pref-srScale" data-pref="srScale"><option value="1">1× · 原生（不推理）</option><option value="2">2×</option><option value="3">3×</option></select></div><div class="row"><label for="pref-fiMode">补帧模式</label><select id="pref-fiMode" data-pref="fiMode"><option value="off">关闭</option><option value="rife">自动（AI 优先，跑不动换光流）</option><option value="flow">光流（最省显卡）</option></select></div><div class="row"><label for="pref-fiFps">补帧上限<span class="hint">最高不会超过屏幕的刷新率</span></label><select id="pref-fiFps" data-pref="fiFps"><option value="60">60 fps</option><option value="120">120 fps</option><option value="144">144 fps</option><option value="240">240 fps</option></select></div><p id="fi-status">${interpolator?.status||'补帧未开启'}</p><div class="row"><div class="label">当前处理状态<span class="hint" id="gpu-status"></span></div><button class="link" id="pip-action">进入画中画 ↗</button></div>`);
  return `<div class="compact-tab"><h2>扩展</h2><div class="section-label">插件</div><div id="plugins44-panel" data-setting-keywords="插件 plugin 扩展 本地脚本 主题 插件市场 上传插件"></div><div class="section-label">内置功能</div>${toggle('clickGui','悬浮设置面板','把设置换成能拖动的悬浮面板。左键开关，右键展开详情，按右 Shift 也能打开')}<div class="row"><label for="pref-btr">Bilibili 线程撕裂者<span class="hint">同时从多条线路下载视频，缓冲更快。一直开着</span></label><input id="pref-btr" type="checkbox" checked disabled aria-describedby="btr-locked"></div><div class="actions"><button id="btr-settings" class="link">线程撕裂者设置 ↗</button><button id="reload" class="link">刷新页面</button></div>${cdnRows()}<div class="row"><div class="label">一键拉黑 UP主<span class="hint">只在首页显示，拉黑会同步到 B站黑名单</span></div><span class="status">首页限定</span></div><div class="section-label">内置下载器</div>${toggle('downloader','视频页显示下载按钮','可以下载单个视频（AVC / AAC），还不支持批量、多 P 和番剧')}<div class="section-label">浏览器扩展</div><div class="note">直接导入 Chrome / Edge 扩展（.crx、.zip 或解压后的文件夹），在客户端的所有页面里运行，不会弹出浏览器窗口。扩展的选项页在客户端里打开。</div><div class="actions"><button class="link" data-ext-action="import-file">导入扩展文件…</button><button class="link" data-ext-action="import-folder">导入扩展文件夹…</button></div><div id="extensions-list" data-setting-keywords="浏览器扩展 扩展 插件 chrome edge crx 广告 去广告 脚本"></div></div>`;
}
const settingsGroupsOpen=new Map();
// 每一页分哪几块、每块放哪些设置。没登记的设置放到「通用 · 其他」，不会悄悄掉进别的组（以前会默认进第一组）
const SETTING_LAYOUT={
 appearance:[['主题',['theme','accent','font','settingsZoom']],['动效',['experimentalBounce','experimentalFullscreenMotion','experimentalFrost','wheelInertia']],['播放进度条',['progressPreview','progressColor','progressHeight','progressRadius','progressThumb','progressAlways']]],
 header:[['顶栏按钮',['headerHome','headerSwipe','headerDynamic','headerHistory','headerBrand','headerSearch','headerFavorites','headerWatchlater','headerMessages','headerUpload','headerAccount','headerBack','headerReset']],['显示',['showChannels','logoAutoHide','showClock','avatarFollowList','videoLinkButton','videoLinkCompact']]],
 home:[['布局',['feedColumns','feedFixedColumns','feedMargin','homeBanner','cornerAutoHide','blacklistButtons']],['壁纸',['wallpaper','wallpaperDim']],['动态',['dynamicCards']],['精选',['swipeBorderless','swipeQualityControls','swipeDataSaver']]],
 play:[['播放',['holdSpeed','speedKeys','fixedPlaybackSpeed','homePreload','hdrVideo','accessibleCc']],['声音',['volumeBoost','soundBalance','sound-balance-status']],['跳过恰饭',['sponsorCommunityLookup','sponsorSelfPromo']],['弹幕',['highEnergy','dmSendStyleOn']],['画质增强',['note','srMode','srModel','srScale','fiMode','fiFps','fi-status','gpu-status']]],
 video:[['视频坞',['videoDock','videoLoadingMode','watchlaterOpen','memorySaver']],['评论区',['commentTree','commentTreeDepth','videoCommentsTabs','saveCommentImages']],['评论屏蔽',['commentBlock','commentBlockUsers','commentBlockWords']],['画中画',['nativePip','pipDanmaku','pipDanmakuMinWidth']]],
 clean:[['广告',['hideAds','slimPages']],['推荐过滤',['feedOnlyFollow','feedHideWatched','watchedBadge','feedMinPlay','feedMinFans','feedMinDuration','feedBlockUps','feedBlockWords']],['卡片类型',['feedHideLive','feedHideBangumi','feedHideCourse','feedHideManga','rescan']]],
 window:[['窗口',['trafficLights','closeAction','bossHotkey','taskGroup']],['缩放',['zoom','autoZoom','autoZoomTarget']]],
 general:[['语言',['language']],['剪贴板与通知',['clipboardAutoOpen','upNotify']],['其他',[]]]};
const settingKey=el=>el.querySelector('[data-pref]')?.dataset.pref||el.querySelector('[data-block-list]')?.dataset.blockList||(el.matches('.themes')?'theme':el.matches('.preview')?'progressPreview':el.querySelector('#header-reset')?'headerReset':el.querySelector('#rescan')?'rescan':el.matches('.note')?'note':el.id||el.querySelector('[id]')?.id||'');
const SETTING_HOME=(()=>{const m=new Map();for(const [page,groups] of Object.entries(SETTING_LAYOUT))groups.forEach(([,keys],g)=>keys.forEach(k=>m.set(k,[page,g])));return m;})();
function organizeSettings(panel,tab=currentTab){
 if(!ASSEMBLED.includes(tab))return;
 const heading=panel.querySelector('h2'),buckets=SETTING_LAYOUT[tab].map(()=>[]);
 for(const el of [...panel.children]){if(el===heading)continue;el.remove();if(el.matches('h2,h3,.section-label,p.subtitle'))continue;
  const home=SETTING_HOME.get(settingKey(el))||['general',SETTING_LAYOUT.general.length-1];if(home[0]===tab)buckets[home[1]].push(el);}
 SETTING_LAYOUT[tab].forEach(([title],g)=>{if(!buckets[g].length)return;const group=document.createElement('section'),head=document.createElement('h3'),card=document.createElement('div');
  const order=SETTING_LAYOUT[tab][g][1],rank=el=>{const i=order.indexOf(settingKey(el));return i<0?order.length:i;};buckets[g].sort((x,y)=>rank(x)-rank(y));
  group.className='set-group';head.textContent=title;card.className='set-card';card.append(...buckets[g]);group.append(head,card);panel.append(group);});
}
// 切换分页：侧栏的选中底色滑到新的一项，内容淡入并往上移一点；设置关着或者减少动态效果时直接到位
let settingsShownTab='';
function animateSettingsTab(panel){
  const box=$('.tabs',shadow),selected=$('.tabs button[aria-selected=true]',shadow),dialog=$('#settings',shadow);if(!box||!selected)return;
  let pill=$('.tab-pill',box);if(!pill){pill=document.createElement('i');pill.className='tab-pill';pill.setAttribute('aria-hidden','true');box.prepend(pill);}
  if(dialog?.hidden||!selected.offsetHeight){pill.style.height='';settingsShownTab='';return;}
  const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches,jump=reduce||!pill.style.height;
  if(jump)pill.style.transition='none';pill.style.height=selected.offsetHeight+'px';pill.style.transform=`translateY(${selected.offsetTop}px)`;
  if(jump){void pill.offsetHeight;pill.style.transition='';}
  if(settingsShownTab&&settingsShownTab!==currentTab&&!reduce&&panel.animate)panel.animate([{opacity:0,transform:'translateY(10px)'},{opacity:1,transform:'none'}],{duration:340,easing:'cubic-bezier(.32,.72,0,1)'});
  settingsShownTab=currentTab;
}
function renderSettings(){
  if(!shadow)return;
  // In a docked video the header has its own settings view. Build a local dialog only if opened.
  if(CONTENT_VIEW&&pageKind()==='video'&&$('#settings',shadow)?.hidden)return;
  const panel=$('#tab-content',shadow);if(!panel)return;
  // Resetting settings belongs to the settings pages, not to the feedback page.
  const reset=$('#reset',shadow);if(reset)reset.hidden=currentTab==='feedback';
  // Preserve the active slider while dragging rather than replacing its DOM node.
  if(panel.contains(shadow.activeElement)&&shadow.activeElement?.matches('input[type=range],input[type=color]')){
    const input=shadow.activeElement;
    if(input.type==='range')input.nextElementSibling.textContent=PREFS[input.dataset.pref]+(['zoom','volumeBoost'].includes(input.dataset.pref)?'%':'px');
    const preview=$('.preview',panel);if(preview){preview.style.setProperty('--height',PREFS.progressHeight+'px');preview.style.setProperty('--radius',PREFS.progressRadius+'px');preview.style.setProperty('--progress',PREFS.progressColor);}return;
  }
  panel.innerHTML=tabContent();organizeSettings(panel);renderUpdatePanel();
  if(currentTab==='downloads')window.BiliDesktop44?.renderDownloads($('#downloads44-panel',panel));
  if(currentTab==='mycomments')renderMyComments(panel);
  if(currentTab==='blocklist')window.BiliDesktop44?.renderBlacklist($('#blacklist44-panel',panel));
  if(currentTab==='community')window.BiliCommunity44?.render($('#community44-panel',panel));
  if(currentTab==='plugins'){renderExtensions();native('extensions',{action:'list'});}
  if(currentTab==='plugins')window.BiliSpacePlugins?.renderPanel($('#plugins44-panel',panel),{update,prefs:PREFS,toast,guide:showMarketGuide});
  const devTab=$('.tabs button[data-tab=developer]',shadow);if(devTab)devTab.hidden=!PREFS.devMode;if(currentTab==='developer'&&!PREFS.devMode)currentTab='about';
  if(currentTab==='developer'){native('dev',{action:'log'});clearInterval(devLogTimer);devLogTimer=setInterval(()=>{if(currentTab!=='developer'||$('#settings',shadow)?.hidden){clearInterval(devLogTimer);return;}if($('#dev-log-auto',shadow)?.checked)native('dev',{action:'log'});},1500);}
  $$('.tabs button',shadow).forEach(b=>{b.setAttribute('aria-selected',String(b.dataset.tab===currentTab));b.tabIndex=b.dataset.tab===currentTab?0:-1;});
  animateSettingsTab(panel);
  $$('select[data-pref]',panel).forEach(s=>s.value=String(PREFS[s.dataset.pref]));
  const nodeSelect=$('#proxy-node',panel);if(nodeSelect)fillProxyNodes(nodeSelect);
  const gs=$('#gpu-status',panel);if(gs)gs.textContent=status;
  const ac=$('#ad-count',panel);if(ac)ac.textContent=`已识别 ${$$('[data-bs-ad=true]').length} 个推广节点`;
}
const FEED_LIMITS=[
  ['feedMinPlay','最低播放量','已关注的 UP 主不受限制',[[0,'不限'],[1000,'1 千'],[5000,'5 千'],[10000,'1 万'],[50000,'5 万'],[100000,'10 万'],[500000,'50 万']]],
  ['feedMinFans','UP 主最低粉丝数','已关注的 UP 主不受限制',[[0,'不限'],[1000,'1 千'],[5000,'5 千'],[10000,'1 万'],[50000,'5 万'],[100000,'10 万']]],
  ['feedMinDuration','最短时长','短于这个时长的视频不推荐',[[0,'不限'],[30,'30 秒'],[60,'1 分钟'],[180,'3 分钟'],[300,'5 分钟'],[600,'10 分钟']]]];
const feedLimit=(key,label,hint,options)=>`<div class="row"><label for="pref-${key}">${label}<span class="hint">${hint}</span></label><select id="pref-${key}" data-pref="${key}">${options.map(([v,n])=>`<option value="${v}">${n}</option>`).join('')}</select></div>`;
let settingsIndex;
function searchSettingEntries(){
  if(settingsIndex)return settingsIndex;
  const selected=currentTab,entries=[];
  try{for(const [tab,[category]] of Object.entries(tabs)){
    currentTab=tab;const template=document.createElement('template');template.innerHTML=tabContent();if(ASSEMBLED.includes(tab)){const box=document.createElement('div');box.append(template.content);organizeSettings(box,tab);template.content.append(...box.childNodes);}
    for(const marker of $$('[data-setting-keywords]',template.content))entries.push({tab,category,label:category,target:marker.id,text:(category+' '+marker.dataset.settingKeywords).normalize('NFKC').toLocaleLowerCase()});
    for(const item of $$('.row,.theme,.chip,.actions button,.chip-actions button',template.content)){
      const labelNode=($('label,.label,.theme span,.chip span',item)||item).cloneNode(true);$$('.hint',labelNode).forEach(node=>node.remove());
      const label=labelNode.textContent.trim().replace(/\s+/g,' ');
      if(!label)continue;const control=$('input,select,button',item)||item;
      entries.push({tab,category,label,target:control.id||'',labelText:label,text:(category+' '+item.textContent).normalize('NFKC').toLocaleLowerCase()});
    }
  }}finally{currentTab=selected;}
  settingsIndex=entries;return entries;
}
/* Related words people use for the same setting; any member of a group finds the others. */
const SETTING_SYNONYMS=[['主题','外观','深色','浅色','暗色','黑色','夜间','白天','亮色','皮肤','配色'],['强调色','颜色','主色','粉色','色彩'],['磨砂','毛玻璃','玻璃','透明','模糊','亚克力'],['字体','字','文字','抖音美好体'],['缩放','放大','缩小','大小','尺寸','zoom','比例'],['音量','声音','响度','静音','200%'],['下载','保存','离线','导出'],['进度条','进度','拖动条','滑块'],['弹幕','评论','字幕'],['画中画','小窗','浮窗','pip','置顶'],['视频坞','官方视频播放样式','右侧视频栏','视频栏','视频坞','悬浮视频','视频切换','悬浮'],['顶部栏','顶栏','导航','标题栏','菜单栏','头部'],['每行','列数','几个','视频数','卡片','网格'],['代理','网络','节点','加速','vpn','梯子'],['更新','版本','升级','新版'],['关闭','退出','托盘','最小化','后台'],['时间','时钟','几点'],['logo','标志','品牌','图标'],['插件','扩展','脚本','油猴'],['超分','画质','清晰','增强','anime4k','4k','超分辨率'],['插帧','帧率','流畅','60帧','fps','补帧'],['动画','弹性','q弹','回弹','动效','弹跳','实验'],['剪贴板','复制','链接','bv'],['账号','登录','账户','切换账号','多账号'],['窗口','红绿灯','按钮','最大化']];
function settingScore(item,words){
  const label=item.label.normalize('NFKC').toLocaleLowerCase();let total=0;
  for(const word of words){
    if(label.includes(word)){total+=3;continue;}if(item.text.includes(word)){total+=2;continue;}
    const related=SETTING_SYNONYMS.filter(group=>group.some(term=>term.includes(word)||word.includes(term))).flat();
    if(related.some(term=>label.includes(term))){total+=1.5;continue;}if(related.some(term=>item.text.includes(term))){total+=1;continue;}
    // Characters typed in order, such as 进条 for 进度条, still find a loose match.
    let at=0;for(const ch of item.text){if(ch===word[at])at++;if(at===word.length)break;}
    if(word.length>=2&&at===word.length){total+=.5;continue;}
    return 0;
  }
  return total;
}
function renderSettingsSearch(){
  const query=$('#settings-query',shadow),list=$('#settings-matches',shadow),status=$('#settings-search-status',shadow);
  const words=query.value.normalize('NFKC').toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
  $('.tabs',shadow).hidden=words.length>0;list.hidden=words.length===0;list.replaceChildren();status.textContent='';
  if(!words.length)return;
  // A small secret: "GUQI" offers a switch that makes the stuck-category scene play every time, until the client restarts.
  if(words.join(' ')==='guqi'){status.textContent='发现了一个彩蛋';const egg=document.createElement('button');egg.type='button';egg.className='settings-match settings-egg';egg.dataset.egg='category';
    const title=document.createElement('span'),note=document.createElement('small');title.textContent=categoryEggForced?'分区彩蛋已开启':'开启分区彩蛋';note.textContent=categoryEggForced?'收起分区时必定触发 · 重启客户端后失效':'收起分区时，总有一个分区字会卡住 · 重启后失效';egg.append(title,note);list.append(egg);return;}
  const ranked=searchSettingEntries().map(item=>({item,score:settingScore(item,words)})).filter(r=>r.score>0).sort((a,b)=>b.score-a.score);
  const matches=ranked.map(r=>r.item),loose=ranked.length&&ranked.every(r=>r.score<words.length*2);
  status.textContent=matches.length?(loose?'找到 '+matches.length+' 项相近设置':'找到 '+matches.length+' 项设置'):'没有找到匹配设置';
  for(const item of matches){
    const button=document.createElement('button');button.type='button';button.className='settings-match';button.dataset.settingTab=item.tab;button.dataset.settingTarget=item.target;button.dataset.settingLabel=item.labelText||item.label;
    const title=document.createElement('span'),category=document.createElement('small');title.textContent=item.label;category.textContent=item.category;button.append(title,category);list.append(button);
  }
}
// 搜索结果：直接滚到那一项并闪一下，而不是只切到所在的分页
let devLogTimer=0,versionTaps=0,versionTapAt=0;
function acceptDevLog(text){const pre=shadow&&$('#dev-log',shadow);if(!pre)return;const atBottom=pre.scrollTop+pre.clientHeight>=pre.scrollHeight-8;pre.textContent=String(text||'').slice(-120000)||'（日志是空的）';if(atBottom)pre.scrollTop=pre.scrollHeight;}
// 关于里连点 7 下版本号打开开发者模式
function tapVersion(){const now=Date.now();versionTaps=now-versionTapAt<700?versionTaps+1:1;versionTapAt=now;if(PREFS.devMode){if(versionTaps===1)toast('开发者模式已经开着，在「开发者」页里');return;}
  if(versionTaps>=3&&versionTaps<7)toast('再点 '+(7-versionTaps)+' 下打开开发者模式');if(versionTaps>=7){versionTaps=0;update({devMode:true});toast('已打开开发者模式');currentTab='developer';renderSettings();}}
let extensionState={items:[],supported:true};
function renderExtensions(){const box=shadow&&$('#extensions-list',shadow);if(!box)return;box.replaceChildren();
  if(!extensionState.supported){const n=document.createElement('div');n.className='note';n.textContent='当前 WebView2 运行库不支持浏览器扩展，更新 Microsoft Edge WebView2 后再试。';box.append(n);return;}
  if(!extensionState.items.length){const n=document.createElement('div');n.className='note';n.textContent='还没有导入扩展';box.append(n);return;}
  for(const e of extensionState.items){const row=document.createElement('div');row.className='row';const label=document.createElement('div');label.className='label';label.textContent=e.name||e.id;
    const hint=document.createElement('span');hint.className='hint';hint.textContent=e.enabled?'已启用':'已停用';label.append(hint);
    const acts=document.createElement('span');acts.className='chip-actions';
    for(const [act,text] of [['toggle',e.enabled?'停用':'启用'],['options','选项'],['remove','移除']]){const b=document.createElement('button');b.type='button';b.className='link';b.textContent=text;b.dataset.extAction=act;b.dataset.extId=e.id;b.dataset.extEnabled=String(!!e.enabled);acts.append(b);}
    row.append(label,acts);box.append(row);}}
function acceptExtensions(state){if(!state||typeof state!=='object')return;extensionState={items:Array.isArray(state.items)?state.items.filter(e=>!/^Microsoft (Clipboard Extension|Edge PDF Viewer)/.test(e?.name||'')).slice(0,64):[],supported:state.supported!==false};
  if(CHROME_VIEW){renderExtensions();if(state.event==='added')toast('已导入扩展：'+String(state.message||'').slice(0,60));else if(state.event==='removed')toast('扩展已移除');else if(state.event==='error')toast(String(state.message||'扩展操作失败').slice(0,120));}}
function revealSetting(id,label){const panel=$('#tab-content',shadow);if(!panel)return;
  let control=id?shadow.getElementById(id):null;
  if(!control&&label)control=[...panel.querySelectorAll('label,.label,.theme span,button,summary')].find(n=>n.textContent.replace(/\s+/g,' ').trim().startsWith(label))||null;
  if(!control)return;for(let p=control.parentElement;p&&p!==shadow.host;p=p.parentElement)if(p.tagName==='DETAILS')p.open=true;
  const row=control.closest('.row,.themes,.theme,.chip,.actions,.preview')||control;
  if(control.matches('input,select,button,summary'))control.focus({preventScroll:true});
  row.classList.remove('search-hit');void row.offsetWidth;row.classList.add('search-hit');setTimeout(()=>row.classList.remove('search-hit'),2200);
  requestAnimationFrame(()=>row.scrollIntoView?.({block:'center',behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'auto':'smooth'}));}
function clearSettingsSearch(){const query=$('#settings-query',shadow);query.value='';renderSettingsSearch();}
function closeSettings(){
  if(!shadow)return;$('#settings',shadow).hidden=true;lastFocus?.focus();
}
// Settings belong to the header layer: a page (Ctrl+, or a link inside it) asks the native host to open them there.
function openSettings(tab,local=false,classic=false){if(CONTENT_VIEW&&!local){native('open-settings',{tab:typeof tab==='string'?tab:''});return;}if(PREFS.clickGui&&CHROME_VIEW&&!classic&&!tab){openClickGui();return;}if(typeof tab==='string'&&tab)currentTab=tab;accountsController?.closeLogin();
  lastFocus=shadow.activeElement||document.activeElement;$('#settings',shadow).hidden=false;settingsIndex=null;clearSettingsSearch();renderSettings();$('#dismiss',shadow).focus();
}
function mountShell(){
  root=document.createElement('bili-space-shell');root.id='bili-space-root';shadow=root.attachShadow({mode:'open'});
  // A content view under the native header hides its copy of the header from the start: until boot sets the mode the
  // whole header (some 800 layout objects) was laid out with every forced layout of the page while it was being parsed.
  root.dataset.mode=CHROME_VIEW?'chrome':CHROME_HOST?'content':'page';
  root.dataset.platform=NATIVE_PLATFORM;
  shadow.innerHTML=`<style>${shellCss}
:host([data-platform=macos]) .header-left{padding-left:78px}:host([data-platform=macos]) .video-home-top{left:78px}:host([data-platform=macos]) .lights,:host([data-platform=macos]) .window-actions,:host([data-platform=linux]) .window-actions{display:none!important}:host([data-platform=macos]) .row:has([data-pref=trafficLights]),:host([data-platform=linux]) .row:has([data-pref=trafficLights]),:host([data-platform=macos]) .row:has([data-pref=srMode]),:host([data-platform=linux]) .row:has([data-pref=srMode]),:host([data-platform=macos]) .row:has([data-pref=fiMode]),:host([data-platform=linux]) .row:has([data-pref=fiMode]){display:none}

/* Still clipped for its own show/hide, but with room around it so a hovered button's bounce and tint are not cut off. */.history-controls{display:flex;align-items:center;gap:2px;flex:0 0 auto;height:32px;overflow:clip;overflow-clip-margin:10px}.history-controls[hidden],.history-back[hidden],.history-forward[hidden]{display:none!important}.history-controls button:disabled{opacity:.35;cursor:default}.history-controls button:disabled:hover{background:transparent;color:var(--muted)}.history-back,.history-forward{display:grid;place-items:center;transition:background 120ms cubic-bezier(.2,.8,.2,1),color 120ms cubic-bezier(.2,.8,.2,1)}.history-back:hover{color:var(--accent);background:color-mix(in srgb,var(--accent) 12%,var(--bg))}.history-back:active{transform:scale(.95)}
.favorites-wrap{position:relative;flex:0 0 auto}/* 稍后再看, favourites and messages sit a little closer to each other than to the search box and the avatar. */.header-right>:is(.watchlater,.favorites-wrap,.messages):not([hidden])~:is(.favorites-wrap,.messages){margin-left:-5px}/* Header controls stay on their own compositing layer: a layer that came and went with each hover bounce made the
   control re-snap to the pixel grid as the bounce ended, so buttons twitched by 1px under a passing pointer. */:is(#chrome :is(button,a),#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top){will-change:scale;backface-visibility:hidden}/* Every header control and floating button gives a little when pressed. */:is(#chrome :is(button,a),#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top):not(:disabled):not(.search-grip):active{scale:.92!important}@media (prefers-reduced-motion:reduce){:is(#chrome :is(button,a),#settings-trigger,.upload,#feed-filter,#feed-roll,#page-top):active{scale:none!important}}.favorites{width:34px;height:34px;display:grid;place-items:center;border:0;border-radius:10px;background:transparent;color:var(--muted);cursor:pointer}.favorites svg{width:20px;height:20px;stroke-width:2}.favorites:hover{color:var(--ink);background:var(--field)}.favorites[aria-expanded=true]{background:var(--field)}
.favorites-panel{position:absolute;right:-44px;top:calc(100% + 16px);width:min(540px,calc(100vw - 48px));background:var(--bg);border:1px solid var(--line);border-radius:18px;box-shadow:0 20px 70px #0005;overflow:hidden;z-index:12;user-select:text}.favorites-panel[hidden]{display:none!important}.favorites-heading{display:flex;align-items:center;gap:16px;padding:16px 18px;border-bottom:1px solid var(--line)}.favorites-heading>div{flex:1}.favorites-heading span{font:600 10px/1.4 sans-serif;letter-spacing:1.8px;color:var(--accent)}.favorites-heading h2{font-size:18px;margin:5px 0 0;letter-spacing:-.5px}.favorites-heading button{border:0;background:none;color:var(--muted);font:inherit;cursor:pointer}.favorites-heading .favorites-close{font-size:24px;width:30px;height:30px}.favorites-heading button:hover{color:var(--accent)}.favorites-layout{display:grid;grid-template-columns:125px minmax(0,1fr);height:min(340px,calc(100vh - 190px));min-height:220px}.favorites-folders{display:flex;flex-direction:column;align-items:stretch;gap:4px;padding:14px 10px;border-right:1px solid var(--line);overflow:auto;background:var(--panel)}.favorites-folder{display:flex;align-items:center;gap:8px;width:100%;padding:11px 10px;border:0;border-radius:8px;background:none;color:var(--muted);font:inherit;font-size:12px;text-align:left;cursor:pointer;overflow-wrap:anywhere}.favorites-count{margin-left:auto;font-size:10px;font-variant-numeric:tabular-nums}.favorites-folder[aria-pressed=true]{color:var(--accent);background:color-mix(in srgb,var(--accent) 12%,var(--bg))}.favorites-folder:hover{color:var(--ink)}.favorites-body{padding:14px;overflow:auto;overscroll-behavior:contain}.favorites-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px 12px}.favorites-video{display:flex;flex-direction:column;gap:7px;min-width:0;text-decoration:none;color:var(--ink)}.favorites-cover{aspect-ratio:16/9;background:var(--field);border-radius:9px;overflow:hidden}.favorites-cover-error{display:grid;place-items:center;width:100%;height:100%;font-size:11px;color:var(--muted)}.favorites-cover img{width:100%;height:100%;object-fit:cover;transition:transform 160ms ease-out}.favorites-video:hover img{transform:scale(1.035)}.favorites-video strong{font-size:12px;font-weight:500;line-height:1.5;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}.favorites-video:hover strong{color:var(--accent)}.favorites-author{font-size:10px;color:var(--muted);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.favorites-video[aria-disabled=true]{opacity:.5}.favorites-empty{display:flex;flex-direction:column;align-items:center;justify-content:center;min-height:200px;gap:20px;color:var(--muted);font-size:13px;text-align:center;line-height:1.8}.favorites-retry,.favorites-more{padding:9px 16px;border:1px solid var(--line);border-radius:9px;color:var(--accent);background:var(--field);font:inherit;font-size:12px;cursor:pointer}.favorites-more{display:block;margin:22px auto 0}
.search:focus-within{border-color:color-mix(in srgb,var(--accent) 55%,var(--line));box-shadow:0 0 0 3px color-mix(in srgb,var(--accent) 9%,transparent)}.search-panel{padding:16px;border-radius:14px;box-shadow:0 18px 50px #0004}.search-panel h2{font-size:11px;letter-spacing:.4px;margin-bottom:12px}.search-row .search-choice{padding:11px 10px!important;border-radius:8px}.search-history-chip{border:1px solid var(--line);background:var(--panel)}#search-panel .search-history-chip{align-items:stretch;overflow:hidden}#search-panel .search-history-chip .search-choice{border-radius:0!important}#search-panel .search-history-chip .search-remove{display:grid;place-items:center;width:26px!important;height:auto!important;padding:0;border-radius:0!important}#search-panel .search-history-chip .search-remove svg{width:10.5px;height:10.5px;fill:none;stroke:currentColor;stroke-width:1.7;stroke-linecap:round}
.dialog aside{background:var(--panel)}.dialog .tabs button{border-radius:9px;margin-bottom:3px}.dialog .tabs button[aria-selected=true]{color:var(--accent);background:color-mix(in srgb,var(--accent) 11%,var(--bg))}.dialog main .section-label{margin-top:26px;padding-top:16px;border-top:1px solid var(--line);color:var(--accent);font-size:11px;letter-spacing:.5px}.dialog main h2{font-size:24px;letter-spacing:-.5px}.dialog .row{padding-block:15px}.dialog .hint{line-height:1.7}.dialog .row label{line-height:1.6}.dialog .row select{max-width:220px;border-radius:8px;padding:8px 10px}.row.block-list{align-items:flex-start}.row.block-list textarea{width:min(260px,48%);min-height:84px;box-sizing:border-box;resize:vertical;background:var(--field);color:var(--ink);border:1px solid var(--line);border-radius:8px;padding:8px 10px;font:inherit;font-size:12px;line-height:1.6;outline:0;transition:border-color .15s}.row.block-list textarea:focus{border-color:var(--accent)}
@media(max-width:800px){.favorites-panel{position:fixed;right:12px;left:auto;top:calc(var(--bs-header-height,58px) + 8px);width:min(540px,calc(100vw - 24px))}.favorites-layout{grid-template-columns:120px minmax(0,1fr)}.favorites-heading{padding:18px}.favorites-body{padding:12px}.favorites-grid{gap:14px 10px}}
@media(prefers-reduced-motion:reduce){.history-back,.favorites-cover img{transition:none!important}.favorites-video:hover img,.history-back:active{transform:none}}

.scrim{z-index:20!important}#page-pending{position:fixed;inset:58px 0 0;padding:48px max(24px,7vw);background:var(--bg);color:var(--muted);pointer-events:auto;box-sizing:border-box;z-index:0}#page-pending p{font-size:15px;margin:0 0 24px}#page-pending button{border:0;border-radius:9px;padding:10px 18px;background:var(--field);color:var(--ink);cursor:pointer}#page-pending button[hidden]{display:none}.page-placeholder{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px}.page-placeholder i{height:clamp(90px,13vw,180px);border-radius:10px;background:var(--field);opacity:.45}#page-pending[data-failed=true] .page-placeholder{display:none}
.brand-slot{display:flex;align-items:center;flex:0 0 auto;min-width:0;height:32px;overflow:hidden}.brand-slot[hidden]{display:none!important}.header-left .brand-label{display:inline-flex;align-items:center;flex:none;height:32px;line-height:20px;padding-top:2px;box-sizing:border-box;font-family:BiliDouyin,sans-serif;font-size:16px;white-space:nowrap;flex-shrink:0}.header-left .brand-label b{color:var(--accent);font-weight:400}.history-back,.history-forward{flex:0 0 32px;width:32px;height:32px;padding:6px;border:0;border-radius:9px;background:transparent;color:var(--muted);cursor:pointer;line-height:0}.history-back svg,.history-forward svg{display:block;width:20px;height:20px;flex:none}.history-back:not(:disabled):hover,.history-forward:not(:disabled):hover{color:var(--ink);background:var(--field)}.upload,#feed-filter,#settings-trigger{z-index:1}/* 左下角三个按钮一样半透明；过渡里必须带上 scale，不然会盖掉弹性动画 */:host{--bs-spring:linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:host(:not([data-corner-hide=true]):not([data-mobile=true])) :is(#settings-trigger,.upload,#feed-filter){opacity:.5;transition:opacity 180ms cubic-bezier(.2,.8,.2,1),scale 650ms var(--bs-spring)}:host(:not([data-corner-hide=true]):not([data-mobile=true])) :is(#settings-trigger,.upload,#feed-filter):is(:hover,:focus-visible,[aria-expanded=true]){opacity:1}:host([data-corner-hide=true]:not([data-mobile=true])) :is(#settings-trigger,.upload,#feed-filter){opacity:.5;transform:none;transition:opacity 180ms cubic-bezier(.2,.8,.2,1),transform 220ms cubic-bezier(.2,.8,.2,1),scale 650ms var(--bs-spring)}:host([data-corner-hide=true]:not([data-mobile=true])[data-corner]) :is(#settings-trigger,.upload,#feed-filter),:host([data-corner-hide=true]:not([data-mobile=true])) :is(#settings-trigger,.upload,#feed-filter):hover,:host([data-corner-hide=true]) :is(#settings-trigger,.upload,#feed-filter):focus-visible,:host([data-corner-hide=true]) #feed-filter[aria-expanded=true]{opacity:1;transform:none}.upload{position:fixed!important;left:20px;bottom:134px;width:44px;min-width:44px;height:44px;padding:10px;display:flex;align-items:center;justify-content:center;border:1px solid var(--line);border-radius:13px;background:var(--bg);color:#fb7299!important;box-shadow:0 4px 18px #0002}.upload svg{width:24px;height:24px}.upload:hover{background:var(--field)}.upload[hidden]{display:none!important}#feed-filter{position:fixed;left:20px;bottom:78px;width:44px;height:44px;padding:0;display:grid;place-items:center;border:1px solid var(--line);border-radius:13px;background:var(--bg);color:var(--ink);cursor:pointer;box-shadow:0 4px 18px #0002}#feed-filter:hover{background:var(--field)}#feed-filter svg{width:22px;height:22px}#feed-filter path{fill:transparent;transition:fill 200ms cubic-bezier(.2,.8,.2,1)}#feed-filter[data-on=true]{color:var(--accent)}#feed-filter[data-on=true] path{fill:color-mix(in srgb,var(--accent) 24%,transparent)}:is(#feed-filter,#feed-filter-panel)[hidden]{display:none!important}
#feed-filter-panel{position:fixed;left:76px;bottom:22px;z-index:12;width:264px;box-sizing:border-box;padding:16px;border:1px solid var(--line);border-radius:16px;background:var(--bg);color:var(--ink);box-shadow:0 20px 60px #0005;outline:0;transform-origin:-20px calc(100% - 78px);animation:bs-filter-in 260ms cubic-bezier(.32,.72,0,1)}:host([data-bounce=true]) #feed-filter-panel{animation:bs-filter-in 520ms var(--bs-spring)}#feed-filter-panel .ff-head{display:flex;align-items:center;justify-content:space-between;height:24px;margin-bottom:8px}#feed-filter-panel h2{margin:0;padding:0;border:0;line-height:24px;letter-spacing:0;font-size:15px;font-weight:400}#feed-filter-panel label{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:40px;font-size:13px;cursor:pointer}#feed-filter-panel select{width:104px;height:30px;padding:0 8px;border:1px solid var(--line);border-radius:8px;background:var(--field);color:var(--ink);font:inherit;font-size:12px;cursor:pointer}#feed-filter-panel select:focus-visible{outline:2px solid var(--accent);outline-offset:1px}#feed-filter-panel button{border:0;background:none;color:var(--muted);font:inherit;font-size:12px;cursor:pointer}#feed-filter-panel button:hover{color:var(--accent)}#feed-filter-panel [data-feed-reset]{padding:4px 0}#feed-filter-panel [data-feed-more]{width:100%;height:34px;margin-top:10px;border-radius:9px;background:var(--field)}@keyframes bs-filter-in{from{opacity:0;transform:scale(.9)}}@media(prefers-reduced-motion:reduce){#feed-filter-panel{animation:none!important}}.brand-label[hidden]{display:none!important}
.header-left[data-instant=true],.header-left[data-instant=true] *{transition:none!important}.header-left[data-controls=windows] .video-home-top{box-sizing:border-box;overflow:hidden}.header-left[data-controls=windows][data-video=true] .primary-nav a[data-route=home][data-leaving=true]{display:inline-flex}.primary-nav a[data-leaving=true]{clip-path:inset(-12px 0)}.primary-nav a{white-space:nowrap;box-sizing:border-box;transition:color 160ms cubic-bezier(.2,.8,.2,1),background 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}nav a[aria-current=page]:after{transform-origin:center}
.history-back,.history-forward{transition:background 120ms cubic-bezier(.2,.8,.2,1),color 120ms cubic-bezier(.2,.8,.2,1),opacity 200ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.history-back:active{transform:none}.history-controls button:not(:disabled):active,.header-left>.back:active,.video-home-top:active,.primary-nav a:active,.favorites:active,.header-right :is(.messages,.watchlater):active{scale:.92}.header-left>.back{transition:transform 240ms cubic-bezier(.23,1,.32,1),color 200ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.video-home-top{transition:opacity 180ms cubic-bezier(.23,1,.32,1),transform 240ms cubic-bezier(.23,1,.32,1),scale 160ms cubic-bezier(.32,.72,0,1)}.header-right :is(.messages,.watchlater){transition:background 160ms cubic-bezier(.2,.8,.2,1),color 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}
.favorites{transition:background 160ms cubic-bezier(.2,.8,.2,1),color 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.favorites svg path{fill:transparent;transition:fill 200ms cubic-bezier(.2,.8,.2,1)}.favorites[aria-expanded=true],:host([data-frost=true]) #chrome .favorites[aria-expanded=true]{color:var(--accent)}.favorites[aria-expanded=true] svg{animation:bs-symbol-bounce 420ms cubic-bezier(.32,.72,0,1)}.favorites[aria-expanded=true] svg path{fill:currentColor}
.favorites-heading .favorites-close{display:grid;place-items:center;border-radius:50%;line-height:1;transition:background 160ms cubic-bezier(.2,.8,.2,1),color 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.favorites-heading .favorites-close:hover{background:var(--field)}.favorites-heading button:active,.favorites-retry:active,.favorites-more:not(:disabled):active{scale:.96}.favorites-official{transition:color 160ms cubic-bezier(.2,.8,.2,1)}.favorites-retry,.favorites-more{transition:background 160ms cubic-bezier(.2,.8,.2,1),color 160ms cubic-bezier(.2,.8,.2,1),opacity 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.favorites-more:disabled{opacity:.6;cursor:default}
.favorites-folders{position:relative}.favorites-folder{position:relative;z-index:1;transition:color 160ms cubic-bezier(.2,.8,.2,1),background 160ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.favorites-folder:active{scale:.97}.favorites-folder:hover:not([aria-pressed=true]){background:color-mix(in srgb,var(--ink) 5%,transparent)}.favorites-folders:has(.favorites-indicator) .favorites-folder[aria-pressed=true]{background:transparent!important}.favorites-indicator{position:absolute;left:10px;right:10px;top:0;z-index:0;border-radius:8px;background:color-mix(in srgb,var(--accent) 12%,var(--bg));pointer-events:none}.favorites-folder-ghost{display:block;flex:none;height:38px;border-radius:8px;background:var(--field);animation:bs-breathe 1.4s ease-in-out infinite}.favorites-folder-ghost:nth-child(2){animation-delay:120ms}.favorites-folder-ghost:nth-child(3){animation-delay:240ms}
.favorites-skeleton,.favorites-empty{animation:bs-fade 220ms ease-out both}.favorites-ghost{display:flex;flex-direction:column;gap:7px}.favorites-ghost i{display:block;border-radius:5px;background:var(--field);animation:bs-breathe 1.4s ease-in-out calc(var(--i,0)*90ms) infinite}.favorites-ghost i:first-child{aspect-ratio:16/9;border-radius:9px}.favorites-ghost i:nth-child(2){height:12px;width:88%}.favorites-ghost i:nth-child(3){height:10px;width:46%}
.favorites-video{animation:bs-rise 420ms cubic-bezier(.32,.72,0,1) calc(var(--i,0)*28ms) both}.favorites-cover{transition:scale 160ms cubic-bezier(.32,.72,0,1)}.favorites-video:active .favorites-cover{scale:.98}.favorites-cover img{opacity:0;transition:opacity 280ms cubic-bezier(.2,.8,.2,1),transform 240ms cubic-bezier(.32,.72,0,1)}.favorites-cover img[data-ready=true]{opacity:1}.favorites-video strong{transition:color 160ms cubic-bezier(.2,.8,.2,1)}
.search input{transition:border-color 160ms cubic-bezier(.2,.8,.2,1),background-color 160ms cubic-bezier(.2,.8,.2,1),box-shadow 160ms cubic-bezier(.2,.8,.2,1)}#chrome .search input:focus,#chrome .search input:focus-visible{outline:none}.search:focus-within{box-shadow:none}#chrome .search input:focus{border-color:color-mix(in srgb,var(--accent) 62%,var(--line))!important;background-color:color-mix(in srgb,var(--accent) 4%,var(--field))!important;box-shadow:var(--elevation-control)!important}:host([data-frost=true]) #chrome .header-right>.search{border-radius:9px;background:color-mix(in srgb,var(--ink) 6%,transparent)!important;box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--ink) 13%,transparent),0 3px 14px #0000000a!important;transition:box-shadow 160ms cubic-bezier(.2,.8,.2,1)}:host([data-frost=true]) #chrome .header-right>.search:focus-within{box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--accent) 50%,transparent),0 3px 14px #0000000a!important}:host([data-frost=true]) #chrome .search input:focus{border-color:transparent!important;background:transparent!important;box-shadow:none!important}:host([data-frost=true]) #chrome .search>button{background:transparent!important;background-image:none!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
@keyframes bs-message-dot{0%,56%,100%{transform:scale(1)}24%{transform:scale(1.75)}}.messages svg path:not(:first-child){transform-box:fill-box;transform-origin:center}.messages:hover svg path:not(:first-child){animation:bs-message-dot 1.15s cubic-bezier(.45,0,.35,1) infinite}.messages:hover svg path:nth-child(4){animation-delay:0s}.messages:hover svg path:nth-child(2){animation-delay:.16s}.messages:hover svg path:nth-child(3){animation-delay:.32s}@media (prefers-reduced-motion:reduce){.messages:hover svg path:not(:first-child){animation:none}}.account .account-face.account-spin-ghost{pointer-events:none;border-color:transparent;will-change:transform,opacity}.page-top{bottom:22px}.feed-roll{bottom:80px}:is(.feed-roll,.page-top){position:fixed;right:18px;z-index:1;width:40px;padding:11px 0 10px;display:flex;flex-direction:column;align-items:center;gap:6px;border:1px solid var(--line);border-radius:12px;background:var(--bg);color:var(--ink);box-shadow:0 4px 18px #0002;font:500 12px/1.15 var(--font,sans-serif);cursor:pointer;transition:color 140ms cubic-bezier(.2,.8,.2,1),border-color 140ms cubic-bezier(.2,.8,.2,1),opacity .24s cubic-bezier(.32,.72,0,1),transform .24s cubic-bezier(.32,.72,0,1),scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:is(.feed-roll,.page-top)[hidden]{display:none}.feed-roll svg{width:17px;height:17px}.feed-roll span{writing-mode:vertical-rl;letter-spacing:2px}.page-top{padding:7px 0 8px;gap:2px}.page-top svg{width:16px;height:16px}:is(.feed-roll,.page-top):hover{color:var(--accent);border-color:color-mix(in srgb,var(--accent) 45%,var(--line))}:is(.feed-roll,.page-top):active{transform:scale(.96)}:is(.feed-roll,.page-top):focus-visible{outline:2px solid var(--accent);outline-offset:3px}.messages-menu{position:fixed;z-index:13;height:auto;bottom:auto;right:auto;display:flex;flex-direction:column;gap:2px;width:168px;padding:6px;box-sizing:border-box;background:var(--panel);color:var(--ink);border-radius:14px;box-shadow:var(--elevation-panel),inset 0 0 0 1px color-mix(in srgb,var(--ink) 7%,transparent);transform-origin:50% 0}.messages-menu[hidden]{display:none!important}.messages-item{display:flex;align-items:center;gap:8px;height:36px;padding:0 10px 0 12px;border-radius:8px;color:var(--ink);font-size:13px;line-height:20px;text-decoration:none;transition:background 140ms cubic-bezier(.2,.8,.2,1),color 140ms cubic-bezier(.2,.8,.2,1),scale 160ms cubic-bezier(.32,.72,0,1)}.messages-item span{flex:1;min-width:0;white-space:nowrap}.messages-item:hover,.messages-item:focus-visible{background:var(--field);color:var(--ink)}.messages-item:focus-visible{outline:2px solid var(--accent);outline-offset:-2px}.messages-item:active{scale:.97}.messages-count{flex:none;display:inline-grid;place-items:center;min-width:18px;height:18px;padding:0 5px;box-sizing:border-box;border-radius:9px;background:var(--accent);color:#fff;font:600 11px/1 var(--font,sans-serif);font-variant-numeric:tabular-nums}.messages-count[hidden]{display:none}.messages-count[data-kind=dot]{min-width:8px;width:8px;height:8px;padding:0;border-radius:50%}:host([data-frost=true]) #chrome .header-right>.search{backdrop-filter:none!important;-webkit-backdrop-filter:none!important}:host([data-frost=true]) #chrome :is(#account-card,#search-panel,#favorites-panel),:host([data-frost=true]) #messages-menu{background:var(--frost-tint)!important;background-image:linear-gradient(160deg,#ffffff0c,transparent 55%)!important;border-color:transparent!important;box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--ink) 10%,transparent),var(--frost-shadow)!important;backdrop-filter:var(--frost-filter)!important;-webkit-backdrop-filter:var(--frost-filter)!important}:host([data-frost=true]) #chrome #search-panel .search-history-chip{background:color-mix(in srgb,var(--ink) 7%,transparent)!important;border-color:transparent!important}:host([data-frost=true]) #messages-menu .messages-item:hover{background:color-mix(in srgb,var(--ink) 9%,transparent)}@media(prefers-reduced-motion:reduce){.messages-item:active{scale:none}}
/* Digits are centred on their cap height and baseline, not on the font's descender-padded line box. */.message-unread[data-kind=count]{display:grid;place-items:center;box-sizing:border-box;font-variant-numeric:tabular-nums;line-height:1}.message-unread[data-kind=count],.messages-count[data-kind=count]{text-box:trim-both cap alphabetic}@supports not (text-box:trim-both cap alphabetic){.message-unread[data-kind=count]{padding-top:1px}}/* The menu's count reads 1px high in its pill; 2px of top padding moves the digit (not the pill) down by 1px. */.messages-count[data-kind=count]{padding-top:2px}@supports not (text-box:trim-both cap alphabetic){.messages-count[data-kind=count]{padding-top:3px}}
.primary-nav a .route-text{display:inline-block;transition:opacity 160ms cubic-bezier(.2,.8,.2,1),transform 260ms cubic-bezier(.32,.72,0,1)}.route-refresh{position:absolute;left:50%;top:50%;width:22px;height:22px;margin:-11px 0 0 -11px;opacity:0;transform:rotate(-120deg) scale(.6);transition:opacity 160ms cubic-bezier(.2,.8,.2,1),transform 360ms cubic-bezier(.32,.72,0,1);pointer-events:none}@media(hover:hover){.header-left:not([data-settling]) .primary-nav a[aria-current=page]:hover .route-text{opacity:0;transform:scale(.8)}.header-left:not([data-settling]) .primary-nav a[aria-current=page]:hover .route-refresh{opacity:1;transform:none}}.primary-nav a[aria-current=page]:focus-visible .route-text{opacity:0;transform:scale(.8)}.primary-nav a[aria-current=page]:focus-visible .route-refresh{opacity:1;transform:none}.header-left:not([data-settling]) .primary-nav a[aria-current=page]:hover,.primary-nav a[aria-current=page]:focus-visible{color:var(--accent)}.route-refresh[data-spin=true]{opacity:1;animation:bs-refresh-spin 640ms cubic-bezier(.32,.72,0,1) both}.primary-nav a:has(.route-refresh[data-spin=true]) .route-text{opacity:0}@keyframes bs-refresh-spin{from{transform:rotate(0)}to{transform:rotate(360deg)}}@media(prefers-reduced-motion:reduce){.route-refresh,.primary-nav a .route-text{transition:opacity 160ms cubic-bezier(.2,.8,.2,1)!important;transform:none!important}.route-refresh[data-spin=true]{animation:none}}
header{zoom:var(--bs-ui-scale,1);height:calc(var(--bs-header-height,58px) / var(--bs-ui-scale,1))}/* Fixed layers inside the zoomed header are positioned in its zoomed coordinates. */.search[aria-busy=true]:after{top:calc((var(--bs-header-height,58px) - 1px) / var(--bs-ui-scale,1))}@media(max-width:1050px){.category-links{top:calc(var(--bs-header-height,58px) / var(--bs-ui-scale,1))!important;left:calc(16px / var(--bs-ui-scale,1))!important;width:calc((100vw - 32px) / var(--bs-ui-scale,1))!important}}@media(max-width:800px){.favorites-panel{top:calc((var(--bs-header-height,58px) + 8px) / var(--bs-ui-scale,1))!important;right:calc(12px / var(--bs-ui-scale,1))!important;width:calc(min(540px,100vw - 24px) / var(--bs-ui-scale,1))!important}}
/* Channel links read exactly like the main nav items they replace. */.category-links{gap:0}.header-left .category-links a{display:inline-flex;align-items:center;justify-content:center;height:32px;min-width:48px;padding:0 10px;border-radius:10px;font-size:14px;line-height:20px;color:var(--muted);background:none;box-sizing:border-box;transition:color 160ms cubic-bezier(.2,.8,.2,1)}.header-left .category-links a:hover,.header-left .category-links a:focus-visible{color:var(--accent);background:none}.brand-leading{transition:opacity 180ms cubic-bezier(.2,.8,.2,1)}header:has(.header-left[data-categories=true]) .brand-leading{opacity:0;pointer-events:none}
.history-controls:not([hidden])+.back{margin-left:-10px}.history-controls{gap:0}:host([data-frost=true]) #chrome{background:var(--bg)!important;box-shadow:0 5px 16px #00000010!important}:host([data-frost=true]) #chrome::before{display:none!important}:host([data-frost=true]) :is(#settings-trigger,.upload,#feed-filter){border-color:transparent!important;background:var(--frost-tint)!important;background-image:linear-gradient(140deg,#ffffff10,transparent 70%)!important;box-shadow:var(--frost-shadow)!important;backdrop-filter:var(--frost-filter)!important;-webkit-backdrop-filter:var(--frost-filter)!important}/* Experimental: every client control bounces once on hover. *//* A damped spring (damping 0.35): about two visible swings, sampled into linear() so it stays smooth and interruptible. */:host([data-bounce=true]) :is(button,a,.search,.account){transition:scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:host([data-bounce=true]) :is(button,a,.search,.account):not(:disabled):hover{scale:1.16}
/* Rows in dropdowns and menus bounce too, but only by 3%: a full-width row then stays inside its panel's padding instead of being clipped. Neighbouring rows stay still. */:host([data-bounce=true]) :is(#search-panel,#messages-menu,#favorites-panel,#feed-filter-panel,#account-card,.account-manager) :is(button,a,.search-choice):not(:disabled){scale:none!important}:host([data-bounce=true]) :is(#search-panel,#messages-menu,#favorites-panel,#feed-filter-panel,#account-card,.account-manager) :is(button,a,.search-choice):not(:disabled):hover{scale:1.03!important}:host([data-bounce=true]) #settings :is(button,a):not(:disabled){scale:none!important}:host([data-bounce=true]) :is(#search-panel,#messages-menu,#favorites-panel,#feed-filter-panel,#account-card,.account-manager) :is(button,a,.search-choice){transition:background 140ms cubic-bezier(.2,.8,.2,1),color 140ms cubic-bezier(.2,.8,.2,1),scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)!important}/* A history word and its × are one chip: the chip bounces as a whole; the word and the × inside it stay still. */:host([data-bounce=true]) #search-panel .search-history-chip :is(.search-choice,.search-remove):not(:disabled):hover{scale:none!important}:host([data-bounce=true]) #search-panel .search-history-chip :is(.search-choice,.search-remove){scale:none!important}:host([data-bounce=true]) #search-panel .search-history-chip{transition:scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:host([data-bounce=true]) #search-panel .search-history-chip:hover{scale:1.06}@media (prefers-reduced-motion:reduce){:host([data-bounce=true]) #search-panel .search-history-chip{transition:none}:host([data-bounce=true]) #search-panel .search-history-chip:hover{scale:none}}/* Nav items bounce their label and refresh glyph, not the link box, so the current-page underline stays put. */:host([data-bounce=true]) .primary-nav a[data-route]{scale:none!important}:host([data-bounce=true]) .primary-nav a[data-route] .route-text{transition:opacity 160ms cubic-bezier(.2,.8,.2,1),transform 260ms cubic-bezier(.32,.72,0,1),scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:host([data-bounce=true]) .primary-nav a[data-route] .route-refresh{transition:opacity 160ms cubic-bezier(.2,.8,.2,1),transform 360ms cubic-bezier(.32,.72,0,1),scale 650ms linear(0,0.053,0.192,0.383,0.597,0.807,0.992,1.139,1.24,1.295,1.309,1.288,1.242,1.181,1.115,1.051,0.995,0.952,0.922,0.907,0.905,0.913,0.928,0.947,0.967,0.987,1.004,1.017,1.025,1.029,1.029,1.026,1.022,1.015,1.009,1.003,0.998,0.994,0.992,0.991,1)}:host([data-bounce=true]) .primary-nav a[data-route]:hover :is(.route-text,.route-refresh){scale:1.16}:host([data-bounce=true]) .primary-nav a[data-route]:has(+ a[data-route]:hover) .route-text,:host([data-bounce=true]) .primary-nav a[data-route]:hover+a[data-route] .route-text{scale:1.03}
/* The search field is several times wider than a button, so the same scale would look enormous on it. */:host([data-bounce=true]) .search:not(:disabled):hover{scale:1.03}:host([data-bounce=true]) :is(button,a):not(:hover):has(+ :is(button,a):hover),:host([data-bounce=true]) :is(button,a):hover+:is(button,a):not(:hover){scale:1.03}:host([data-bounce=true]) :is(.messages-item,.favorites-video,.favorites-folder,.search-choice):hover{animation:none}@media(prefers-reduced-motion:reduce){:host([data-bounce=true]) *{animation:none!important}}
@keyframes bs-search-hit{0%{box-shadow:0 0 0 0 color-mix(in srgb,var(--accent,#fb7299) 0%,transparent);background:transparent}18%{box-shadow:0 0 0 3px color-mix(in srgb,var(--accent,#fb7299) 70%,transparent);background:color-mix(in srgb,var(--accent,#fb7299) 16%,transparent)}100%{box-shadow:0 0 0 0 transparent;background:transparent}}
.search-hit{border-radius:12px;animation:bs-search-hit 2s cubic-bezier(.32,.72,0,1)}
@media (prefers-reduced-motion: reduce){.search-hit{animation:none;background:color-mix(in srgb,var(--accent,#fb7299) 14%,transparent)}}
.dev-log{margin:8px 0 0;max-height:360px;overflow:auto;padding:12px 14px;border-radius:12px;background:#00000040;box-shadow:inset 0 0 0 1px #ffffff12;font:12px/1.55 ui-monospace,Consolas,monospace;white-space:pre-wrap;word-break:break-all;color:var(--ink,#ddd);user-select:text}
.dev-auto{display:inline-flex;align-items:center;gap:6px;font-size:13px;margin:0 6px}
button[data-tab=developer][hidden]{display:none!important}
.settings-group{margin:0 0 14px;padding:0 18px;border:0;border-radius:14px;background:color-mix(in srgb,var(--panel) 82%,var(--bg));box-shadow:0 1px 2px #0000000c,0 6px 20px #00000014;interpolate-size:allow-keywords}.settings-group>summary{padding:15px 0;gap:10px;font-size:15px;letter-spacing:-.1px}.settings-group>summary small{padding:2px 8px;border-radius:999px;background:var(--field);font-variant-numeric:tabular-nums}.settings-group>summary::after{content:'';width:8px;height:8px;border:solid var(--muted);border-width:0 1.8px 1.8px 0;transform:translateY(-2px) rotate(45deg);transition:transform 240ms cubic-bezier(.32,.72,0,1)}.settings-group[open]>summary::after{transform:translateY(2px) rotate(-135deg)}.settings-group>summary:hover{color:var(--accent)}.settings-group::details-content{block-size:0;overflow:hidden;transition:block-size 320ms cubic-bezier(.32,.72,0,1),content-visibility 320ms allow-discrete}.settings-group[open]::details-content{block-size:auto}.settings-group .row+.row{border-top:1px solid color-mix(in srgb,var(--line) 55%,transparent)}.settings-group .row{border-bottom:0!important}.settings-match{border-radius:10px;transition:background 140ms cubic-bezier(.2,.8,.2,1)}@media(prefers-reduced-motion:reduce){.settings-group::details-content,.settings-group>summary::after{transition:none}}
#page-pending{animation:bs-pending-in 220ms ease-out 800ms both}#page-pending .page-placeholder{display:none}@keyframes bs-pending-in{from{opacity:0}}
#home-bubble{position:fixed;left:50%;top:calc(var(--bs-header-height,58px) + 14px);transform:translate(-50%,0);z-index:30;padding:11px 18px;border-radius:18px;background:#fff;color:#1d1d22;font-size:14px;font-weight:600;line-height:20px;white-space:nowrap;box-shadow:0 2px 6px #00000014,0 12px 32px #0000002b;pointer-events:none}#home-bubble::before{content:'';position:absolute;left:50%;top:-6px;width:14px;height:14px;margin-left:-7px;border-radius:3px;background:#fff;transform:rotate(45deg)}#home-bubble[hidden]{display:none}
/* Right-hand header controls read as one set: same icon family, 22px glyphs, 1.8 stroke, 28px avatar. */.header-right :is(.favorites,.messages)>svg{width:22px!important;height:22px!important;stroke-width:1.8!important}.header-right .account .account-face{width:28px;height:28px;border:0;box-shadow:0 0 0 .5px #0000001f,0 1px 3px #00000033}.header-right .account{translate:4px 0}/* The avatar frame (挂件) keeps Bilibili's proportion to the face: about 1.65× its width, centred on it. */.header-right .account .account-pendant{display:block!important;inset:auto;left:50%;top:50%;transform:translate(-50%,-50%);width:46px;height:46px;z-index:1}.header-right .account .account-vip-badge{width:12px;height:12px;right:2px;bottom:2px;z-index:2}.header-right .account-wrap:not(:has(.account-face)){flex:0 0 auto}.header-right .account:not(:has(.account-face)){width:auto;max-width:none;min-width:0;height:28px;padding:0 11px;border-radius:14px;background:var(--field);color:var(--ink);font-size:12px;font-weight:600;line-height:28px;display:inline-flex;align-items:center;box-shadow:0 1px 2px #0000000f,0 2px 8px #00000014;transition:background 160ms cubic-bezier(.2,.8,.2,1),color 160ms cubic-bezier(.2,.8,.2,1)}.header-right .account:not(:has(.account-face)):hover{color:var(--accent)}
:host([data-mode=content]) :is(#chrome,#settings-trigger,.upload,#feed-filter,#feed-filter-panel,#messages-menu){display:none!important}:host([data-mode=chrome]) :is(#page-pending){display:none!important}
@keyframes bs-symbol-bounce{0%{transform:scale(1)}35%{transform:scale(.84)}70%{transform:scale(1.06)}100%{transform:scale(1)}}@keyframes bs-breathe{0%,100%{opacity:.5}50%{opacity:1}}@keyframes bs-fade{from{opacity:0}}@keyframes bs-rise{from{opacity:0;transform:translateY(8px)}}
@media(prefers-reduced-motion:reduce){.favorites-video,.favorites-skeleton,.favorites-empty,.favorites[aria-expanded=true] svg{animation:none!important}.favorites-ghost i,.favorites-folder-ghost{animation:none!important;opacity:.7}.history-controls button:active,.header-left>.back:active,.video-home-top:active,.primary-nav a:active,.favorites:active,.header-right .messages:active,.favorites-folder:active,.favorites-video:active .favorites-cover,.favorites-heading button:active,.favorites-retry:active,.favorites-more:active{scale:none}.favorites-cover img{transition:opacity 200ms cubic-bezier(.2,.8,.2,1)}}
</style><header id="chrome"><div class="header-left" data-video="false"><a class="video-home-top" href="https://www.bilibili.com/" aria-label="返回首页" hidden>${ICON_TV}<span>首页</span></a><div class="lights"><button class="light close" data-window="close" aria-label="关闭窗口" title="关闭"><svg viewBox="0 0 12 12" aria-hidden="true"><path d="m3 3 6 6M9 3 3 9"/></svg></button><button class="light min" data-window="minimize" aria-label="最小化窗口" title="最小化"><svg viewBox="0 0 12 12" aria-hidden="true"><path d="M2.5 6h7"/></svg></button><button class="light max" data-window="maximize" aria-label="最大化或还原窗口" title="最大化或还原"><svg viewBox="0 0 12 12" aria-hidden="true"><rect x="2.5" y="2.5" width="7" height="7" rx=".5"/></svg></button></div><div class="history-controls" role="group" aria-label="页面历史导航"><button class="history-back" type="button" data-window="back" aria-label="返回上一页" title="返回 · Alt+←"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5m6-6-6 6 6 6"/></svg></button><button class="history-forward" type="button" data-window="forward" aria-label="前进下一页" title="前进"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14m-6-6 6 6-6 6"/></svg></button></div><button class="back" type="button" aria-label="展开分区" aria-controls="header-categories" aria-expanded="false" title="展开频道分区"><svg viewBox="0 0 20 20" aria-hidden="true"><path d="m12.6 4.4-6.2 5.6 6.2 5.6" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></button><div class="nav-lane"><div id="header-categories" class="category-links" role="navigation" aria-label="频道分区" inert>${CATEGORIES.map(([label,url])=>`<a href="${url}">${label}</a>`).join('')}</div><nav class="primary-nav" aria-label="主导航"><a data-route="home" href="https://www.bilibili.com/">首页</a><a data-route="swipe" data-swipe-link href="https://www.bilibili.com/#swipe">精选</a><a data-route="dynamic" href="https://t.bilibili.com/">动态</a><a data-route="history" href="https://www.bilibili.com/history">历史</a></nav></div></div><div class="brand"><div class="brand-leading"><button type="button" class="video-link" aria-label="复制视频链接" hidden><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 13a5 5 0 0 0 7 .1l3-3a5 5 0 0 0-7-7l-1.7 1.7M14 11a5 5 0 0 0-7-.1l-3 3a5 5 0 0 0 7 7l1.7-1.7"/></svg><span class="video-link-text"></span></button><time class="header-clock" aria-label="当前时间" hidden></time></div><span class="brand-label">Bili-<b>Space</b></span></div><div class="header-right"><form class="search" role="search" aria-busy="false"><input name="keyword" aria-label="搜索视频" placeholder="搜索你感兴趣的内容" autocomplete="off"><button aria-label="搜索">${icon('search')}</button><span class="sr-only" id="search-status" role="status" aria-live="polite"></span><section id="search-panel" class="search-panel" aria-label="搜索历史和官方联想" hidden></section></form><a class="watchlater" href="https://www.bilibili.com/watchlater/#/list" aria-label="稍后再看" title="稍后再看"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12.5" r="8.5"/><path class="wl-hour" d="M12 12.5V8.6"/><path class="wl-minute" d="M12 12.5h3.6"/><path d="M8.5 2.6h7"/></svg></a><div class="favorites-wrap"><button class="favorites" type="button" aria-label="收藏夹" title="我的收藏夹" aria-expanded="false" aria-controls="favorites-panel"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m19 21-7-4-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v16z"/></svg></button><section id="favorites-panel" class="favorites-panel" aria-label="我的收藏夹" hidden><div class="favorites-heading"><div><span>YOUR COLLECTION</span><h2>我的收藏夹</h2></div><button type="button" class="favorites-official" title="打开完整收藏夹">全部收藏 ↗</button><button type="button" class="favorites-close" aria-label="关闭收藏夹">×</button></div><div class="favorites-layout"><nav class="favorites-folders" aria-label="收藏夹列表"></nav><div class="favorites-body" aria-live="polite"></div></div></section></div><a class="messages" href="https://message.bilibili.com/#/reply" aria-label="消息" title="消息">${ICON_MESSAGE}</a><div id="messages-menu" class="messages-menu" role="navigation" aria-label="消息分类" hidden><a class="messages-item" data-kind="reply" href="https://message.bilibili.com/#/reply"><span>回复我的</span><b class="messages-count" hidden></b></a><a class="messages-item" data-kind="at" href="https://message.bilibili.com/#/at"><span>@我的</span><b class="messages-count" hidden></b></a><a class="messages-item" data-kind="love" href="https://message.bilibili.com/#/love"><span>收到的赞</span><b class="messages-count" hidden></b></a><a class="messages-item" data-kind="system" href="https://message.bilibili.com/#/system"><span>系统消息</span><b class="messages-count" hidden></b></a><a class="messages-item" data-kind="whisper" href="https://message.bilibili.com/#/whisper"><span>我的消息</span><b class="messages-count" hidden></b></a></div><a class="upload" href="https://member.bilibili.com/platform/upload/video/frame" aria-label="投稿" title="投稿到B站"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg></a><div class="account-wrap"><a class="account" aria-controls="account-card" aria-expanded="false" href="https://passport.bilibili.com/login?gourl=https%3A%2F%2Fwww.bilibili.com%2F">登录 B站</a><section id="account-card" class="account-card" role="region" aria-label="我的账户信息" hidden><div class="account-banner" hidden></div><div class="account-identity"><div class="account-portrait" hidden></div><div class="account-card-head"><strong class="account-name"></strong><span class="account-level"></span><span class="account-vip-label" hidden></span></div></div><div class="account-stats"><div><b data-stat="follower">—</b><span>粉丝</span></div><div><b data-stat="following">—</b><span>关注</span></div><div><b data-stat="likes">—</b><span>获赞</span></div></div><p class="account-status"></p></section></div><div class="window-actions" aria-label="窗口控制" hidden><button type="button" data-window="minimize" aria-label="最小化"><svg viewBox="0 0 16 16"><path d="M3 8h10"/></svg></button><button type="button" data-window="maximize" data-maximized="false" aria-label="最大化" title="最大化"><svg viewBox="0 0 16 16"><path class="max-back" pathLength="1" d="M5.5 5V4.5a1.5 1.5 0 0 1 1.5-1.5h5a1.5 1.5 0 0 1 1.5 1.5v5a1.5 1.5 0 0 1-1.5 1.5H11.5"/><rect class="max-front" x="3" y="3" width="10" height="10" rx="1"/></svg></button><button type="button" data-window="close" aria-label="关闭"><svg viewBox="0 0 16 16"><path d="m3 3 10 10M13 3 3 13"/></svg></button></div></div></header><button id="settings-trigger" aria-label="客户端设置" title="客户端设置 · Ctrl+,">${ICON_SETTINGS}</button><div class="scrim" id="settings" hidden><section class="dialog" role="dialog" aria-modal="true" aria-labelledby="settings-title"><aside><h1 id="settings-title">客户端设置</h1><input id="settings-query" type="search" aria-label="搜索客户端设置" placeholder="搜索设置" maxlength="80" autocomplete="off"><p id="settings-search-status" role="status" aria-live="polite"></p><div id="settings-matches" class="settings-matches" aria-label="匹配的设置" hidden></div><div class="tabs" role="tablist" aria-label="设置分类">${TAB_SECTIONS.map(([title,keys])=>{const list=keys.filter(k=>tabs[k]);return list.length?`<p class="tab-section" aria-hidden="true">${title}</p>`+list.map(key=>`<button role="tab" data-tab="${key}" aria-controls="tab-content">${icon(tabs[key][1])}<span>${tabs[key][0]}</span></button>`).join(''):'';}).join('')}</div><div class="aside-footer"><b>Bili-Space</b>${APP_META.version}</div></aside><main><button id="dismiss" aria-label="关闭设置"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="m6 6 12 12M18 6 6 18"/></svg></button><div id="tab-content" role="tabpanel" tabindex="-1"></div><div class="actions"><button class="link" id="reset">恢复默认设置</button></div></main></section></div><div role="status" id="toast" hidden></div>`;
  {const st=document.createElement('style');st.id='bs-settings-v2';st.textContent=SETTINGS_CSS;shadow.append(st);}
  const updateCss=document.createElement('style');updateCss.textContent='#settings-trigger[data-update-available=true]::after{content: "";position:absolute;right:7px;top:7px;width:7px;height:7px;border-radius:50%;background:#fb7299}#update-notes{padding-left:20px;line-height:1.9;overflow-wrap:anywhere;max-height:220px;overflow:auto}';shadow.append(updateCss);
  document.documentElement.append(root);
  renderMessageUnread();
  const dialog=$('.dialog',shadow);if(typeof ResizeObserver!=='undefined'){const observer=new ResizeObserver(([entry])=>{if(entry.contentRect.width>0)dialog.dataset.compact=String(entry.contentRect.width<620);});observer.observe(dialog);}
  shadow.addEventListener('click',e=>{
    const upload=e.target.closest('a.upload');if(upload){e.preventDefault();native('open-external',{url:upload.href});return;}
    if(e.target.closest?.('#app-version')){tapVersion();return;}
    const b=e.target.closest('button');
    if(['check','download','ignore','install','log'].includes(b?.dataset.update)){native('updates',{action:b.dataset.update});return;}
    if(b?.classList.contains('video-link')){copyCurrentVideoLink(e.shiftKey);return;}
    if(b?.dataset.egg==='category'){categoryEggForced=true;renderSettingsSearch();toast('彩蛋已开启：去展开再收起分区试试');return;}
    if(b?.dataset.settingTab){currentTab=b.dataset.settingTab;const id=b.dataset.settingTarget,label=b.dataset.settingLabel||'';clearSettingsSearch();renderSettings();revealSetting(id,label);return;}
    if(b?.dataset.dev){native('dev',{action:b.dataset.dev});if(b.dataset.dev==='clear-log')setTimeout(()=>native('dev',{action:'log'}),300);return;}
    if(b?.hasAttribute('data-dev-copy')){const t=$('#dev-log',shadow)?.textContent||'';navigator.clipboard?.writeText(t).then(()=>toast('日志已复制'),()=>toast('复制失败'));return;}
    if(b?.dataset.extAction){native('extensions',{action:b.dataset.extAction,id:b.dataset.extId||'',enabled:b.dataset.extEnabled!=='true'});return;}
    if(b?.dataset.window){native('window',{action:b.dataset.window});return;}
    if(b?.classList.contains('back')){setCategories(b.getAttribute('aria-expanded')!=='true',e.detail===0);return;}
    if(b?.id==='settings-trigger')openSettings();
    if(b?.id==='dismiss'||e.target.id==='settings')closeSettings();
    if(b?.dataset.tab){currentTab=b.dataset.tab;renderSettings();$(`[data-tab="${currentTab}"]`,shadow).focus();if(currentTab==='plugins')native('downloader',{action:'status'});}
    if(b?.dataset.themeChoice)update({theme:b.dataset.themeChoice});
    if(b?.id==='proxy-free'){toast('正在重启…');native('proxy',{action:'free',url:location.href});}
    if(b?.id==='proxy-import')native('proxy',{action:'import',url:location.href});
    if(b?.id==='proxy-check')checkProxyRegion();
    if(b?.id==='proxy-refresh')native('proxy',{action:'nodes'});
    if(b?.id==='category-reset')update({categorySelection:DEFAULTS.categorySelection.slice()});
    if(b?.id==='category-default')update({categorySelection:DEFAULT_CATEGORIES.slice(),categoryPreset:1});
    if(b?.id==='category-all')update({categorySelection:CATEGORIES.map((_,i)=>i),categoryPreset:1});
    if(b?.id==='category-none')update({categorySelection:[],categoryPreset:1});
    if(b?.id==='reset')showResetConfirmation();
    if(b?.id==='wallpaper-pick'){chooseWallpaper();return;}if(b?.id==='wallpaper-clear'){clearWallpaper();return;}
    if(b?.id==='header-reset'){update(Object.fromEntries(HEADER_ITEMS.map(([key])=>[key,true])));toast('已恢复顶部默认布局');}
    if(b?.id==='rescan'){markAds();renderSettings();}
    if(b?.id==='feedback-open'){openFeedback();return;}if(b?.id==='whats-new-open'){closeSettings();openWhatsNew();return;}if(b?.id==='share-open'){closeSettings();showShare();return;}if(b?.id==='cdn-test'){cdnTest();return;}
    if(b?.id==='cdn-fastest'){const fast=Object.entries(cdnLatency).filter(([,ms])=>ms>=0).sort((a,b)=>a[1]-b[1]).slice(0,3).map(([h])=>h);if(!fast.length){toast('先点「测速」');return;}saveBtrSync({mode:'custom',modeChosen:true,customHosts:fast});renderSettings();toast('已选最快的 '+fast.length+' 个节点，重新打开视频后生效');return;}
    if(b?.id==='btr-settings'){closeSettings();if(!PREFS.btr)toast('请先开启线程撕裂者并刷新页面');else document.dispatchEvent(new CustomEvent('btr-userscript-open-settings'));}
    if(b?.id==='reload')native('window',{action:'reload'});
    if(b?.id==='pip-action'){closeSettings();requestPip();}
    if(b?.id==='downloader-check'){native('downloader',{action:'status'});}
    if(b?.id==='downloader-enable')native('downloader',{action:'enable'});
    if(b?.id==='downloader-open')native('downloader',{action:'open'});
    if(b?.id==='downloader-browse')native('downloader',{action:'browse'});
  });
  shadow.addEventListener('change',e=>{
    if(e.target?.id==='cdn-mode'){saveBtrSync({mode:e.target.value,modeChosen:true});renderSettings();toast('已保存，重新打开视频后生效');return;}
    if(e.target?.dataset?.cdnHost){const hosts=new Set(btrSync().customHosts||[]);if(e.target.checked)hosts.add(e.target.dataset.cdnHost);else hosts.delete(e.target.dataset.cdnHost);saveBtrSync({mode:'custom',modeChosen:true,customHosts:[...hosts]});toast(hosts.size?`已选 ${hosts.size} 个节点，重新打开视频后生效`:'一个都没选时按大陆节点自动选择');return;}
    const list=e.target?.dataset?.blockList;if(list){const lines=[...new Set(e.target.value.split(/\r?\n/).map(x=>x.trim()).filter(x=>x&&x.length<=60))].slice(0,300);update({[list]:lines});e.target.value=lines.join('\n');toast(lines.length?`已保存 ${lines.length} 条`:'已清空');return;}
    if(e.target?.dataset?.pref==='settingsZoom')update({settingsZoom:Math.min(160,Math.max(80,Math.round(Number(e.target.value)||100)))});});
  shadow.addEventListener('input',e=>{
    const el=e.target;
    if(el.id==='settings-query'){if(!e.isComposing)renderSettingsSearch();return;}
    if(el.dataset.action==='proxy-toggle'){
      const on=el.checked;
      proxyInfo.enabled=on;
      const line=$('#proxy-status',shadow);if(line)line.textContent=on?'正在重启…':'正在重启…';
      toast(on?'正在重启…':'正在重启…');
      native('proxy',{action:on?'enable':'disable',url:location.href});return;
    }
    if(el.id==='proxy-node'){
      if(el.value){proxyInfo.node=el.value;native('proxy',{action:'select',node:el.value});toast('已切换到 '+el.value);}return;
    }
    if(el.dataset.category!==undefined){const selected=new Set(PREFS.categorySelection);if(el.checked)selected.add(Number(el.dataset.category));else selected.delete(Number(el.dataset.category));update({categorySelection:[...selected].sort((a,b)=>a-b),categoryPreset:1});return;}
    const key=el.dataset.pref;if(!key)return;
    // The settings window scales with this slider, so it follows on release; while dragging only the number moves.
    if(key==='settingsZoom'){const out=el.parentElement?.querySelector('output');if(out)out.textContent=el.value+'%';return;}
    // The experimental fullscreen motion asks first; the switch stays off unless the warning is accepted.
    if(key==='experimentalFullscreenMotion'&&el.checked&&!PREFS.experimentalFullscreenMotion){el.checked=false;confirmFullscreenMotion(el);return;}
    if(key==='taskGroup'&&el.checked&&!PREFS.taskGroup){tryTaskGroup(el);return;}
    let v=el.type==='checkbox'?el.checked:['range','number'].includes(el.type)||['srScale','srFps','fiFps','fiFlowScale','autoZoomTarget','downloadConnections','feedColumns','feedFixedColumns','wallpaperDim','feedMinPlay','feedMinDuration','feedMinFans','settingsZoom','holdSpeed','commentTreeDepth'].includes(key)?Number(el.value):el.value;
    update({[key]:v});
    if(key==='btr')toast('刷新页面后生效');
    if(key==='proxyAll')toast('重启后生效');
  });
  accountsController=window.installBiliAccounts?.({shadow,native,refreshAccount,hideAccountCard,toast,isCaptchaVisible:foreignCaptchaVisible});
  if(CHROME_VIEW&&!/jsdom/i.test(navigator.userAgent))setTimeout(()=>maybeAskUpdateChannel(),4000);
  installSearchPanel();favoritesController=window.installBiliFavorites?.({shadow,native,closeSearch:closeSearchPanel});installMessagesMenu();installSearchQuips();installSearchGrip();installWatchlaterSpin();installAvatarSpin();installFeedRoll();installFeedFilter();installRouteRefresh();installVideoLinkDrag();installChromeView();
  $('.search',shadow).addEventListener('submit',e=>{e.preventDefault();submitSearch();});
  $('#chrome',shadow).addEventListener('mousedown',e=>{if(e.button===0&&!e.target.closest('button,a,input,form'))native('window',{action:'drag',screenX:e.screenX,screenY:e.screenY});});
  // 窗口大小一变（最大化、还原、拖边框）、切回窗口或标签页，都重新问一次窗口状态
  syncWindowState();addEventListener('resize',()=>syncWindowState(120));addEventListener('focus',()=>syncWindowState());document.addEventListener('visibilitychange',()=>{if(!document.hidden)syncWindowState();});
  $('#chrome',shadow).addEventListener('dblclick',e=>{if(!e.target.closest('button,a,input'))native('window',{action:'maximize'});});
  shadow.addEventListener('compositionend',e=>{if(e.target.id==='settings-query')renderSettingsSearch();});
  shadow.addEventListener('keydown',e=>{
    if(e.target.id==='settings-query'&&!e.isComposing&&e.keyCode!==229){
      if(e.key==='Escape'){e.preventDefault();e.stopPropagation();if(e.target.value)clearSettingsSearch();else closeSettings();return;}
      if(['Enter','ArrowDown'].includes(e.key)){const first=$('.settings-match',shadow);if(first){e.preventDefault();if(e.key==='Enter')first.click();else first.focus();}return;}
    }
    if(e.target.matches('[role=tab]')&&['ArrowUp','ArrowDown'].includes(e.key)){
      e.preventDefault();let keys=Object.keys(tabs),n=keys.indexOf(currentTab);currentTab=keys[(n+(e.key==='ArrowDown'?1:keys.length-1))%keys.length];renderSettings();$(`[data-tab="${currentTab}"]`,shadow).focus();
    }
    if(e.key==='Tab'&&!$('#settings',shadow).hidden){
      const items=$$('button,input,select,a[href]',$('.dialog',shadow)).filter(el=>el.tabIndex>=0&&!el.disabled&&el.getClientRects().length);
      if(!items.length)return;
      if(e.shiftKey&&shadow.activeElement===items[0]){e.preventDefault();items.at(-1).focus();}
      if(!e.shiftKey&&shadow.activeElement===items.at(-1)){e.preventDefault();items[0].focus();}
    }
  });
  const accountWrap=$('.account-wrap',shadow);accountWrap.addEventListener('pointerenter',e=>{if(e.pointerType&&e.pointerType!=='mouse')return;clearTimeout(accountHideTimer);if(accountProfile)accountShowTimer=setTimeout(showAccountCard,150);});accountWrap.addEventListener('pointerleave',()=>{clearTimeout(accountShowTimer);accountHideTimer=setTimeout(hideAccountCard,160);});accountWrap.addEventListener('focusin',()=>{clearTimeout(accountHideTimer);const card=$('#account-card',shadow);if(accountProfile&&(card.hidden||card.dataset.open!=='true'))showAccountCard(false);});accountWrap.addEventListener('focusout',e=>{if(!accountWrap.contains(e.relatedTarget))hideAccountCard();});
  const trigger=$('.back',shadow),left=$('.header-left',shadow),lane=$('.nav-lane',shadow);
  // Mouse wheel notches glide the channel strip toward an accumulated target each frame; touchpads already scroll smoothly and pass straight through.
  // Chromium never routes a real pointerleave through ancestors, so the root watches the bubbling pointerout and
  // treats it as a leave once the pointer is outside the whole button; this survives the caption buttons being rebuilt.
  // Only a deliberate hover (at least 150ms) earns the flourish; sweeping past the buttons stays quiet.
  const captionEntered=new WeakMap(),captionButton=e=>e.target.closest?.('.window-actions [data-window]');
  shadow.addEventListener('pointerover',e=>{const button=captionButton(e);if(button&&!button.contains(e.relatedTarget))captionEntered.set(button,performance.now());});
  shadow.addEventListener('pointerout',e=>{const button=captionButton(e);if(!button||button.contains(e.relatedTarget))return;const since=captionEntered.get(button);captionEntered.delete(button);if(since!==undefined&&performance.now()-since>=150)windowLeaveMotion(e,button);});
  {let target=null,frame=0;const links=$('#header-categories',shadow);
   const glide=()=>{const left=links.scrollLeft,step=(target-left)*.2;if(Math.abs(target-left)<.5){links.scrollLeft=target;target=null;frame=0;return;}links.scrollLeft=left+step;frame=requestAnimationFrame(glide);};
   links.addEventListener('wheel',e=>{if(innerWidth<=1050||links.scrollWidth<=links.clientWidth||e.ctrlKey)return;e.preventDefault();const delta=(e.deltaY||e.deltaX)*(e.deltaMode===1?40:1),max=links.scrollWidth-links.clientWidth;
     if(e.deltaMode===0&&Math.abs(delta)<40&&!frame){links.scrollLeft+=delta;return;}
     target=Math.max(0,Math.min(max,(target??links.scrollLeft)+delta*1.2));if(!frame)frame=requestAnimationFrame(glide);},{passive:false});}
  left.addEventListener('focusout',()=>setTimeout(()=>{if(!left.contains(shadow.activeElement))setCategories(false);},0));
  left.addEventListener('keydown',e=>{if(e.key==='Escape'){setCategories(false,true);trigger.focus();e.stopPropagation();}if(e.target===trigger&&e.key==='ArrowDown'){e.preventDefault();setCategories(true,true);$('#header-categories a:not([hidden])',shadow)?.focus();}});
  document.addEventListener('pointerdown',e=>{if(!e.composedPath().includes(left))setCategories(false);},{passive:true});
  // Re-marking the feed cards and waking the page's own scroll handlers does not depend on the window size, and doing it
  // on every step of a window drag made dragging stutter; it runs once the size has stopped changing.
  let feedResize;window.addEventListener('resize',()=>{setCategories(trigger.getAttribute('aria-expanded')==='true');clearTimeout(feedResize);feedResize=setTimeout(()=>{compactHomeFeed();window.dispatchEvent(new Event('scroll'));alignVideoToolbar();},180);});
  setCategories(false);
  renderSettings();
}

// macOS has no shrunken always-on-top client window: there the system's own picture in picture floats the video instead.
function systemPip(video){
  try{if(document.pictureInPictureElement===video){document.exitPictureInPicture();return true;}
    if(typeof video.webkitSetPresentationMode==='function'){video.webkitSetPresentationMode(video.webkitPresentationMode==='picture-in-picture'?'inline':'picture-in-picture');return true;}
    if(video.requestPictureInPicture){video.requestPictureInPicture().catch(()=>toast('画中画暂时打不开'));return true;}}catch{}
  return false;}
const postNativePip=(()=>{
  try{const view=window.chrome.webview;return view.postMessage.bind(view);}catch{return null;}
})();
let nativePipVideo=null,nativePipPending=false;
function reportNativePip(on){
  if(typeof PLUGIN_TOKEN==='string')postNativePip?.({type:'native-pip',token:PLUGIN_TOKEN,on});
}
async function toggleWindowsPip(video){
  if(nativePipPending)return;
  nativePipPending=true;
  const unavailable=reason=>{diagnostic('System PiP unavailable: '+reason);toast('系统画中画暂不可用');};
  try{
    if(document.pictureInPictureElement===video){await document.exitPictureInPicture();return;}
    if(!document.pictureInPictureEnabled||typeof video.requestPictureInPicture!=='function'){unavailable('video PiP API disabled or missing');return;}
    // Request in the player's click stack so WebView2 can consume its transient user activation.
    await video.requestPictureInPicture();
    if(document.pictureInPictureElement!==video)return;
    nativePipVideo=video;
    video.addEventListener('leavepictureinpicture',function leave(){
      if(document.pictureInPictureElement===video)return;
      video.removeEventListener('leavepictureinpicture',leave);
      if(nativePipVideo!==video)return;
      nativePipVideo=null;
      reportNativePip(false);
    });
    reportNativePip(true);
  }catch(error){unavailable(error?.name||'request failed');}
  finally{nativePipPending=false;}
}
function requestPip(){
  const video=playbackVideo();if(!video){toast('先打开一个视频，再进入画中画');return;}
  if(NATIVE_PLATFORM==='macos'||NATIVE_PLATFORM==='ios'){if(!systemPip(video))toast('这台设备不支持画中画');return;}
  if(WINDOWS_NATIVE_PIP&&!pipActive&&(PREFS.nativePip===true||document.pictureInPictureElement===video))return toggleWindowsPip(video);
  const enter=()=>native('window',{action:'pip'});if(document.fullscreenElement)document.exitFullscreen().then(enter).catch(()=>toast('请先退出全屏后进入画中画'));else enter();
}
// Presentation-only controls. Leave Bilibili in charge of the selected stream and the player layout.
let originalView=null,originalPending=false,playbackInfo=null;
// 超分「左右对比」：左边是原视频，右边是超分后的画面，中间的线可以拖。超分画面本来就是盖在视频上的画布，
// 对比时把画布左边那一截裁掉、让底下的原视频露出来，不多算一张图
let srCompare=null;
// NVIDIA 超分由显卡驱动在显示视频时做，客户端拿不到放大后的画面，但可以反过来：把视频原样画到一张画布上（不经过驱动），
// 盖住左半边当「原画」，右半边就是驱动放大后的视频
function plainCopy(video){
  const canvas=document.createElement('canvas'),parent=video.parentElement,ctx=canvas.getContext('2d',{alpha:false});if(!ctx||!parent)return null;
  canvas.className='bs-compare-canvas';canvas.style.cssText='position:absolute;inset:0;width:100%;height:100%;object-fit:contain;pointer-events:none;z-index:2;background:#000';
  const g={native:true,video,parent,canvas,shown:true,stopped:false},draw=()=>{if(g.stopped)return;
    if(!video.isConnected||video.parentElement!==parent){endSrCompare();return;}
    if(video.videoWidth){if(canvas.width!==video.videoWidth||canvas.height!==video.videoHeight){canvas.width=video.videoWidth;canvas.height=video.videoHeight;}ctx.drawImage(video,0,0);}
    video.requestVideoFrameCallback(draw);};
  if(getComputedStyle(parent).position==='static')parent.style.position='relative';parent.append(canvas);draw();return g;}
function applySrCompare(){const c=srCompare;if(!c)return;const g=c.gpu;
  if(g.native)g.canvas.style.clipPath=`inset(0 ${100-c.pct}% 0 0)`;
  else{g.canvas.style.clipPath=`inset(0 0 0 ${c.pct}%)`;g.video.style.opacity=originalVideoOpacity.get(g.video)||'';}
  if(!c.bar.isConnected)g.parent.append(c.bar);c.bar.style.left=c.pct+'%';}
function endSrCompare(){const c=srCompare;if(!c)return;srCompare=null;c.bar.remove();const g=c.gpu;if(g.native){g.stopped=true;g.canvas.remove();syncViewActions();return;}g.canvas.style.clipPath='';if(g.shown&&!g.stopped)g.video.style.opacity='0';syncViewActions();}
function toggleSrCompare(){
  if(srCompare){endSrCompare();return;}
  let g=gpu;
  if(!g||g.stopped||!g.sr||!g.shown||!g.plan_?.upscale){
    // 客户端没有接管画面时（没开补帧和自己的超分），视频由浏览器直接交给显卡：可以对比驱动的超分
    const video=enhanceTarget(),dpr=devicePixelRatio||1;
    if(hasNvidiaRtx()&&(!g||g.stopped)&&!ownSr()&&PREFS.fiMode==='off'&&video?.videoWidth&&typeof video.requestVideoFrameCallback==='function'){
      if(video.getBoundingClientRect().width*dpr<video.videoWidth*1.05){toast('画面没有比片源大，显卡不会放大，没有东西可对比。换低一点的清晰度，或者放大窗口');return;}
      g=plainCopy(video);}
    else g=null;
    if(!g){toast(PREFS.fiMode!=='off'&&srActual()==='nvidia'?'补帧开着时 NVIDIA 超分不生效，先关掉补帧再对比':'超分正在工作时才能对比（画面比片源大时才会放大）');return;}}
  const bar=document.createElement('div');bar.className='bs-sr-compare';bar.innerHTML='<span>原画</span><i></i><span>超分</span>';
  srCompare={gpu:g,pct:50,bar};
  // B 站在外层的捕获阶段就处理点击（暂停、双击全屏），所以在窗口最外层先拦下分割线上的鼠标事件；拖动时跟着整个窗口的鼠标走
  const move=e=>{if(!srCompare)return;const r=g.parent.getBoundingClientRect();srCompare.pct=Math.max(2,Math.min(98,(e.clientX-r.left)/r.width*100));applySrCompare();};
  let dragging=false;const up=()=>{dragging=false;removeEventListener('pointermove',move,true);removeEventListener('pointerup',up,true);};
  const guard=e=>{if(!srCompare||srCompare.bar!==bar){for(const t of GUARD)removeEventListener(t,guard,true);return;}
    if(!dragging&&!e.composedPath().includes(bar))return;e.stopImmediatePropagation();if(e.cancelable)e.preventDefault();
    if(e.type==='pointerdown'&&e.button===0){dragging=true;addEventListener('pointermove',move,true);addEventListener('pointerup',up,true);move(e);}};
  const GUARD=['pointerdown','mousedown','mouseup','click','dblclick'];for(const t of GUARD)addEventListener(t,guard,true);
  if(!document.getElementById('bs-sr-compare-style')){const st=document.createElement('style');st.id='bs-sr-compare-style';
    st.textContent='.bs-sr-compare{position:absolute;top:0;bottom:0;z-index:3;width:24px;margin-left:-12px;cursor:ew-resize;touch-action:none;display:flex;align-items:center;justify-content:center}.bs-sr-compare>i{position:absolute;top:0;bottom:0;left:11px;width:2px;background:#fff;box-shadow:0 0 6px rgba(0,0,0,.6)}.bs-sr-compare>span{position:absolute;top:12px;padding:2px 8px;border-radius:4px;background:rgba(0,0,0,.55);color:#fff;font-size:12px;line-height:18px;white-space:nowrap;pointer-events:none}.bs-sr-compare>span:first-child{right:20px}.bs-sr-compare>span:last-child{left:20px}';
    document.head.append(st);}
  applySrCompare();syncViewActions();
  toast(g.native?'左右对比：左边原画、右边 NVIDIA 超分。两边一样的话，去 NVIDIA App 打开「RTX 视频增强 → 超级分辨率」':g.aiActive?'左右对比：拖中间的线。补帧开着，右边比左边晚 0.35 秒':'左右对比：拖中间的线，左边原画、右边超分');}
function syncViewActions(){
  for(const button of $$('.bs-sr-ctrl [data-bs-view]')){
    const on=button.dataset.bsView==='original'?!!originalView:button.dataset.bsView==='compare'?!!srCompare:!!playbackInfo;
    setData(button,'on',String(on));button.setAttribute('aria-pressed',String(on));
  }
}
// 原尺寸观影：解码画面按物理像素居中，较大的源等比缩小。左右留白写在自己的 <style> 里，B 站重置 <video> 的内联样式也不会丢。
function fitOriginal(){
  const view=originalView;if(!view)return;
  const v=view.video;
  if(!v.isConnected){endOriginal();return;}
  // A new source (same element after emptied) has no size until its metadata arrives; keep the last fit until then.
  if(!v.videoWidth)return;
  const dpr=devicePixelRatio||1,pad=Math.max(0,(Math.round(v.getBoundingClientRect().width*dpr)-v.videoWidth)/2);
  const css='video[data-bs-original=true]{padding:0 '+Math.ceil(pad)/dpr+'px 0 '+Math.floor(pad)/dpr+'px!important}';
  if(view.style.textContent!==css)view.style.textContent=css;
}
// Ends the view. The enhancer then starts again exactly as the settings say (resume=false: the caller restarts it).
function endOriginal(resume=true){
  const view=originalView;if(!view)return null;
  originalView=null;
  const v=view.video;
  v.removeEventListener('resize',fitOriginal);v.removeEventListener('loadedmetadata',fitOriginal);
  window.removeEventListener('resize',fitOriginal);document.removeEventListener('fullscreenchange',view.onFullscreen);
  view.style.remove();delete v.dataset.bsOriginal;
  syncViewActions();
  if(resume)startEnhancer();
  return view;
}
// Leaving by the menu or because the window left fullscreen: fullscreen this view entered itself is left too.
function leaveOriginal(){
  const view=endOriginal();
  if(view?.entered&&document.fullscreenElement)document.exitFullscreen?.()?.catch?.(()=>{});
}
async function toggleOriginal(){
  if(originalView){leaveOriginal();return;}
  if(originalPending)return;
  const v=playbackVideo(),box=v?.closest('.bpx-player-container,#bilibili-player');
  if(!box)return;
  const refuse=()=>toast('无法进入全屏，请在播放器全屏后重试');
  const entered=!document.fullscreenElement;
  if(entered){
    // 网页全屏只是把播放器铺满窗口，没有屏幕的物理像素可对齐；让用户先切到播放器全屏
    if(v.closest('.bpx-player-container:is([data-screen=web],[data-screen=webscreen]),.mode-webscreen')){refuse();return;}
    originalPending=true;
    try{await box.requestFullscreen();}catch{refuse();return;}finally{originalPending=false;}
  }
  if(!v.isConnected||!document.fullscreenElement?.contains(v)){
    if(entered&&document.fullscreenElement)document.exitFullscreen?.()?.catch?.(()=>{});
    refuse();return;
  }
  const view=originalView={video:v,entered,style:document.createElement('style'),
    onFullscreen:()=>{if(originalView===view&&!document.fullscreenElement?.contains(v))endOriginal();}};
  view.style.id='bs-original-view';
  gpu?.stop();gpu=interpolator=null;
  v.dataset.bsOriginal='true';(document.head||document.documentElement).append(view.style);
  // Quality switches and new sources in the same element keep the view; their new size is fitted when it arrives.
  v.addEventListener('resize',fitOriginal);v.addEventListener('loadedmetadata',fitOriginal);
  window.addEventListener('resize',fitOriginal);document.addEventListener('fullscreenchange',view.onFullscreen);
  fitOriginal();syncViewActions();
}
// 播放信息：只在面板打开、标签页可见时每秒采样一次。速率按媒体时间算，暂停和拖动时不计；
// 切清晰度、拖动、换片源、暂停后继续、换了 <video> 之后都重新取基线。
const PLAYBACK_INFO_EVENTS=['seeking','emptied','pause','play','ratechange'];
function streamUrls(stream){
  return [stream?.baseUrl,stream?.base_url].concat(stream?.backupUrl||[],stream?.backup_url||[]).filter(u=>typeof u==='string'&&u).map(u=>u.split('?')[0]);
}
function streamFile(url){return url.slice(url.lastIndexOf('/')+1);}
function streamCodec(stream){
  const codecs=String(stream?.codecs||'').toLowerCase(),id=Number(stream?.codecid);
  if(codecs.startsWith('av01')||id===13)return 'AV1';
  if(/^(hev1|hvc1|dvh1|dvhe)/.test(codecs)||id===12)return 'HEVC';
  if(/^avc[13]/.test(codecs)||id===7)return 'AVC';
  return '';
}
function streamFrameRate(stream){
  const raw=String(stream?.frameRate||stream?.frame_rate||''),[top,bottom]=raw.split('/').map(Number);
  const rate=raw.includes('/')?top/bottom:Number(raw);
  return rate>0&&rate<1000?rate:0;
}
// The manifest embedded in the page describes the video the page was served with. After switching videos in place it
// belongs to another cid and is ignored.
function playbackManifest(){
  try{
    const raw=window.__playinfo__,body=raw?.data||raw?.result,data=body?.video_info||body;
    if(!Array.isArray(data?.dash?.video)||!data.dash.video.length)return null;
    const cid=String(window.player?.getManifest?.()?.cid||window.__INITIAL_STATE__?.cid||'');
    return !cid||data.dash.video.some(s=>streamUrls(s).some(u=>u.includes(cid)))?data:null;
  }catch{return null;}
}
function playerQuality(){
  try{
    const q=window.player?.getQuality?.(),now=Number(q?.nowQ)||0,next=Number(q?.newQ)||0;
    return {qn:Number(q?.realQ)||now,pending:now>0&&next>0&&next!==now};
  }catch{return {qn:0,pending:false};}
}
function qualityLabel(data,qn){
  if(!qn)return '';
  const format=Array.isArray(data?.support_formats)?data.support_formats.find(f=>Number(f?.quality)===qn):null;
  if(format?.new_description||format?.display_desc)return String(format.new_description||format.display_desc);
  const index=Array.isArray(data?.accept_quality)?data.accept_quality.map(Number).indexOf(qn):-1;
  if(index>=0&&data.accept_description?.[index])return String(data.accept_description[index]);
  const item=document.querySelector('.bpx-player-ctrl-quality-menu-item[data-value="'+qn+'"]');
  return String((item?.querySelector('.bpx-player-ctrl-quality-text')||item)?.textContent||'').trim();
}
// The playing representation: the player's quality id and the decoded size; between codecs of one quality, the one whose
// segments the player requested last. Whatever stays ambiguous is left out rather than guessed.
function playingStream(v,info){
  const data=playbackManifest(),{qn,pending}=playerQuality(),w=v.videoWidth,h=v.videoHeight;
  let found=data&&w&&h?data.dash.video.filter(s=>Number(s?.width)===w&&Number(s?.height)===h&&(!qn||Number(s?.id)===qn)):[];
  if(found.length>1){
    let latest=-1,pick=null;
    for(const s of found)for(const url of streamUrls(s)){const at=info.fetched.get(streamFile(url));if(at>latest){latest=at;pick=s;}}
    if(pick)found=[pick];
  }
  const one=found.length===1?found[0]:null,codecs=new Set(found.map(streamCodec)),rates=new Set(found.map(streamFrameRate));
  return {pending,stream:one,videos:data?.dash.video||[],codec:codecs.size===1?[...codecs][0]:'',frameRate:rates.size===1?[...rates][0]:0,
    label:qualityLabel(data,qn||Number(one?.id)||0)};
}
// The CDN host of the latest video segment, and the transfer speed of the last ten seconds of segments. Sizes are only
// exposed when the CDN allows timing; without them the host is shown alone.
function segmentSource(info,stream){
  const own=stream.stream?[stream.stream]:stream.videos;
  const files=own.length?new Set(own.flatMap(s=>streamUrls(s).map(streamFile))):null;
  const recent=info.segments.filter(segment=>!files||files.has(segment.file)),latest=recent[recent.length-1];
  if(!latest)return '—';
  const now=performance.now();let bytes=0,time=0;
  for(const segment of recent)if(now-segment.end<10000&&segment.bytes>0&&segment.time>0){bytes+=segment.bytes;time+=segment.time;}
  return latest.host+(time>0?' · '+formatMbps(bytes*8000/time)+' Mb/s':'');
}
// Segment requests show which representation the player downloads. Observed only while the panel is open.
function watchSegments(info){
  if(typeof PerformanceObserver!=='function'||!PerformanceObserver.supportedEntryTypes?.includes('resource'))return;
  try{
    info.observer=new PerformanceObserver(list=>{
      for(const entry of list.getEntries()){
        const url=String(entry.name).split('?')[0];if(!url.endsWith('.m4s'))continue;
        const file=streamFile(url);info.fetched.delete(file);info.fetched.set(file,entry.startTime);
        if(info.fetched.size>24)info.fetched.delete(info.fetched.keys().next().value);
        let host='';try{host=new URL(entry.name).host;}catch{}
        info.segments.push({file,host,end:entry.responseEnd,bytes:entry.encodedBodySize||0,time:entry.duration});
        if(info.segments.length>48)info.segments.shift();
      }
    });
    info.observer.observe({type:'resource',buffered:true});
  }catch{info.observer=null;}
}
function playbackInfoArea(video){return video?.closest('.bpx-player-video-area,.bpx-player-container,#bilibili-player')||null;}
function presentingEnhancer(v){return gpu&&!gpu.stopped&&gpu.shown&&gpu.video===v&&gpu.canvas.isConnected?gpu:null;}
function formatFps(rate){return (Math.abs(rate-Math.round(rate))<.01?String(Math.round(rate)):rate.toFixed(2).replace(/0$/,''))+' fps';}
function formatMbps(bits){return (bits/1e6).toFixed(2);}
function bindPlaybackInfo(info,video){
  for(const type of PLAYBACK_INFO_EVENTS)info.video?.removeEventListener(type,info.onMedia);
  info.video=video;info.samples.length=0;info.size='';info.pendingSince=0;info.fetched.clear();info.segments.length=0;
  for(const type of PLAYBACK_INFO_EVENTS)video.addEventListener(type,info.onMedia);
}
function closePlaybackInfo(){
  const info=playbackInfo;if(!info)return;
  playbackInfo=null;clearInterval(info.timer);info.timer=0;info.observer?.disconnect();
  document.removeEventListener('visibilitychange',info.onVisibility);
  for(const type of PLAYBACK_INFO_EVENTS)info.video?.removeEventListener(type,info.onMedia);
  info.panel.remove();syncViewActions();
}
// A hidden tab does not sample; coming back starts from a fresh baseline.
function schedulePlaybackInfo(info){
  clearInterval(info.timer);info.timer=0;
  if(playbackInfo!==info||document.hidden)return;
  info.samples.length=0;refreshPlaybackInfo(info);
  if(playbackInfo===info)info.timer=setInterval(()=>refreshPlaybackInfo(info),1000);
}
function showInfo(info,i,text){if(info.texts[i]!==text){info.texts[i]=text;info.values[i].textContent=text;}}
function refreshPlaybackInfo(info){
  if(playbackInfo!==info)return;
  // Follow the player when Bilibili replaces the <video> or rebuilds the player around it.
  const current=playbackVideo();
  if(current!==info.video||!info.panel.isConnected){
    const area=playbackInfoArea(current);
    if(!area){closePlaybackInfo();return;}
    if(info.panel.parentElement!==area)area.append(info.panel);
    if(current!==info.video)bindPlaybackInfo(info,current);
  }
  const v=info.video,w=v.videoWidth,h=v.videoHeight,box=v.getBoundingClientRect(),dpr=devicePixelRatio||1,now=performance.now();
  const quality=v.getVideoPlaybackQuality?.(),stream=playingStream(v,info),enhancer=presentingEnhancer(v);
  // 切换中: a quality request still in flight (a request that never settles stops counting after 12 s), or a new decoded size.
  if(!stream.pending)info.pendingSince=0;else if(!info.pendingSince)info.pendingSince=now;
  const size=w&&h?w+'x'+h:'',switching=(stream.pending&&now-info.pendingSince<12000)||(!!info.size&&!!size&&size!==info.size);
  if(size)info.size=size;
  const paused=v.paused||v.ended,last=info.samples[info.samples.length-1];
  const sample={media:v.currentTime,frames:quality?.totalVideoFrames,bytes:v.webkitVideoDecodedByteCount,wall:now,enhancer,presented:enhancer?.frames};
  // Counters that went backwards belong to another source; start again from this sample.
  const backwards=!!last&&(sample.media<last.media||sample.frames<last.frames||sample.bytes<last.bytes);
  if(switching||paused||v.seeking||backwards)info.samples.length=0;
  if(!switching&&!paused&&!v.seeking){info.samples.push(sample);if(info.samples.length>6)info.samples.shift();}
  // Rates over up to five seconds of media time: frames and compressed bytes per second of the stream itself.
  const first=info.samples[0],newest=info.samples[info.samples.length-1],span=first&&newest!==first?newest.media-first.media:0;
  const delta=key=>span>.2&&span<30&&Number.isFinite(first[key])&&Number.isFinite(newest[key])?(newest[key]-first[key])/span:0;
  const fps=delta('frames'),bits=delta('bytes')*8;
  const own=info.samples.filter(s=>s.enhancer&&s.enhancer===enhancer),from=own[0],to=own[own.length-1];
  const output=from&&to&&to.wall-from.wall>100?(to.presented-from.presented)*1000/(to.wall-from.wall):0;
  const scale=w&&h?Math.min(box.width/w,box.height/h)*dpr:0,factor=originalView?.video===v?Math.min(1,scale):scale;
  const nominal=Number(stream.stream?.bandwidth)||0,declared=stream.frameRate;
  const rate=text=>switching?'切换中':paused?'已暂停':text;
  showInfo(info,0,switching?'切换中':[stream.label,stream.codec].filter(Boolean).join(' · ')||'—');
  showInfo(info,1,size?w+' × '+h:'—');
  showInfo(info,2,factor?Math.round(w*factor)+' × '+Math.round(h*factor):'—');
  // The manifest frame rate is the stream's own; a measurement more than 10 % away from it is shown instead.
  showInfo(info,3,rate(fps>0&&fps<1000?(declared&&Math.abs(fps-declared)<=declared*.1?formatFps(declared):Math.round(fps)+' fps'):declared?formatFps(declared):'—'));
  showInfo(info,4,enhancer?rate(output>0?Math.round(output)+' fps':'—'):'原生画面');
  showInfo(info,5,rate(bits>0?formatMbps(bits)+' Mb/s'+(nominal?'（标称 '+formatMbps(nominal)+'）':''):nominal?'≈ '+formatMbps(nominal)+' Mb/s':'—'));
  showInfo(info,6,segmentSource(info,stream));
  let ahead=0;
  for(let i=0;i<v.buffered.length;i++)if(v.buffered.start(i)<=v.currentTime&&v.buffered.end(i)>=v.currentTime){ahead=v.buffered.end(i)-v.currentTime;break;}
  showInfo(info,7,ahead.toFixed(1)+' s');
  showInfo(info,8,Number.isFinite(quality?.droppedVideoFrames)?String(quality.droppedVideoFrames):'—');
}
function togglePlaybackInfo(){
  if(playbackInfo){closePlaybackInfo();return;}
  const video=playbackVideo(),area=playbackInfoArea(video);
  if(!area)return;
  const panel=document.createElement('section');panel.className='bs-video-info';
  panel.setAttribute('aria-label','播放信息');
  panel.innerHTML='<header><strong>播放信息</strong><button type="button" aria-label="关闭">×</button></header>';
  const values=['片源','解码尺寸','显示区域','源帧率','增强输出','视频码率','CDN 节点','缓冲时长','累计丢帧'].map(text=>{
    const row=document.createElement('div'),key=document.createElement('span'),value=document.createElement('span');
    key.textContent=text;row.append(key,value);panel.append(row);return value;
  });
  const info=playbackInfo={panel,values,texts:[],video:null,samples:[],size:'',pendingSince:0,fetched:new Map(),segments:[],timer:0,observer:null};
  info.onMedia=e=>{info.samples.length=0;if(e.type==='emptied'){info.size='';info.fetched.clear();info.segments.length=0;}};
  info.onVisibility=()=>schedulePlaybackInfo(info);
  $('button',panel).onclick=closePlaybackInfo;
  panel.addEventListener('click',e=>e.stopPropagation());
  panel.addEventListener('dblclick',e=>e.stopPropagation());
  area.append(panel);bindPlaybackInfo(info,video);watchSegments(info);
  document.addEventListener('visibilitychange',info.onVisibility);
  schedulePlaybackInfo(info);syncViewActions();
}
// 倍速菜单：B 站只给到 2 倍。最上面加一条竖着的自定义滑条（0.25–4 倍，可以滚轮微调）和 3.0x。
// 菜单加宽到 100 像素放一条横的滑条；竖的会让菜单比普通大小的播放器还高，被裁掉。优先用播放器自己的 setPlaybackRate，它不认的速度再直接改 video。
const RATE_MIN=.25,RATE_MAX=4,RATE_STEP=.05;
const rateText=r=>(Math.round(r*100)/100).toFixed(r*10%1?2:1).replace(/(\.\d)0$/,'$1')+'x';
function setPlayerRate(rate){
  const v=playbackVideo();rate=Math.round(Math.min(RATE_MAX,Math.max(RATE_MIN,Number(rate)||1))/RATE_STEP)*RATE_STEP;rate=Math.round(rate*100)/100;
  try{window.player?.setPlaybackRate?.(rate);}catch{}
  if(v&&Math.abs(v.playbackRate-rate)>.001)v.playbackRate=rate;
  syncRateMenu();
}
function syncRateMenu(){
  const box=$('.bpx-player-ctrl-playbackrate');if(!box||!box.querySelector('.bs-rate-custom'))return;
  const v=playbackVideo(),rate=v?Math.round(v.playbackRate*100)/100:1,range=$('.bs-rate-range',box);
  if(range&&range!==document.activeElement)range.value=String(rate);
  const label=$('.bs-rate-value',box);if(label)label.textContent=rateText(rate);
  const listed=[...box.querySelectorAll('.bpx-player-ctrl-playbackrate-menu-item[data-value]')];
  const known=listed.some(li=>Math.abs(Number(li.dataset.value)-rate)<.001);
  $('.bs-rate-three',box)?.classList.toggle('bpx-state-active',Math.abs(rate-3)<.001);
  if(!known){for(const li of listed)li.classList.remove('bpx-state-active');const result=$('.bpx-player-ctrl-playbackrate-result',box);if(result)result.textContent=rateText(rate);}
}
function mountRateMenu(){
  const menu=$('.bpx-player-ctrl-playbackrate-menu');if(!menu||menu.querySelector('.bs-rate-custom'))return;
  if(!$('#bs-rate-style')){const st=document.createElement('style');st.id='bs-rate-style';st.textContent='.bpx-player-ctrl-playbackrate-menu:has(.bs-rate-custom){width:100px!important;margin-left:-15px}.bpx-player-ctrl-playbackrate-menu .bs-rate-custom{display:grid;justify-items:center;gap:2px;height:auto!important;padding:8px 10px 6px!important;cursor:default}.bs-rate-custom .bs-rate-value{font-size:13px;line-height:16px;color:#fff;font-variant-numeric:tabular-nums}.bs-rate-custom .bs-rate-range{width:80px;height:16px;margin:0;accent-color:var(--bs-accent,#00aeec);cursor:pointer}';document.head.append(st);}
  const custom=document.createElement('li');custom.className='bpx-player-ctrl-playbackrate-menu-item bs-rate-custom';custom.title='拖动或滚轮调倍速';
  custom.innerHTML=`<span class="bs-rate-value">1.0x</span><input class="bs-rate-range" type="range" min="${RATE_MIN}" max="${RATE_MAX}" step="${RATE_STEP}" value="1" aria-label="自定义倍速">`;
  const three=document.createElement('li');three.className='bpx-player-ctrl-playbackrate-menu-item bs-rate-three';three.textContent='3.0x';
  menu.prepend(custom,three);
  // 不让 B 站的菜单把我们的点击当成它自己的选项
  for(const el of [custom,three])for(const t of ['click','mousedown','pointerdown'])el.addEventListener(t,e=>e.stopPropagation());
  three.addEventListener('click',()=>setPlayerRate(3));
  const range=$('.bs-rate-range',custom);
  range.addEventListener('input',()=>setPlayerRate(range.value));
  custom.addEventListener('wheel',e=>{e.preventDefault();e.stopPropagation();setPlayerRate((playbackVideo()?.playbackRate||1)+(e.deltaY<0?RATE_STEP:-RATE_STEP));},{passive:false});
  if(!window.__bsRateWatch){window.__bsRateWatch=true;document.addEventListener('ratechange',e=>{if(e.target instanceof HTMLVideoElement)syncRateMenu();},true);}
  syncRateMenu();
}

// ---- 弹幕列表：播放器下方弹幕开关左边一个列表按钮，看这个视频的全部弹幕，可以点赞、复制、举报，点一条跳到那一秒 ----
// 弹幕按 6 分钟一段从 seg.so 读（和画中画弹幕同一个接口）；弹幕 id 有 19 位，超过 JS 数字的精度，只用接口里的字符串 id。
// 点赞和举报走 B 站网页版自己用的接口，用登录 Cookie 里的 bili_jct 作 csrf。
const DM_REPORT_REASONS=[[1,'违法违禁'],[2,'色情低俗'],[3,'赌博诈骗'],[4,'人身攻击'],[5,'侵犯隐私'],[6,'垃圾广告'],[7,'引战'],[8,'剧透'],[9,'恶意刷屏'],[10,'视频无关'],[12,'青少年不良信息'],[11,'其他']];
const DM_LIST_ICON='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="M9 6.5h11M9 12h11M9 17.5h11"/><circle cx="4.5" cy="6.5" r="1.1" fill="currentColor" stroke="none"/><circle cx="4.5" cy="12" r="1.1" fill="currentColor" stroke="none"/><circle cx="4.5" cy="17.5" r="1.1" fill="currentColor" stroke="none"/></svg>';
const DM_ICONS={like:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" aria-hidden="true"><path d="M7.5 10.5v9h-3v-9ZM7.5 10.5l3.6-6.3a1.6 1.6 0 0 1 3 .9l-.6 3.9h4.7a2 2 0 0 1 2 2.4l-1.3 6.2a2 2 0 0 1-2 1.4H7.5"/></svg>',copy:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" aria-hidden="true"><rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5V6a1.5 1.5 0 0 0-1.5-1.5H6A1.5 1.5 0 0 0 4.5 6v8A1.5 1.5 0 0 0 6 15.5h2.5"/></svg>',report:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5.5 20.5v-16M5.5 4.5h11l-2 4 2 4h-11"/></svg>'};
const DM_LIST_CSS=`.bs-dm-list-btn{display:inline-grid;place-items:center;width:28px;height:28px;margin-right:6px;padding:0;border:0;border-radius:7px;background:transparent;color:inherit;opacity:.85;cursor:pointer;flex:none;transition:background 160ms cubic-bezier(.32,.72,0,1),opacity 160ms}
.bs-dm-list-btn:hover,.bs-dm-list-btn[aria-expanded=true]{opacity:1;background:color-mix(in srgb,currentColor 12%,transparent)}.bs-dm-list-btn svg{width:19px;height:19px}
#bs-dm-list{position:absolute;right:14px;bottom:60px;z-index:120;display:flex;flex-direction:column;width:min(380px,calc(100% - 28px));height:min(460px,calc(100% - 90px));min-height:200px;border-radius:14px;background:rgba(32,32,35,.96);color:#eeeef0;box-shadow:0 22px 60px #0000008c,0 4px 14px #0000004d;font:13px/1.4 system-ui,"Microsoft YaHei UI",sans-serif;overflow:hidden;transform-origin:85% 100%;animation:bs-dm-in 300ms cubic-bezier(.32,.72,0,1)}
#bs-dm-list[hidden]{display:none}@keyframes bs-dm-in{from{opacity:0;transform:translateY(8px) scale(.97)}}
#bs-dm-list header{display:flex;align-items:center;gap:8px;padding:12px 12px 8px 16px}#bs-dm-list header strong{font-size:14px;font-weight:600}#bs-dm-list header small{color:#9a9aa3;font-size:12px;margin-right:auto}
#bs-dm-list header button{width:26px;height:26px;border:0;border-radius:50%;background:#ffffff12;color:#c8c8d0;cursor:pointer;font-size:16px;line-height:1}
#bs-dm-list .bs-dm-search{margin:0 12px 8px;height:32px;padding:0 12px;border:0;border-radius:8px;background:#ffffff10;color:inherit;font:inherit;outline:0}#bs-dm-list .bs-dm-search:focus{box-shadow:0 0 0 2px color-mix(in srgb,var(--bs-accent,#fb7299) 55%,transparent)}
#bs-dm-list .bs-dm-scroll{flex:1;min-height:0;overflow-y:auto;position:relative;scrollbar-width:thin;scrollbar-color:#ffffff26 transparent}
#bs-dm-list .bs-dm-row{position:absolute;left:0;right:0;height:34px;display:flex;align-items:center;gap:10px;padding:0 8px 0 16px;box-sizing:border-box;cursor:pointer}
#bs-dm-list .bs-dm-row:hover,#bs-dm-list .bs-dm-row:focus-visible{background:#ffffff0d;outline:0}#bs-dm-list .bs-dm-row[data-now]{background:color-mix(in srgb,var(--bs-accent,#fb7299) 14%,transparent)}
#bs-dm-list .bs-dm-time{flex:none;width:42px;color:#8f8f98;font-variant-numeric:tabular-nums;font-size:12px}#bs-dm-list .bs-dm-text{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#bs-dm-list .bs-dm-acts{flex:none;display:flex;gap:2px;opacity:0;transition:opacity 140ms}#bs-dm-list .bs-dm-row:hover .bs-dm-acts,#bs-dm-list .bs-dm-row:focus-within .bs-dm-acts{opacity:1}
#bs-dm-list .bs-dm-acts button{width:26px;height:26px;display:grid;place-items:center;border:0;border-radius:6px;background:none;color:#b8b8c0;cursor:pointer;padding:0}#bs-dm-list .bs-dm-acts button:hover{background:#ffffff14;color:#fff}#bs-dm-list .bs-dm-acts svg{width:16px;height:16px}
#bs-dm-list .bs-dm-acts button[aria-pressed=true]{color:var(--bs-accent,#fb7299)}#bs-dm-list .bs-dm-acts button[aria-pressed=true] path{fill:color-mix(in srgb,var(--bs-accent,#fb7299) 30%,transparent)}
#bs-dm-list .bs-dm-state{padding:28px 16px;text-align:center;color:#9a9aa3}
#bs-dm-list .bs-dm-merge{position:relative;display:flex;margin:0 12px 8px;padding:3px;border-radius:9px;background:#ffffff0d}#bs-dm-list .bs-dm-merge button{position:relative;z-index:1;flex:1;height:26px;border:0;border-radius:7px;background:none;color:#a8a8b0;font:inherit;font-size:12px;cursor:pointer;transition:color 200ms}#bs-dm-list .bs-dm-merge button[aria-checked=true]{color:#fff}
#bs-dm-list .bs-dm-merge i{position:absolute;left:0;top:3px;bottom:3px;border-radius:7px;background:#ffffff1f;box-shadow:0 2px 8px #00000059;transition:transform 300ms cubic-bezier(.32,.72,0,1),width 300ms cubic-bezier(.32,.72,0,1)}
#bs-dm-list .bs-dm-count{flex:none;margin-right:6px;padding:1px 6px;border-radius:999px;background:color-mix(in srgb,var(--bs-accent,#fb7299) 24%,transparent);color:color-mix(in srgb,var(--bs-accent,#fb7299) 70%,#fff);font-style:normal;font-size:11px;font-variant-numeric:tabular-nums}
@media(prefers-reduced-motion:reduce){#bs-dm-list .bs-dm-merge i{transition:none}}
#bs-dm-report{position:absolute;inset:0;z-index:2;display:flex;flex-direction:column;background:rgba(32,32,35,.98);animation:bs-dm-in 260ms cubic-bezier(.32,.72,0,1)}#bs-dm-report[hidden]{display:none}
#bs-dm-report p{margin:14px 16px 4px;color:#9a9aa3;font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}#bs-dm-report .reasons{display:grid;grid-template-columns:1fr 1fr;gap:6px;padding:8px 16px;overflow:auto}
#bs-dm-report .reasons button{height:34px;border:0;border-radius:8px;background:#ffffff0f;color:inherit;font:inherit;cursor:pointer}#bs-dm-report .reasons button:hover{background:#ffffff1c}#bs-dm-report .reasons button[aria-pressed=true]{background:color-mix(in srgb,var(--bs-accent,#fb7299) 30%,transparent)}
#bs-dm-report textarea{margin:4px 16px;min-height:54px;padding:8px 10px;border:0;border-radius:8px;background:#ffffff10;color:inherit;font:inherit;resize:none;outline:0}#bs-dm-report textarea[hidden]{display:none}
#bs-dm-report .go{display:flex;justify-content:flex-end;gap:8px;margin-top:auto;padding:12px 16px}#bs-dm-report .go button{height:32px;padding:0 16px;border:0;border-radius:8px;background:#ffffff12;color:inherit;font:inherit;cursor:pointer}#bs-dm-report .go .primary{background:var(--bs-accent,#fb7299);color:#fff}#bs-dm-report .go .primary:disabled{opacity:.45;cursor:default}
@media(prefers-reduced-motion:reduce){#bs-dm-list,#bs-dm-report{animation:none}}`;
const dmList={key:'',cid:0,items:[],shown:[],liked:new Set(),loading:null};
const dmTime=t=>{t=Math.max(0,Math.floor(t));const h=Math.floor(t/3600),m=Math.floor(t/60)%60,s=String(t%60).padStart(2,'0');return h?h+':'+String(m).padStart(2,'0')+':'+s:m+':'+s;};
const dmCsrf=()=>document.cookie.match(/(?:^|;\s*)bili_jct=([^;]+)/)?.[1]||'';
async function dmPost(url,body){const r=await fetch(url,{method:'POST',credentials:'include',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams(body)});const j=await r.json().catch(()=>({code:-1}));return j;}
async function loadDanmakuList(){
  const key=currentVideoLink();if(dmList.key===key&&(dmList.items.length||dmList.loading))return dmList.loading;
  dmList.key=key;dmList.items=[];dmList.liked=new Set();const loader=new PipDanmaku();loader.abort=new AbortController();
  return dmList.loading=(async()=>{try{
    const cid=await loader.identify(),nav=await loader.json('https://api.bilibili.com/x/web-interface/nav',true);loader.cid=cid;loader.keys=nav.wbi_img;
    const duration=playbackVideo()?.duration||Number(window.__INITIAL_STATE__?.videoData?.duration)||360,count=Math.min(60,Math.max(1,Math.ceil(duration/360)));
    const parts=[];for(let i=1;i<=count;i++){parts.push(await loader.segment(i).catch(()=>[]));if(dmList.key!==key)return;}
    const seen=new Set();dmList.cid=cid;dmList.items=parts.flat().filter(x=>{const k=x.id||x.time+'|'+x.text;if(seen.has(k))return false;seen.add(k);return true;}).sort((a,b)=>a.time-b.time);
  }finally{if(dmList.key===key)dmList.loading=null;}})();
}
// 合并重复：文字完全一样的算一条。合并相似：先统一全角半角和大小写，去掉标点、空格和表情，连着重复的字和词缩成一个（「哈哈哈哈」「awsl awsl」），
// 再把只差一个字的（四个字以上）也并进来。合并后放在第一次出现的时间，后面写「×次数」。
function dmMergeKey(text,similar){let t=String(text).trim();if(!similar)return t;
  t=t.normalize('NFKC').toLocaleLowerCase().replace(/[^\p{L}\p{N}]+/gu,'');
  for(let n=1;n<=4;n++)t=t.replace(new RegExp(`(.{${n}})\\1+`,'gu'),'$1');return t||String(text).trim();}
function dmNear(a,b){if(a===b)return true;a=[...a];b=[...b];const la=a.length,lb=b.length;if(Math.abs(la-lb)>1||Math.min(la,lb)<4)return false;
  let i=0;while(i<la&&i<lb&&a[i]===b[i])i++;let j=0;while(j<la-i&&j<lb-i&&a[la-1-j]===b[lb-1-j])j++;return la+lb-2*(i+j)<=2&&Math.max(la,lb)-(i+j)<=1;}
const dmMerged={src:null,mode:'',list:[]};
function mergeDanmaku(items,mode){
  if(mode!=='same'&&mode!=='similar')return items;if(dmMerged.src===items&&dmMerged.mode===mode)return dmMerged.list;
  const groups=new Map(),byLen=new Map(),out=[];
  for(const d of items){let key=dmMergeKey(d.text,mode==='similar'),g=groups.get(key);
    // 只差一个字的两条，开头或结尾的字总有一个相同：按「长度 + 首字」「长度 + 尾字」分桶，只在桶里找
    const cs=[...key],f=cs[0],l=cs[cs.length-1];
    if(!g&&mode==='similar'&&cs.length>=4)find:for(const L of [cs.length-1,cs.length,cs.length+1])for(const b of [L+'f'+f,L+'l'+l])for(const k of byLen.get(b)||[])if(dmNear(k,key)){g=groups.get(k);break find;}
    if(g){g.count++;continue;}
    g={...d,count:1};groups.set(key,g);out.push(g);if(mode==='similar'&&cs.length>=4)for(const b of [cs.length+'f'+f,cs.length+'l'+l]){const L=byLen.get(b)||[];if(L.length<600)L.push(key);byLen.set(b,L);}}
  dmMerged.src=items;dmMerged.mode=mode;dmMerged.list=out;return out;}
function mountDanmakuList(){
  if(document.getElementById('bs-dm-list')&&(pageKind()!=='video'||dmList.key!==currentVideoLink()))closeDanmakuList();
  if(!PAGE_VIEW||pageKind()!=='video')return;
  const sw=document.querySelector('.bpx-player-dm-switch');if(!sw||pageAppPending(sw)||sw.previousElementSibling?.classList.contains('bs-dm-list-btn'))return;
  if(!document.getElementById('bs-dm-list-css'))document.head.append(Object.assign(document.createElement('style'),{id:'bs-dm-list-css',textContent:DM_LIST_CSS}));
  const button=document.createElement('button');button.type='button';button.className='bs-dm-list-btn';button.title='弹幕列表';button.setAttribute('aria-label','弹幕列表');button.setAttribute('aria-expanded','false');button.innerHTML=DM_LIST_ICON;
  button.addEventListener('click',e=>{e.preventDefault();e.stopPropagation();toggleDanmakuList();});sw.before(button);
}
function closeDanmakuList(){const panel=document.getElementById('bs-dm-list');if(panel)panel.remove();document.querySelectorAll('.bs-dm-list-btn').forEach(b=>b.setAttribute('aria-expanded','false'));}
function toggleDanmakuList(){
  if(document.getElementById('bs-dm-list')){closeDanmakuList();return;}
  const host=document.querySelector('.bpx-player-container')||document.querySelector('.bpx-player-video-wrap')?.parentElement;if(!host)return;
  const panel=document.createElement('section');panel.id='bs-dm-list';panel.setAttribute('role','dialog');panel.setAttribute('aria-label','弹幕列表');
  panel.innerHTML='<header><strong>弹幕列表</strong><small>正在读取…</small><button type="button" aria-label="关闭">×</button></header><input class="bs-dm-search" type="search" placeholder="搜索弹幕" aria-label="搜索弹幕" maxlength="40"><div class="bs-dm-merge" role="radiogroup" aria-label="合并弹幕"><button type="button" role="radio" data-merge="off">全部</button><button type="button" role="radio" data-merge="same">合并重复</button><button type="button" role="radio" data-merge="similar">合并相似</button><i></i></div><div class="bs-dm-scroll" tabindex="-1"><div class="bs-dm-state">正在读取弹幕…</div></div><section id="bs-dm-report" hidden></section>';
  host.append(panel);document.querySelectorAll('.bs-dm-list-btn').forEach(b=>b.setAttribute('aria-expanded','true'));
  // 播放器自己的快捷键（空格、方向键）不能被列表里的输入和点击触发
  for(const t of ['keydown','keyup','click','dblclick','wheel','pointerdown'])panel.addEventListener(t,e=>{e.stopPropagation();if(t==='keydown'&&e.key==='Escape'){e.preventDefault();if(!$('#bs-dm-report',panel).hidden)$('#bs-dm-report',panel).hidden=true;else closeDanmakuList();}},t==='wheel'?{passive:true}:false);
  $('header button',panel).onclick=closeDanmakuList;
  const scroll=$('.bs-dm-scroll',panel),search=$('.bs-dm-search',panel),count=$('header small',panel),ROW=34;
  const draw=()=>{const list=dmList.shown,top=scroll.scrollTop,first=Math.max(0,Math.floor(top/ROW)-6),last=Math.min(list.length,first+Math.ceil(scroll.clientHeight/ROW)+12),now=playbackVideo()?.currentTime??-1;
    let body=scroll.firstElementChild;if(!body||!body.classList.contains('bs-dm-body')){scroll.replaceChildren();body=document.createElement('div');body.className='bs-dm-body';body.style.position='relative';scroll.append(body);}
    body.style.height=list.length*ROW+'px';const rows=[];
    for(let i=first;i<last;i++){const d=list[i],row=document.createElement('div');row.className='bs-dm-row';row.tabIndex=0;row.style.top=i*ROW+'px';row.dataset.index=String(i);if(now>=d.time&&now<d.time+3)row.dataset.now='';
      const time=document.createElement('span');time.className='bs-dm-time';time.textContent=dmTime(d.time);const text=document.createElement('span');text.className='bs-dm-text';text.textContent=d.text;text.title=d.count>1?d.text+'（'+d.count+' 条）':d.text;if(d.count>1){const n=document.createElement('em');n.className='bs-dm-count';n.textContent='×'+d.count;text.prepend(n);}
      const acts=document.createElement('span');acts.className='bs-dm-acts';acts.innerHTML=`<button type="button" data-act="like" aria-label="点赞" title="点赞" aria-pressed="${dmList.liked.has(d.id)}">${DM_ICONS.like}</button><button type="button" data-act="copy" aria-label="复制" title="复制">${DM_ICONS.copy}</button><button type="button" data-act="report" aria-label="举报" title="举报">${DM_ICONS.report}</button>`;
      row.append(time,text,acts);rows.push(row);}
    body.replaceChildren(...rows);};
  const filter=()=>{const q=search.value.trim().toLocaleLowerCase(),base=mergeDanmaku(dmList.items,PREFS.dmListMerge);dmList.shown=q?base.filter(d=>d.text.toLocaleLowerCase().includes(q)):base;count.textContent=q?`${dmList.shown.length} / ${base.length} 条`:base===dmList.items?`${dmList.items.length} 条`:`${base.length} 条 · 共 ${dmList.items.length}`;
    if(!dmList.shown.length){scroll.replaceChildren(Object.assign(document.createElement('div'),{className:'bs-dm-state',textContent:dmList.items.length?'没有找到这条弹幕':'这个视频还没有弹幕'}));return;}draw();};
  scroll.addEventListener('scroll',()=>{if(scroll.firstElementChild?.classList.contains('bs-dm-body'))draw();},{passive:true});search.addEventListener('input',()=>{scroll.scrollTop=0;filter();});
  const merge=$('.bs-dm-merge',panel),syncMerge=()=>{const mode=PREFS.dmListMerge||'off';let on=null;$$('[data-merge]',merge).forEach(b=>{const yes=b.dataset.merge===mode;b.setAttribute('aria-checked',String(yes));if(yes)on=b;});const pill=$('i',merge);if(on){pill.style.width=on.offsetWidth+'px';pill.style.transform=`translateX(${on.offsetLeft}px)`;}};
  merge.addEventListener('click',e=>{const b=e.target.closest('[data-merge]');if(!b||b.dataset.merge===(PREFS.dmListMerge||'off'))return;update({dmListMerge:b.dataset.merge});syncMerge();scroll.scrollTop=0;if(dmList.items.length)filter();});requestAnimationFrame(syncMerge);
  scroll.addEventListener('click',e=>{const row=e.target.closest('.bs-dm-row');if(!row)return;const d=dmList.shown[Number(row.dataset.index)];if(!d)return;const act=e.target.closest('[data-act]')?.dataset.act;
    if(!act){const v=playbackVideo();if(v){v.currentTime=Math.max(0,d.time-.3);}return;}
    if(act==='copy'){navigator.clipboard?.writeText(d.text).then(()=>toast('已复制弹幕'),()=>toast('复制失败'));return;}
    if(!dmCsrf()){toast(act==='like'?'登录后才能点赞弹幕':'登录后才能举报弹幕');return;}
    if(!d.id){toast('这条弹幕没有编号，没法'+(act==='like'?'点赞':'举报'));return;}
    if(act==='like')likeDanmaku(d,e.target.closest('[data-act]'));else openDanmakuReport(panel,d);});
  const ready=()=>{if(!panel.isConnected)return;filter();const v=playbackVideo();if(v&&!search.value){const i=dmList.shown.findIndex(d=>d.time>=v.currentTime);if(i>3)scroll.scrollTop=(i-3)*ROW;draw();}};
  if(dmList.key===currentVideoLink()&&dmList.items.length&&!dmList.loading)ready();
  else loadDanmakuList().then(ready,err=>{if(!panel.isConnected)return;count.textContent='读取失败';scroll.replaceChildren(Object.assign(document.createElement('div'),{className:'bs-dm-state',textContent:'弹幕读取失败：'+(err?.message||'网络错误')}));});
  search.focus({preventScroll:true});
}
async function likeDanmaku(d,button){const on=!dmList.liked.has(d.id);button.disabled=true;
  try{const j=await dmPost('https://api.bilibili.com/x/v2/dm/thumbup/add',{oid:dmList.cid,dmid:d.id,op:on?1:2,platform:'web_player',csrf:dmCsrf()});
    if(j.code===0){if(on)dmList.liked.add(d.id);else dmList.liked.delete(d.id);button.setAttribute('aria-pressed',String(on));toast(on?'已点赞':'已取消点赞');}else toast((on?'点赞':'取消点赞')+'失败'+(j.message?'：'+j.message:''));
  }catch{toast('网络错误，没有点赞成功');}finally{button.disabled=false;}}
function openDanmakuReport(panel,d){const box=$('#bs-dm-report',panel);let reason=0;
  box.innerHTML=`<header><strong>举报弹幕</strong><small></small><button type="button" aria-label="返回">×</button></header><p></p><div class="reasons">${DM_REPORT_REASONS.map(([v,n])=>`<button type="button" data-reason="${v}" aria-pressed="false">${n}</button>`).join('')}</div><textarea maxlength="150" placeholder="说明一下原因（选填）" hidden></textarea><div class="go"><button type="button" data-go="cancel">取消</button><button type="button" class="primary" data-go="send" disabled>举报</button></div>`;
  $('p',box).textContent=dmTime(d.time)+'  '+d.text;box.hidden=false;const send=$('[data-go=send]',box),note=$('textarea',box);
  box.onclick=async e=>{const r=e.target.closest('[data-reason]');if(r){reason=Number(r.dataset.reason);$$('[data-reason]',box).forEach(b=>b.setAttribute('aria-pressed',String(b===r)));note.hidden=reason!==11;send.disabled=false;return;}
    const go=e.target.closest('[data-go],header button');if(!go)return;if(go.dataset.go!=='send'){box.hidden=true;return;}
    send.disabled=true;try{const j=await dmPost('https://api.bilibili.com/x/dm/report/add',{cid:dmList.cid,dmid:d.id,reason,content:reason===11?note.value.trim():'',csrf:dmCsrf()});
      if(j.code===0){toast('已举报，谢谢');box.hidden=true;}else{toast('举报失败'+(j.message?'：'+j.message:''));send.disabled=false;}}catch{toast('网络错误，没有举报成功');send.disabled=false;}};}
// ---- 前方高能：「前方高能」「吓死」这类弹幕扎堆的地方算一个高能点，在进度条上标出来，播到前几秒提醒一下，可以直接跳过 ----
// 只看弹幕的文字和时间，弹幕照常显示。和弹幕列表共用一次读取。
// 「前方高能」一般在吓人的地方之前几秒发，「吓死」一般在之后一两秒发，所以前者往后推 3 秒、后者往前推 1.5 秒，再找扎堆的地方。
const HI_WARN=/前方(高能|核能)|高能(预警|警告|注意|来了|[!！])|^高能$|非战斗人员|胆小(的)?(慎|勿|撤|退|别|快)|心脏不好|保护好(耳朵|心脏)|捂(住)?眼|别回头|跳脸|jump\s*scare/i;
const HI_REACT=/吓(死|尿|哭|到|一跳|我一跳|人|疯)|好吓人|妈呀|救命|啊{4,}|卧槽|我草|魂(都)?(吓)?飞|心脏(骤停|病)/i;
const HI_SKIP=/系统|上线|[吗？?]/;
const HI_LEAD=4;
function findHighEnergy(items,duration){
  const len=Math.max(1,Math.ceil(duration||items.reduce((m,d)=>Math.max(m,d.time),0))+6),score=new Float32Array(len);
  // 开头几秒是「高能预警系统上线」这类打招呼，带问号的是在问「有高能吗」，都不算
  for(const d of items){const text=String(d.text||'');if(d.time<8||HI_SKIP.test(text))continue;let at=-1,w=0;if(HI_WARN.test(text)){at=d.time+3;w=3;}else if(HI_REACT.test(text)){at=d.time-1.5;w=1;}
    if(w&&at>=0&&at<len)score[Math.floor(at)]+=w;}
  const smooth=new Float32Array(len);for(let i=0;i<len;i++){let s=0;for(let j=Math.max(0,i-2);j<=Math.min(len-1,i+2);j++)s+=score[j];smooth[i]=s;}
  // 弹幕特别多的视频，随手发的「卧槽」也多，门槛跟着抬高
  // 最高的那处的 15% 以下也不算：吓人的视频里到处都有人刷「吓死」
  let top=0;for(const v of smooth)top=Math.max(top,v);const need=Math.max(6,Math.round(items.length/2500)*3,top*.15),peaks=[];
  for(let i=0;i<len;i++)if(smooth[i]>=need&&(i===0||smooth[i]>=smooth[i-1])&&(i===len-1||smooth[i]>smooth[i+1]))peaks.push([i,smooth[i]]);
  peaks.sort((a,b)=>b[1]-a[1]);const out=[];
  // 峰顶常常是平的，取前后 2 秒里按分数加权的中心
  const centre=i=>{let w=0,sum=0;for(let j=Math.max(0,i-2);j<=Math.min(len-1,i+2);j++){w+=score[j];sum+=score[j]*(j+.5);}return w?Math.round(sum/w*10)/10:i;};
  for(const [i] of peaks){if(out.length>=40)break;const t=centre(i);if(out.every(x=>Math.abs(x-t)>=20))out.push(t);}
  return out.sort((a,b)=>a-b);
}
const HI_ICON='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" aria-hidden="true"><path d="M13.5 2.8 5.2 13.4h6.1l-1 7.8 8.4-10.7h-6.2Z"/></svg>';
const HI_CSS=`.bs-hi-btn{display:inline-grid;place-items:center;width:28px;height:28px;margin-right:2px;padding:0;border:0;border-radius:7px;background:transparent;color:inherit;opacity:.85;cursor:pointer;flex:none;transition:background 160ms cubic-bezier(.32,.72,0,1),opacity 160ms,color 160ms}
.bs-hi-btn:hover{opacity:1;background:color-mix(in srgb,currentColor 12%,transparent)}.bs-hi-btn svg{width:18px;height:18px}.bs-hi-btn[aria-pressed=true]{opacity:1;color:#ffb21a}.bs-hi-btn[aria-pressed=true] path{fill:color-mix(in srgb,#ffb21a 35%,transparent)}
.bs-hi-marks{position:absolute;inset:0;pointer-events:none;z-index:3}.bs-hi-marks i{position:absolute;top:50%;width:4px;height:max(10px,calc(100% + 6px));border-radius:2px;background:#ffb21a;box-shadow:0 0 6px #ffb21a99;transform:translate(-50%,-50%)}
#bs-hi-tip{position:absolute;left:50%;top:18px;z-index:110;display:flex;align-items:center;gap:12px;padding:8px 8px 8px 16px;border-radius:999px;background:rgba(28,28,30,.9);color:#fff;font:600 14px/1 system-ui,"Microsoft YaHei UI",sans-serif;box-shadow:0 14px 40px #00000073,0 3px 10px #0000004d;transform:translateX(-50%);animation:bs-hi-in 320ms cubic-bezier(.32,.72,0,1)}
#bs-hi-tip[hidden]{display:none}#bs-hi-tip svg{width:18px;height:18px;color:#ffb21a}#bs-hi-tip svg path{fill:#ffb21a55}#bs-hi-tip b{min-width:1.2em;color:#ffb21a;font-size:18px;font-variant-numeric:tabular-nums;text-align:center}
#bs-hi-tip button{height:28px;padding:0 12px;border:0;border-radius:999px;background:#ffffff1c;color:inherit;font:inherit;font-weight:500;font-size:13px;cursor:pointer}#bs-hi-tip button:hover{background:#ffffff2e}#bs-hi-tip button.skip{background:#ffb21a;color:#1c1c1e}
@keyframes bs-hi-in{from{opacity:0;transform:translate(-50%,-8px) scale(.96)}}@media(prefers-reduced-motion:reduce){#bs-hi-tip{animation:none}}`;
const hiState={key:'',points:[],loading:null,dismissed:new Set()};
async function loadHighEnergy(){
  const key=currentVideoLink();if(hiState.key===key)return hiState.loading||hiState.points;
  hiState.key=key;hiState.points=[];hiState.dismissed=new Set();
  return hiState.loading=(async()=>{try{await loadDanmakuList();if(hiState.key!==key)return [];if(dmList.key!==key){hiState.key='';return [];}
    hiState.points=findHighEnergy(dmList.items,playbackVideo()?.duration);drawHighEnergyMarks();return hiState.points;}
    catch{return [];}finally{if(hiState.key===key)hiState.loading=null;}})();
}
function drawHighEnergyMarks(){
  $$('.bs-hi-marks').forEach(el=>el.remove());const video=playbackVideo(),bar=document.querySelector('.bpx-player-progress-schedule');
  if(!PREFS.highEnergy||!bar||!video||!Number.isFinite(video.duration)||!hiState.points.length||hiState.key!==currentVideoLink())return;
  const box=document.createElement('div');box.className='bs-hi-marks';
  for(const t of hiState.points){const i=document.createElement('i');i.style.left=Math.min(100,t/video.duration*100)+'%';box.append(i);}bar.append(box);
}
function syncHighEnergyButton(){for(const b of $$('.bs-hi-btn')){b.setAttribute('aria-pressed',String(!!PREFS.highEnergy));b.title=PREFS.highEnergy?'前方高能提醒：开':'前方高能提醒：关';}}
function mountHighEnergy(){
  if(!PAGE_VIEW||pageKind()!=='video'){$('#bs-hi-tip')?.remove();return;}
  const list=document.querySelector('.bs-dm-list-btn');
  if(list&&!list.previousElementSibling?.classList.contains('bs-hi-btn')){
    if(!document.getElementById('bs-hi-css'))document.head.append(Object.assign(document.createElement('style'),{id:'bs-hi-css',textContent:HI_CSS}));
    const b=document.createElement('button');b.type='button';b.className='bs-hi-btn';b.setAttribute('aria-label','前方高能提醒');b.innerHTML=HI_ICON;
    b.addEventListener('click',async e=>{e.preventDefault();e.stopPropagation();const on=!PREFS.highEnergy;update({highEnergy:on});syncHighEnergyButton();
      if(!on){toast('前方高能提醒已关闭');return;}toast('前方高能提醒已打开，正在找高能的地方…');const points=await loadHighEnergy();
      if(PREFS.highEnergy&&hiState.key===currentVideoLink())toast(points.length?`这个视频有 ${points.length} 处高能，进度条上标黄了`:'这个视频没找到高能的地方');});
    list.before(b);syncHighEnergyButton();
  }
  if(!PREFS.highEnergy){$$('.bs-hi-marks').forEach(el=>el.remove());$('#bs-hi-tip')?.remove();return;}
  if(hiState.key!==currentVideoLink())loadHighEnergy();else if(hiState.points.length&&!document.querySelector('.bs-hi-marks'))drawHighEnergyMarks();
}
function tickHighEnergy(video){
  // 换了视频（页面里直接切的，没有触发重新扫描）就重新找一遍
  if(PREFS.highEnergy&&PAGE_VIEW&&pageKind()==='video'&&video===playbackVideo()&&hiState.key!==currentVideoLink()&&!hiState.loading)loadHighEnergy();
  if(!PREFS.highEnergy||hiState.key!==currentVideoLink()||!hiState.points.length||video!==playbackVideo()){$('#bs-hi-tip')?.remove();return;}
  const now=video.currentTime;for(const t of hiState.points)if(now<t-HI_LEAD-2)hiState.dismissed.delete(t);
  const next=hiState.points.find(t=>now>=t-HI_LEAD&&now<t+1&&!hiState.dismissed.has(t));let tip=$('#bs-hi-tip');
  if(next===undefined){tip?.remove();return;}
  const host=document.querySelector('.bpx-player-container')||video.parentElement;if(!host)return;
  if(!tip||tip.dataset.at!==String(next)){tip?.remove();tip=document.createElement('div');tip.id='bs-hi-tip';tip.dataset.at=String(next);tip.setAttribute('role','status');
    tip.innerHTML=`${HI_ICON}<span>前方高能</span><b></b><button type="button" class="skip">跳过这段</button><button type="button" class="ok">知道了</button>`;
    for(const type of ['click','dblclick','pointerdown','keydown'])tip.addEventListener(type,e=>e.stopPropagation());
    tip.querySelector('.skip').onclick=()=>{hiState.dismissed.add(next);tip.remove();video.currentTime=next+5;toast('已跳过高能片段');};
    tip.querySelector('.ok').onclick=()=>{hiState.dismissed.add(next);tip.remove();};host.append(tip);}
  const left=Math.ceil(next-now);tip.querySelector('b').textContent=left>0?String(left):'!';
}

// ---- 记住发弹幕的样式：在播放器「A」面板里选过的字号、模式、颜色记下来，换视频以后自动选回去 ----
// 面板要鼠标移上去才生成，所以选回去要等它生成；B 站自己只记住了「标准/小」以外的东西都不记。
function rememberDmStyle(e){
  if(PREFS.dmSendStyleOn===false)return;
  const span=e.target.closest?.('.bpx-player-mode-selection-container .selection-span[data-type][data-value]');
  const color=e.target.closest?.('.bpx-player-mode-selection-container .danmaku-color .bui-color-picker-option[data-value]');
  if(!span&&!color)return;const cur={...(PREFS.dmSendStyle||{})};
  if(span)cur[span.dataset.type]=span.dataset.value;if(color)cur.color=color.dataset.value.toUpperCase();update({dmSendStyle:cur});
}
function rememberDmColorInput(e){if(PREFS.dmSendStyleOn===false)return;const input=e.target;if(!input.matches?.('.bpx-player-mode-selection-container .danmaku-color .bui-color-picker-input input'))return;
  const v=input.value.trim().toUpperCase();if(/^#[0-9A-F]{6}$/.test(v))update({dmSendStyle:{...(PREFS.dmSendStyle||{}),color:v}});}
let dmStyleApplied='';
function applyDmStyle(){
  const want=PREFS.dmSendStyle;if(!want||!Object.keys(want).length||!PAGE_VIEW)return;
  const box=document.querySelector('.bpx-player-mode-selection-container');if(!box)return;const key=currentVideoLink()+'|'+JSON.stringify(want);if(dmStyleApplied===key)return;
  for(const type of ['fontsize','mode']){if(!want[type])continue;const el=box.querySelector(`.selection-span[data-type="${type}"][data-value="${want[type]}"]`);if(el&&!el.classList.contains('active'))el.click();}
  if(want.color){const shown=box.querySelector('.danmaku-color .bui-color-picker-input input')?.value.trim().toUpperCase();
    if(shown!==want.color){const opt=box.querySelector(`.danmaku-color .bui-color-picker-option[data-value="${want.color}" i]`);
      if(opt)opt.click();else{const input=box.querySelector('.danmaku-color .bui-color-picker-input input');if(input){input.value=want.color;input.dispatchEvent(new Event('input',{bubbles:true}));input.dispatchEvent(new Event('change',{bubbles:true}));input.dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',bubbles:true}));}}}}
  dmStyleApplied=key;
}
function mountDmStyleMemory(){
  if(!window.__bsDmStyle){window.__bsDmStyle=true;document.addEventListener('click',rememberDmStyle,true);document.addEventListener('change',rememberDmColorInput,true);}
  if(!PAGE_VIEW||PREFS.dmSendStyleOn===false||!PREFS.dmSendStyle||!Object.keys(PREFS.dmSendStyle).length)return;
  const btn=document.querySelector('.bpx-player-video-btn-dm');if(!btn)return;
  // 面板还没生成：让播放器以为鼠标移上来了一下，它会把面板建好（建好后藏着，不会弹出来）
  if(!btn.querySelector('.bpx-player-mode-selection-container')&&!btn.dataset.bsBuilt){btn.dataset.bsBuilt='1';for(const t of ['mouseenter','mouseover'])btn.dispatchEvent(new MouseEvent(t,{bubbles:t==='mouseover'}));
    setTimeout(()=>{for(const t of ['mouseleave','mouseout'])btn.dispatchEvent(new MouseEvent(t,{bubbles:t==='mouseout'}));applyDmStyle();},60);return;}
  applyDmStyle();
}
function mountPlayerTools(){
  $$('.bs-player-tool').forEach(el=>el.remove());mountDanmakuList();mountHighEnergy();mountDmStyleMemory();
  if(originalView&&!originalView.video.isConnected)endOriginal();
  mountFiButton();mountSrButton();syncFiText();
}
// 全屏时 B 站把自己的按钮字放大、控制栏变高，「超分」「补帧」要跟着「1080P」那个按钮一起变，不然会矮一截、往下掉。
function syncFiText(){const ref=document.querySelector('.bpx-player-ctrl-quality-result,.bpx-player-ctrl-playbackrate-result');if(!ref)return;const c=getComputedStyle(ref);
  for(const el of $$('.bs-fi-ctrl-text')){el.style.fontSize=c.fontSize;el.style.lineHeight=c.lineHeight;el.style.fontWeight=c.fontWeight;}
  for(const el of $$('.bs-fi-ctrl')){el.style.height='100%';el.style.alignSelf='stretch';}
  // 再把字的中心线对到「1080P」上（两边按钮的内边距不一样，光同字号还会差几像素）
  const mid=e=>{const r=e.getBoundingClientRect();return r.top+r.height/2;},target=mid(ref);
  for(const el of $$('.bs-fi-ctrl-text')){el.style.position='relative';el.style.top='0px';const d=Math.round(target-mid(el));if(Math.abs(d)<=20)el.style.top=d+'px';}}
{const later=()=>{setTimeout(syncFiText,60);setTimeout(syncFiText,400);};addEventListener('resize',later);document.addEventListener('fullscreenchange',later);}
// 超分按钮：放在补帧左边，样子和补帧一样；悬停出面板（开关、模式、模型）
// 超分有两种：自己用 WebGPU 算（性能、质量），或者交给 NVIDIA 显卡驱动的 RTX 视频超分（Chromium 110 以后默认支持，要在 NVIDIA 控制面板里打开）。
// 「自动」在 RTX 显卡上用 NVIDIA 的，其他显卡用自己的性能模式。选 NVIDIA 时自己的超分不画，视频照原样交给系统合成，驱动才能接手。
// 显卡名字可以被改（注册表里改型号），所以不只看名字里有没有 RTX，还看设备编号：NVIDIA 的 0x1E00–0x1F7F 是 RTX 20 系，0x2200 以后是 RTX 30/40/50 系
// （0x1F80–0x21FF 是 GTX 16 系和更早的，没有 RTX 视频超分）。WebGPU 报出的架构是 turing/ampere/ada/blackwell 也算。
let nvRtx=null;
function nvidiaRtxFrom(name,arch=''){
  if(!/NVIDIA|0x10de/i.test(name)&&!/^(turing|ampere|lovelace|ada|blackwell|hopper)/i.test(arch))return false;
  if(/\bRTX\b/i.test(name)||/^(turing|ampere|lovelace|ada|blackwell)/i.test(arch))return true;
  const id=Number.parseInt((name.match(/\(0x([0-9a-f]{4,8})\)/i)||[])[1],16);
  return Number.isFinite(id)&&((id>=0x1e00&&id<0x1f80)||(id>=0x2200&&id<0x3000));}
function hasNvidiaRtx(){if(nvRtx!==null)return nvRtx;try{const gl=document.createElement('canvas').getContext('webgl'),ext=gl?.getExtension('WEBGL_debug_renderer_info'),name=ext?String(gl.getParameter(ext.UNMASKED_RENDERER_WEBGL)):'';
  nvRtx=nvidiaRtxFrom(name);gl?.getExtension('WEBGL_lose_context')?.loseContext();}catch{nvRtx=false;}
  // WebGPU 的架构要异步问，问到了再补一次（只会把 false 改成 true）
  if(!nvRtx&&navigator.gpu?.requestAdapter)navigator.gpu.requestAdapter().then(a=>{const info=a?.info||{};if(nvidiaRtxFrom(String(info.vendor||'')+' '+String(info.description||''),String(info.architecture||''))){nvRtx=true;if(PREFS.srMode==='auto'||PREFS.srMode==='nvidia'){startEnhancer();syncSrButton();}}}).catch(()=>{});
  return nvRtx;}
// 补帧开着时画面是自己画在视频上面的，驱动只能放大视频本身，NVIDIA 超分接不上：「自动」这时改用自己的超分
function srActual(){const m=PREFS.srMode;return m==='auto'?(hasNvidiaRtx()&&PREFS.fiMode==='off'?'nvidia':'performance'):m;}
function ownSr(){const m=srActual();return m==='performance'||m==='quality';}
let lastSrMode='quality';
function mountSrButton(){
  if(NATIVE_PLATFORM!=='windows'||(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7))return;
  const fi=document.querySelector('.bpx-player-control-bottom-right .bs-fi-ctrl:not(.bs-sr-ctrl)');if(!fi)return;
  let btn=fi.parentElement.querySelector('.bs-sr-ctrl');
  if(!btn){btn=document.createElement('div');btn.className='bpx-player-ctrl-btn bs-fi-ctrl bs-sr-ctrl';btn.setAttribute('role','button');btn.tabIndex=0;
    const item=(attr,value,text)=>'<div class="bs-fi-menu-item" '+attr+'="'+value+'"><span>'+text+'</span></div>';
    btn.innerHTML='<div class="bs-fi-ctrl-text">超分</div><div class="bs-fi-menu"><div class="bs-fi-menu-box"><div class="bs-fi-menu-item" data-sr="toggle"><span>超分</span><i class="bs-fi-switch"></i></div>'
      +'<div class="bs-fi-menu-sep"></div><div class="bs-fi-menu-title">模式</div>'+item('data-sr-mode','auto','自动')+item('data-sr-mode','nvidia','NVIDIA RTX')+item('data-sr-mode','performance','性能')+item('data-sr-mode','quality','质量')
      +'<div class="bs-fi-menu-sep"></div><div class="bs-fi-menu-title">模型</div>'+item('data-sr-model','auto','自动识别')+item('data-sr-model','anime','动画（Anime4K）')+item('data-sr-model','general','通用')
      +'<div class="bs-fi-menu-sep"></div><button type="button" class="bs-fi-menu-item" data-bs-view="compare">左右对比</button><button type="button" class="bs-fi-menu-item" data-bs-view="original">原尺寸观影</button><button type="button" class="bs-fi-menu-item" data-bs-view="stats">播放信息</button></div></div>';
    const toggle=()=>{const on=PREFS.srMode==='off';if(!on)lastSrMode=PREFS.srMode;update({srMode:on?lastSrMode:'off'});if(!on)toast(hasNvidiaRtx()&&PREFS.fiMode==='off'?'Bili-Space 的超分已关闭。NVIDIA App 里开着的话，显卡还是会放大视频，画面和「NVIDIA RTX」一样':'超分已关闭');setTimeout(syncSrButton,50);};
    btn.addEventListener('click',e=>{e.stopPropagation();
      // 鼠标点完不把焦点留在按钮里：否则菜单一直开着，之后按空格还会再按一次刚点的项。键盘按下（detail 为 0）保留焦点，好继续用 Tab。
      if(e.detail>0&&btn.contains(document.activeElement))document.activeElement.blur();
      const mode=e.target.closest('[data-sr-mode]')?.dataset.srMode,model=e.target.closest('[data-sr-model]')?.dataset.srModel;
      const action=e.target.closest('[data-bs-view]')?.dataset.bsView;
      if(action){if(action==='stats')togglePlaybackInfo();else if(action==='compare')toggleSrCompare();else toggleOriginal();return;}
      if(mode){lastSrMode=mode;update({srMode:mode});setTimeout(syncSrButton,50);return;}
      if(model){update({srModel:model});toast('超分模型：'+e.target.closest('[data-sr-model]').textContent.trim());setTimeout(syncSrButton,50);return;}
      if(e.target.closest('.bs-fi-menu')&&!e.target.closest('[data-sr=toggle]'))return;toggle();});
    btn.addEventListener('keydown',e=>{if(e.target===btn&&(e.key==='Enter'||e.key===' ')){e.preventDefault();toggle();}});
    fi.before(btn);syncViewActions();}
  syncSrButton();
}
function syncSrButton(){const btn=document.querySelector('.bs-sr-ctrl');if(!btn)return;const on=PREFS.srMode!=='off';if(on)lastSrMode=PREFS.srMode;
  btn.dataset.on=String(on);btn.setAttribute('aria-pressed',String(on));btn.setAttribute('aria-label',on?'关闭超分':'开启超分');
  btn.querySelector('[data-sr=toggle]')?.setAttribute('data-on',String(on));
  btn.querySelectorAll('[data-sr-mode]').forEach(el=>el.dataset.on=String(on&&el.dataset.srMode===PREFS.srMode));
  const autoText=btn.querySelector('[data-sr-mode=auto] span');if(autoText)autoText.textContent=PREFS.srMode==='auto'?'自动（'+(srActual()==='nvidia'?'NVIDIA':'性能')+'）':'自动';
  btn.querySelectorAll('[data-sr-model]').forEach(el=>el.hidden=on&&!ownSr());
  btn.querySelectorAll('[data-sr-model]').forEach(el=>el.dataset.on=String(el.dataset.srModel===(PREFS.srModel||'auto')));}
// 补帧按钮：放在播放器右下角「清晰度」左边，用播放器自己的按钮样式，看起来就是原生的；点一下开/关
function mountFiButton(){
  if(NATIVE_PLATFORM!=='windows'||(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7))return;
  const quality=document.querySelector('.bpx-player-control-bottom-right .bpx-player-ctrl-quality');if(!quality)return;
  let btn=quality.parentElement.querySelector('.bs-fi-ctrl:not(.bs-sr-ctrl)');
  if(!btn){btn=document.createElement('div');btn.className='bpx-player-ctrl-btn bs-fi-ctrl';btn.setAttribute('role','button');btn.tabIndex=0;
    btn.innerHTML='<div class="bs-fi-ctrl-text">补帧</div><div class="bs-fi-menu"><div class="bs-fi-menu-box"><div class="bs-fi-menu-item" data-fi="toggle"><span>补帧</span><i class="bs-fi-switch"></i></div><div class="bs-fi-menu-sep"></div><div class="bs-fi-menu-title">补帧方式</div><div class="bs-fi-menu-item" data-fi-engine="rife"><span>自动（AI 优先）</span></div><div class="bs-fi-menu-item" data-fi-engine="flow"><span>光流（省显卡）</span></div><div class="bs-fi-menu-sep"></div><div class="bs-fi-menu-title">最高帧率（不超过屏幕刷新率）</div>'+[60,120,144,240].map(n=>'<div class="bs-fi-menu-item" data-fi-fps="'+n+'"><span>'+n+' 帧</span></div>').join('')+'</div></div>';
    if(!document.getElementById('bs-fi-ctrl-style')){const st=document.createElement('style');st.id='bs-fi-ctrl-style';
      st.textContent='.bs-fi-ctrl{position:relative;display:flex;align-items:center;justify-content:center;width:auto!important;padding:0 6px;margin-right:0;cursor:pointer}.bs-fi-ctrl:not(.bs-sr-ctrl){margin-right:12px!important}.bs-sr-ctrl{margin-right:2px!important}.bs-fi-menu{position:absolute;bottom:100%;left:50%;transform:translateX(-50%);padding-bottom:14px;display:none;z-index:100;cursor:default}.bs-fi-ctrl:hover .bs-fi-menu{display:block}.bs-fi-menu-box{min-width:132px;padding:6px 0;border-radius:6px;background:rgba(21,21,21,.9);box-shadow:0 2px 12px rgba(0,0,0,.25)}.bs-fi-menu-title{padding:4px 14px 6px;font-size:12px;color:rgba(255,255,255,.5);white-space:nowrap}.bs-fi-menu-item{display:flex;align-items:center;justify-content:space-between;gap:14px;height:32px;padding:0 14px;font-size:13px;color:rgba(255,255,255,.9);white-space:nowrap;cursor:pointer}.bs-fi-menu-item:hover{background:rgba(255,255,255,.1)}.bs-fi-menu-item[data-on=true]{color:var(--bpx-primary-color,#00aeec)}.bs-fi-menu-sep{height:1px;margin:4px 10px;background:rgba(255,255,255,.12)}.bs-fi-switch{width:28px;height:16px;border-radius:8px;background:rgba(255,255,255,.3);position:relative;transition:background .15s}.bs-fi-switch:after{content:"";position:absolute;left:2px;top:2px;width:12px;height:12px;border-radius:50%;background:#fff;transition:transform .15s}.bs-fi-menu-item[data-on=true] .bs-fi-switch{background:var(--bpx-primary-color,#00aeec)}.bs-fi-menu-item[data-on=true] .bs-fi-switch:after{transform:translateX(12px)}.bs-fi-ctrl-text{font-size:14px;font-weight:600;line-height:22px;color:rgba(255,255,255,.8);white-space:nowrap;transition:color .15s}.bs-fi-ctrl:hover .bs-fi-ctrl-text{color:#fff}.bs-fi-ctrl[data-on=true] .bs-fi-ctrl-text{color:var(--bpx-primary-color,#00aeec)}';
      st.textContent+=`
.bs-sr-ctrl:focus-visible .bs-fi-menu{display:block}
.bs-sr-ctrl:has(:focus-visible) .bs-fi-menu{display:block}
.bs-sr-ctrl button[data-bs-view]{width:100%;border:0;border-radius:0;background:transparent;font-family:inherit}
.bs-sr-ctrl button[data-bs-view]:is(:hover,:focus-visible){background:#ffffff1a}
.bs-video-info{position:absolute;top:14px;left:14px;z-index:45;box-sizing:border-box;width:max-content;max-width:calc(100% - 28px);max-height:calc(100% - 28px);overflow:auto;padding:10px 14px;border:1px solid #ffffff24;border-radius:8px;background:#14171ded;color:#fff;font:13px/1.7 system-ui,sans-serif;font-variant-numeric:tabular-nums;pointer-events:auto}
.bs-video-info>header,.bs-video-info>div{display:flex;align-items:center;justify-content:space-between;gap:22px;color:inherit}
.bs-video-info>header{padding-bottom:5px;border-bottom:1px solid #ffffff26;margin-bottom:5px}
.bs-video-info>div>span:first-child{flex:none;color:#c9ccd3}
.bs-video-info>div>span:last-child{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.bs-video-info button{background:none;border:0;color:inherit;cursor:pointer;font-size:19px;line-height:1;padding:2px 4px}
video[data-bs-original=true]{box-sizing:border-box!important;object-fit:contain!important}
`;
      document.head.append(st);}
    const engine=()=>PREFS.fiEngine==='flow'?'flow':'rife',toggle=()=>{const on=PREFS.fiMode==='off';update({fiMode:on?engine():'off'});toast(on?'补帧已开启（最高 '+(PREFS.fiFps||60)+' 帧）':'补帧已关闭');setTimeout(syncFiButton,50);};
    btn.addEventListener('click',e=>{e.stopPropagation();
      // 和「超分」一样：鼠标点完不把焦点留在按钮上，否则之后按空格会再开关一次补帧，而不是暂停。键盘按下（detail 为 0）保留焦点。
      if(e.detail>0&&btn.contains(document.activeElement))document.activeElement.blur();
      const pickEngine=e.target.closest('[data-fi-engine]')?.dataset.fiEngine;if(pickEngine){update({fiEngine:pickEngine,fiMode:pickEngine});toast(pickEngine==='flow'?'补帧改用光流：最省显卡，快速运动时边缘可能有拖影':'补帧改为自动：显卡跑得动用 AI，跑不动换光流');setTimeout(syncFiButton,50);return;}
      const fps=e.target.closest('[data-fi-fps]')?.dataset.fiFps;if(fps){update({fiFps:Number(fps)});if(PREFS.fiMode==='off')update({fiMode:engine()});toast('补帧上限 '+fps+' 帧');setTimeout(syncFiButton,50);return;}if(e.target.closest('.bs-fi-menu')&&!e.target.closest('[data-fi=toggle]'))return;toggle();});
    btn.addEventListener('keydown',e=>{if(e.target===btn&&(e.key==='Enter'||e.key===' ')){e.preventDefault();toggle();}});
    quality.before(btn);}
  syncFiButton();
}
function syncFiButton(){const btn=document.querySelector('.bs-fi-ctrl:not(.bs-sr-ctrl)');if(!btn)return;const on=PREFS.fiMode!=='off';btn.dataset.on=String(on);btn.querySelector('[data-fi=toggle]')?.setAttribute('data-on',String(on));btn.querySelectorAll('[data-fi-fps]').forEach(el=>el.dataset.on=String(on&&Number(el.dataset.fiFps)===Number(PREFS.fiFps||60)));btn.querySelectorAll('[data-fi-engine]').forEach(el=>el.dataset.on=String(on&&el.dataset.fiEngine===(PREFS.fiMode==='flow'?'flow':'rife')));btn.setAttribute('aria-pressed',String(on));btn.setAttribute('aria-label',on?'关闭补帧':'开启补帧');}

const originalVideoOpacity=new WeakMap(),originalHostPosition=new WeakMap();
function rememberVideo(video){if(!originalVideoOpacity.has(video))originalVideoOpacity.set(video,video.style.opacity);const host=video.parentElement;if(!originalHostPosition.has(host))originalHostPosition.set(host,host.style.position);return originalVideoOpacity.get(video);}
function restoreVideo(video,exclude){
  const active=[gpu,interpolator].filter(p=>p&&p!==exclude&&p.video===video&&!p.stopped);
  video.style.opacity=srCompare?.gpu?.video!==video&&active.some(p=>p.frames>0&&p.canvas.width>0&&p.canvas.style.visibility!=='hidden')?'0':originalVideoOpacity.get(video)||''; // 左右对比时原视频要露出来
  if(!active.length&&video.parentElement)video.parentElement.style.position=originalHostPosition.get(video.parentElement)||'';
}
/* Video enhancement runs as one WebGPU pipeline on one canvas, so super-resolution and frame generation can never
   fight over what is on screen:

     each decoded frame  → GPU copy (no CPU readback) → super-resolution once (Anime4K for anime, sharpened bicubic
                           for everything else) → block motion between this frame and the previous one
     each display frame  → warp the two upscaled frames along that motion to the moment being shown (frame
                           generation in the manner of Lossless Scaling, one source frame behind) → canvas

   The canvas stays up from its first frame until the enhancer stops; pausing and seeking only change what it draws. */
// Where between the previous source frame (0) and the newest one (1) the display is, one source frame behind.
function enhancePhase(now,previousTime,currentTime){
  const interval=currentTime-previousTime;if(!(interval>2&&interval<120))return 1;
  return Math.max(0,Math.min(1,(now-interval-previousTime)/interval));
}
/* Anime is told by the page's own data: bangumi seasons of type 番剧/国创, and videos filed under the animation,
   bangumi and guochuang zones or tagged as hand-drawn, MAD/MMD or virtual-idol work. */
const ANIME_ZONES=new Set([1,24,25,27,47,253,13,33,32,51,152,167,153,168,169,195,170]);
function animeFromVideoInfo(info){
  if(!info||typeof info!=='object')return false;
  if(info.seasonType!=null)return [1,4].includes(Number(info.seasonType));
  if(ANIME_ZONES.has(Number(info.tid))||ANIME_ZONES.has(Number(info.tidParent)))return true;
  return /动画|番剧|国创|动漫|MAD|AMV|MMD|手书|虚拟UP|VUP|二次元/i.test(String(info.tname||'')+' '+String(info.tags||''));
}
const animeCache=new Map();
async function videoIsAnime(){
  const model=PREFS.srModel||'auto';if(model==='anime')return true;if(model==='general')return false;
  const path=location.pathname,key=(path.match(/\/(?:video\/(BV[0-9A-Za-z]+|av\d+)|bangumi\/play\/((?:ep|ss)\d+))/)||[])[0]||path;
  if(animeCache.has(key))return animeCache.get(key);
  let anime=false;
  try{
    const state=window.__INITIAL_STATE__||{},nextData=window.__NEXT_DATA__?.props?.pageProps?.dehydratedState;
    const season=state.mediaInfo?.season_type??state.mediaInfo?.ssType??state.epInfo?.season_type;
    if(/\/bangumi\/play\//.test(path)){
      let type=season;
      if(type==null){const id=key.match(/(ep|ss)(\d+)/);if(id){const r=await fetch('https://api.bilibili.com/pgc/view/web/season?'+(id[1]==='ep'?'ep_id=':'season_id=')+id[2],{credentials:'include'});type=(await r.json())?.result?.type;}}
      anime=animeFromVideoInfo({seasonType:type??(nextData?1:null)});
    }else{
      let video=state.videoData;
      if(!video?.tid){const id=key.match(/BV[0-9A-Za-z]+|av\d+/)?.[0];if(id){const r=await fetch('https://api.bilibili.com/x/web-interface/view?'+(id.startsWith('BV')?'bvid=':'aid=')+id.replace(/^av/,''),{credentials:'include'});video=(await r.json())?.data;}}
      anime=animeFromVideoInfo({tid:video?.tid,tidParent:video?.tid_v2_parent??video?.tidv2_parent,tname:video?.tname||video?.tname_v2,tags:(state.tags||[]).map(t=>t.tag_name).join(' ')});
    }
  }catch{}
  animeCache.set(key,anime);return anime;
}
let aiLibrariesPromise;
function loadAiLibraries(){
  if(window['anime4k-webgpu'])return Promise.resolve();
  if(!aiLibrariesPromise)aiLibrariesPromise=new Promise((resolve,reject)=>{native('load-ai');const start=performance.now();const check=()=>{if(window['anime4k-webgpu'])resolve();else if(performance.now()-start>15000){aiLibrariesPromise=null;reject(Error('超分组件加载超时'));}else setTimeout(check,40);};check();});
  return aiLibrariesPromise;
}
// ---- 片源真实分辨率：有的视频文件是 1080p，画面其实是 540p 放大的。取画面中间 256×256（原始像素）做频谱，
// 看高频（0.55–0.95）比中频（0.2–0.4）低多少分贝：真清楚的画面低 7–14，放大来的、或者本来就糊的低 16–22。
// 返回 [分贝差, 亮度标准差]；标准差小于 12 是暗场或纯色，判断不了。
function detailDrop(L,n){
  let mean=0;for(let i=0;i<n*n;i++)mean+=L[i];mean/=n*n;let sd=0;for(let i=0;i<n*n;i++)sd+=(L[i]-mean)**2;sd=Math.sqrt(sd/(n*n));
  const re=new Float64Array(n*n),im=new Float64Array(n*n),win=new Float64Array(n);for(let i=0;i<n;i++)win[i]=.5-.5*Math.cos(2*Math.PI*i/(n-1));
  for(let y=0;y<n;y++)for(let x=0;x<n;x++)re[y*n+x]=(L[y*n+x]-mean)*win[x]*win[y];
  const bits=Math.log2(n),rev=new Uint32Array(n);for(let i=0;i<n;i++){let r=0;for(let b=0;b<bits;b++)r|=((i>>b)&1)<<(bits-1-b);rev[i]=r;}
  const cos=new Float64Array(n/2),sin=new Float64Array(n/2);for(let i=0;i<n/2;i++){cos[i]=Math.cos(2*Math.PI*i/n);sin[i]=-Math.sin(2*Math.PI*i/n);}
  const fft=(off,stride)=>{for(let i=0;i<n;i++){const j=rev[i];if(j>i){const a=off+i*stride,b=off+j*stride;let t=re[a];re[a]=re[b];re[b]=t;t=im[a];im[a]=im[b];im[b]=t;}}
    for(let size=2;size<=n;size*=2){const half=size/2,step=n/size;for(let st=0;st<n;st+=size)for(let k=0;k<half;k++){const a=off+(st+k)*stride,b=off+(st+k+half)*stride,c=cos[k*step],s=sin[k*step],tr=re[b]*c-im[b]*s,ti=re[b]*s+im[b]*c;re[b]=re[a]-tr;im[b]=im[a]-ti;re[a]+=tr;im[a]+=ti;}}};
  for(let y=0;y<n;y++)fft(y*n,1);for(let x=0;x<n;x++)fft(x,n);
  const B=32,sum=new Float64Array(B),cnt=new Float64Array(B),h=n/2;
  for(let y=0;y<n;y++){const ky=y<h?y:y-n;for(let x=0;x<n;x++){const kx=x<h?x:x-n,r=Math.max(Math.abs(kx),Math.abs(ky))/h,i=Math.floor(r*B);if(i>=B)continue;const p=re[y*n+x]**2+im[y*n+x]**2;sum[i]+=p;cnt[i]++;}}
  const band=(a,b)=>{let t=0,c=0;for(let i=0;i<B;i++){const r=(i+.5)/B;if(r>=a&&r<b&&cnt[i]){t+=10*Math.log10(sum[i]/cnt[i]+1e-9);c++;}}return t/c;};
  return [band(.55,.95)-band(.2,.4),sd];
}
// 分贝差的中位数换成「真实细节小几倍」：-15.5 以上算原样，-18.5 以上算小 1.5 倍，再低算小 2 倍（分不出 3 倍和 2 倍，宁可少缩）
const detailScale=drop=>drop>-15.5?1:drop>-18.5?1.5:2;
const ENHANCE_SHADERS={
  // Full-screen triangle shared by the render passes.
  vertex:`struct Out{@builtin(position) pos:vec4f,@location(0) uv:vec2f};
    @vertex fn vs(@builtin(vertex_index) i:u32)->Out{var p=array<vec2f,3>(vec2f(-1.,-1.),vec2f(3.,-1.),vec2f(-1.,3.));var o:Out;o.pos=vec4f(p[i],0.,1.);o.uv=vec2f((p[i].x+1.)*.5,(1.-p[i].y)*.5);return o;}`,
  // 缩到片源真实细节的大小：四个双线性采样平均，最多缩一半也不会出锯齿。u = (源宽, 源高, 目标宽, 目标高)
  shrink:`@group(0) @binding(0) var src:texture_2d<f32>;@group(0) @binding(1) var samp:sampler;@group(0) @binding(2) var<uniform> u:vec4f;
    @fragment fn fs(i:Out)->@location(0) vec4f{let d=.25/u.zw;return (textureSampleLevel(src,samp,i.uv+vec2f(-d.x,-d.y),0.)+textureSampleLevel(src,samp,i.uv+vec2f(d.x,-d.y),0.)+textureSampleLevel(src,samp,i.uv+vec2f(-d.x,d.y),0.)+textureSampleLevel(src,samp,i.uv+vec2f(d.x,d.y),0.))*.25;}`,
  // General upscaling: Catmull-Rom bicubic from nine bilinear taps, then contrast-adaptive sharpening that never
  // overshoots the local range (no halos).
  general:`@group(0) @binding(0) var src:texture_2d<f32>;@group(0) @binding(1) var samp:sampler;@group(0) @binding(2) var<uniform> u:vec4f;
    fn bicubic(uv:vec2f)->vec3f{let size=u.xy;let p=uv*size-.5;let f=fract(p);let base=floor(p)+.5;
      let w0=f*(-.5+f*(1.-.5*f));let w1=1.+f*f*(-2.5+1.5*f);let w2=f*(.5+f*(2.-1.5*f));let w3=f*f*(-.5+.5*f);
      let w12=w1+w2;let t0=(base-1.)/size;let t3=(base+2.)/size;let t12=(base+w2/w12)/size;
      var c=vec3f(0.);
      c+=textureSampleLevel(src,samp,vec2f(t0.x,t0.y),0.).rgb*w0.x*w0.y;c+=textureSampleLevel(src,samp,vec2f(t12.x,t0.y),0.).rgb*w12.x*w0.y;c+=textureSampleLevel(src,samp,vec2f(t3.x,t0.y),0.).rgb*w3.x*w0.y;
      c+=textureSampleLevel(src,samp,vec2f(t0.x,t12.y),0.).rgb*w0.x*w12.y;c+=textureSampleLevel(src,samp,vec2f(t12.x,t12.y),0.).rgb*w12.x*w12.y;c+=textureSampleLevel(src,samp,vec2f(t3.x,t12.y),0.).rgb*w3.x*w12.y;
      c+=textureSampleLevel(src,samp,vec2f(t0.x,t3.y),0.).rgb*w0.x*w3.y;c+=textureSampleLevel(src,samp,vec2f(t12.x,t3.y),0.).rgb*w12.x*w3.y;c+=textureSampleLevel(src,samp,vec2f(t3.x,t3.y),0.).rgb*w3.x*w3.y;
      return c;}
    @fragment fn fs(@location(0) uv:vec2f)->@location(0) vec4f{
      let px=1./u.xy;let c=bicubic(uv);
      let n=textureSampleLevel(src,samp,uv+vec2f(0.,-px.y),0.).rgb;let s=textureSampleLevel(src,samp,uv+vec2f(0.,px.y),0.).rgb;
      let e=textureSampleLevel(src,samp,uv+vec2f(px.x,0.),0.).rgb;let w=textureSampleLevel(src,samp,uv+vec2f(-px.x,0.),0.).rgb;
      let lo=min(min(min(n,s),min(e,w)),c);let hi=max(max(max(n,s),max(e,w)),c);
      let amount=u.z*sqrt(clamp(min(lo,1.-hi)/max(hi,vec3f(.001)),vec3f(0.),vec3f(1.)));
      let sharp=c+(c-(n+s+e+w)*.25)*amount*2.;
      return vec4f(clamp(sharp,lo,hi),1.);}`,
  // Block motion: for each block of the newest frame, the offset d with  newest(x) ≈ previous(x + d), in source pixels.
  // A coarse pass searches widely on 32 px blocks; the fine pass refines 16 px blocks from the coarse neighbours.
  motion:`@group(0) @binding(0) var a:texture_2d<f32>;@group(0) @binding(1) var b:texture_2d<f32>;@group(0) @binding(2) var samp:sampler;
    @group(0) @binding(3) var coarseIn:texture_2d<f32>;@group(0) @binding(4) var outField:texture_storage_2d<rgba16float,write>;@group(0) @binding(5) var<uniform> u:vec4f;
    fn luma(t:texture_2d<f32>,p:vec2f)->f32{return dot(textureSampleLevel(t,samp,p/u.xy,0.).rgb,vec3f(.299,.587,.114));}
    fn cost(center:vec2f,size:f32,d:vec2f)->f32{var s=0.;let step=size/6.;
      for(var y=0;y<6;y++){for(var x=0;x<6;x++){let o=center+(vec2f(f32(x),f32(y))-2.5)*step;s+=abs(luma(b,o)-luma(a,o+d));}}
      return s/36.+length(d)*.0004;}
    @compute @workgroup_size(8,8) fn coarse(@builtin(global_invocation_id) id:vec3u){
      let dims=textureDimensions(outField);if(id.x>=dims.x||id.y>=dims.y){return;}
      let center=(vec2f(id.xy)+.5)*32.;var best=vec2f(0.);var bestCost=cost(center,32.,best);
      for(var y=-8;y<=8;y++){for(var x=-8;x<=8;x++){let d=vec2f(f32(x),f32(y))*8.;let c=cost(center,32.,d);if(c<bestCost){bestCost=c;best=d;}}}
      let still=cost(center,32.,vec2f(0.));if(bestCost>still-.004){best=vec2f(0.);bestCost=still;}
      textureStore(outField,id.xy,vec4f(best,bestCost,1.));}
    @compute @workgroup_size(8,8) fn fine(@builtin(global_invocation_id) id:vec3u){
      let dims=textureDimensions(outField);if(id.x>=dims.x||id.y>=dims.y){return;}
      let center=(vec2f(id.xy)+.5)*16.;let cdims=vec2i(textureDimensions(coarseIn));let cid=vec2i(id.xy/2u);
      var mean=vec2f(0.);for(var y=-1;y<=1;y++){for(var x=-1;x<=1;x++){mean+=textureLoad(coarseIn,clamp(cid+vec2i(x,y),vec2i(0),cdims-1),0).xy;}}mean/=9.;
      var best=vec2f(0.);var bestCost=cost(center,16.,best)+length(mean)*.004;
      for(var y=-1;y<=1;y++){for(var x=-1;x<=1;x++){let q=clamp(cid+vec2i(x,y),vec2i(0),cdims-1);let d=textureLoad(coarseIn,q,0).xy;let c=cost(center,16.,d)+length(d-mean)*.004;if(c<bestCost){bestCost=c;best=d;}}}
      for(var r=0;r<2;r++){let stepSize=select(1.,4.,r==0);let around=best;
        for(var y=-2;y<=2;y++){for(var x=-2;x<=2;x++){let d=around+vec2f(f32(x),f32(y))*stepSize;let c=cost(center,16.,d)+length(d-mean)*.004;if(c<bestCost){bestCost=c;best=d;}}}}
      let still=cost(center,16.,vec2f(0.));if(bestCost>still-.003){best=vec2f(0.);bestCost=still;}
      textureStore(outField,id.xy,vec4f(best,bestCost,1.));}`,
  // Frame generation: both frames move along the motion to the shown moment and are blended; where the match is poor
  // (occlusion, scene change) the nearer real frame is shown instead of a guess.
  present:`@group(0) @binding(0) var ua:texture_2d<f32>;@group(0) @binding(1) var ub:texture_2d<f32>;@group(0) @binding(2) var field:texture_2d<f32>;
    @group(0) @binding(3) var samp:sampler;@group(0) @binding(4) var<uniform> u:vec4f;
    @fragment fn fs(@location(0) uv:vec2f)->@location(0) vec4f{
      let t=u.z;let b=textureSampleLevel(ub,samp,uv,0.);
      if(u.w<.5||t>=.999){return vec4f(b.rgb,1.);}
      let a=textureSampleLevel(ua,samp,uv,0.);if(t<=.001){return vec4f(a.rgb,1.);}
      let m=textureSampleLevel(field,samp,uv,0.);let d=m.xy/u.xy;
      let wa=textureSampleLevel(ua,samp,uv+t*d,0.).rgb;let wb=textureSampleLevel(ub,samp,uv-(1.-t)*d,0.).rgb;
      let warped=mix(wa,wb,t);let nearest=select(b.rgb,a.rgb,t<.5);
      let trust=(1.-smoothstep(.03,.09,m.z))*(1.-smoothstep(.05,.16,length(wa-wb)));
      return vec4f(mix(nearest,warped,trust),1.);}`
};
// GPU work waits about a second after a video's first frame and then for an idle moment (at most another second): the
// device request and shader compilation never compete with the start of playback.
const ENHANCE_SETTLE_MS=1000,ENHANCE_IDLE_MS=1000;
// ---- RIFE 预生成补帧 ----
// 画面和声音一起晚 RIFE_DELAY 秒：视频照常解码，每来一张真画面就和上一张配对，用 RIFE（assets/rife-webgpu.js）提前把屏幕要显示的中间帧算好，
// 放在显存里排队；屏幕刷新时取最接近「现在 − RIFE_DELAY」的那张。只占显存，不写磁盘，关视频、关软件就释放。
const RIFE_DELAY=.35,AI_BASE='https://s1.hdslb.com/__bili_space_ai__/';
let rifeScript=null,rifeWeights=null,ravuScript=null;
// RAVU（LGPL，单独一个文件 assets/ravu-webgpu.js）：通用超分
function loadRavu(){if(window.BiliRavu)return Promise.resolve();if(!ravuScript)ravuScript=new Promise((resolve,reject)=>{const s=document.createElement('script');s.src=AI_BASE+'ravu-webgpu.js';s.onload=()=>window.BiliRavu?resolve():reject(Error('RAVU 没有加载'));s.onerror=()=>{ravuScript=null;reject(Error('RAVU 加载失败'));};(document.head||document.documentElement).append(s);});return ravuScript;}
function loadRifeScript(){if(window.BiliRife)return Promise.resolve();
  if(!rifeScript)rifeScript=new Promise((resolve,reject)=>{const s=document.createElement('script');s.src=AI_BASE+'rife-webgpu.js';s.onload=()=>window.BiliRife?resolve():reject(Error('RIFE 脚本没有加载'));s.onerror=()=>{rifeScript=null;reject(Error('RIFE 脚本加载失败'));};(document.head||document.documentElement).append(s);});
  return rifeScript;}
async function loadRife(device){
  await loadRifeScript();
  if(!rifeWeights)rifeWeights=Promise.all([fetch(AI_BASE+'rife-v4.25-lite.f16.bin').then(r=>{if(!r.ok)throw Error('RIFE 权重读不到');return r.arrayBuffer();}),fetch(AI_BASE+'rife-v4.25-lite.json').then(r=>r.json())]).catch(e=>{rifeWeights=null;throw e;});
  const [weights,manifest]=await rifeWeights;return window.BiliRife.create(device,weights,manifest);
}
class VideoEnhancer {
  constructor(video){
    if(!navigator.gpu)throw Error('需要 WebGPU 显卡支持');
    this.video=video;this.frames=0;this.generated=0;this.sourceFrames=0;this.stopped=false;this.shown=false;
    this.sr=ownSr();this.fi=PREFS.fiMode!=='off';this.anime=null;this.slots=[];this.current=-1;this.history=0;
    // Texture sets are numbered. The canvas covers the video only when it draws with a set whose first frame came back
    // from the device without errors.
    this.builds=0;this.confirmed=-1;this.presented=-1;this.revealing=false;
    rememberVideo(video);this.parent=video.parentElement;
    this.canvas=document.createElement('canvas');this.canvas.className='bs-gpu-canvas bs-enhance-canvas';this.canvas.style.visibility='hidden';
    if(getComputedStyle(this.parent).position==='static')this.parent.style.position='relative';this.parent.append(this.canvas);
    this.onFrame=this.onFrame.bind(this);this.onDisplay=this.onDisplay.bind(this);
    // 点推荐视频时 B 站在同一个 <video> 里换片源：旧的补帧/超分画布停在黑帧上、原视频又被藏着，看起来就是播放不了，要刷新才好。换源就整个重建。
    // 重建期间先露出原视频，新画布画好第一帧再盖上。
    this.onReset=()=>{if(this.stopped)return;this.conceal();setTimeout(()=>{if(!this.stopped&&gpu===this)startEnhancer();},0);};video.addEventListener('emptied',this.onReset);
    // Pausing between generated frames would leave an in-between picture on screen; show the real frame instead.
    this.onPause=()=>{if(this.stopped)return;
      // AI 补帧时画面比视频晚 RIFE_DELAY：暂停时切掉延迟线里那段余音，把视频退回到屏幕上看到的那一帧，继续播放时接得上
      if(this.aiActive){audioGate(this.video,false);const back=this.aiShownMedia;if(back!=null&&back<this.video.currentTime&&this.video.currentTime-back<1)try{this.video.currentTime=back;}catch{}}
      if(this.interpolating&&this.current>=0){try{this.present(1);}catch(e){this.fail(e?.message||String(e));return;}}this.resync();};
    video.addEventListener('pause',this.onPause);
    // Pausing, a stall and a new speed move the player's clock against the display's, by the pause or by the time played
    // times the change in speed: the mapping starts afresh on each, and again on play, since a frame delivered while paused
    // (a seek) was timed against a stopped clock.
    this.resync=this.resync.bind(this);for(const type of ['play','playing','ratechange'])video.addEventListener(type,this.resync);
    this.begin=()=>{if(this.started||this.stopped)return;this.started=true;this.start().catch(e=>this.fail(e?.message||String(e)));};
    // The player delivers a real frame first. A video that has only just started keeps its first second to itself; one
    // that has been playing for a while (settings changed, original size left) starts at the next idle moment.
    const settle=delay=>{this.settleTimer=setTimeout(()=>{this.settleTimer=0;if(this.stopped)return;
      if(typeof requestIdleCallback==='function')this.idleHandle=requestIdleCallback(this.begin,{timeout:ENHANCE_IDLE_MS});else this.begin();},delay);};
    if(video.readyState>=2)settle(video.currentTime<1?ENHANCE_SETTLE_MS:0);
    else this.frameHandle=video.requestVideoFrameCallback(()=>{this.frameHandle=null;if(!this.stopped)settle(ENHANCE_SETTLE_MS);});
  }
  async start(){
    if(this.sr){this.anime=await Promise.race([videoIsAnime(),new Promise(r=>setTimeout(()=>r(false),1500))]);if(this.anime)await loadAiLibraries();else await Promise.race([loadRavu().catch(()=>{}),new Promise(r=>setTimeout(r,3000))]);}
    if(this.stopped)return;
    const adapter=await navigator.gpu.requestAdapter({powerPreference:'high-performance'});if(!adapter)throw Error('找不到 WebGPU 显卡');
    if(this.stopped)return;
    // RIFE 在 1080P 下单个缓冲区超过默认的 128 MB，补帧时按显卡的上限申请
    const d=this.device=await adapter.requestDevice(this.fi&&adapter.limits?.maxStorageBufferBindingSize?{requiredLimits:{maxStorageBufferBindingSize:adapter.limits.maxStorageBufferBindingSize,maxBufferSize:adapter.limits.maxBufferSize},requiredFeatures:adapter.features?.has?.('timestamp-query')?['timestamp-query']:[]}:undefined);if(this.stopped){d.destroy();return;}
    // A lost device, or an error no scope captured, ends enhancement at once: the native video comes back with one notice.
    d.addEventListener?.('uncapturederror',e=>{e.preventDefault?.();if(!this.stopped)this.fail(e.error?.message||String(e.error));});
    d.lost?.then(info=>{if(!this.stopped)this.fail('显卡已重置：'+(info?.message||info?.reason||''));});
    this.scopes=typeof d.pushErrorScope==='function'&&typeof d.popErrorScope==='function';
    this.context=this.canvas.getContext('webgpu');if(!this.context)throw Error('WebGPU 画布不可用');
    this.format=navigator.gpu.getPreferredCanvasFormat();this.context.configure({device:d,format:this.format,alphaMode:'opaque'});
    this.sampler=d.createSampler({magFilter:'linear',minFilter:'linear',addressModeU:'clamp-to-edge',addressModeV:'clamp-to-edge'});
    this.uniform=d.createBuffer({size:16,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});
    this.presentUniform=d.createBuffer({size:16,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});
    // Pipelines compile off the GPU process's main thread where the browser offers it (a synchronous compile there makes the
    // playing video drop frames), and only the ones this enhancer uses: general upscaling for non-anime super-resolution,
    // motion search for frame generation. All of them exist before the canvas can cover the video.
    const render=(code,format)=>{const module=d.createShaderModule({code:ENHANCE_SHADERS.vertex+code}),
      descriptor={layout:'auto',vertex:{module,entryPoint:'vs'},fragment:{module,entryPoint:'fs',targets:[{format}]},primitive:{topology:'triangle-list'}};
      return typeof d.createRenderPipelineAsync==='function'?d.createRenderPipelineAsync(descriptor):d.createRenderPipeline(descriptor);};
    const motion=this.fi?d.createShaderModule({code:ENHANCE_SHADERS.motion}):null,compute=entryPoint=>{const descriptor={layout:'auto',compute:{module:motion,entryPoint}};
      return typeof d.createComputePipelineAsync==='function'?d.createComputePipelineAsync(descriptor):d.createComputePipeline(descriptor);};
    if(this.sr&&!this.anime&&window.BiliRavu)try{this.ravu=window.BiliRavu.create(d);}catch(e){diagnostic('RAVU 不可用，改用普通放大：'+e.message);}
    this.shrinkUniform=d.createBuffer({size:16,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});this.blitUniform=d.createBuffer({size:16,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});d.queue.writeBuffer(this.blitUniform,0,new Float32Array([1,1,0,0]));
    if(this.fi)this.blitPipeline=await render(ENHANCE_SHADERS.present,'rgba16float');
    [this.presentPipeline,this.generalPipeline,this.coarsePipeline,this.finePipeline,this.shrinkPipeline]=await Promise.all([render(ENHANCE_SHADERS.present,this.format),
      this.sr&&!this.anime?render(ENHANCE_SHADERS.general,'rgba16float'):null,this.fi?compute('coarse'):null,this.fi?compute('fine'):null,this.sr?render(ENHANCE_SHADERS.shrink,'rgba16float'):null]);
    if(this.stopped)return;
    // RIFE 在后台加载；加载好之前、加载失败、或者显卡算不过来时，补帧用光流（块匹配）。选了「光流」就不加载 RIFE
    if(this.fi&&PREFS.fiMode!=='flow')loadRife(d).then(r=>{if(!this.stopped&&this.device===d)this.rife=r;}).catch(e=>{this.rifeError=e.message;diagnostic('RIFE 补帧不可用，改用普通补帧：'+e.message);});
    this.frameHandle=this.video.requestVideoFrameCallback(this.onFrame);
    if(this.fi)this.raf=requestAnimationFrame(this.onDisplay);
    this.setStatus(this.sr?(this.anime?'超分：动画模型（Anime4K）':'超分：通用模型')+' · 等待视频帧':'补帧已就绪，等待视频帧');
  }
  // Source size and output size; output follows what the player actually shows, capped near 4 megapixels.
  plan(){
    const w=this.video.videoWidth,h=this.video.videoHeight;if(!w||!h)return null;
    let factor=1,inW=w,inH=h;
    if(this.sr){
      if(w*h>1920*1080)return {w,h,inW,inH,outW:w,outH:h,upscale:false,key:w+'x'+h+'@native'};
      // 文件是 1080p、画面其实是 540p 放大来的：先缩回真实细节的大小，再从那里放大（detail 由 measureDetail 测出来）
      const e=this.detail||1;if(e>1){inW=Math.max(2,Math.round(w/e/2)*2);inH=Math.max(2,Math.round(h/e/2)*2);}
      const box=this.video.getBoundingClientRect(),dpr=Math.min(devicePixelRatio||1,2),shown=Math.max(box.width*dpr/inW,box.height*dpr/inH);
      factor=Math.min((Number(PREFS.srScale)||2)*e,Math.max(1,shown),Math.sqrt(4.2e6/(inW*inH)));if(factor<1.05)factor=1;
      // 动画模型：质量模式下 540P 及以下用 Anime4K 的 ModeA（先修复压缩模糊，再放大，最吃显卡），直接放大到播放器大小（最多 4 倍）；其余用 CNNx2VL 固定放大 2 倍（UL 太重，画质差别很小）
      const restore=this.anime&&PREFS.srMode==='quality'&&inW*inH<=960*540;
      if(this.anime)factor=restore?Math.max(1.25,Math.min(4,shown)):2;
      // 通用模型用 RAVU：固定放大 2 倍，要放大到 3 倍以上（并且不超过约 840 万像素）时连做两次放大 4 倍
      else if(this.ravu&&factor>1)factor=shown>=3&&inW*inH*16<=8.4e6?4:2;
      if(factor===1){inW=w;inH=h;}}
    const restore=this.sr&&this.anime&&PREFS.srMode==='quality'&&inW*inH<=960*540;
    return {w,h,inW,inH,outW:Math.round(inW*factor),outH:Math.round(inH*factor),upscale:this.sr&&factor>1,restore,key:w+'x'+h+'/'+inW+'@'+factor.toFixed(2)+(restore?'r':'')};
  }
  build(plan){
    this.releaseSlots();this.builds++;const d=this.device,{w,h,outW,outH}=plan;this.plan_=plan;
    const usage=GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST|GPUTextureUsage.COPY_SRC|GPUTextureUsage.RENDER_ATTACHMENT;
    this.aiDrop();
    for(let i=0;i<3;i++){
      const src=d.createTexture({size:[w,h],format:'rgba16float',usage});let up=src,anime=null,low=null,shrink=null,mid=null;
      const inW=plan.inW||w,inH=plan.inH||h;
      if(plan.upscale&&(inW!==w||inH!==h)&&this.shrinkPipeline){low=d.createTexture({size:[inW,inH],format:'rgba16float',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.RENDER_ATTACHMENT});
        shrink=d.createBindGroup({layout:this.shrinkPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:src.createView()},{binding:1,resource:this.sampler},{binding:2,resource:{buffer:this.shrinkUniform}}]});}
      if(plan.upscale&&this.anime){const lib=window['anime4k-webgpu'];
        anime=plan.restore&&lib.ModeA?new lib.ModeA({device:d,inputTexture:low||src,nativeDimensions:{width:inW,height:inH},targetDimensions:{width:outW,height:outH}}):new (PREFS.srMode==='quality'?lib.CNNx2VL:lib.CNNx2M)({device:d,inputTexture:low||src});up=anime.getOutputTexture();}
      else if(plan.upscale){up=d.createTexture({size:[outW,outH],format:'rgba16float',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.STORAGE_BINDING});
        if(this.ravu&&outW>=(plan.inW||w)*4)mid=d.createTexture({size:[(plan.inW||w)*2,(plan.inH||h)*2],format:'rgba16float',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.STORAGE_BINDING});}
      this.slots.push({src,up,anime,low,shrink,mid,time:0,media:0});
    }
    if(this.slots[0].low)d.queue.writeBuffer(this.shrinkUniform,0,new Float32Array([w,h,plan.inW,plan.inH]));
    if(plan.upscale&&!this.anime){d.queue.writeBuffer(this.uniform,0,new Float32Array([plan.inW||w,plan.inH||h,PREFS.srMode==='quality'?1.:.7,0]));
      for(const slot of this.slots)slot.general=d.createBindGroup({layout:this.generalPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:(slot.low||slot.src).createView()},{binding:1,resource:this.sampler},{binding:2,resource:{buffer:this.uniform}}]});}
    const fieldUsage=GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.STORAGE_BINDING;
    // Three frames and the motion into each: the display runs 1.5 source frames behind, so an early or late frame still
    // falls inside a pair that can be interpolated. The present pass reads a motion field even without frame generation.
    this.fields=[0,1,2].map(()=>d.createTexture({size:[Math.ceil(w/16),Math.ceil(h/16)],format:'rgba16float',usage:fieldUsage}));this.field=this.fields[0];
    if(this.fi&&this.coarsePipeline){
      this.coarse=d.createTexture({size:[Math.ceil(w/32),Math.ceil(h/32)],format:'rgba16float',usage:fieldUsage});
      this.motionUniform=this.motionUniform||d.createBuffer({size:16,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});d.queue.writeBuffer(this.motionUniform,0,new Float32Array([w,h,0,0]));
      // Motion is always measured from the slot just written (b) back to the other one (a).
      this.motionGroups=[0,1,2].map(i=>{const b=this.slots[i].src.createView(),a=this.slots[(i+2)%3].src.createView();const entries=(pipeline,coarseIn,out)=>d.createBindGroup({layout:pipeline.getBindGroupLayout(0),entries:[{binding:0,resource:a},{binding:1,resource:b},{binding:2,resource:this.sampler},...(coarseIn?[{binding:3,resource:coarseIn.createView()}]:[]),{binding:4,resource:out.createView()},{binding:5,resource:{buffer:this.motionUniform}}]});
        return {coarse:entries(this.coarsePipeline,null,this.coarse),fine:entries(this.finePipeline,this.coarse,this.fields[i])};});
    }
    this.presentGroups=[0,1,2].map(i=>d.createBindGroup({layout:this.presentPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:this.slots[(i+2)%3].up.createView()},{binding:1,resource:this.slots[i].up.createView()},{binding:2,resource:this.fields[i].createView()},{binding:3,resource:this.sampler},{binding:4,resource:{buffer:this.presentUniform}}]}));
    const real=this.slots[0].up;this.canvas.width=real?.width||outW;this.canvas.height=real?.height||outH;this.current=-1;this.history=0;
  }
  releaseSlots(){
    for(const slot of this.slots){if(slot.anime){const seen=new Set(),visit=o=>{if(!o||typeof o!=='object'||seen.has(o))return;seen.add(o);if(typeof o.destroy==='function'&&typeof o.createView==='function'){if(o!==slot.src)o.destroy();return;}if(Array.isArray(o))o.forEach(visit);else for(const [k,v] of Object.entries(o))if(k!=='device')visit(v);};visit(slot.anime);}else if(slot.up!==slot.src)slot.up.destroy();slot.low?.destroy();slot.mid?.destroy();slot.src.destroy();}
    this.slots=[];this.coarse?.destroy();this.fields?.forEach(f=>f.destroy());this.coarse=this.field=this.fields=null;
  }
  onFrame(now,meta){
    if(this.stopped)return;
    try{
      this.frameHandle=this.video.requestVideoFrameCallback(this.onFrame);
      if(!this.video.isConnected){this.stop();scheduleScan();return;}
      const plan=this.plan();
      // 真实分辨率测稳了（连续 3 次一样）以后改成每 10 秒查一次：每次在主线程上算 25 毫秒左右的频谱
      if(this.sr&&now-(this.lastMeasure??-1e9)>((this.detailVote?.n||0)>=3?10000:2500)){this.lastMeasure=now;setTimeout(()=>{if(!this.stopped)this.measureDetail();},0);}
      // Nothing to enhance (no picture, or neither upscaling nor frame generation needed): the native video shows.
      if(!plan||(!this.fi&&!plan.upscale)){this.conceal();return;}
      const d=this.device,rebuilt=!this.plan_||plan.key!==this.plan_.key;
      // New textures, and the first frame drawn with them, can fail on the GPU after the calls have returned. Their errors
      // are captured for this frame and the canvas covers the video only after a clean result; a new source size (quality
      // switch) shows the native video again until then.
      const check=this.scopes&&!this.revealing&&(rebuilt||this.confirmed!==this.builds);
      if(check){d.pushErrorScope('out-of-memory');d.pushErrorScope('validation');}
      try{
        if(rebuilt){if(this.plan_&&(this.plan_.w!==plan.w||this.plan_.h!==plan.h))this.conceal();this.build(plan);}
        const next=this.current<0?0:(this.current+1)%3,slot=this.slots[next],raw=meta?.mediaTime??this.video.currentTime,shown=meta?.expectedDisplayTime??now;
        const previous=this.current<0?null:this.slots[this.current],rawGap=previous?raw-(previous.raw??previous.media):0,maxGap=this.maxGap(now);
        // 跳过重复帧以后，真画面出现的时间跟着屏幕刷新走，不均匀：24 帧放在 60 帧文件里是 50、33、50、33 毫秒交替（3:2）。
        // 按最近十几张真画面算出真正的间隔，把时间排匀了再补帧，不然动作一快一慢。和实际时间差太多（拖动、卡顿）就不排。
        let media=raw;
        if(!previous||rawGap<=0||rawGap>.25||this.video.seeking)this.rawTimes=[];
        else{const list=this.rawTimes||(this.rawTimes=[]);
          if(now-(this.lastRepeat??-1e9)<1500&&list.length>=5){const cadence=(list[list.length-1]-list[0])/(list.length-1),predicted=previous.media+cadence;
            if(cadence>.004&&cadence<maxGap&&Math.abs(raw-predicted)<cadence*.6)media=predicted+(raw-predicted)*.15;}}
        (this.rawTimes||(this.rawTimes=[])).push(raw);if(this.rawTimes.length>13)this.rawTimes.shift();
        // Seeking, a stall or a backwards jump starts a fresh pair instead of generating frames across the gap.
        const gap=previous?media-previous.media:0;
        if(!previous||gap<=0||gap>.25||this.video.seeking){this.history=0;this.anchor=null;}
        else if(gap<maxGap){(this.sourceGaps||(this.sourceGaps=[])).push(gap);if(this.sourceGaps.length>30)this.sourceGaps.shift();}
        // 切清晰度的那一下，视频报的新尺寸和送来的这一帧可能对不上：跳过这一帧，不要把整个增强关掉
        if(meta?.width&&meta?.height&&(meta.width<plan.w||meta.height<plan.h))return;
        d.queue.copyExternalImageToTexture({source:this.video},{texture:slot.src},[plan.w,plan.h]);
        const encoder=d.createCommandEncoder();
        if(plan.upscale&&slot.low){const pass=encoder.beginRenderPass({colorAttachments:[{view:slot.low.createView(),loadOp:'clear',storeOp:'store',clearValue:{r:0,g:0,b:0,a:1}}]});pass.setPipeline(this.shrinkPipeline);pass.setBindGroup(0,slot.shrink);pass.draw(3);pass.end();}
        if(plan.upscale&&!slot.anime&&this.ravu){const input=slot.low||slot.src,iw=plan.inW||plan.w,ih=plan.inH||plan.h;if(slot.mid){this.ravu.pass(encoder,input,slot.mid,iw,ih);this.ravu.pass(encoder,slot.mid,slot.up,iw*2,ih*2);}else this.ravu.pass(encoder,input,slot.up,iw,ih);}
        else if(plan.upscale){if(slot.anime)slot.anime.pass(encoder);else{const pass=encoder.beginRenderPass({colorAttachments:[{view:slot.up.createView(),loadOp:'clear',storeOp:'store',clearValue:{r:0,g:0,b:0,a:1}}]});pass.setPipeline(this.generalPipeline);pass.setBindGroup(0,slot.general);pass.draw(3);pass.end();}}
        // Frames are generated only when the screen really shows more outputs than the source has frames: a 120 cap on a
        // 60 Hz display shows 60 fps content as it is.
        // AI（RIFE）在跑就用 AI；没加载好、选了「光流」、或者这个视频算不过来时，用块匹配的光流补帧。
        // 只在屏幕上的输出确实比片源多（间隔长出一成以上）时才补：120 上限的 60 Hz 屏上，60 帧视频原样显示
        const ai=this.aiOn(plan);
        const interpolate=this.fi&&!ai&&!this.aiActive&&!!this.coarsePipeline&&this.history>0&&gap>0&&gap<maxGap&&gap*1000/this.outputInterval()>(this.video.playbackRate||1)*1.1;
        if(interpolate){const groups=this.motionGroups[next];
          const c=encoder.beginComputePass();c.setPipeline(this.coarsePipeline);c.setBindGroup(0,groups.coarse);c.dispatchWorkgroups(Math.ceil(this.coarse.width/8),Math.ceil(this.coarse.height/8));
          c.setPipeline(this.finePipeline);c.setBindGroup(0,groups.fine);c.dispatchWorkgroups(Math.ceil(this.field.width/8),Math.ceil(this.field.height/8));c.end();}
        d.queue.submit([encoder.finish()]);
        // AI 补帧接在超分后面：超分开着时，拿超分后的画面来补
        if(ai)this.aiFrame(slot,media,gap);
        // Display times are snapped to the screen's refresh; media times are exact. Map one to the other with a slowly
        // corrected offset so generated frames advance evenly.
        const offset=media-shown*(this.video.playbackRate||1)/1000;this.clockOffset=this.history===0||this.clockOffset==null?offset:this.clockOffset+(offset-this.clockOffset)*.08;
        slot.time=shown;slot.media=media;slot.raw=raw;this.current=next;this.history=Math.min(3,this.history+1);this.sourceFrames++;
        // Without frame generation (or while paused) each source frame is shown as it arrives.
        this.interpolating=interpolate||ai;
        if(!ai||this.video.paused||rebuilt||!this.aiQueue?.length)this.present(1);
      }finally{if(check)this.confirm();}
    }catch(e){this.fail(e?.message||String(e));}
  }
  onDisplay(now){
    if(this.stopped)return;this.raf=requestAnimationFrame(this.onDisplay);
    // The display's refresh interval comes from the spacing of recent callbacks (two seconds at 60 Hz), measured whether or
    // not frames are generated.
    const since=now-this.lastDisplay;this.lastDisplay=now;
    if(since>1&&since<100){(this.refreshes||(this.refreshes=[])).push(since);if(this.refreshes.length>120)this.refreshes.shift();}
    if(this.aiActive&&this.aiOn(this.plan_)){this.aiDisplay(now);return;}
    if(!this.interpolating||this.current<0||this.video.paused||document.hidden)return;
    try{
      // Cap at the chosen rate: on a fast display whole refreshes are skipped evenly, exactly as many as outputInterval plans
      // for (half a refresh of slack). Until the display has been measured, an output waits most of the cap's interval.
      const refresh=VideoEnhancer.steady(this.refreshes),interval=this.outputInterval(refresh);
      if(now-(this.lastPresent||0)<(refresh?interval-refresh/2:interval*.8))return;this.lastPresent=now;
      if(this.history<2){this.present(1,this.current);return;}
      const newest=this.current,b=this.slots[newest],a=this.slots[(newest+2)%3],dur=b.media-a.media;
      if(!(dur>.002&&dur<this.maxGap(now))){this.present(1,newest);return;}
      const rate=this.video.playbackRate||1,target=now*rate/1000+(this.clockOffset||0)-1.5*dur;
      let pair=newest;if(target<a.media&&this.history>=3)pair=(newest+2)%3;
      const nb=this.slots[pair],na=this.slots[(pair+2)%3],span=Math.max(.001,nb.media-na.media);
      this.present(this.phaseAt((target-na.media)/span,span,interval*rate/1000),pair);
    }catch(e){this.fail(e?.message||String(e));}
  }
  // Time between drawn outputs: the measured refresh times the whole number of refreshes the cap allows, which onDisplay
  // waits for. At least one, and a cap may be passed by up to a quarter: 120 on a 144 Hz display, or 60 on a 75 Hz one,
  // draws every refresh. The cap itself until the display has been measured.
  outputInterval(refresh=VideoEnhancer.steady(this.refreshes)){
    const cap=1000/(Number(PREFS.fiFps)||120);if(!refresh)return cap;
    // 每隔几次刷新画一张：输出最多可以超过上限一半。120 上限在 165、170、180 Hz 屏上每次刷新都画，而不是隔一次只画 82.5；
    // 240 Hz 画 120，60 Hz 画 60；60 上限在 144 Hz 屏上画 72。
    return refresh*Math.max(1,Math.ceil(cap/refresh/1.5-.01));
  }
  // The phase to draw between two real frames, given the unclamped time phase `raw`, the pair's media span and the media
  // time one output covers (`step`). Every output advances by the same step, so motion stays even whatever the ratio of
  // output to source rate. When that ratio is a small whole-number fraction (60→120 and 30→120 are 2 and 4 outputs per
  // frame, 24→60 is 5 outputs per 2 frames), outputs are held on that lattice: one constant time shift of under half an
  // output puts every few outputs exactly on a real frame, which is then drawn unmodified, and the in-between outputs stay
  // evenly spaced. Other ratios (25 or 30 fps at 144, 25 at 120) keep the exact time phase; an output within a tenth of a
  // step of a real frame shows that frame.
  // Whole-number cadences are within 0.1% of the fraction (29.97 or 59.94 against 120) and the measured intervals within
  // about 0.2% of the truth, so 0.7% holds them. The common ratios that are not whole-number cadences are at least 1% off
  // (25 fps at 240 Hz, 24 or 25 at 165, 24 at 170): on a lattice they would slip an output several times a second.
  phaseAt(raw,span,step){
    const frame=VideoEnhancer.steady(this.sourceGaps)||span,ratio=frame/step;
    let per=0;for(const q of [1,2]){const p=Math.round(ratio*q);if(p>=2&&Math.abs(ratio*q/p-1)<=.007){per=p;break;}}
    if(per!==this.lattice){this.lattice=per;this.anchor=null;}
    if(!per){const phase=Math.max(0,Math.min(1,raw)),real=Math.round(phase);return Math.abs(phase-real)<.1*step/span?real:phase;}
    // Lattice units in this pair (twice as many when the player dropped the frame between the two).
    const units=per*Math.max(1,Math.round(span/frame)),at=raw*units;
    let whole=Math.round(at+(this.anchor??0));
    // The shift stays put while the clocks agree; it moves only when they have drifted a quarter unit off the lattice
    // (29.97 fps at 120 slips one output every few seconds, like a display showing it natively).
    if(this.anchor==null||Math.abs(at+this.anchor-whole)>.25){this.anchor=Math.round(at)-at;whole=Math.round(at);}
    return Math.max(0,Math.min(1,whole/units));
  }
  // The next source frame starts a fresh pair and takes the clock offset as it is, as after a seek. Easing the old offset in
  // took seconds without generated frames: about three after a ten-second pause, and after a speed change the offset is off
  // by the whole time played times the change.
  // 每 2.5 秒在空闲时量一次画面真实细节（只管 1080p 及以下的文件），最近 5 次取中位数，连续 3 次结果一样才换，免得来回重建
  measureDetail(){
    if(this.noDetail||!this.sr||this.video.paused)return;const v=this.video,w=v.videoWidth,h=v.videoHeight,n=256;
    if(!w||!h||w<n||h<n||w*h>1920*1080)return;
    if(this.detailSize!==w+'x'+h){this.detailSize=w+'x'+h;this.detailDrops=[];this.detailVote=null;this.detail=1;}
    try{const c=this.detailCanvas||(this.detailCanvas=Object.assign(document.createElement('canvas'),{width:n,height:n})),g=this.detailCtx||(this.detailCtx=c.getContext('2d',{willReadFrequently:true}));
      g.drawImage(v,(w-n)>>1,(h-n)>>1,n,n,0,0,n,n);const px=g.getImageData(0,0,n,n).data,L=new Float32Array(n*n);
      for(let i=0;i<n*n;i++)L[i]=px[i*4]*.299+px[i*4+1]*.587+px[i*4+2]*.114;
      const [drop,sd]=detailDrop(L,n);if(sd<12)return;
      const list=this.detailDrops||(this.detailDrops=[]);list.push(drop);if(list.length>5)list.shift();if(list.length<3)return;
      const e=detailScale(VideoEnhancer.median(list));
      if(this.detailVote?.e===e)this.detailVote.n++;else this.detailVote={e,n:1};
      if(this.detailVote.n>=3&&e!==(this.detail||1))this.detail=e;
    }catch{this.noDetail=true;}
  }
  aiOn(plan){
    // AI 补帧的画面推迟 0.35 秒，声音要跟着推迟。声音被别的程序占着、推迟不了时，用不推迟画面的光流，免得音画对不上
    if(audioBlocked.has(this.video)&&!this.aiOff){this.aiOff=true;if(this.aiActive)this.aiDrop();audioDelays.set(this.video,0);diagnostic('这个视频的声音不能推迟，AI 补帧改用光流');}
    if(!this.rife||this.aiOff||!plan||PREFS.fiMode==='flow'||this.aiW(plan)*this.aiH(plan)>3840*2160)return false;
    const ok=this.aiAffordable(plan);if(ok!=='slow'){this.aiSlowSince=null;return ok;}
    // 最小的计算尺寸也算不过来，连续 2 秒：这个视频改用光流，不再来回切（AI 补帧的声音推迟了 0.35 秒，切一次声音要跳一下）
    const now=performance.now();this.aiSlowSince??=now;
    if(now-this.aiSlowSince<2000)return this.aiActive;
    this.aiOff=true;if(this.aiActive){this.aiDrop();setAudioDelay(this.video,0);audioGate(this.video,true);}
    diagnostic(`AI 补帧算不过来（${this.aiW(plan)}×${this.aiH(plan)}），这个视频改用光流补帧`);return false;}
  // AI 补帧在哪个尺寸上合成：超分开着就是超分后的尺寸
  aiW(plan){return plan.upscale?plan.outW:plan.w;}aiH(plan){return plan.upscale?plan.outH:plan.h;}
  // 全部用 AI 补帧：网络在缩小的画面上算运动（内部尺寸），补出来的帧用原图按这个运动合成，清晰度不变。
  // 内部尺寸按显卡预算挑：（每秒要补的张数 + 真画面的额外开销约四分之一张）× 补一张的耗时 ≤ 60% 显卡时间，挑最大的那档（720/540/432/360）。
  // 补一张的耗时按像素数估（5070 上 720P 约 13 毫秒），显卡打了时间戳就按实测折算。量到算不过来就降一档。
  aiAffordable(plan){
    const gap=VideoEnhancer.steady((this.aiGaps?.length||0)>=5?this.aiGaps:this.sourceGaps);if(!gap||(this.sourceGaps?.length||0)<10)return false;
    const srcFps=1/gap,outFps=1000/this.outputInterval(),per=Math.max(0,Math.ceil(outFps/srcFps-.05)-1);if(!per)return false;
    // 每档内部尺寸各用自己的实测耗时；没量过的按量过的那档的每像素耗时折算，都没量过按像素数估
    const cur=this.aiInternal,curMs=cur?this.rife.gpuMsAt(cur.w,cur.h):0,perPx=curMs?curMs/(cur.w*cur.h):1.1e-5;
    const W=this.aiW(plan),H=this.aiH(plan),sizes=[H,720,540,432,360,288,216].filter((h,i,a)=>h<=H&&a.indexOf(h)===i).map(h=>{const w=Math.round(W*h/H/2)*2;return {w,h};});
    // 从大到小挑第一档算得过来的；360P 以下画面太糊，都算不过来就告诉 aiOn 改用光流
    // 还要补得够多：输出至少到上限（最多按 120 帧算）。30 帧片源只补得出 1 张就是 60 帧，在高刷屏上不如光流顺（实测）
    // 网络本身的耗时之外，还有拷贝、合成和排队（别的程序也在用显卡）：按实测的总耗时和网络耗时之比放大
    const slow=curMs&&this.aiCost?Math.max(1,Math.min(4,this.aiCost/curMs)):1;
    const need=Math.max(1,Math.min(per,Math.ceil(Math.min(outFps,120)/srcFps-.05)-1));
    let pick=null;for(const z of sizes.filter(z=>z.h>=Math.min(360,H))){const own=this.rife.gpuMsAt(z.w,z.h),cost=(own||z.w*z.h*perPx)*slow,gens=Math.min(per,Math.floor(gap*1000*.6/cost));if(gens>=need&&srcFps*(gens+.25)*cost/1000<=.6){pick=z;break;}}
    if(!pick)return 'slow';
    // 计算尺寸至少稳定 5 秒才换（每档实测耗时不同，判断会来回翻）；换的时候不清空已经算好的队列，只让下一对重新配对
    if(cur&&(cur.w!==pick.w||cur.h!==pick.h)){const now=performance.now();if(now-(this.aiInternalAt||0)<5000)return true;this.aiPrev?.h?.release();this.aiPrev=null;this.aiInternalAt=now;}
    else if(!cur)this.aiInternalAt=performance.now();
    this.aiInternal=pick;return true;}
  aiTexture(){const P=this.plan_;this.aiFreeList=this.aiFreeList||[];if(this.aiFreeList.length)return this.aiFreeList.pop();// 要装下提前量里的真画面和补出来的帧；按显存最多占 1.2 GB 左右
    if((this.aiCount||0)>=Math.max(12,Math.min(72,Math.floor(1.2e9/(this.aiW(P)*this.aiH(P)*8)))))return null;this.aiCount=(this.aiCount||0)+1;
    return this.device.createTexture({size:[this.aiW(P),this.aiH(P)],format:'rgba16float',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.STORAGE_BINDING|GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT});}
  // 把一张纹理原样画到纹理池里的一张（超分的输出纹理不一定能直接拷）
  aiBlit(e,src,dst){let g=(this.aiBlits||(this.aiBlits=new WeakMap())).get(src);if(!g){g=this.device.createBindGroup({layout:this.blitPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:src.createView()},{binding:1,resource:src.createView()},{binding:2,resource:this.fields[0].createView()},{binding:3,resource:this.sampler},{binding:4,resource:{buffer:this.blitUniform}}]});this.aiBlits.set(src,g);}
    const pass=e.beginRenderPass({colorAttachments:[{view:dst.createView(),loadOp:'clear',storeOp:'store',clearValue:{r:0,g:0,b:0,a:1}}]});pass.setPipeline(this.blitPipeline);pass.setBindGroup(0,g);pass.draw(3);pass.end();}
  aiFlush(){this.aiShownMedia=null;this.aiThumb=null;if(this.aiRaw)this.aiRaw.length=0;this.aiFreeList=this.aiFreeList||[];for(const x of this.aiQueue||[])this.aiFreeList.push(x.tex);this.aiQueue=[];this.aiPrev?.h?.release();this.aiPrev=null;}
  aiDrop(){this.aiFlush();for(const t of this.thumbs||[]){t.store.destroy();t.map.destroy();}this.thumbs=[];for(const t of this.aiFreeList||[])t.destroy();this.aiFreeList=[];this.aiCount=0;this.aiActive=false;}
  // 这对画面会在屏幕上从 disp(tp) 显示到 disp(tn)：按屏幕的刷新节奏算出这段时间里要显示的每个时刻，只补这些。
  // 显卡算不过来（按最近实测的每张耗时）就均匀少补几张，排队太多就只补中间一张。
  // AI 补帧的输出节奏：屏幕刷新的整数倍，按显卡实际补得出的张数定，不按上限硬凑——补不满的刷新只能沿用上一张，间隔就 5、10 毫秒乱跳。
  // 每秒要补的张数 ×补一张的耗时 不超过 700 毫秒，在这个前提下挑最快的节奏，也不超过设置的上限。
  aiInterval(rate=this.video.playbackRate||1){
    const refresh=VideoEnhancer.steady(this.refreshes),cap=this.outputInterval(refresh),gap=VideoEnhancer.steady((this.aiGaps?.length||0)>=5?this.aiGaps:this.sourceGaps),z=this.aiInternal,cost=(z&&this.rife?.gpuMsAt?.(z.w,z.h))||this.rife?.gpuMs||(z?z.w*z.h*1.1e-5:0);
    if(!refresh||!gap||!cost)return cap;const srcFps=rate/gap;
    for(let k=Math.max(1,Math.round(cap/refresh));k<12;k++){const fps=1000/(refresh*k);if(fps<=srcFps*1.05||(fps-srcFps)*cost<=700)return refresh*k;}
    return cap;}
  aiPhases(tp,tn,rate){
    const refresh=VideoEnhancer.steady(this.refreshes),interval=this.aiInterval(rate),D=RIFE_DELAY*rate,span=tn-tp;
    if(this.clockOffset==null||!(interval>0))return [.5];
    const disp=m=>(m+D-this.clockOffset)/rate*1000,base=this.lastPresent||performance.now(),to=disp(tn),out=[];
    for(let k=Math.ceil((disp(tp)-base)/interval);out.length<12;k++){const tau=base+k*interval;if(tau>=to)break;const p=((tau*rate/1000+this.clockOffset-D)-tp)/span;if(p>.03&&p<.97)out.push(p);}
    if(!out.length)return out;
    // 排队没算完的批数超过提前量能容下的一半：这一对不补，直接显示真画面。显卡快就每对都补，慢就隔几对补一次，最差是原样的帧率，不会比不补更卡
    if((this.aiBusy||0)>Math.min(3,Math.max(1,Math.floor(RIFE_DELAY/(span/rate)/2))))return [];
    // 节奏已经按显卡算力挑好了，这里只防偶尔一对算不完：一对最多用掉这对时长的 1.5 倍（提前量够摊）
    const cost=this.rife.gpuMs||this.aiCost,budget=cost?Math.max(1,Math.floor(span/rate*1000*1.5/cost)):out.length;
    if(out.length<=budget)return out;const pick=[];for(let i=0;i<budget;i++)pick.push(out[Math.floor((i+.5)*out.length/budget)]);return pick;
  }
  // 每张真画面先存进纹理池，同时在显卡上算一张 48×27 的亮度缩略图，异步读回来再决定是不是重复帧（片源 20 帧、文件 60 帧那种）：
  // 以前用 getImageData 同步读画面，要等显卡把排着的 RIFE 计算全做完，主线程每次卡 50 毫秒，显示循环跟着停，画面一顿一顿。
  aiFrame(slot,media,gap){
    const d=this.device,P=this.plan_,e=d.createCommandEncoder();
    if(!this.aiActive){this.aiActive=true;setAudioDelay(this.video,RIFE_DELAY);}
    const real=this.aiTexture();if(!real){d.queue.submit([e.finish()]);return;}
    const src=P.upscale?slot.up:slot.src;this.aiBlit(e,src,real);
    const reset=this.history===0||!this.aiQueue,builds=this.builds,probe=this.aiProbe(e,real);d.queue.submit([e.finish()]);
    // 等结果期间切了清晰度（整套纹理重建过）：这张是旧尺寸的，直接销毁，不能放回新的纹理池（它还挂着已经销毁的旧资源，会让整个增强报错关掉）
    const go=lum=>{if(this.stopped||this.builds!==builds){real.destroy();return;}this.aiAccept(real,media,reset,lum);};
    if(probe)probe.then(go,()=>go(null));else go(null);
  }
  aiProbe(e,tex){
    const d=this.device;if(!this.thumbPipeline)this.thumbPipeline=d.createComputePipeline({layout:'auto',compute:{module:d.createShaderModule({code:`@group(0) @binding(0) var src:texture_2d<f32>;@group(0) @binding(1) var<storage,read_write> out:array<f32>;
@compute @workgroup_size(8,8,1) fn main(@builtin(global_invocation_id) g:vec3u){if(g.x>=48u||g.y>=27u){return;}let s=vec2f(textureDimensions(src));var acc=0.;
 for(var j=0u;j<8u;j++){for(var i=0u;i<8u;i++){let q=(vec2f(f32(g.x),f32(g.y))+(vec2f(f32(i),f32(j))+.5)/8.)/vec2f(48.,27.)*s;acc+=dot(textureLoad(src,min(vec2u(q),vec2u(s)-1u),0).rgb,vec3f(.299,.587,.114));}}
 out[g.y*48u+g.x]=acc/64.;}`}),entryPoint:'main'}});
    this.thumbs=this.thumbs||[];let t=this.thumbs.find(x=>!x.busy);if(!t){if(this.thumbs.length>=8)return null;t={store:d.createBuffer({size:48*27*4,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_SRC}),map:d.createBuffer({size:48*27*4,usage:GPUBufferUsage.MAP_READ|GPUBufferUsage.COPY_DST}),groups:new WeakMap()};this.thumbs.push(t);}
    let g=t.groups.get(tex);if(!g){g=d.createBindGroup({layout:this.thumbPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:tex.createView()},{binding:1,resource:{buffer:t.store}}]});t.groups.set(tex,g);}
    const c=e.beginComputePass();c.setPipeline(this.thumbPipeline);c.setBindGroup(0,g);c.dispatchWorkgroups(6,4);c.end();e.copyBufferToBuffer(t.store,0,t.map,0,48*27*4);t.busy=true;
    return new Promise((resolve,reject)=>setTimeout(()=>t.map.mapAsync(GPUMapMode.READ).then(()=>{const v=new Float32Array(t.map.getMappedRange().slice(0));t.map.unmap();t.busy=false;resolve(v);},err=>{t.busy=false;reject(err);}),0));
  }
  aiAccept(real,media,reset,lum){
    const d=this.device,P=this.plan_,rate=this.video.playbackRate||1,now=performance.now();
    if(reset)this.aiFlush();
    // 重复帧：和上一张收下的画面比，平均亮度差不到 0.25/255 就扔掉（实测压缩出来的重复帧最多差 0.19/255，真实 60 帧画面最少也差 0.33/255）
    if(lum&&this.aiThumb&&!reset){let s=0;for(let i=0;i<lum.length;i++)s+=Math.abs(lum[i]-this.aiThumb[i]);if(s/lum.length<.25/255){this.aiFreeList.push(real);this.repeats=(this.repeats||0)+1;this.lastRepeat=now;return;}}
    if(lum)this.aiThumb=lum;
    const prev=this.aiPrev;let gap=prev?media-prev.media:0;
    // 跳过重复帧以后真画面的时间不均匀（24 帧放进 60 帧是 50、33 毫秒交替）：有重复帧时按最近十几张的平均间隔排匀
    const list=this.aiRaw||(this.aiRaw=[]);if(!prev||gap<=0||gap>.25){list.length=0;}
    else if(now-(this.lastRepeat??-1e9)<1500&&list.length>=5){const cad=(list[list.length-1]-list[0])/(list.length-1),pred=prev.media+cad;if(cad>.004&&Math.abs(media-pred)<cad*.6){media=pred+(media-pred)*.15;gap=media-prev.media;}}
    list.push(media);if(list.length>13)list.shift();
    if(prev&&gap>0&&gap<.2){(this.aiGaps||(this.aiGaps=[])).push(gap);if(this.aiGaps.length>30)this.aiGaps.shift();}
    this.aiQueue.push({media,tex:real,real:true});
    const e=d.createCommandEncoder(),W=this.aiW(P),H=this.aiH(P),z=this.aiInternal||{w:W,h:H},h=this.rife.prepareScaled(e,real,W,H,z.w,z.h);let made=0;
    if(prev&&h&&gap>0&&gap<this.maxGap(now))
      for(const p of this.aiPhases(prev.media,media,rate)){const tex=this.aiTexture();if(!tex)break;this.rife.interpolateScaled(e,prev.h,h,p,tex,prev.tex,real);this.aiQueue.push({media:prev.media+p*(media-prev.media),tex});made++;}
    prev?.h?.release();this.aiPrev=h?{media,h,tex:real}:null;this.aiQueue.sort((a,b)=>a.media-b.media);
    const t0=performance.now();d.queue.submit([e.finish()]);this.aiMade=(this.aiMade||0)+made;
    if(made){this.aiBusy=(this.aiBusy||0)+1;d.queue.onSubmittedWorkDone().then(()=>{this.aiBusy--;const ms=(performance.now()-t0)/made;this.aiCost=this.aiCost?this.aiCost*.85+ms*.15:ms;});}
  }
  aiDisplay(now){
    const q=this.aiQueue;if(this.video.paused||document.hidden||!q?.length)return;
    const refresh=VideoEnhancer.steady(this.refreshes),interval=this.aiInterval();
    if(now-(this.lastPresent||0)<(refresh?interval-refresh/2:interval*.8))return;this.lastPresent=now;
    const rate=this.video.playbackRate||1,target=now*rate/1000+(this.clockOffset||0)-RIFE_DELAY*rate,step=interval*rate/1000;
    // 按顺序往下走：每个显示时刻换成队列里的下一张，不再每次挑「离目标时刻最近」的那张——目标时刻是从播放器时钟换算的，有几毫秒抖动，
    // 补出来的帧只隔 8 毫秒左右，挑最近的会一张显示两次、下一张跳过，看起来一顿一顿（实测间隔 5–24 毫秒乱跳）。只有落后明显时才跳几张追上。
    if(typeof RUNTIME!=='undefined'&&RUNTIME.testing){(this.aiTrace||(this.aiTrace=[])).push([Math.round(now*10)/10,+target.toFixed(4),+q[0].media.toFixed(4),+q[q.length-1].media.toFixed(4),q.length,this.aiShownMedia==null?null:+this.aiShownMedia.toFixed(4)]);if(this.aiTrace.length>400)this.aiTrace.shift();}
    const cur=this.aiShownMedia??-1e9;let k=q.findIndex(x=>x.media>cur+1e-6);if(k<0)return;
    while(k+1<q.length&&q[k+1].media<=target-step)k++;
    if(q[k].media>target+step*1.5)return;
    for(let i=0;i<k;i++)this.aiFreeList.push(q[i].tex);q.splice(0,k);this.aiPresent(q[0]);
  }
  aiPresent(entry){this.aiShownMedia=entry.media;
    const d=this.device,P=this.plan_;let g=entry.tex.bsGroup;
    if(!g)g=entry.tex.bsGroup=d.createBindGroup({layout:this.presentPipeline.getBindGroupLayout(0),entries:[{binding:0,resource:entry.tex.createView()},{binding:1,resource:entry.tex.createView()},{binding:2,resource:this.fields[0].createView()},{binding:3,resource:this.sampler},{binding:4,resource:{buffer:this.presentUniform}}]});
    d.queue.writeBuffer(this.presentUniform,0,new Float32Array([P.w,P.h,0,0]));
    const e=d.createCommandEncoder(),pass=e.beginRenderPass({colorAttachments:[{view:this.context.getCurrentTexture().createView(),loadOp:'clear',storeOp:'store',clearValue:{r:0,g:0,b:0,a:1}}]});
    pass.setPipeline(this.presentPipeline);pass.setBindGroup(0,g);pass.draw(3);pass.end();d.queue.submit([e.finish()]);
    if(entry.drawn!==true){entry.drawn=true;this.frames++;if(!entry.real)this.generated++;}
    if(!this.shown){if(!this.scopes||this.confirmed===this.builds)this.reveal();}else if(this.video.style.opacity!=='0'&&srCompare?.gpu!==this)this.video.style.opacity='0';
    if(this.frames%30===1){const src=VideoEnhancer.steady(this.aiGaps?.length?this.aiGaps:this.sourceGaps);this.setStatus(`AI 补帧（RIFE 4.25${this.aiInternal&&this.aiInternal.h<P.h?` · 内部 ${this.aiInternal.h}P`:''}）· 预生成 ${this.aiMade||0} 帧 · 上限 ${PREFS.fiFps}fps`+(src?` · 片源 ${Math.round(1/src)} 帧`:'')+(this.rife.gpuMs||this.aiCost?` · 每帧 ${(this.rife.gpuMs||this.aiCost).toFixed(1)}ms`:'')+(this.repeats?`（跳过重复帧 ${this.repeats}）`:''));}
  }
  resync(){this.history=0;this.anchor=null;this.clockOffset=null;this.thumb=null;this.rawTimes=[];}
  // 两张真画面最多隔多远还补：平时 120 毫秒（8 帧以上），片源本身帧率很低、文件里重复帧凑数的，放宽到 180 毫秒（6 帧以上）。
  maxGap(now){return now-(this.lastRepeat??-1e9)<1500?.18:.12;}
  // 把当前画面缩成 48×27 和上一张真正不同的画面比：平均每个颜色差不到 0.25（满分 255）就当作重复帧。实测压缩出来的重复帧最多差 0.19，
  // 真实 60 帧游戏视频里不怎么动的相邻两帧最少也差 0.33（门槛原来是 0.6，会把它们当成重复帧，60 帧被认成 26 帧，补帧节奏全乱）。
  // 只和上一张收下的画面比，慢慢动的镜头差异会累积，过一两帧就会被收下。读不了画面（跨域）就不再比较。
  sameAsLast(){
    if(this.noThumb)return false;
    // 连续 300 帧都没有重复帧的正常视频，改成每 8 帧抽查一次（读回画面要等显卡，1080P 每帧都做会挤掉真画面）；一发现重复帧就恢复逐帧检查
    this.dupSeen=(this.dupSeen||0)+1;if(!this.repeats&&this.dupSeen>300&&this.dupSeen%8)return false;
    try{const W=48,H=27,c=this.thumbCanvas||(this.thumbCanvas=Object.assign(document.createElement('canvas'),{width:W,height:H})),g=this.thumbCtx||(this.thumbCtx=c.getContext('2d',{willReadFrequently:true}));
      g.drawImage(this.video,0,0,W,H);const px=g.getImageData(0,0,W,H).data,prev=this.thumb;
      if(prev&&prev.length===px.length){let diff=0;for(let i=0;i<px.length;i+=4)diff+=Math.abs(px[i]-prev[i])+Math.abs(px[i+1]-prev[i+1])+Math.abs(px[i+2]-prev[i+2]);if(diff/(W*H*3)<.25)return true;}
      this.thumb=px;return false;}catch{this.noThumb=true;return false;}
  }
  static median(list){if(!list?.length)return 0;const sorted=[...list].sort((x,y)=>x-y);return sorted[sorted.length>>1];}
  // The steady spacing in a list of intervals: the mean of all of them that lie within a fifth of the recent median, so a
  // missed refresh or a dropped frame does not count. Page timestamps are coarsened to 0.1 ms and jitter by a fraction of a
  // millisecond, and media times may be whole milliseconds (24 fps as 42, 41, 42 ms): a median of such spacings is off by
  // 0.4–1.6% at 120–240 Hz, which hid whole-number cadences. A mean of consecutive spacings is the time they span over
  // their count, so those errors shrink with the length of the list.
  static steady(list){
    const mid=VideoEnhancer.median(list?.slice(-15));if(!mid)return 0;
    let sum=0,count=0;for(const x of list)if(Math.abs(x-mid)<=mid*.2){sum+=x;count++;}
    return sum/count;
  }
  present(phase,pair=this.current){
    const d=this.device,plan=this.plan_;if(!plan||this.current<0)return;
    d.queue.writeBuffer(this.presentUniform,0,new Float32Array([plan.w,plan.h,phase,this.fi&&this.history>1?1:0]));
    const encoder=d.createCommandEncoder(),pass=encoder.beginRenderPass({colorAttachments:[{view:this.context.getCurrentTexture().createView(),loadOp:'clear',storeOp:'store',clearValue:{r:0,g:0,b:0,a:1}}]});
    pass.setPipeline(this.presentPipeline);pass.setBindGroup(0,this.presentGroups[pair]);pass.draw(3);pass.end();d.queue.submit([encoder.finish()]);
    this.frames++;this.presented=this.builds;if(phase>.001&&phase<.999)this.generated++;
    if(typeof RUNTIME!=='undefined'&&RUNTIME.testing){{const b=this.slots[pair],o=this.slots[(pair+2)%3];(this.trace||(this.trace=[])).push([performance.now(),o.media+phase*(b.media-o.media),b.media-o.media,phase]);}if(this.trace.length>240)this.trace.shift();}
    // The canvas covers the video in the same task as a draw with a confirmed texture set, so it never shows an empty
    // canvas; until then the native video stays on screen.
    if(!this.shown){if(!this.scopes||this.confirmed===this.builds)this.reveal();}
    // The player resets the element's inline style now and then; keep the raw video from compositing under the canvas.
    else if(this.video.style.opacity!=='0'&&srCompare?.gpu!==this)this.video.style.opacity='0';
    if(this.frames%30===1){const parts=[];if(plan.upscale)parts.push((this.anime?(plan.restore?'动画模型 Anime4K 修复+放大':'动画模型 Anime4K'):this.ravu?'通用模型 RAVU':'通用模型')+(plan.inW&&plan.inW!==plan.w?` 片源实际约 ${plan.inW}×${plan.inH}（文件 ${plan.w}×${plan.h}）→ ${plan.outW}×${plan.outH}`:` ${plan.w}×${plan.h} → ${plan.outW}×${plan.outH}`));else if(this.sr)parts.push('超分待机（画面不比源大）');if(this.fi){const src=VideoEnhancer.steady(this.sourceGaps);parts.push((this.interpolating?'光流补帧'+(PREFS.fiMode==='flow'?'':this.aiOff?'（AI 算不过来）':this.rifeError?'（AI 不可用：'+this.rifeError+'）':'（AI 加载中）'):PREFS.fiMode==='flow'?'光流补帧待机':this.rifeError?'AI 补帧不可用：'+this.rifeError:'AI 补帧加载中')+` · 上限 ${PREFS.fiFps}fps`+(src?` · 片源 ${Math.round(1/src)} 帧`:'')+(this.repeats?`（跳过重复帧 ${this.repeats}）`:''));}this.setStatus(parts.join(' · '));}
  }
  // Pops the two scopes pushed for one source frame: an error ends enhancement; a clean result lets the next draw cover the
  // video (at once when no other draw is coming: paused, or one draw per source frame).
  confirm(){
    const d=this.device,build=this.builds;this.revealing=true;
    Promise.all([d.popErrorScope(),d.popErrorScope()]).then(([validation,memory])=>{
      this.revealing=false;if(this.stopped)return;
      const error=validation||memory;if(error){this.fail(error.message||String(error));return;}
      this.confirmed=build;
      if(!this.shown&&this.presented===build&&(this.video.paused||!this.interpolating)){try{this.present(1);}catch(e){this.fail(e?.message||String(e));}}
    },error=>{this.revealing=false;if(!this.stopped)this.fail(error?.message||String(error));});
  }
  reveal(){if(this.stopped||this.shown)return;this.shown=true;this.canvas.style.visibility='visible';this.video.style.opacity='0';if(srCompare?.gpu===this)applySrCompare();}
  // The canvas steps aside and the native video shows: nothing needs enhancing, or a new source size is being built.
  conceal(){if(!this.shown)return;this.shown=false;this.canvas.style.visibility='hidden';this.video.style.opacity=originalVideoOpacity.get(this.video)||'';}
  setStatus(text){status=text;updateStatus();this.status=text;const el=shadow&&$('#fi-status',shadow);if(el)el.textContent=text;}
  fail(message){if(this.stopped)return;this.stop();this.setStatus('画面增强已关闭：'+message+'；已恢复原生播放');toast('画面增强不可用，已恢复原生播放：'+message);diagnostic(status);}
  stop(){
    if(this.stopped)return;if(srCompare?.gpu===this)endSrCompare();this.stopped=true;this.shown=false;
    // The picture goes back to the native video first; the GPU clean-up below may throw on a lost device.
    this.canvas.remove();restoreVideo(this.video,this);
    this.video.removeEventListener('emptied',this.onReset);this.video.removeEventListener('pause',this.onPause);
    for(const type of ['play','playing','ratechange'])this.video.removeEventListener(type,this.resync);
    clearTimeout(this.settleTimer);if(this.idleHandle&&typeof cancelIdleCallback==='function')cancelIdleCallback(this.idleHandle);
    if(this.aiActive)setAudioDelay(this.video,0);
    try{cancelAnimationFrame(this.raf);if(this.frameHandle!=null)this.video.cancelVideoFrameCallback?.(this.frameHandle);this.aiDrop();this.releaseSlots();this.context?.unconfigure();this.device?.destroy();}catch{}
  }
}
function updateStatus(){
  const label=shadow&&$('#gpu-status',shadow);if(label)label.textContent=status;
  $$('.bs-player-tool[data-kind=sr] output').forEach(el=>el.textContent=status);
}
// One enhancer serves both settings; `gpu` and `interpolator` stay as names for the rest of the page script.
function startEnhancer(){
  gpu?.stop();gpu=interpolator=null;if(CHROME_VIEW)return;
  if(originalView)return;
  if(!ownSr()&&PREFS.fiMode==='off'){status=srActual()==='nvidia'?'NVIDIA 显卡驱动超分':'未开启';updateStatus();return;}
  const video=enhanceTarget();if(!video){status='等待视频';updateStatus();return;}
  if(!navigator.gpu){status='需要 WebGPU 显卡支持，已保留原生播放';updateStatus();return;}
  if(!video.requestVideoFrameCallback){status='此系统不支持逐帧处理，已保留原生播放';updateStatus();return;}
  try{gpu=interpolator=new VideoEnhancer(video);}
  catch(e){status=e.message;updateStatus();toast('画面增强不可用，原生播放不受影响：'+e.message);diagnostic(status);}
}
function startGpu(){startEnhancer();}
function startInterpolation(){if(!gpu||gpu.stopped||gpu.video!==enhanceTarget()||gpu.fi!==(PREFS.fiMode!=='off'))startEnhancer();}

let volumeDrag=null;const volumeWatched=new WeakSet(),volumeTracks=new WeakSet(),volumeIntents=new WeakMap(),volumeObserved=new WeakMap();
function playerVolumePercent(){const video=playbackVideo();return video?Math.round((video.muted?0:video.volume)*Math.max(1,Math.min(2,Number(PREFS.volumeBoost||100)/100))*100):0;}
function syncNativeVolume(){
 const host=$('.bpx-player-ctrl-volume');if(!host)return;const percent=playerVolumePercent(),number=$('.bpx-player-ctrl-volume-number',host),track=$('.bui-track',host),bar=$('.bui-bar-normal',host),thumb=$('.bui-thumb',host);host.dataset.bsMaxVolume='200';if(number&&number.textContent!==String(percent))number.textContent=String(percent);
 if(!track)return;track.dataset.bsVolumeSlider='';track.tabIndex=0;track.setAttribute('role','slider');track.setAttribute('aria-orientation','vertical');track.setAttribute('aria-valuemin','0');track.setAttribute('aria-valuemax','200');track.setAttribute('aria-valuenow',String(percent));track.setAttribute('aria-valuetext',percent+'%');track.setAttribute('aria-label','音量');const position=(percent/2)+'%';
 if(bar){if(bar.style.height!==position)bar.style.height=position;if(bar.style.transform!=='none')bar.style.transform='none';}if(thumb){if(thumb.style.bottom!==position)thumb.style.bottom=position;if(thumb.style.transform!=='translateY(50%)')thumb.style.transform='translateY(50%)';}
 if(!volumeTracks.has(track)){volumeTracks.add(track);track.addEventListener('keydown',e=>{const steps={ArrowUp:5,ArrowRight:5,ArrowDown:-5,ArrowLeft:-5,PageUp:20,PageDown:-20};if(!(e.key in steps)&&!['Home','End'].includes(e.key))return;e.preventDefault();e.stopImmediatePropagation();setPlayerVolume(e.key==='Home'?0:e.key==='End'?200:playerVolumePercent()+steps[e.key],true);showPlayerVolumeHint();});}
}
function setPlayerVolume(percent,persist=false){
  const video=playbackVideo();if(!video)return;percent=Math.max(0,Math.min(200,Math.round(Number(percent)||0)));PREFS.volumeBoost=Math.max(100,percent);volumeIntents.set(video,Math.min(1,percent/100));video.volume=Math.min(1,percent/100);video.muted=percent===0;applyAudioBoost();syncNativeVolume();if(persist)update({volumeBoost:PREFS.volumeBoost});
}
let volumeHintTimer;
function showPlayerVolumeHint(text){
  const player=$('.bpx-player-video-wrap')||$('.bpx-player-container');if(!player)return;
  let hint=$('[data-bs-volume-hint]',player);
  if(!hint){hint=document.createElement('div');hint.dataset.bsVolumeHint='';hint.setAttribute('role','status');hint.setAttribute('aria-live','polite');hint.style.cssText='position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);z-index:90;pointer-events:none;padding:12px 20px;border-radius:10px;background:rgba(0,0,0,.65);color:#fff;font:500 18px/1.4 sans-serif;transition:opacity 150ms cubic-bezier(.2,.8,.2,1)';player.append(hint);}
  hint.textContent=text||'音量 '+playerVolumePercent()+'%';hint.style.opacity='1';clearTimeout(volumeHintTimer);volumeHintTimer=setTimeout(()=>{hint.style.opacity='0';},1100);
}
function installPlayerInteractions(){
  // 数字键切倍速：1 是 1 倍速，2 是 2 倍速……9 是 9 倍速。输入框里、按着修饰键时不管；设置里可以关
  document.addEventListener('keydown',e=>{if(PREFS.speedKeys===false||!/^[1-9]$/.test(e.key)||e.ctrlKey||e.altKey||e.metaKey||e.shiftKey||pageKind()!=='video')return;const video=playbackVideo();if(!video)return;
    const path=e.composedPath();if(path.some(el=>el?.matches?.('input,textarea,select,[contenteditable=true],[role=textbox],[role=dialog]'))||shadow&&!$('#settings',shadow).hidden)return;
    e.preventDefault();e.stopImmediatePropagation();video.playbackRate=Number(e.key);showPlayerVolumeHint(`倍速 ${e.key}×`);},true);
  document.addEventListener('keydown',e=>{if(!['ArrowUp','ArrowDown'].includes(e.key)||e.ctrlKey||e.altKey||e.metaKey||e.shiftKey||pageKind()!=='video'||!playbackVideo())return;const path=e.composedPath();if(path.some(el=>el?.matches?.('input,textarea,select,[contenteditable=true],[role=textbox],[role=dialog]'))||shadow&&!$('#settings',shadow).hidden)return;e.preventDefault();e.stopImmediatePropagation();setPlayerVolume(playerVolumePercent()+(e.key==='ArrowUp'?5:-5),true);showPlayerVolumeHint();},true);

  document.addEventListener('click',e=>{const button=e.target.closest?.('.bpx-player-ctrl-pip,.bilibili-player-video-btn-pip');if(!button||e.button!==0)return;e.preventDefault();e.stopImmediatePropagation();requestPip();},true);
  const endVolume=(e,cancel=false)=>{if(!volumeDrag||e&&volumeDrag.pointer!==e.pointerId)return;const drag=volumeDrag;if(!cancel&&e&&drag.track.isConnected&&drag.video===playbackVideo())change(e);volumeDrag=null;delete drag.host.dataset.bsDragging;try{if(drag.track.hasPointerCapture?.(drag.pointer))drag.track.releasePointerCapture(drag.pointer);}catch{}if(e){e.preventDefault();e.stopImmediatePropagation();}update({volumeBoost:PREFS.volumeBoost});};
  const change=e=>{if(!volumeDrag)return;if(!volumeDrag.track.isConnected||volumeDrag.video!==playbackVideo()){endVolume(null,true);return;}const rect=volumeDrag.track.getBoundingClientRect();if(rect.height>0&&Number.isFinite(e.clientY)){setPlayerVolume((rect.bottom-e.clientY)/rect.height*200);showPlayerVolumeHint();}};
  document.addEventListener('pointerdown',e=>{const slider=e.target.closest?.('.bpx-player-ctrl-volume-progress');if(!slider||e.button!==0||e.isPrimary===false)return;const host=slider.closest('.bpx-player-ctrl-volume'),track=$('.bui-track',slider)||slider;if(!host)return;e.preventDefault();e.stopImmediatePropagation();if(volumeDrag)endVolume(null,true);volumeDrag={host,track,pointer:e.pointerId,video:playbackVideo()};host.dataset.bsDragging='true';try{track.setPointerCapture?.(e.pointerId);}catch{}change(e);},true);
  document.addEventListener('pointermove',e=>{if(!volumeDrag||volumeDrag.pointer!==e.pointerId)return;e.preventDefault();e.stopImmediatePropagation();change(e);},true);
  document.addEventListener('pointerup',e=>endVolume(e),true);document.addEventListener('pointercancel',e=>endVolume(e,true),true);document.addEventListener('lostpointercapture',e=>endVolume(e,true),true);window.addEventListener('blur',()=>endVolume(null,true));
  for(const type of ['mousedown','click','dblclick'])document.addEventListener(type,e=>{if(e.target.closest?.('.bpx-player-ctrl-volume-progress')){e.preventDefault();e.stopImmediatePropagation();}},true);
  // A document-wide non-passive listener makes unrelated scrolling wait for the main thread.
  const volumeWheel=e=>{if(e.ctrlKey||!e.deltaY)return;e.preventDefault();e.stopImmediatePropagation();setPlayerVolume(playerVolumePercent()+(e.deltaY<0?5:-5),true);showPlayerVolumeHint();};
  const bindVolume=slider=>slider?.addEventListener('wheel',volumeWheel,{capture:true,passive:false});
  document.querySelectorAll('.bpx-player-ctrl-volume-progress').forEach(bindVolume);
  document.addEventListener('pointerover',e=>bindVolume(e.target.closest?.('.bpx-player-ctrl-volume-progress')),{capture:true,passive:true});
}
let audioContext,audioVideo,soundBalanceTimer,soundBalanceOwner;const audioGraphs=new WeakMap(),audioStarting=new WeakSet(),audioDelays=new WeakMap();
// AI 补帧把画面晚 RIFE_DELAY 秒显示，声音在处理链最前面晚同样的时间，口型对得上
// 暂停时关闸，切掉延迟线里还没放完的那段；继续播放时等延迟线里旧的声音过完（RIFE_DELAY）再开，短暂停顿不会把同一段放两遍
// 一个视频的声音只能被接管一次。B 站播放器的「音量均衡」「音效增强」也会接管，它先接管时我们就再也接不上：音量放大无效，
// AI 补帧的声音推迟不了、音画对不上。所以在浏览器的接口上留个插口：别人接管时照常把同一个对象交给它，只是它接出去的线
// 先经过一个直通节点（tap），我们需要时把自己的处理插在原声和 tap 之间，它那套在后面照常工作。
// 反过来，我们先接管时也不能让它报错：它那边只建了一半，换视频时关旧的音量均衡就会崩，换视频的流程中断，页面退回原来的视频
//（反馈：点推荐、合集下一集、分 P 总是跳回原视频）。这时给它一个没有声音的空节点，它的方法都能照常调用，声音仍由我们处理。
const audioTaps=new WeakMap(),audioBlocked=new WeakSet(),audioOwned=new WeakSet();let ownAudioSource=false;
(()=>{const proto=(window.AudioContext||window.webkitAudioContext)?.prototype,real=proto?.createMediaElementSource;if(CHROME_VIEW||typeof real!=='function')return;
  proto.createMediaElementSource=function(media){if(!ownAudioSource&&audioOwned.has(media)){const empty=this.createGain();try{Object.defineProperty(empty,'mediaElement',{value:media});}catch{}return empty;}
    const source=real.call(this,media);if(ownAudioSource){audioOwned.add(media);return source;}
    try{const tap=this.createGain(),connect=source.connect.bind(source),disconnect=source.disconnect.bind(source);connect(tap);
      source.connect=(...a)=>tap.connect(...a);source.disconnect=(...a)=>tap.disconnect(...a);audioTaps.set(media,{source,tap,connect,disconnect,context:this});}catch{}
    return source;};})();
function audioGate(video,open){const g=audioGraphs.get(video)?.gate;if(!g)return;clearTimeout(g.bsTimer);if(!open){audioParamValue(g.gain,0,.01);return;}
  const d=audioDelays.get(video)||0;g.bsTimer=setTimeout(()=>audioParamValue(g.gain,1,.01),d>0?d*1000:0);}
function setAudioDelay(video,seconds){audioDelays.set(video,seconds);const graph=audioGraphs.get(video);if(graph?.delay)audioParamValue(graph.delay.delayTime,seconds,.05);else if(seconds>0)applyAudioBoost();}
function stopSoundBalance(){clearInterval(soundBalanceTimer);soundBalanceTimer=null;soundBalanceOwner=null;}
function soundBalanceStep(rms,db,seconds){
  if(!Number.isFinite(rms)||rms<.003)return db;
  const target=Math.max(-15,Math.min(12,20*Math.log10(.08/rms))),dt=Math.max(0,Math.min(.25,seconds));
  return db+(target-db)*(1-Math.exp(-dt/(target<db ? .18 : 1.8)));
}
/* Program loudness: the mean square of non-silent audio, averaged over about three seconds (it rises in under a
   second so a loud video is caught quickly, and falls over four). Returns the matching RMS level, or 0 until enough
   sound has been heard. */
function soundBalanceLoudness(graph,square,seconds){
  const dt=Math.max(0,Math.min(.25,seconds));
  if(!Number.isFinite(square)||square<1e-5)return graph.heard>1?Math.sqrt(graph.energy):0;
  if(!graph.energy){graph.energy=square;graph.heard=0;}
  graph.heard+=dt;graph.energy+=(square-graph.energy)*(1-Math.exp(-dt/(square>graph.energy?.8:4)));
  return graph.heard>.6?Math.sqrt(graph.energy):0;
}
function audioParamValue(param,value,time=.12){if(param.setTargetAtTime){param.cancelScheduledValues(audioContext.currentTime);param.setTargetAtTime(value,audioContext.currentTime,time);}else param.value=value;}
function configureSoundBalance(video,graph){
  const enabled=!!PREFS.soundBalance&&!!graph.level&&!graph.shared; // B 站自己在调音量时不叠加
  if(!graph.level){video.dataset.bsBalance=PREFS.soundBalance?'unavailable':'off';return;}
  if(!enabled){stopSoundBalance();audioParamValue(graph.level.gain,1);audioParamValue(graph.compressor.ratio,1);audioParamValue(graph.compressor.threshold,0);graph.balanceEnabled=false;video.dataset.bsBalance='off';return;}
  if(!graph.balanceEnabled){audioParamValue(graph.compressor.threshold,-16);audioParamValue(graph.compressor.knee,8);audioParamValue(graph.compressor.ratio,4);audioParamValue(graph.compressor.attack,.003);audioParamValue(graph.compressor.release,.25);graph.balanceEnabled=true;}
  video.dataset.bsBalance='active';
  if(video.paused||video.ended){if(soundBalanceOwner===graph)stopSoundBalance();return;}
  if(soundBalanceTimer&&soundBalanceOwner===graph)return;
  stopSoundBalance();soundBalanceOwner=graph;graph.balanceLast=performance.now();
  soundBalanceTimer=setInterval(()=>{
    const now=performance.now(),dt=(now-graph.balanceLast)/1000;graph.balanceLast=now;
    if(!PREFS.soundBalance||video!==playbackVideo()||!video.isConnected||video.paused||video.muted||video.seeking||video.volume<.01||video.readyState<2||document.hidden)return;
    graph.analyser.getFloatTimeDomainData(graph.samples);let sum=0;for(const sample of graph.samples)sum+=sample*sample;
    // Measured before the balance and boost stages, compensating the element volume rather than the user's choice.
    const square=sum/graph.samples.length/Math.max(1e-4,video.volume*video.volume);
    graph.balanceDb=soundBalanceStep(soundBalanceLoudness(graph,square,dt),graph.balanceDb,dt);audioParamValue(graph.level.gain,10**(graph.balanceDb/20),.25);
  },100);
}
// Opening the audio device for the graph (new AudioContext) blocks the page for about 150 ms. For the sound balance alone it
// waits until the video has shown its first frame and the page is idle, so it never delays the start; the first moments
// play at their own level and the balance eases in.
const audioGraphAllowed=new WeakSet(),audioGraphWaiting=new WeakSet();
function audioGraphReady(video){
  if(audioGraphAllowed.has(video)||audioGraphs.has(video))return true;
  if(audioGraphWaiting.has(video))return false;
  audioGraphWaiting.add(video);
  const go=()=>{audioGraphWaiting.delete(video);audioGraphAllowed.add(video);if(video.isConnected)applyAudioBoost();};
  const idle=()=>typeof requestIdleCallback==='function'?requestIdleCallback(go,{timeout:1500}):setTimeout(go,300);
  if(video.readyState>=2&&!video.paused)idle();
  else if(typeof video.requestVideoFrameCallback==='function')video.requestVideoFrameCallback(()=>idle());
  else video.addEventListener('playing',idle,{once:true});
  return false;
}
function applyAudioBoost(){
  const video=playbackVideo();if(!video){stopSoundBalance();return;}
  if(!volumeWatched.has(video)){volumeWatched.add(video);volumeObserved.set(video,video.volume);video.addEventListener('volumechange',()=>{const expected=volumeIntents.get(video),previous=volumeObserved.get(video),changed=Math.abs(video.volume-previous)>.001;volumeObserved.set(video,video.volume);if(changed&&(expected===undefined||Math.abs(video.volume-expected)>.001)&&Number(PREFS.volumeBoost)>100){volumeIntents.delete(video);PREFS.volumeBoost=100;const graph=audioGraphs.get(video);if(graph)graph.gain.gain.value=1;native('config',{value:{volumeBoost:100},revision:++revision});}syncNativeVolume();});}syncNativeVolume();
  const amount=Math.max(1,Math.min(2,Number(PREFS.volumeBoost||100)/100));
  if(audioVideo&&audioVideo!==video){const old=audioGraphs.get(audioVideo);if(old){old.gain.gain.value=1;if(old.level)audioParamValue(old.level.gain,1);}stopSoundBalance();}audioVideo=video;
  let graph=audioGraphs.get(video);if(!graph&&amount<=1&&!PREFS.soundBalance&&!(audioDelays.get(video)>0))return;
  // 别的程序占着这个视频的声音、插不进去：这个视频不会再放开，不重试（以前每次扫描、点击、按键都试，一秒十几次）
  const shared=audioTaps.get(video);if(!graph&&audioBlocked.has(video))return;
  // B 站自己在调音量时不再叠一层声音平衡；只有放大音量或推迟声音才需要插进去
  if(!graph&&shared&&amount<=1&&!(audioDelays.get(video)>0)){video.dataset.bsBalance='site';return;}
  if(!graph&&amount<=1&&!video.currentSrc&&!video.src&&!video.srcObject)return;
  // Only the default sound balance waits; a volume boost the user chose applies from the first moment.
  if(!graph&&amount<=1&&!audioGraphReady(video))return;
  if(!graph){
    try{
      const src=video.currentSrc||video.src;
      if(src&&!src.startsWith('blob:')&&!video.crossOrigin&&new URL(src,location.href).origin!==location.origin){video.dataset.bsAudio='unsupported-cors';video.dataset.bsBalance='unsupported-cors';return;}
      const Audio=window.AudioContext||window.webkitAudioContext;if(!Audio){video.dataset.bsBalance='unavailable';return;}
      audioContext=shared?.context||(audioContext?.state!=='closed'&&audioContext)||new Audio();
      if(!shared&&audioContext.state!=='running'){
        video.dataset.bsAudio='pending-gesture';if(!audioStarting.has(video)){audioStarting.add(video);audioContext.resume().then(()=>{audioStarting.delete(video);if(audioContext.state==='running')applyAudioBoost();}).catch(()=>audioStarting.delete(video));}return;
      }
      /* source → analyser → level (balance) → compressor (balance) → gain (user boost) → limiter → speakers.
         The boost comes after the balance stage so it really is louder, and the limiter only catches peaks above
         -1 dBFS so a 200% boost does not crackle. */
      let level,analyser,compressor,limiter;
      if(audioContext.createAnalyser&&audioContext.createDynamicsCompressor){analyser=audioContext.createAnalyser();analyser.fftSize=2048;level=audioContext.createGain();level.gain.value=1;audioParamValue(level.gain,10**(-4/20),.3);compressor=audioContext.createDynamicsCompressor();limiter=audioContext.createDynamicsCompressor();limiter.threshold.value=-1;limiter.knee.value=0;limiter.ratio.value=20;limiter.attack.value=.002;limiter.release.value=.12;}
      ownAudioSource=true;let source;try{source=shared?.source||audioContext.createMediaElementSource(video);}finally{ownAudioSource=false;}
      const gain=audioContext.createGain(),out=shared?.tap||audioContext.destination,from=shared?node=>shared.connect(node):node=>source.connect(node),delay=audioContext.createDelay?audioContext.createDelay(1):null,gate=delay?audioContext.createGain():null,head=gate||{connect:from};
      if(shared)shared.disconnect();
      if(delay){delay.delayTime.value=audioDelays.get(video)||0;from(delay);delay.connect(gate);}
      if(level){head.connect(analyser);analyser.connect(level);level.connect(compressor);compressor.connect(gain);gain.connect(limiter);limiter.connect(out);}else{head.connect(gain);gain.connect(out);}
      graph={source,context:audioContext,shared:!!shared,delay,gate,gain,level,analyser,compressor,limiter,balanceDb:-4,energy:0,heard:0,samples:new Float32Array(2048)};audioGraphs.set(video,graph);if(typeof RUNTIME!=='undefined'&&RUNTIME.testing)window.__bsAudioGraph=graph;
      video.addEventListener('play',()=>{audioContext?.resume().catch(()=>{});applyAudioBoost();audioGate(video,true);});
      video.addEventListener('pause',()=>{if(audioVideo===video)stopSoundBalance();});
      for(const type of ['emptied','loadstart'])video.addEventListener(type,()=>{graph.balanceDb=-4;graph.energy=0;graph.heard=0;if(graph.level)audioParamValue(graph.level.gain,PREFS.soundBalance?10**(-4/20):1,.03);});
    }catch(e){audioBlocked.add(video);video.dataset.bsAudio='blocked';if(shared)try{shared.disconnect();shared.connect(shared.tap);}catch{}diagnostic('音量增益不可用，这个视频保留原声：'+e.message);return;}
  }
  audioContext=graph.context||audioContext;graph.gain.gain.value=amount;video.dataset.bsAudio='gain-'+Math.round(amount*100);configureSoundBalance(video,graph);audioContext.resume().catch(()=>{});
  const line=shadow&&$('#sound-balance-status',shadow);if(line)line.textContent=PREFS.soundBalance&&video.dataset.bsBalance!=='active'?'此视频暂不支持声音平衡':'';
}

function pauseForTray(){playbackSuspended=true;swipeAway();$$('video,audio').forEach(media=>media.pause());if(shadow)$$('video',shadow).forEach(media=>media.pause());if(nativePipVideo&&document.pictureInPictureElement===nativePipVideo)document.exitPictureInPicture().catch(()=>{});finishVideoLoading();recordVideoLoading('tray-paused');}
function restoreFromTray(){playbackSuspended=false;swipeAway();refreshMessageUnread(true);}
let pagePendingTimer=0,pagePendingStart=0;
function updatePagePending(failed=false){
  const panel=shadow?.querySelector('#page-pending');if(!panel)return;
  clearTimeout(pagePendingTimer);const body=document.body;
  const rendered=body&&(((typeof body.innerText==='string'?body.innerText:body.textContent)||'').trim().length>24||[...body.querySelectorAll('img')].some(img=>img.complete&&img.naturalWidth>0&&img.getBoundingClientRect().width>80));
  if(rendered){panel.remove();document.documentElement.dataset.bsContentState='ready';return;}
  if(failed||performance.now()-pagePendingStart>12000){panel.dataset.failed='true';panel.querySelector('p').textContent='页面暂未加载完成，请重试';panel.querySelector('button').hidden=false;document.documentElement.dataset.bsContentState='failed';return;}
  pagePendingTimer=setTimeout(updatePagePending,80);
}
function startPagePending(){
  if(pageKind()==='video'||!shadow)return;
  const panel=document.createElement('section');panel.id='page-pending';panel.setAttribute('role','status');
  const title=document.createElement('p');title.textContent='正在加载'+({home:'首页',dynamic:'动态',history:'历史记录',search:'搜索结果',space:'个人空间',messages:'消息'}[pageKind()]||'页面')+'…';
  const retry=document.createElement('button');retry.type='button';retry.textContent='重新加载';retry.hidden=true;retry.onclick=()=>location.reload();panel.append(title,retry);shadow.append(panel);pagePendingStart=performance.now();document.documentElement.dataset.bsContentState='pending';updatePagePending();
  window.addEventListener('pagehide',()=>clearTimeout(pagePendingTimer),{once:true});
}
/* The header grows in small windows and the gain eases off as the window widens: 1240px gives about 20%, 2000px about 8%, 2560px about 5%. */
// The scale lives in its own stylesheet: Bilibili rewrites the root element's inline style while it loads.
// The client zooms pages so they stay near 1280 CSS px wide. The feed's column count follows the page's own CSS width, so
// zooming in gives fewer, larger cards and covers keep their size next to the titles; counting from the window's real
// width put 7 columns into a 1280px page on big screens (small covers under full-size titles) and ignored page zoom.
// The setting is a minimum: at least that many at any width, more when the page is wide enough for them.
let pageZoom=1;function setPageZoom(z){z=Number(z);if(!(z>0)||Math.abs(z-pageZoom)<.001)return;pageZoom=z;applyUiScale();}
function applyUiScale(){const html=document.documentElement;if(!html)return;const width=Math.max(320,innerWidth||1240),scale=Math.round(Math.min(1.28,Math.max(1,1+.2*Math.pow(1240/width,2)))*50)/50;
  let sheet=document.getElementById('bs-ui-scale');if(!sheet){sheet=document.createElement('style');sheet.id='bs-ui-scale';html.append(sheet);}
  // 按每张卡片约 280 像素宽来排：窗口越宽、页面缩得越小，一行放的视频越多（最多 10 个）
  const auto=width<=800?2:width<=1100?3:Math.max(4,Math.min(10,Math.floor(width/280))),least=Number.isInteger(PREFS.feedColumns)&&PREFS.feedColumns>=2&&PREFS.feedColumns<=10?PREFS.feedColumns:0;
  const fixed=PREFS.feedFixedColumns,columns=Number.isInteger(fixed)&&fixed>=2&&fixed<=8?fixed:Math.max(auto,least);
  const css='html:root{--bs-ui-scale:'+scale+';--bs-header-height:'+Math.round((width<=800?102:58)*scale)+'px;--bs-feed-columns:'+columns+'}';if(sheet.textContent!==css)sheet.textContent=css;if(!sheet.isConnected)html.append(sheet);}
// These variables sit on the root, so changing them restyles the whole page. A window drag used to change the scale on
// nearly every step (it was kept to 0.001), restyling and relaying out every element of a long feed each frame; the scale
// now moves in 0.02 steps and is only applied once the size has stopped changing.
let uiScaleFrame;window.addEventListener('resize',()=>{clearTimeout(uiScaleFrame);uiScaleFrame=setTimeout(applyUiScale,150);});
/* Video pages tell the native host their title and cover so the video dock can label them. */
let tabInfoSent='',tabInfoTimer;
function reportTabInfo(){clearTimeout(tabInfoTimer);tabInfoTimer=setTimeout(()=>{const liveRoom=isLiveRoom();if(typeof RUNTIME==='undefined'||(pageKind()!=='video'&&!liveRoom))return;
  const heading=document.querySelector('h1.video-title,.video-title,.media-title,h1')?.textContent?.trim();
  const title=(heading||document.title.replace(/_哔哩哔哩_bilibili$|_bilibili$/,'')).trim().slice(0,200);
  const liveCover=liveRoom?(window.__NEPTUNE_IS_MY_WAIFU__?.roomInfoRes?.data?.room_info?.cover||document.querySelector('.room-cover img,.live-room-cover img')?.src||''):'';
  const meta=liveCover||document.querySelector('meta[itemprop=image],meta[property="og:image"],meta[itemprop=thumbnailUrl]')?.content||'';const cover=/^(https?:)?\/\/[a-z0-9.-]+\.hdslb\.com\//i.test(meta)?meta:'';
  const key=title+'|'+cover;if(!title||key===tabInfoSent)return;tabInfoSent=key;native('tab-info',{title,cover});},400);}
function homeBubble(text='你已经在主页啦！'){
  if(!shadow)return;let bubble=$('#home-bubble',shadow);if(!bubble){bubble=document.createElement('div');bubble.id='home-bubble';bubble.setAttribute('role','status');shadow.append(bubble);}
  bubble.textContent=text;clearTimeout(homeBubble.timer);bubble.hidden=false;bubble.dataset.leaving='false';
  if(bubble.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches)bubble.animate([{opacity:0,transform:'translate(-50%,-10px) scale(.86)'},{opacity:1,offset:.35},{opacity:1,transform:'translate(-50%,0) scale(1)'}],{duration:460,easing:'cubic-bezier(.3,1.3,.5,1)'});
  homeBubble.timer=setTimeout(()=>{const done=()=>{if(bubble.dataset.leaving==='true')bubble.hidden=true;};bubble.dataset.leaving='true';if(bubble.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches)bubble.animate([{opacity:1,transform:'translate(-50%,0) scale(1)'},{opacity:0,transform:'translate(-50%,-6px) scale(.94)'}],{duration:200,easing:'cubic-bezier(.4,0,1,1)',fill:'forwards'}).onfinish=done;else done();},1700);
}
function ctrlHome(){if(pageKind()==='home')homeBubble();else location.href='https://www.bilibili.com/';}
/* Header view: the native host reports the visible page's address (also the moment a navigation starts), so the
   header moves on click instead of waiting for the next page to load. */
let chromePending=null,chromeDirection=null,chromeHoldControls=false,chromeAssume={};
// Back/forward started outside the header (mouse side buttons, Alt+arrows) announce their direction the same way a header click does.
function chromeStep(d){if(!CHROME_VIEW||(d!=='back'&&d!=='forward'))return;chromeDirection=d;setTimeout(()=>{if(chromeDirection===d)chromeDirection=null;},1500);}
// 视频坞小技巧：第一次把视频放进视频坞时提示一次（新用户和更新上来的老用户都会看到）
// 更新通道：这一版装好后先让用户选一次（新安装的也一样），之后在 设置 → 关于与更新 改
function maybeAskUpdateChannel(tries=0){if(!CHROME_VIEW||!shadow||PREFS.updateChannel||$('#channel-pick',shadow)||/jsdom/i.test(navigator.userAgent))return;
  const busy=farewellDue()||['#onboarding','#whats-new','#language-pick','#share-card','#news-card','#update-notice','#feedback'].some(q=>$(q,shadow))||!$('#settings',shadow)?.hidden;
  if(busy){if(tries<240)setTimeout(()=>maybeAskUpdateChannel(tries+1),1500);return;}
  const wrap=document.createElement('div');wrap.id='channel-pick';wrap.className='scrim';
  wrap.innerHTML=`<style>#channel-pick{position:fixed;inset:0;z-index:60;display:grid;place-items:center;background:#0008;animation:bs-ch-fade .3s ease both}
#channel-pick .card{width:min(560px,92vw);padding:30px 30px 24px;border-radius:22px;background:var(--panel,#1e1e21);color:var(--ink,#eeeef0);box-shadow:0 0 0 1px #ffffff12,0 30px 80px #000a;animation:bs-ch-in .42s cubic-bezier(.32,.72,0,1) both}
#channel-pick h2{margin:0 0 6px;font-size:22px}#channel-pick p{margin:0 0 20px;color:var(--muted,#9a9aa2);font-size:14px;line-height:1.6}
#channel-pick .opts{display:grid;grid-template-columns:1fr 1fr;gap:14px}#channel-pick button.opt{text-align:left;padding:18px;border-radius:16px;border:1px solid #ffffff14;background:#ffffff08;color:inherit;font:inherit;cursor:pointer;transition:transform .2s cubic-bezier(.32,.72,0,1),border-color .2s}
#channel-pick button.opt:hover,#channel-pick button.opt:focus-visible{transform:translateY(-2px);border-color:var(--accent,#fb7299);outline:none}#channel-pick b{display:block;font-size:17px;margin-bottom:6px}#channel-pick small{color:var(--muted,#9a9aa2);font-size:13px;line-height:1.55;display:block}
#channel-pick .tag{display:inline-block;margin-left:8px;padding:1px 8px;border-radius:999px;background:var(--accent,#fb7299);color:#fff;font-size:11px;vertical-align:2px}
@keyframes bs-ch-fade{from{opacity:0}}@keyframes bs-ch-in{from{opacity:0;transform:translateY(16px) scale(.97)}}@media (prefers-reduced-motion: reduce){#channel-pick,#channel-pick .card{animation:none}}</style>
<div class="card" role="dialog" aria-modal="true" aria-labelledby="channel-title"><h2 id="channel-title">选择更新通道</h2><p>以后可以在 设置 → 关于与更新 里随时改。</p><div class="opts">
<button class="opt" data-channel="stable"><b>稳定版<span class="tag">推荐</span></b><small>只更新大版本，小修小补攒到下一次大更新一起来，打扰最少。</small></button>
<button class="opt" data-channel="latest"><b>最新版</b><small>GitHub 上发布的每一个版本都会更新，新功能和修复第一时间拿到。</small></button></div></div>`;
  shadow.append(wrap);reportChromeLayout();wrap.querySelector('[data-channel=stable]').focus();
  wrap.addEventListener('click',e=>{const b=e.target.closest('[data-channel]');if(!b)return;update({updateChannel:b.dataset.channel});toast(b.dataset.channel==='stable'?'已选择稳定版：只更新大版本':'已选择最新版：每个版本都更新');wrap.remove();reportChromeLayout();});}
// ---- 最后一个网页版：更新后第一次打开说一次，看满 5 秒才能关。排在选语言、引导后面，别的提示前面
const GROUP_LINK='https://qm.qq.com/q/Vl2J5xTpSk';
let farewellTimer=0,farewellTries=0;
// 还没说过：公告、更新公告、分享卡、更新通道都等它说完
function farewellDue(){return !PREFS.lastWebSeen&&!CONTENT_VIEW&&typeof RUNTIME!=='undefined';}
function scheduleFarewell(delay=900){
  if(!farewellDue())return;
  clearTimeout(farewellTimer);farewellTimer=setTimeout(()=>{
    if(PREFS.lastWebSeen||!shadow||$('#farewell',shadow))return;
    const busy=!PREFS.languageChosen||!onboardingDone()||chromeModalOpen()||document.visibilityState!=='visible'||!CHROME_VIEW&&!/(^|\.)bilibili\.com$/.test(location.hostname);
    if(busy){if(++farewellTries<1200)scheduleFarewell(1000);return;}
    showFarewell();
  },delay);
}
function showFarewell(seconds=5){
  const previous=shadow.activeElement,still=matchMedia('(prefers-reduced-motion: reduce)').matches,layer=document.createElement('div');layer.id='farewell';layer.className='wn-layer';
  layer.innerHTML=`<section class="wn-card" role="alertdialog" aria-modal="true" aria-labelledby="farewell-title" aria-describedby="farewell-text" tabindex="-1" style="width:min(520px,100%)">
<header><div><p class="wn-eyebrow">Bili-Space</p><h2 id="farewell-title">这是最后一个网页版</h2></div></header>
<div id="farewell-text" style="font-size:15px;line-height:1.75;color:var(--muted)"><p style="margin:0 0 10px">接下来 Bili-Space 会转到原生 C++ 版本：不再套网页，打开更快，占的内存更少。</p><p style="margin:0">新版本过几天发布。这个版本还能继续用。想第一时间知道消息，可以加群。</p></div>
<footer><span class="wn-gap"></span><button type="button" class="wn-ghost" data-farewell="group">加入交流群</button><button type="button" class="wn-primary" data-farewell="ok" disabled style="min-width:116px"><span>知道了</span><span data-left data-i18n-skip></span></button></footer></section>`;
  shadow.append(layer);reportChromeLayout();const card=$('.wn-card',layer),ok=$('[data-farewell=ok]',layer),left=$('[data-left]',layer);let rest=seconds;
  const show=()=>{left.textContent=rest>0?`（${rest}）`:'';ok.disabled=rest>0;ok.style.opacity=rest>0?'.45':'';ok.style.cursor=rest>0?'default':'';};
  // 按看得见的时间算：切到别的窗口去就停下来等
  show();const tick=setInterval(()=>{if(document.visibilityState!=='visible')return;rest--;show();if(rest<=0){clearInterval(tick);ok.focus({preventScroll:true});}},1000);
  const close=()=>{if(rest>0)return;update({lastWebSeen:true});layer.remove();reportChromeLayout();previous?.focus?.();scheduleMarketTip();};
  layer.addEventListener('click',e=>{const act=e.target.closest('[data-farewell]')?.dataset.farewell;if(act==='group')native('open-external',{url:GROUP_LINK});else if(act==='ok')close();});
  layer.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();e.stopPropagation();close();}});
  if(!still){layer.animate([{opacity:0},{opacity:1}],{duration:240,easing:'ease-out'});card.animate([{opacity:0,transform:'translateY(14px) scale(.97)'},{opacity:1,transform:'none'}],{duration:440,easing:'cubic-bezier(.32,.72,0,1)'});}
  card.focus({preventScroll:true});
}
// ---- 插件市场指引：首页的设置按钮旁边提示一次，点「带我去看」就打开市场，一处一处圈出来讲。市场里的「怎么用？」可以重看。
let marketTipTimer=0,marketTipTries=0;
function scheduleMarketTip(delay=4000){
  if(!CHROME_VIEW||NATIVE_PLATFORM!=='windows'||PREFS.marketGuideSeen||typeof RUNTIME==='undefined')return;
  clearTimeout(marketTipTimer);marketTipTimer=setTimeout(()=>{
    if(PREFS.marketGuideSeen||!shadow||$('#market-tip',shadow))return;const gear=$('#settings-trigger',shadow);
    // 排在语言、引导、更新公告后面，只在首页、设置按钮看得见的时候出现
    const busy=!PREFS.languageChosen||!onboardingDone()||chromeModalOpen()||document.visibilityState!=='visible'||pageKind(chromeLocation||location)!=='home'||!gear||gear.hidden||!gear.offsetWidth;
    if(busy){if(++marketTipTries<600)scheduleMarketTip(2000);return;}
    showMarketTip(gear);
  },delay);
}
function showMarketTip(gear){
  const tip=document.createElement('div'),r=gear.getBoundingClientRect();tip.id='market-tip';tip.setAttribute('role','status');
  tip.innerHTML=`<style>#market-tip{position:fixed;left:${Math.round(r.right+14)}px;bottom:${Math.max(12,Math.round(innerHeight-r.bottom))}px;z-index:30;width:270px;padding:16px 18px 14px;border-radius:18px;background:var(--panel);color:var(--ink);box-shadow:0 18px 44px #0008;font-size:13px;line-height:1.6;transform-origin:0 100%;animation:bs-mt-in .45s cubic-bezier(.32,.72,0,1) both}
#market-tip::before{content:'';position:absolute;left:-5px;bottom:16px;width:12px;height:12px;border-radius:3px;background:inherit;transform:rotate(45deg)}#market-tip.out{animation:bs-mt-out .22s ease-in both}
#market-tip b{display:block;font-size:15px;margin-bottom:4px}#market-tip p{margin:0;color:var(--muted)}#market-tip .row{display:flex;justify-content:flex-end;gap:6px;margin-top:12px}
#market-tip button{border:0;border-radius:999px;padding:7px 15px;font:600 13px inherit;cursor:pointer;background:transparent;color:var(--muted)}#market-tip button:last-child{background:var(--accent);color:#fff}
@keyframes bs-mt-in{from{opacity:0;transform:translateX(-10px) scale(.94)}}@keyframes bs-mt-out{to{opacity:0;transform:scale(.96)}}@media (prefers-reduced-motion:reduce){#market-tip,#market-tip.out{animation:none}}</style>
<b>插件市场上线了</b><p>别人写好的插件，点一下就能装：换外观、加功能都有。</p><div class="row"><button type="button">知道了</button><button type="button">带我去看</button></div>`;
  shadow.append(tip);reportChromeLayout();tip.addEventListener('animationend',reportChromeLayout);const [no,yes]=tip.querySelectorAll('button');
  const close=()=>{update({marketGuideSeen:true});tip.classList.add('out');setTimeout(()=>{tip.remove();reportChromeLayout();},230);};
  no.onclick=close;yes.onclick=()=>{close();showMarketGuide();};
}
const MARKET_STEPS=[
  ['.plugin-tabs button:nth-child(2)','从这里进插件市场','以后在 设置 → 扩展 里，点「插件市场」就能回来。'],
  ['.market-bar','找想要的插件','直接搜名字，或者按「安装最多」排序。'],
  ['.market-card','看好了就点安装','装完马上生效。写着「需要完整权限」的能读写文件、运行程序，只装你信得过的。'],
  ['.plugin-tabs button:nth-child(1)','装好的在这里管','开关、调设置、删除都在「已安装」里。市场有新版本时，安装按钮会变成「更新」。'],
  ['.plugin-tabs button:nth-child(3)','自己写的也能传上去','填好名字和简介，检查没问题就立刻上架。']];
function showMarketGuide(){
  if(!CHROME_VIEW||!shadow||$('#market-guide',shadow))return;update({marketGuideSeen:true});
  if($('#settings',shadow).hidden||currentTab!=='plugins')openSettings('plugins');window.BiliSpacePlugins?.show?.('market');
  const layer=document.createElement('div');layer.id='market-guide';
  layer.innerHTML=`<style>#market-guide{position:fixed;inset:0;z-index:200;overflow:hidden;animation:bs-mg-fade .25s ease-out}
#market-guide .hole{position:absolute;left:0;top:0;border-radius:14px;box-shadow:0 0 0 4px var(--accent),0 0 0 9999px #000a;pointer-events:none}#market-guide .hole.move{transition:transform .38s cubic-bezier(.32,.72,0,1),width .38s cubic-bezier(.32,.72,0,1),height .38s cubic-bezier(.32,.72,0,1)}
#market-guide .say{position:absolute;left:0;top:0;width:300px;box-sizing:border-box;padding:18px 20px 14px;border-radius:18px;background:var(--panel);color:var(--ink);box-shadow:0 20px 60px #0009;outline:0}#market-guide .say.move{transition:transform .38s cubic-bezier(.32,.72,0,1)}
#market-guide h3{margin:0 0 6px;font-size:16px}#market-guide p{margin:0;font-size:13px;line-height:1.65;color:var(--muted)}#market-guide .foot{display:flex;align-items:center;gap:6px;margin-top:14px}#market-guide .count{margin-right:auto;font-size:12px;color:var(--muted);font-variant-numeric:tabular-nums}
#market-guide button{border:0;border-radius:999px;padding:7px 14px;font:600 13px inherit;cursor:pointer;background:transparent;color:var(--muted)}#market-guide [data-go=next]{background:var(--accent);color:#fff}#market-guide :focus-visible{outline:2px solid var(--accent);outline-offset:2px}
@keyframes bs-mg-fade{from{opacity:0}}@media (prefers-reduced-motion:reduce){#market-guide{animation:none}#market-guide .move{transition:none!important}}</style>
<div class="hole"></div><section class="say" role="dialog" aria-modal="true" aria-labelledby="market-guide-title" tabindex="-1"><h3 id="market-guide-title"></h3><p></p><div class="foot"><span class="count"></span><button type="button" data-go="skip">跳过</button><button type="button" data-go="back">上一步</button><button type="button" data-go="next"></button></div></section>`;
  shadow.append(layer);const hole=$('.hole',layer),say=$('.say',layer),go=name=>$(`[data-go=${name}]`,layer);let step=0,frame=0,before='',scrolled=-1,turned=-1e4;
  const close=()=>{cancelAnimationFrame(frame);layer.remove();reportChromeLayout();$('#plugins44-panel .plugin-tabs [aria-selected=true]',shadow)?.focus({preventScroll:true});};
  // 列表加载、窗口缩放都会挪位置，所以每帧对一次，变了才动
  const follow=()=>{frame=requestAnimationFrame(follow);const panel=$('#plugins44-panel',shadow),target=panel&&($(MARKET_STEPS[step][0],panel)||$('.market-list',panel));if($('#settings',shadow).hidden){close();return;}if(!target)return;
    if(scrolled!==step){scrolled=step;target.scrollIntoView({block:'nearest'});}
    const r=target.getBoundingClientRect(),view=(target.closest('.dialog')||document.documentElement).getBoundingClientRect(),top=Math.max(r.top,view.top)-6,bottom=Math.min(r.bottom,view.bottom,innerHeight)+6,left=r.left-6,width=r.width+12,height=Math.max(24,bottom-top);
    const w=say.offsetWidth,h=say.offsetHeight,x=Math.max(12,Math.min(innerWidth-w-12,left+width/2-w/2)),y=bottom+16+h<innerHeight?bottom+16:top-16-h>0?top-16-h:Math.max(12,innerHeight-h-12),now=[left,top,width,height,x,y].map(Math.round).join();
    if(now===before)return;hole.style.cssText=`transform:translate(${left}px,${top}px);width:${width}px;height:${height}px`;say.style.transform=`translate(${Math.round(x)}px,${Math.round(y)}px)`;
    if(!before)requestAnimationFrame(()=>{hole.classList.add('move');say.classList.add('move');});before=now;};
  const draw=()=>{const [,title,text]=MARKET_STEPS[step];$('h3',say).textContent=title;$('p',say).textContent=text;$('.count',say).textContent=`${step+1} / ${MARKET_STEPS.length}`;const last=step===MARKET_STEPS.length-1;go('back').hidden=!step;go('skip').hidden=last;go('next').textContent=last?'完成':'下一步';};
  const turn=by=>{const to=step+by;if(to<0)return;if(to>=MARKET_STEPS.length){close();return;}step=to;turned=performance.now();draw();};
  // 换步时卡片在移动，连点会落到滑过来的「跳过」上
  layer.addEventListener('click',e=>{const b=e.target.closest('[data-go]');if(b&&(e.detail===0||performance.now()-turned>400))b.dataset.go==='skip'?close():turn(b.dataset.go==='next'?1:-1);});
  layer.addEventListener('keydown',e=>{e.stopPropagation();if(e.isComposing)return;if(e.key==='Escape'){e.preventDefault();close();}else if(e.key==='ArrowRight'||e.key==='ArrowLeft'){e.preventDefault();turn(e.key==='ArrowRight'?1:-1);}
    else if(e.key==='Tab'){e.preventDefault();const items=[...say.querySelectorAll('button:not([hidden])')],i=items.indexOf(shadow.activeElement);items[(i+(e.shiftKey?-1:1)+items.length)%items.length].focus();}});
  draw();follow();reportChromeLayout();go('next').focus({preventScroll:true});
}
function showDockTip(){if(!CHROME_VIEW||!shadow||PREFS.dockTipSeen||$('#dock-tip',shadow))return;
  const tip=document.createElement('div');tip.id='dock-tip';tip.setAttribute('role','status');
  tip.innerHTML=`<style>#dock-tip{position:fixed;right:18px;top:78px;z-index:30;width:300px;padding:18px 18px 14px;border-radius:16px;background:var(--panel,#1e1e21);color:var(--ink,#eeeef0);box-shadow:0 0 0 1px #ffffff14,0 18px 40px #0007;font-size:13px;line-height:1.55;animation:bs-dock-tip-in .45s cubic-bezier(.32,.72,0,1) both}
#dock-tip.out{animation:bs-dock-tip-out .25s cubic-bezier(.32,.72,0,1) both}#dock-tip b{display:block;font-size:15px;margin-bottom:6px}#dock-tip kbd{display:inline-block;padding:1px 7px;margin:0 2px;border-radius:6px;background:#ffffff14;box-shadow:inset 0 -1px 0 #ffffff1f;font:600 12px inherit}
#dock-tip .row{display:flex;align-items:center;gap:8px;margin:4px 0}#dock-tip button{margin-top:10px;float:right;border:0;border-radius:999px;padding:6px 16px;background:var(--accent,#fb7299);color:#fff;font:600 13px inherit;cursor:pointer}
@keyframes bs-dock-tip-in{from{opacity:0;transform:translateX(24px) scale(.96)}to{opacity:1;transform:none}}@keyframes bs-dock-tip-out{to{opacity:0;transform:translateX(16px) scale(.98)}}
@media (prefers-reduced-motion: reduce){#dock-tip,#dock-tip.out{animation:none}}</style><b>视频坞小技巧</b>
<div class="row">按住 <kbd>Alt</kbd> 指向视频坞里的视频，再按 <kbd>左键</kbd> 直接关掉</div><div class="row">或者用 <kbd>鼠标中键</kbd> 点一下</div><div class="row">直播间现在也会放进视频坞，可以同时开好几个</div><button type="button">知道了</button>`;
  shadow.append(tip);update({dockTipSeen:true});reportChromeLayout();
  const close=()=>{if(!tip.isConnected)return;tip.classList.add('out');setTimeout(()=>{tip.remove();reportChromeLayout();},260);};
  tip.querySelector('button').addEventListener('click',close);setTimeout(close,12000);}
function chromeActive(state){
  if(!CHROME_VIEW||!state?.url)return;if(state.video&&!PREFS.dockTipSeen&&NATIVE_PLATFORM==='windows')setTimeout(showDockTip,1400);let next;try{next=new URL(state.url);}catch{return;}
  // While a navigation is under way the page still reports its old address (history updates, state reads); those
  // reports must not pull the header back. The destination's own report, or 8s without one, ends the wait.
  const kind=pageKind(next);
  const previewed=chromePending?.kind===kind?chromePending.previewed:0;
  if(state.starting)chromePending={kind,until:Date.now()+8000,previewed};else if(kind!=='search'||state.complete)clearSearchBusy();
  else if(chromePending){if(kind!==chromePending.kind&&Date.now()<chromePending.until)return;chromePending=null;}
  /* A starting navigation already tells what history it ends with, so back/forward move once, with the logo and the
     underline, instead of waiting for the page to load and moving again. */
  if(state.starting){
    chromeAssume=chromeDirection==='back'?{forward:true}:chromeDirection==='forward'?{back:true}:{};
    // Anything that is not a back/forward step is a new page: it can go back and has nothing ahead.
    const was=navigationState||{back:false,forward:false};
    navigationState=chromeDirection?{back:was.back||!!chromeAssume.back,forward:was.forward||!!chromeAssume.forward}:{back:true,forward:false};chromeHoldControls=false;
    chromeDirection=null;
  }else{navigationState={back:!!state.back||!!chromeAssume.back,forward:!!state.forward||!!chromeAssume.forward};chromeHoldControls=false;}try{favBackWatch(next,state);}catch{}chromeLocation=next;syncRoute();syncNavigationControls();reportChromeLayout();scheduleHomeLayout();
}
let chromeLayoutKey='',chromeLayoutFrame,webFullscreen=false,immersive=false;
// The player's web fullscreen fills the page; the floating buttons of the header would cover its controls.
// 全屏看视频时，鼠标移到屏幕最上面出现一个小条：退出全屏、关闭视频（像 B 站网页版全屏时顶上那样顺手）
// 盖在视频上的东西不能用毛玻璃（backdrop-filter）：浏览器要读视频画面来模糊，就不再把视频单独交给显卡，NVIDIA 超分随之失效；
// 变透明、挪出屏幕都不算数，只要元素还在就一样
function installFullscreenTopBar(){if(CHROME_VIEW)return;let bar=null,hideTimer=0;
  const build=()=>{bar=document.createElement('div');bar.id='bs-fs-top';bar.setAttribute('role','toolbar');bar.setAttribute('aria-label','全屏操作');
    bar.innerHTML='<button type="button" data-act="exit">退出全屏</button><button type="button" data-act="close">关闭视频</button>';
    const st=document.createElement('style');st.textContent='#bs-fs-top{position:fixed;top:14px;left:50%;z-index:2147483647;display:flex;gap:6px;padding:5px;border-radius:12px;background:rgba(20,20,22,.9);box-shadow:0 8px 28px #0006;transform:translate(-50%,-140%);opacity:0;visibility:hidden;transition:transform 240ms cubic-bezier(.23,1,.32,1),opacity 180ms ease,visibility 0s 240ms;pointer-events:none;font:500 13px/1 system-ui,"Microsoft YaHei UI",sans-serif}#bs-fs-top[data-on]{transform:translate(-50%,0);opacity:1;visibility:visible;transition-delay:0s;pointer-events:auto}#bs-fs-top button{all:unset;cursor:pointer;color:#f2f2f4;padding:8px 14px;border-radius:8px}#bs-fs-top button:hover{background:#ffffff1f}#bs-fs-top button[data-act=close]{color:#ff8fb0}#bs-fs-top button:focus-visible{outline:2px solid #fb7299}';
    bar.append(st);
    bar.addEventListener('click',e=>{const act=e.target.closest('button')?.dataset.act;if(!act)return;bar.removeAttribute('data-on');
      if(act==='exit'){if(document.fullscreenElement)document.exitFullscreen().catch(()=>{});else native('window',{action:'fullscreen'});}
      else native('window',{action:'close-video'});});
    bar.addEventListener('pointerenter',()=>clearTimeout(hideTimer));bar.addEventListener('pointerleave',()=>{hideTimer=setTimeout(()=>bar.removeAttribute('data-on'),700);});};
  const inFull=()=>!!document.fullscreenElement||document.documentElement.dataset.bsFull==='true';
  document.addEventListener('pointermove',e=>{if(!inFull()||pageKind()!=='video'){bar?.removeAttribute('data-on');return;}
    if(!bar)build();const host=document.fullscreenElement||document.body;if(bar.parentNode!==host)host.append(bar);
    // 出现以后 2.5 秒没碰它就收起；多屏时鼠标从顶边直接移到上面那块屏幕，窗口再收不到移动，不能指望「往下移」来收
    if(e.clientY<36){clearTimeout(hideTimer);bar.setAttribute('data-on','');hideTimer=setTimeout(()=>{if(!bar.matches(':hover'))bar.removeAttribute('data-on');},2500);}
    else if(e.clientY>120&&bar.hasAttribute('data-on')&&!bar.matches(':hover')){clearTimeout(hideTimer);hideTimer=setTimeout(()=>bar.removeAttribute('data-on'),400);}},{passive:true});
  // 鼠标移出窗口（比如移到另一块屏幕）就收起
  document.addEventListener('pointerout',e=>{if(e.relatedTarget||!bar)return;clearTimeout(hideTimer);hideTimer=setTimeout(()=>bar.removeAttribute('data-on'),300);},{passive:true});
  document.addEventListener('fullscreenchange',()=>{if(!document.fullscreenElement)bar?.removeAttribute('data-on');});}
// 看大图（评论区笔记图片等）：屏幕中间被一层盖满整个窗口、里面有图片的固定层盖住时，顶栏淡出、底部的坞收起，关掉再回来
function installImmersive(){if(!CONTENT_VIEW)return;let on=false,timer=0;
  const deep=(x,y)=>{let root=document,e=null;for(let i=0;i<8;i++){const n=root.elementFromPoint(x,y);if(!n||n===e)break;e=n;if(n.shadowRoot)root=n.shadowRoot;else break;}return e;};
  const viewer=()=>{let e=deep(innerWidth/2,innerHeight/2);for(let i=0;e&&i<40;i++){if(e.nodeType===1){const cs=getComputedStyle(e);if(cs.position==='fixed'){const r=e.getBoundingClientRect();
        if(r.width>=innerWidth*.95&&r.height>=innerHeight*.95&&cs.visibility!=='hidden'&&Number(cs.opacity)>0&&!e.closest?.('.bpx-player-container,#fullscreen-container,#bs-swipe')&&!e.querySelector?.('.bpx-player-container')&&(e.querySelector?.('img,canvas')||e.shadowRoot?.querySelector('img,canvas')))return true;}}
      e=e.parentNode||e.host;if(e===document)break;}return false;};
  // B 站的笔记大图没有关闭按钮，只能点空白处；补一个
  let closer=null;const showCloser=v=>{if(v&&!closer){closer=document.createElement('button');closer.type='button';closer.id='bs-viewer-close';closer.setAttribute('aria-label','关闭图片');
      closer.innerHTML='<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M6 6l12 12M18 6 6 18"/></svg>';
      closer.style.cssText='position:fixed;top:18px;right:18px;z-index:2147483647;width:44px;height:44px;border-radius:50%;border:0;display:grid;place-items:center;cursor:pointer;color:#fff;background:rgba(20,20,24,.62);backdrop-filter:blur(10px);box-shadow:0 6px 20px rgba(0,0,0,.35);transition:transform .15s,background .15s';
      closer.onmouseenter=()=>{closer.style.background='rgba(251,114,153,.9)';};closer.onmouseleave=()=>{closer.style.background='rgba(20,20,24,.62)';};
      closer.onclick=e=>{e.stopPropagation();const esc=t=>t.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',code:'Escape',keyCode:27,bubbles:true,composed:true}));esc(document);esc(window);
        setTimeout(()=>{if(viewer()){const blank=deep(24,innerHeight/2);blank?.click();}setTimeout(check,120);},250);};
      document.documentElement.append(closer);}
    else if(!v&&closer){closer.remove();closer=null;}};
  const check=()=>{const v=viewer();if(v!==on){on=v;native('immersive',{on});setData(document.documentElement,'bsImmersive',String(on));showCloser(on);}if(on){clearTimeout(timer);timer=setTimeout(check,500);}};
  const soon=()=>{setTimeout(check,350);setTimeout(check,900);};
  document.addEventListener('click',soon,true);document.addEventListener('keydown',e=>{if(e.key==='Escape')soon();},true);
  const leave=()=>{if(on){on=false;native('immersive',{on:false});setData(document.documentElement,'bsImmersive','false');}};document.addEventListener('visibilitychange',()=>{if(document.hidden)leave();});addEventListener('pagehide',leave);if(window.__bsImmersiveLeft!==true){window.__bsImmersiveLeft=true;native('immersive',{on:false});}}
function setImmersive(v){if(!CHROME_VIEW||!shadow)return;immersive=!!v;shadow.host.toggleAttribute('data-immersive',immersive);reportChromeLayout();}
// Windows 的顶栏是单独一层，由外壳收起来；Mac、Linux、安卓的顶栏就在页面里，没有外壳来通知，自己跟着播放器收。
function watchWebFullscreen(){if(CHROME_VIEW)return;let was=false,expandedPlayer=null;
  const player='.bpx-player-container';
  const expanded=player+':is([data-screen=web],[data-screen=webscreen],[data-screen=full])';
  // 直播间的网页全屏不经过 .bpx-player-container：页面给 body 加 player-full-win，把播放器和聊天栏钉到窗口最上面。
  const liveRoom=isLiveRoom();
  const liveFull=()=>liveRoom&&!!document.body?.classList.contains('player-full-win');
  const check=()=>{
    expandedPlayer=document.querySelector(expanded);
    const on=!!(document.fullscreenElement||expandedPlayer||liveFull());syncWideLayout();
    if(!CHROME_HOST&&shadow){
      const full=!!document.fullscreenElement||expandedPlayer?.dataset.screen==='full';
      if(full!==fullActive)window.BiliSpace?.setFullscreen?.(full);
    }
    setData(document.documentElement,'bsWebfull',String(on&&!document.fullscreenElement&&expandedPlayer?.dataset.screen!=='full'));
    if(on!==was){was=on;if(CONTENT_VIEW||NATIVE_PLATFORM==='windows')native('web-fullscreen',{on});}
  };
  // Check replacements in the same mutation batch as attribute changes, before the player can paint.
  const hasExpanded=node=>node.nodeType===1&&(node.matches(expanded)||node.querySelector(expanded));
  new MutationObserver(records=>{
    if(expandedPlayer&&!expandedPlayer.isConnected||records.some(record=>record.type==='attributes'?record.target.matches(player):
      Array.prototype.some.call(record.addedNodes,hasExpanded)))check();
  }).observe(document.documentElement,{subtree:true,childList:true,attributes:true,attributeFilter:['data-screen']});
  // 直播间只盯 body 的 class，不在整棵树上多收一个属性。boot() 在 DOMContentLoaded 之后才调这里，body 已经在了。
  if(liveRoom&&document.body)new MutationObserver(check).observe(document.body,{attributes:true,attributeFilter:['class']});
  document.addEventListener('fullscreenchange',check);
  addEventListener('pageshow',e=>{if(e.persisted)was=null;check();});
  check();
}
function setWebFullscreen(on){if(!CHROME_VIEW||!shadow)return;webFullscreen=!!on;shadow.host.toggleAttribute('data-web-full',webFullscreen);reportChromeLayout();}
const CAPTCHA_SELECTOR='[class*="geetest"],[id*="geetest"],[class*="captcha"],[id*="captcha"],iframe[src*="geetest"],iframe[src*="captcha"]';
function foreignCaptchaVisible(){
  for(const el of document.querySelectorAll(CAPTCHA_SELECTOR)){
    try{
      if(el.closest('input,label,[class*="captcha-input"],[hidden],[aria-hidden="true"]'))continue;
      if(el.closest('#bili-space-login-mount')&&!el.matches('[class*="geetest"],[id*="geetest"],iframe[src*="geetest"],iframe[src*="captcha"]'))continue;
      const r=el.getBoundingClientRect();
      if(r.width<60||r.height<60||r.right<=0||r.bottom<=0||r.left>=innerWidth||r.top>=innerHeight)continue;
      if(['hidden','collapse'].includes(getComputedStyle(el).visibility))continue;
      let parent=el;
      while(parent&&getComputedStyle(parent).opacity!=='0')parent=parent.parentElement;
      if(!parent)return true;
    }catch{}
  }
  return false;
}
function chromeModalOpen(){
  return !!shadow?.querySelector('#settings:not([hidden]),.scrim:not([hidden]),#update-notice,#plugin-dialog,#onboarding,#feedback,#whats-new,#share-card,#news-card,#language-pick,#farewell,#clickgui,#channel-pick,#task-group-trial,#market-guide');
}
function reportChromeLayout(){
  if(!CHROME_VIEW||!shadow)return;cancelAnimationFrame(chromeLayoutFrame);chromeLayoutFrame=requestAnimationFrame(()=>{
    const rects=[],scale=devicePixelRatio||1;
    const add=el=>{if(!el||el.hidden||!el.isConnected)return;const look=getComputedStyle(el);if(look.display==='none'||look.visibility==='hidden'||Number(look.opacity)===0)return;const r=el.getBoundingClientRect();if(r.width>0&&r.height>0)rects.push([Math.floor(r.left*scale),Math.floor(r.top*scale),Math.ceil(r.right*scale),Math.ceil(r.bottom*scale)]);};
    // fixed/absolute descendants that stick out of their container (popups of the login panel and the like)
    const addOverflow=root=>{const box=root.getBoundingClientRect();let n=0;for(const d of root.querySelectorAll('*')){if(++n>400)break;const pos=getComputedStyle(d).position;if(pos!=='fixed'&&pos!=='absolute')continue;
      const r=d.getBoundingClientRect();if(r.width<4||r.height<4)continue;if(r.left<box.left-1||r.top<box.top-1||r.right>box.right+1||r.bottom>box.bottom+1)add(d);}};
    if(!swipeTucked&&!immersive)add($('#chrome',shadow));for(const q of ['#search-panel','#favorites-panel','#account-card','#messages-menu','#header-categories',...(webFullscreen||immersive?[]:['#settings-trigger','.upload','#feed-filter','#feed-filter-panel','#feed-roll','#page-top']),'#toast','#clipboard-video-prompt','.account-manager','#dock-tip','#market-tip'])add($(q,shadow));for(const p of $$('.bs-plugin-panel',shadow))add(p);
    // Windows that other scripts open in this document (the login panel, the thread ripper's settings dialog) sit
    // outside the shadow root; without their rectangles the clicks would land on the page underneath.
    // 验证码的外层容器可能没有尺寸，面板和遮罩由它自己的子元素绘制。
    let foreignModal=foreignCaptchaVisible();
    for(const el of document.querySelectorAll('html>*:not(head):not(body),body>*')){if(el.id==='bili-space-root'||el.matches('style,script,link,meta,template,dialog:not([open])'))continue;
      // 验证码之类直接挂在 body 下的 iframe：看得见才算
      if(el.matches('iframe')){const r=el.getBoundingClientRect();if(r.width<40||r.height<40)continue;}
      if(el.matches('dialog[open]')){let isModal=true;try{isModal=el.matches(':modal');}catch{}if(isModal){foreignModal=true;continue;}}
      if(el.matches('.toast__mask[data-bs-login-progress]:has(.toast__img_loading)'))continue;
      try{if(getComputedStyle(el).pointerEvents!=='none'){add(el);addOverflow(el);}}catch{}}
    const modal=foreignModal||chromeModalOpen();
    const key=JSON.stringify([rects,modal]);if(key===chromeLayoutKey)return;chromeLayoutKey=key;native('chrome-layout',{rects,modal});
  });
}
/* 启动时的本地导航（Windows，见 src/home_start.hpp）：顶栏层记下顶栏，首页记下顶部的频道按钮，各自把屏幕上真正画出来的
   样子交给原生：每一项的物理像素位置、文字、颜色、圆角、字号、字重、字体和去处。原生存起来，下次启动时窗口、缩放、主题、
   语言和下面这些设置都一样，才在网页出来之前照着画、接点击；这边量出来的和记录一致时交接。
   只在记下的内容变了才发：页面刚打开的几秒里约 80ms 合并一次（交接靠它），之后 500ms，改窗口大小停下后再量。
   页面不在顶部时不量，也不随滚动发。不记账号头像、昵称、时钟和推荐。 */
const HOME_LAYOUT_PREFS=['theme','accent','font','language','zoom','autoZoom','autoZoomTarget','showChannels','homeBanner','categorySelection','categoryPreset','feedMargin','feedColumns','feedFixedColumns','searchWidth','trafficLights','logoAutoHide','showClock','experimentalFrost','hideAds','slimPages','wallpaper','wallpaperDim','pluginsDisabled','headerHome','headerSwipe','headerDynamic','headerHistory','headerBrand','headerSearch','headerFavorites','headerWatchlater','headerMessages','headerUpload','headerAccount','headerBack'];
const HOME_LAYOUT_FONTS=['BiliDouyin','Microsoft YaHei UI','Microsoft YaHei','Segoe UI'];
const HOME_LAYOUT_CHANNELS='.channel-items__left a,.channel-link,.bili-header__channel a,.channel-container a,.header-channel a';
var homeLayoutBorn=performance.now(),homeLayoutSent='',homeLayoutTimer=0,homeLayoutRetries=0,homeLayoutCanvas=null,homeLayoutTopWait=false,homeLayoutFontWait=false;
function homeLayoutEnabled(){return CHROME_HOST&&NATIVE_PLATFORM==='windows'&&!(typeof RUNTIME!=='undefined'&&RUNTIME.legacyWin7)&&deviceKind()==='desktop';}
function scheduleHomeLayout(delay,retry=false){
  if(!homeLayoutEnabled())return;if(!retry)homeLayoutRetries=0;clearTimeout(homeLayoutTimer);
  homeLayoutTimer=setTimeout(sendHomeLayout,delay??(performance.now()-homeLayoutBorn<6000?80:500));
}
function sendHomeLayout(){
  homeLayoutTimer=0;let layout=null;
  try{layout=CHROME_VIEW?measureHomeHeader():measureHomeChannels();}catch{layout=null;}
  if(!layout)return;
  // 正在动画、鼠标停在上面或字体还在加载：过一会儿再量
  if(layout.retry){const starting=performance.now()-homeLayoutBorn<6000;if(starting||++homeLayoutRetries<=15)scheduleHomeLayout(starting?120:400,true);return;}
  const key=JSON.stringify([layout,HOME_LAYOUT_PREFS.map(k=>PREFS[k])]);if(key===homeLayoutSent)return;
  homeLayoutSent=key;native('home-layout',layout);
}
// 计算样式里的颜色统一成 rgba(r,g,b,a)；color-mix() 的结果是 color(srgb …)。'' 是透明，null 是认不出的格式。
function homeLayoutColor(value,opacity=1){
  const v=String(value||'').trim().toLowerCase();if(!v||v==='transparent'||v==='none')return '';
  let m=v.match(/^rgba?\(\s*([\d.]+)[\s,]+([\d.]+)[\s,]+([\d.]+)(?:\s*[,/]\s*([\d.]+)(%)?)?\s*\)$/),r,g,b,a=1;
  if(m){r=+m[1];g=+m[2];b=+m[3];if(m[4]!==undefined)a=m[5]?m[4]/100:+m[4];}
  else if((m=v.match(/^color\(srgb\s+([\d.e+-]+)\s+([\d.e+-]+)\s+([\d.e+-]+)(?:\s*\/\s*([\d.]+)(%)?)?\s*\)$/))){r=m[1]*255;g=m[2]*255;b=m[3]*255;if(m[4]!==undefined)a=m[5]?m[4]/100:+m[4];}
  else return null;
  a*=opacity;if(![r,g,b,a].every(Number.isFinite))return null;if(a<.004)return '';
  const c=x=>Math.max(0,Math.min(255,Math.round(x)));return 'rgba('+c(r)+','+c(g)+','+c(b)+','+Math.round(Math.min(1,a)*1000)/1000+')';
}
function homeLayoutChain(el,read){let n=el;for(let i=0;n&&n.nodeType===1&&i<64;i++){read(getComputedStyle(n));n=n.parentElement||n.getRootNode?.().host||null;}}
// 顶栏用 CSS zoom 跟着界面缩放：计算样式里的字号、圆角是缩放前的，要乘上一路累积的 zoom
function homeLayoutZoom(el){if(typeof el.currentCSSZoom==='number'&&el.currentCSSZoom>0)return el.currentCSSZoom;let z=1;homeLayoutChain(el,look=>{const v=parseFloat(look.zoom);if(v>0)z*=v;});return z;}
function homeLayoutOpacity(el){let o=1;homeLayoutChain(el,look=>{const v=parseFloat(look.opacity);if(Number.isFinite(v))o*=v;});return o;}
// 只等这段文字自己正在等的字体：B 站首页把 HarmonyOS 字体切成几十片一直加载（实测 3 秒多才全到齐），而频道按钮用的是系统字体。以前看整个
// document.fonts 的状态，频道布局要在 DOMContentLoaded 之后再等约 0.27 秒才发出去，交接也跟着晚。不能用 document.fonts.check()：字体列表里
// B 站声明了却用不到的网页字体永远是 unloaded，check 永远是 false。这里只看「正在加载、字体族在这段文字的列表里、unicode-range 盖到这段文字」
// 的字体：浏览器画这段文字真要用的字体才会在加载；用回退字体量出来的宽度不对，所以它在加载时仍然要等。
let homeLayoutLoadingFaces=null;
function homeLayoutFontFamilies(list){return String(list||'').split(',').map(f=>f.trim().replace(/^["']|["']$/g,'').toLowerCase()).filter(Boolean);}
function homeLayoutRangeCovers(range,text){
  if(!range||/^u\+0-10ffff$/i.test(range.trim()))return true;
  const spans=[];for(const part of range.split(',')){const m=part.trim().match(/^u\+([0-9a-f?]+)(?:-([0-9a-f]+))?$/i);if(!m)return true;
    if(m[1].includes('?')){spans.push([parseInt(m[1].replace(/\?/g,'0'),16),parseInt(m[1].replace(/\?/g,'f'),16)]);}else spans.push([parseInt(m[1],16),parseInt(m[2]||m[1],16)]);}
  for(const ch of text){const c=ch.codePointAt(0);if(spans.some(([a,b])=>c>=a&&c<=b))return true;}
  return false;
}
function homeLayoutFontReady(look,text){
  if(!document.fonts||typeof document.fonts[Symbol.iterator]!=='function')return true;
  if(!homeLayoutLoadingFaces){homeLayoutLoadingFaces=[];try{for(const face of document.fonts)if(face.status==='loading')homeLayoutLoadingFaces.push(face);}catch{}}
  if(!homeLayoutLoadingFaces.length)return true;
  const families=homeLayoutFontFamilies(look.fontFamily);
  return !homeLayoutLoadingFaces.some(face=>families.includes(String(face.family||'').replace(/^["']|["']$/g,'').toLowerCase())&&homeLayoutRangeCovers(face.unicodeRange,text||' '));
}
function homeLayoutShown(el){
  if(!el?.isConnected||el.closest?.('[hidden]'))return false;
  if(el.checkVisibility&&!el.checkVisibility({opacityProperty:true,visibilityProperty:true}))return false;
  const look=getComputedStyle(el);return look.display!=='none'&&look.visibility!=='hidden'&&!(parseFloat(look.opacity)<=0);
}
function homeLayoutInside(r){return !!r&&r.width>0&&r.height>0&&r.left>=-.5&&r.top>=-.5&&r.right<=innerWidth+.5&&r.bottom<=innerHeight+.5;}
function homeLayoutRect(r,dpr){
  const x=Math.max(0,Math.round(r.left*dpr)),y=Math.max(0,Math.round(r.top*dpr)),w=Math.round(innerWidth*dpr),h=Math.round(innerHeight*dpr);
  return {x,y,w:Math.max(1,Math.min(w-x,Math.round(r.right*dpr)-x)),h:Math.max(1,Math.min(h-y,Math.round(r.bottom*dpr)-y))};
}
function homeLayoutBusy(el){
  if(el.matches?.(':hover'))return true;
  try{return !!el.getAnimations?.({subtree:true}).some(a=>a.playState==='running'&&Number.isFinite(a.effect?.getComputedTiming?.().endTime));}catch{return false;}
}
// 只认 www/t.bilibili.com 的简单路径（原生端还会再校验一遍），参数一律去掉；精选是固定的 #swipe
function homeLayoutHref(href){
  try{const u=new URL(href,location.href);if(u.protocol!=='https:'||u.username||u.password||u.port)return '';
    if(u.hostname==='www.bilibili.com'&&u.pathname==='/'&&u.hash==='#swipe')return 'https://www.bilibili.com/#swipe';
    if(u.hostname!=='www.bilibili.com'&&u.hostname!=='t.bilibili.com')return '';
    const path=u.pathname||'/';return /^\/[A-Za-z0-9/_.-]*$/.test(path)&&!path.includes('//')&&!path.includes('..')&&path.length<=160?'https://'+u.hostname+path:'';}catch{return '';}
}
function homeLayoutFamily(list){const names=String(list||'').split(',').map(s=>s.trim().replace(/^["']|["']$/g,''));return names.find(n=>HOME_LAYOUT_FONTS.includes(n))||'Microsoft YaHei UI';}
function homeLayoutLabel(text){const t=String(text||'').replace(/\s+/g,' ').trim();return t&&[...t].length<=12&&t.length<=16?t:'';}
// 字体的上升高度：文字框顶边加上它就是基线，原生按基线写字，换了渲染方式也对得齐
function homeLayoutMetrics(look,size){
  if(typeof TextMetrics==='undefined'||!('fontBoundingBoxAscent' in TextMetrics.prototype))return null;
  try{homeLayoutCanvas??=document.createElement('canvas');const c=homeLayoutCanvas.getContext('2d');if(!c)return null;
    c.font=(look.fontStyle==='italic'?'italic ':'')+(look.fontWeight||400)+' '+size+'px '+(look.fontFamily||'sans-serif');
    const m=c.measureText('国');return m.fontBoundingBoxAscent>0&&m.fontBoundingBoxDescent>=0?{ascent:m.fontBoundingBoxAscent,descent:m.fontBoundingBoxDescent}:null;}catch{return null;}
}
function homeLayoutTextNode(node,dpr,item){
  const host=node.parentElement,label=homeLayoutLabel(node.data);if(!host||!label)return null;
  const look=getComputedStyle(host);let r=null;
  try{const range=document.createRange();range.setStart(node,node.data.search(/\S/));range.setEnd(node,node.data.replace(/\s+$/,'').length);r=range.getBoundingClientRect?.()||null;}catch{}
  if(!r||!(r.width>0&&r.height>0))r=host.getBoundingClientRect();
  if(!homeLayoutInside(r))return null;
  const size=(parseFloat(look.fontSize)||0)*homeLayoutZoom(host);if(!(size>=8&&size<=40))return null;
  const color=homeLayoutColor(look.color,homeLayoutOpacity(host));if(!color)return null;
  if(!homeLayoutFontReady(look,label))homeLayoutFontWait=true; // 只为真要记的文字等字体
  const ascent=homeLayoutMetrics(look,size)?.ascent??r.height*.8;
  Object.assign(item,{t:label,tx:Math.max(0,Math.round(r.left*dpr)),ty:Math.max(0,Math.round((r.top+ascent)*dpr)),c:color,fs:Math.round(size*100)/100,fw:Math.min(1000,Math.max(100,Math.round(Number(look.fontWeight)||400))),ff:homeLayoutFamily(look.fontFamily)});
  return r;
}
function homeLayoutText(el,dpr,item){
  const walker=document.createTreeWalker(el,NodeFilter.SHOW_TEXT);
  for(let node=walker.nextNode();node;node=walker.nextNode())if(node.data.trim()&&!node.parentElement?.closest('svg,style,script,[hidden]'))return homeLayoutTextNode(node,dpr,item);
  return null;
}
function homeLayoutRing(shadow){
  for(const layer of String(shadow||'').split(/,(?![^(]*\))/)){
    if(!/\binset\b/.test(layer))continue;const color=(layer.match(/(?:rgba?|color)\([^)]*\)/)||[])[0];
    const sizes=layer.replace(/(?:rgba?|color)\([^)]*\)/,'').replace(/\binset\b/,'').trim().split(/\s+/).map(parseFloat);
    if(color&&sizes.length===4&&!sizes[0]&&!sizes[1]&&!sizes[2]&&sizes[3]>0)return {color,width:sizes[3]};
  }
  return null;
}
// 底色、圆角和一圈描边（四边一样的边框，或者 inset 0 0 0 Npx 的阴影）
function homeLayoutBox(el,r,item){
  const look=getComputedStyle(el),zoom=homeLayoutZoom(el),opacity=homeLayoutOpacity(el);
  const bg=homeLayoutColor(look.backgroundColor,opacity);if(bg)item.bg=bg;
  const corner=String(look.borderTopLeftRadius||'0'),radius=corner.endsWith('%')?parseFloat(corner)/100*Math.min(r.width,r.height):(parseFloat(corner)||0)*zoom;
  if(radius>.2)item.rad=Math.round(Math.min(radius,256)*100)/100;
  const width=parseFloat(look.borderTopWidth)||0;
  const ring=width>0&&look.borderTopStyle==='solid'&&['Right','Bottom','Left'].every(s=>look['border'+s+'Width']===look.borderTopWidth&&look['border'+s+'Style']==='solid'&&look['border'+s+'Color']===look.borderTopColor)?{color:look.borderTopColor,width}:homeLayoutRing(look.boxShadow);
  const line=ring&&homeLayoutColor(ring.color,opacity);if(line){item.bc=line;item.bw=Math.round(Math.min(8,Math.max(.25,ring.width*zoom))*100)/100;}
  return item;
}
// 当前页下面那条强调色短线是 ::after 伪元素，按它的计算位置算出来
function homeLayoutUnderline(a,r,dpr){
  const line=getComputedStyle(a,'::after');
  if(!line||/^(none|normal)$/.test(line.content||'none')||line.display==='none'||line.visibility==='hidden'||!(parseFloat(line.opacity)>0)||(line.transform&&line.transform!=='none'))return null;
  const look=getComputedStyle(a),zoom=homeLayoutZoom(a),bl=parseFloat(look.borderLeftWidth)||0,bt=parseFloat(look.borderTopWidth)||0;
  const cw=r.width/zoom-bl-(parseFloat(look.borderRightWidth)||0),ch=r.height/zoom-bt-(parseFloat(look.borderBottomWidth)||0);
  const len=(v,basis)=>{v=String(v||'');return v.endsWith('px')?parseFloat(v):v.endsWith('%')?parseFloat(v)/100*basis:NaN;};
  let left=len(line.left,cw),width=len(line.width,cw),top=len(line.top,ch),height=len(line.height,ch);
  if(!Number.isFinite(width))width=cw-left-len(line.right,cw);if(!Number.isFinite(left))left=cw-width-len(line.right,cw);
  if(!Number.isFinite(height))height=ch-top-len(line.bottom,ch);if(!Number.isFinite(top))top=ch-height-len(line.bottom,ch);
  if(![left,width,top,height].every(Number.isFinite)||width<=0||height<=0)return null;
  const x=r.left+(bl+left)*zoom,y=r.top+(bt+top)*zoom,box={left:x,top:y,right:x+width*zoom,bottom:y+height*zoom,width:width*zoom,height:height*zoom};
  const bg=homeLayoutColor(line.backgroundColor,homeLayoutOpacity(a)*parseFloat(line.opacity));if(!bg||!homeLayoutInside(box))return null;
  const item={k:'box',u:true,...homeLayoutRect(box,dpr),bg},corner=(parseFloat(line.borderTopLeftRadius)||0)*zoom;if(corner>.2)item.rad=Math.round(corner*100)/100;
  return item;
}
// 搜索框里的提示文字：在输入框内容区里垂直居中
function homeLayoutPlaceholder(input,dpr){
  const label=homeLayoutLabel(input?.placeholder);if(!label||!homeLayoutShown(input))return null;
  const r=input.getBoundingClientRect();if(!homeLayoutInside(r))return null;
  const look=getComputedStyle(input),hint=getComputedStyle(input,'::placeholder'),zoom=homeLayoutZoom(input),px=k=>(parseFloat(look[k])||0)*zoom;
  const size=(parseFloat(hint.fontSize||look.fontSize)||0)*zoom;if(!(size>=8&&size<=40))return null;
  const color=homeLayoutColor(hint.color||look.color,homeLayoutOpacity(input));if(!color)return null;
  const left=r.left+px('borderLeftWidth')+px('paddingLeft'),top=r.top+px('borderTopWidth')+px('paddingTop');
  const box={left,top,right:r.right-px('borderRightWidth')-px('paddingRight'),bottom:r.bottom-px('borderBottomWidth')-px('paddingBottom')};box.width=box.right-box.left;box.height=box.bottom-box.top;
  const metrics=homeLayoutMetrics(hint.fontFamily?hint:look,size)||{ascent:size*.92,descent:size*.24},baseline=top+(box.height-(metrics.ascent+metrics.descent))/2+metrics.ascent;
  if(!homeLayoutInside(box)||baseline<=top||baseline>box.bottom)return null;
  if(!homeLayoutFontReady(hint.fontFamily?hint:look,label))homeLayoutFontWait=true;
  return {k:'text',...homeLayoutRect(box,dpr),t:label,tx:Math.round(left*dpr),ty:Math.round(baseline*dpr),c:color,fs:Math.round(size*100)/100,fw:Math.min(1000,Math.max(100,Math.round(Number(hint.fontWeight||look.fontWeight)||400))),ff:homeLayoutFamily(hint.fontFamily||look.fontFamily)};
}
function homeLayoutBase(part){
  const dpr=devicePixelRatio||1;
  return {part,v:1,w:Math.round(innerWidth*dpr),h:Math.round(innerHeight*dpr),dpr:Math.round(dpr*10000)/10000,
    theme:(CHROME_VIEW?root?.dataset.theme:document.documentElement.dataset.bsTheme)==='light'?'light':'dark',
    lang:uiLanguage(),ui:Math.round(headerZoom()*1000)/1000,zoom:Math.round((CHROME_VIEW?1:pageZoom)*1000)/1000,items:[]};
}
// 顶栏：只在首页、没滚动、没有弹窗和展开的分区时量，这就是启动时的样子
function measureHomeHeader(){
  if(!CHROME_VIEW||!shadow||document.visibilityState==='hidden'||pageKind()!=='home')return null;
  if(swipeTucked||immersive||webFullscreen||pageScrolled||chromeModalOpen()||foreignCaptchaVisible()||document.querySelector('dialog[open]')||$('.back',shadow)?.getAttribute('aria-expanded')==='true')return null;
  const chrome=$('#chrome',shadow);if(!chrome||!homeLayoutShown(chrome))return null;
  const bar=chrome.getBoundingClientRect();if(!homeLayoutInside(bar)||bar.top>1)return null;
  if(homeLayoutBusy(chrome))return {retry:true};
  const layout=homeLayoutBase('header'),dpr=layout.dpr,items=layout.items;homeLayoutFontWait=false;homeLayoutLoadingFaces=null;
  const head=homeLayoutBox(chrome,bar,{k:'box',...homeLayoutRect(bar,dpr)});if(head.bg||head.bc)items.push(head);
  const brand=$('.brand-label',shadow);
  if(brand&&homeLayoutShown(brand)){const walker=document.createTreeWalker(brand,NodeFilter.SHOW_TEXT);for(let node=walker.nextNode();node;node=walker.nextNode()){const piece={k:'text'},box=homeLayoutTextNode(node,dpr,piece);if(box)items.push({...piece,...homeLayoutRect(box,dpr)});}}
  for(const a of $$('.primary-nav a[data-route]',shadow)){
    if(!homeLayoutShown(a))continue;const r=a.getBoundingClientRect();if(!homeLayoutInside(r))continue;
    const item=homeLayoutBox(a,r,{k:'link',...homeLayoutRect(r,dpr)});if(!homeLayoutText($('.route-text',a)||a,dpr,item))continue;
    const href=homeLayoutHref(a.href);if(href)item.href=href;items.push(item);
    if(a.getAttribute('aria-current')==='page'){const line=homeLayoutUnderline(a,r,dpr);if(line)items.push(line);}
  }
  const search=$('.header-right>.search',shadow);
  if(search&&homeLayoutShown(search)){const r=search.getBoundingClientRect();if(homeLayoutInside(r)){const box=homeLayoutBox(search,r,{k:'box',...homeLayoutRect(r,dpr)});if(box.bg||box.bc)items.push(box);const field=$('input',search),hint=field&&homeLayoutPlaceholder(field,dpr);if(hint)items.push(hint);}}
  // 没登录时的「登录」入口；登录后是头像，不记
  const account=$('.account-wrap>.account',shadow);
  if(account&&homeLayoutShown(account)&&/^https:\/\/passport\.bilibili\.com\/login/.test(account.href||'')&&!account.querySelector('img,picture,canvas')&&(getComputedStyle(account).backgroundImage||'none')==='none'){
    const r=account.getBoundingClientRect();if(homeLayoutInside(r)){const item=homeLayoutBox(account,r,{k:'link',...homeLayoutRect(r,dpr)});if(homeLayoutText(account,dpr,item))items.push(item);}
  }
  for(const b of $$('.window-actions:not([hidden]) [data-window],.lights:not([hidden]) [data-window]',shadow)){
    const k={minimize:'min',maximize:'max',close:'close'}[b.dataset.window];if(!k||!homeLayoutShown(b))continue;
    const r=b.getBoundingClientRect();if(!homeLayoutInside(r))continue;
    const item=homeLayoutBox(b,r,{k,...homeLayoutRect(r,dpr)}),icon=b.closest('.window-actions')&&$('svg',b);
    if(icon&&homeLayoutShown(icon)){
      const s=icon.getBoundingClientRect(),look=getComputedStyle(icon),stroke=parseFloat(look.strokeWidth),c=homeLayoutColor(look.stroke&&look.stroke!=='none'?look.stroke:look.color,homeLayoutOpacity(icon));
      if(c&&stroke>0&&s.width>=2&&s.height>=2&&homeLayoutInside(s))Object.assign(item,{ix:Math.round(s.left*dpr),iy:Math.round(s.top*dpr),iw:Math.round(s.width*dpr),ih:Math.round(s.height*dpr),c,sw:Math.round(Math.min(6,Math.max(.25,stroke))*100)/100});
    }
    items.push(item);
  }
  if(homeLayoutFontWait)return {retry:true};
  if(items.length>48)items.length=48;
  return items.some(i=>i.k==='link'&&i.href)?layout:null;
}
// 首页：顶部 300 像素以内看得见的频道按钮；页面没在顶部时不量
function measureHomeChannels(){
  if(!CONTENT_VIEW||pageKind()!=='home'||document.visibilityState==='hidden'||document.readyState==='loading'||document.documentElement.dataset.bsSwipe==='true')return null;
  if(scrollY>2||(document.scrollingElement?.scrollTop||0)>2){homeLayoutWaitTop();return null;}
  // 首页壁纸是图片，原生画不出来：不记，下次启动照旧走启动页
  if(!document.body||document.documentElement.dataset.bsWallpaper==='true'||!(document.documentElement.getBoundingClientRect().width>0))return null;
  const page=homeLayoutColor(getComputedStyle(document.body).backgroundColor)||homeLayoutColor(getComputedStyle(document.documentElement).backgroundColor);
  if(!page||!page.endsWith(',1)'))return null;
  const links=[...document.querySelectorAll(HOME_LAYOUT_CHANNELS)];
  if(!links.length&&PREFS.showChannels&&performance.now()-homeLayoutBorn<6000)return {retry:true};
  const layout=homeLayoutBase('channels'),dpr=layout.dpr,items=layout.items;layout.page=page;homeLayoutFontWait=false;homeLayoutLoadingFaces=null;
  for(const a of links){
    if(items.length>46)break;
    if(!homeLayoutShown(a))continue;const r=a.getBoundingClientRect();if(!homeLayoutInside(r)||r.top>=300)continue;
    if(homeLayoutBusy(a))return {retry:true};
    const item=homeLayoutBox(a,r,{k:'link',...homeLayoutRect(r,dpr)});if(!homeLayoutText(a,dpr,item))continue;
    const href=homeLayoutHref(a.href);if(href)item.href=href;items.push(item);
    // 大图标频道（动态、热门）图标的彩色圆底
    let n=0;for(const d of a.querySelectorAll('*')){if(++n>24)break;if(d.closest('svg')||!homeLayoutColor(getComputedStyle(d).backgroundColor)||!homeLayoutShown(d))continue;const dr=d.getBoundingClientRect();if(dr.width<12||dr.height<12||!homeLayoutInside(dr))continue;items.push(homeLayoutBox(d,dr,{k:'box',...homeLayoutRect(dr,dpr)}));break;}
  }
  if(homeLayoutFontWait)return {retry:true};
  if(items.length>48)items.length=48;
  return layout;
}
function homeLayoutWaitTop(){if(homeLayoutTopWait)return;homeLayoutTopWait=true;const back=()=>{if(scrollY>2)return;removeEventListener('scroll',back);homeLayoutTopWait=false;scheduleHomeLayout();};addEventListener('scroll',back,{passive:true});}
function installHomeLayoutRecorder(){
  if(!CONTENT_VIEW||!homeLayoutEnabled())return;
  // 装上就量一次（boot 在 DOMContentLoaded 里，页面已经排好）：首页的布局就绪得越早，本地导航交接得越早
  sendHomeLayout();requestAnimationFrame(()=>scheduleHomeLayout(0));for(const ms of [500,1500,3500])setTimeout(()=>scheduleHomeLayout(0),ms);
  addEventListener('load',()=>scheduleHomeLayout(),{once:true});addEventListener('resize',()=>scheduleHomeLayout(500));
  document.fonts?.addEventListener?.('loadingdone',()=>scheduleHomeLayout(performance.now()-homeLayoutBorn<6000?40:undefined));
  const watch=()=>{const bar=document.querySelector('.bili-header__channel,.channel-container');if(!bar)return false;new MutationObserver(()=>scheduleHomeLayout()).observe(bar,{subtree:true,childList:true,attributes:true,attributeFilter:['class','style','href','hidden']});return true;};
  if(!watch())addEventListener('load',watch,{once:true});
}
// Ctrl+wheel over the header zooms one step per notch; the client animates the step instead of the browser jumping.
// Over a page the host does the same before the page sees the wheel (comp::forwardMouse), so pages keep no blocking
// wheel listener for it and still zoom when they never saw the Ctrl key.
function installZoomWheel(){let at=0;addEventListener('wheel',e=>{if(!e.ctrlKey)return;e.preventDefault();const now=performance.now();if(now-at<90||!e.deltaY)return;at=now;native('zoom-step',{dir:e.deltaY<0?1:-1});},{passive:false});}
function installChromeView(){
  if(!CHROME_VIEW||!shadow)return;
  // A click on the separate header WebView can leave keyboard focus there after the feed is visible.
  let rightDown=false;
  const cancelRight=()=>{if(rightDown){rightDown=false;native('swipe-key',{action:'cancel'});}};
  const routeKey=e=>{
    if(!swipeArrows.includes(e.key))return;
    const down=e.type==='keydown';
    const usable=swipeOn&&pageKind(chromeLocation||location)==='swipe'&&!swipeKeyFiltered(e)&&!chromeModalOpen()&&!swipeHeaderMenuOpen()&&
      !foreignCaptchaVisible()&&!document.querySelector('dialog[open]')&&
      !e.composedPath().some(n=>n.matches?.('[role="menu"],[role="menuitem"],[role="dialog"],[role="listbox"],.bs-plugin-panel'));
    if(!usable){if(e.key==='ArrowRight')cancelRight();return;}
    if(!down&&(e.key!=='ArrowRight'||!rightDown))return;
    if(e.key==='ArrowRight')rightDown=down;
    e.preventDefault();e.stopImmediatePropagation();
    native('swipe-key',{key:e.key,action:down?'down':'up',repeat:e.repeat});
  };
  addEventListener('keydown',routeKey);addEventListener('keyup',routeKey);addEventListener('blur',cancelRight);
  document.addEventListener('focusin',cancelRight,true);
  // Links in the header open on the visible page, never inside the header view.
  shadow.addEventListener('click',e=>{const step=e.composedPath().find(n=>n.dataset?.window==='back'||n.dataset?.window==='forward');if(step&&!step.disabled){const d=chromeDirection=step.dataset.window;setTimeout(()=>{if(chromeDirection===d)chromeDirection=null;},1500);}},true);
  shadow.addEventListener('click',e=>{if(e.defaultPrevented||e.button)return;const a=e.composedPath().find(n=>n.tagName==='A'&&n.href);if(a&&/^https?:/i.test(a.href)){e.preventDefault();native('navigate',{url:a.href});}});
  // Reported when something can have changed, not on a timer: DOM changes (plus one late check for the motion that
  // follows them), finished transitions and animations, and window resizes.
  let settle;const changed=()=>{reportChromeLayout();clearTimeout(settle);settle=setTimeout(reportChromeLayout,450);scheduleHomeLayout();};
  new MutationObserver(changed).observe(shadow,{subtree:true,childList:true,attributes:true,attributeFilter:['hidden','class','style','data-open','aria-expanded','data-categories']});
  new MutationObserver(changed).observe(document.documentElement,{subtree:true,childList:true,attributes:true,attributeFilter:['open','hidden','class','style']});
  for(const type of ['transitionend','animationend','animationcancel'])shadow.addEventListener(type,reportChromeLayout,true);
  addEventListener('resize',changed);
  installZoomWheel();
  surfaceRevealed();acceptRouteOrigin('');native('navigation-state',{action:'read'});reportChromeLayout();
  document.fonts?.addEventListener?.('loadingdone',()=>scheduleHomeLayout());scheduleHomeLayout();
}
let resumeMedia=[];
function tabShown(){if(pageKind()==='video')cardMorphIncomingShown();else cardMorphOutClear();if(swipe){swipe.tabAway=false;swipeAway();}reportTabInfo();refreshMessageUnread?.(true);const media=[...resumeMedia,...(window.__bsEarlyPaused||[])].filter(m=>m.isConnected);resumeMedia=[];window.__bsEarlyPaused=[];for(const m of new Set(media))m.play?.().catch(()=>{});}
function tabHidden(){cardMorphOutClear();cardMorphBackClear();closeCommentImageMenu?.();if(swipe){swipe.tabAway=true;swipeAway();}resumeMedia=[...document.querySelectorAll('video,audio')].filter(m=>m!==nativePipVideo&&!m.paused&&!m.ended);for(const m of resumeMedia)m.pause();closeSearchPanel?.();favoritesController?.close();hideMessageMenu?.(true);}
window.addEventListener('load',()=>{reportTabInfo();const title=document.querySelector('title');if(title)new MutationObserver(reportTabInfo).observe(title,{childList:true,characterData:true,subtree:true});},{once:true});
// macOS 那种连续圆角：转角是超椭圆，弧线从更远处开始弯，比一段圆弧顺。同样的半径下超椭圆会显得方，所以半径放大 1.5 倍
// 再配 superellipse(1.5)（测试窗口里对过几组，这组最像 macOS 的窗口角）。只改我们自己的样式表：像素圆角才改，
// 百分比（头像这类正圆）和 100 像素以上（胶囊形）保持正圆；B 站自己的样式、评论树的拐弯线不动。
const MAC_CORNER_SCALE=1.5,MAC_CORNER_SHAPE='superellipse(1.5)',macCornerSheets=new WeakSet();
const MAC_CORNER_LONGHANDS=['border-top-left-radius','border-top-right-radius','border-bottom-right-radius','border-bottom-left-radius'];
function macCornerRules(rules){for(const r of rules){if(r.cssRules)macCornerRules(r.cssRules);const st=r.style;if(!st||st.getPropertyValue('corner-shape'))continue;let changed=false;
  for(const k of MAC_CORNER_LONGHANDS){const v=st.getPropertyValue(k).trim();if(!v)continue;const parts=v.split(/\s+/);
    if(!parts.every(x=>/^\d+(\.\d+)?px$/.test(x)&&parseFloat(x)<100))continue;
    st.setProperty(k,parts.map(x=>+(parseFloat(x)*MAC_CORNER_SCALE).toFixed(2)+'px').join(' '),st.getPropertyPriority(k));changed=true;}
  if(changed)st.setProperty('corner-shape',MAC_CORNER_SHAPE);}}
function macCornerSheet(sheet){if(!sheet||macCornerSheets.has(sheet))return;macCornerSheets.add(sheet);try{macCornerRules(sheet.cssRules);}catch{}}
function sweepMacCorners(){if(!macCornersSupported())return;
  for(const el of document.querySelectorAll('style[id^="bs-"],style#bili-space-style'))macCornerSheet(el.sheet);
  if(shadow){for(const el of shadow.querySelectorAll('style'))macCornerSheet(el.sheet);for(const sh of shadow.adoptedStyleSheets||[])macCornerSheet(sh);}}
let macCornerQueued=false;
const macCornersSupported=()=>typeof CSS!=='undefined'&&typeof CSS.supports==='function'&&CSS.supports('corner-shape',MAC_CORNER_SHAPE);
function installMacCorners(){if(!macCornersSupported())return;sweepMacCorners();
  // 后来插进来或者整段换掉的样式（菜单、弹窗、设置页）：下一帧再过一遍，处理过的样式表不会重复放大
  const queue=()=>{if(macCornerQueued)return;macCornerQueued=true;requestAnimationFrame(()=>{macCornerQueued=false;sweepMacCorners();});};
  const watch=node=>node&&new MutationObserver(queue).observe(node,{childList:true,subtree:true,characterData:true});
  watch(document.head||document.documentElement);if(shadow)watch(shadow);if(document.documentElement!==document.head)new MutationObserver(m=>{if(m.some(x=>[...x.addedNodes].some(n=>n.localName==='style')))queue();}).observe(document.documentElement,{childList:true});}
function prepareShell(){if(root||!document.documentElement)return;applyUiScale();style=document.createElement('style');style.id='bili-space-style';style.textContent=pageCss;document.documentElement.append(style);{const darkNow=PREFS.theme==='dark'||(PREFS.theme==='system'&&mediaTheme.matches);document.documentElement.dataset.bsTheme=darkNow?'dark':'light';}if(!CHROME_VIEW){if(pageKind()==='video'){cardMorphIntake();cardMorphIncoming(videoLoadingKey());}else cardMorphBackStart();}applyPageFlags();mountShell();applyHeaderPreferences();const dark=PREFS.theme==='dark'||(PREFS.theme==='system'&&mediaTheme.matches);root.dataset.theme=dark?'dark':'light';document.documentElement.dataset.bsTheme=dark?'dark':'light';root.style.setProperty('--accent',PREFS.accent);if(pageKind()==='search')setLoading(true);startPagePending();surfaceRevealed();installMacCorners();}
function boot(){
  prepareShell();native('app-visibility');installMobile();installTV();installFloatingChannels();installHomePrewarm();installCardMorph();installVideoLinkFit();installForeignLayerWatch();installCornerReveal();installFullscreenTopBar();installPlayerInteractions();
  if(PAGE_VIEW)installCommentImageMenu(document);
  if(pageKind()==='video'){beginVideoLoading();settleVideoLoading();}
  // Player links may switch in place or be handled by the site. The media and document events own their loading feedback.
  document.addEventListener('click',e=>{
    if(CHROME_VIEW||pageKind()==='video'||e.button!==0||e.ctrlKey||e.metaKey||e.shiftKey||e.altKey)return;
    const link=e.composedPath().find(el=>el?.matches?.('a[href]'));if(!link||link.hasAttribute('download')||(link.target&&link.target!=='_self'))return;
    try{const url=new URL(link.href,location.href);if(/(^|\.)bilibili\.com$/i.test(url.hostname)&&/\/video\/BV[a-z0-9]{10}/i.test(url.pathname))beginVideoLoading(url.href);}catch{}
  },true);
  // One-time migration: profiles that never touched the category list still carry all 18.
  if(!Number(INITIAL.categoryPreset)&&Array.isArray(PREFS.categorySelection)&&PREFS.categorySelection.length===CATEGORIES.length)update({categorySelection:DEFAULT_CATEGORIES.slice(),categoryPreset:1});
  if(!PREFS.experimentalControlsV1)update({srMode:'off',fiMode:'off',experimentalControlsV1:true});
  // 补帧默认改成 120 帧：还停在旧默认 60 的改一次，以后自己再选什么都不动
  if(!PREFS.fiDefault120)update({fiFps:Number(PREFS.fiFps)===60?120:PREFS.fiFps,fiDefault120:true});
  applyPreferences(); // syncRoute already mounted the banner and compacted the active home feed.
  if(!homeFeedActive())markAds();
  linkifyDescriptions();cacheSpaceBackgrounds();mountPlayerTools();startGpu();startInterpolation();if(ownSr()){let warned=null;try{warned=localStorage.getItem('bs-test-warned');}catch{}const run=typeof PLUGIN_TOKEN!=='undefined'?PLUGIN_TOKEN:'';if(!run||warned!==run){try{localStorage.setItem('bs-test-warned',run);}catch{}toast('测试功能已开启：超分可能卡顿或闪烁。');}}
  if(CONTENT_VIEW&&pageKind()==='video'){
    const finish=()=>{clearTimeout(fallback);document.removeEventListener('playing',finish,true);refreshAccount();};
    const fallback=setTimeout(finish,4500);
    document.addEventListener('playing',finish,true);
  }else refreshAccount();
  if(pageKind()==='search'&&document.readyState!=='complete')setLoading(true);watchSearchReady();
  window.addEventListener('load',()=>setLoading(false),{once:true});
  window.addEventListener('focus',()=>{refreshAccount();refreshMessageUnread(true);});
  let unreadTimer=setInterval(()=>refreshMessageUnread(),60000),unreadReadTimer;
  document.addEventListener('visibilitychange',()=>{if(!document.hidden)refreshMessageUnread(true);});
  document.addEventListener('click',()=>{if(pageKind()==='messages'){clearTimeout(unreadReadTimer);unreadReadTimer=setTimeout(()=>refreshMessageUnread(true),1200);}},true);
  window.addEventListener('pagehide',()=>{clearInterval(unreadTimer);unreadTimer=null;clearTimeout(unreadReadTimer);messageRequest?.abort();});
  window.addEventListener('pageshow',()=>{if(!unreadTimer)unreadTimer=setInterval(()=>refreshMessageUnread(),60000);refreshMessageUnread(true);});
  for(const method of ['pushState','replaceState']){
    const original=history[method];
    history[method]=function(...args){const result=Reflect.apply(original,this,args);syncRoute();scheduleScan();return result;};
  }
  window.addEventListener('popstate',()=>{syncRoute();scheduleScan();});
  window.addEventListener('hashchange',syncSwipeHash);setTimeout(syncSwipeHash,0);
  window.addEventListener('pagehide',()=>{if(swipe)native('swipe-state',{on:false});});
  window.addEventListener('hashchange',syncRoute);
  // Danmaku and live-chat lines arrive many times a second and never need a page scan (ads, links, player tools).
  const SCAN_QUIET='#bili-space-root,.bs-player-tool,.bs-cc-picker,.bs-video-info,.bs-gpu-canvas,.bs-pw-badge,.home-card-blacklist-overlay[data-bili-space-inline=true],.bili-danmaku-x-dm,.b-danmaku,#chat-items';
  const observer=new MutationObserver(records=>{
    releaseDetachedLoops(records);
    if(accessibleCc&&(!accessibleCc.player.isConnected||(accessibleCc.panel&&!accessibleCc.panel.isConnected)))syncAccessibleCc();
    const home=document.documentElement.dataset.bsPage==='home';
    // Only a marked card can stop being an ad through a change inside it. Other marked nodes
    // match AD_SELECTOR themselves.
    const inAdCard=node=>!!node?.closest('[data-bs-ad=true]')?.matches(FEED_CARD+','+AD_CONTAINER);
    const needsScan=r=>{
      const target=r.target.nodeType===1?r.target:r.target.parentElement;
      // The carousel stays mounted while hidden as an ad and keeps rotating every 5 s
      // (link, dots, text, tag). Nothing in it affects the cards.
      if(home&&target?.closest('.recommended-swipe'))return false;
      if(r.type==='attributes'){
        if(!home)return false;
        if(r.attributeName==='src')return !!target.closest('[data-bs-stuck=true]')||
          (target.matches('img')&&!target.getAttribute('src')&&!!target.closest(FEED_CARD));
        if((r.attributeName==='style'||r.attributeName==='hidden')&&!target.matches(FEED_CARD))return false;
        if(!target.closest('.bili-feed4-layout'))return false;
        if(r.attributeName==='id')return target.id==='slide_ad'||inAdCard(target);
        return r.attributeName!=='class'||target.matches(FEED_CARD)||target.matches(AD_LABEL)||target.matches(AD_SELECTOR)||inAdCard(target);
      }
      if(target?.closest('.basic-desc-info,.desc-info-text,#v_desc .info,'+AD_LABEL))return true;
      if(home&&r.removedNodes.length){
        if(inAdCard(target))return true;
        // Removing the last link or image can turn an existing card back into a skeleton.
        if(target?.closest(FEED_CARD)&&[...r.removedNodes].some(n=>n.nodeType===1&&
          (n.matches('a,img')||n.querySelector('a,img'))))return true;
      }
      return [...r.addedNodes].some(n=>n.nodeType===1&&!n.closest(SCAN_QUIET));
    };
    if(!home){if(records.some(needsScan))scheduleScan();return;}
    // The bundled blocker adds owner classes and a button in the same delivery as the cards.
    // Ignore its presentation changes without discarding other mutations in that batch.
    const changes=records.filter(needsScan);
    if(changes.length)scheduleScan(appendedHomeCards(changes));
  });observer.observe(document.body,{childList:true,subtree:true,characterData:true,attributes:true,
    attributeFilter:['class','style','hidden','id','data-ad-label','src']});
  // Links need their old value. Asking for old values above would also copy the inline style
  // on every player and danmaku style change, so links get an observer of their own.
  new MutationObserver(records=>{
    if(document.documentElement.dataset.bsPage!=='home')return;
    // B站 adds spm_id_from to a link on its first click or right-click; the carousel rotates its own link.
    if(records.some(r=>r.target.closest(FEED_CARD)&&r.target.closest('.bili-feed4-layout')&&!r.target.closest('.recommended-swipe')&&
      withoutSpm(r.oldValue)!==withoutSpm(r.target.getAttribute(r.attributeName))))scheduleScan();
  }).observe(document.body,{subtree:true,attributes:true,attributeOldValue:true,attributeFilter:['href','data-target-url']});
  mediaTheme.addEventListener('change',applyPreferences);
  document.addEventListener('pointerdown',applyAudioBoost,{passive:true});document.addEventListener('keydown',applyAudioBoost);document.addEventListener('loadedmetadata',applyAudioBoost,true);window.addEventListener('pagehide',stopSoundBalance);window.addEventListener('pageshow',applyAudioBoost);
  const controls=document.createElement('div');controls.className='bs-pip-controls';controls.innerHTML='<button type="button" aria-label="返回客户端" title="返回客户端"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 3H3v5M3 3l7 7M14 3h7v18H3v-7"/></svg></button><button class="bs-pip-play" type="button" data-paused="true" aria-label="播放" aria-pressed="false"><svg viewBox="0 0 24 24" aria-hidden="true"><path class="pip-play-glyph" d="M8 5l11 7-11 7z"/><g class="pip-pause-glyph"><path d="M7 5v14M17 5v14"/></g></svg></button>';
  document.body.append(controls);$('button',controls).onclick=()=>native('window',{action:'pip'});$('.bs-pip-play',controls).onclick=()=>{const v=playbackVideo();if(v){if(v.paused)v.play().catch(()=>{});else v.pause();}syncPipPlayback();};
  for(const type of ['timeupdate','seeked'])document.addEventListener(type,e=>{if(e.target instanceof HTMLVideoElement&&PREFS.highEnergy)tickHighEnergy(e.target);},true);
  document.addEventListener('durationchange',e=>{if(e.target instanceof HTMLVideoElement&&PREFS.highEnergy&&hiState.points.length)drawHighEnergyMarks();},true);
  for(const type of ['play','pause','ended','emptied'])document.addEventListener(type,()=>{syncPipPlayback();if(pipDanmaku.timer)pipDanmaku.tick();},true);document.addEventListener('loadedmetadata',()=>{if(pipActive)syncPipPresentation();},true);
  window.addEventListener('resize',()=>{layoutHeaderLeading();syncPipPresentation();});
  scheduleHeaderClock();syncPipPlayback();watchVideoLoading();watchWebFullscreen();installImmersive();watchPageScroll();watchWatched();installLiveBlock();installSentComments();
  document.addEventListener('keydown',e=>{
    if(e.ctrlKey&&e.key.toLowerCase()==='w'){e.preventDefault();e.stopImmediatePropagation();native('window',{action:'close'});return;}
    if(e.ctrlKey&&e.key===','){e.preventDefault();openSettings();}
    if(e.key==='Escape'){if(!$('#settings',shadow).hidden)closeSettings();if(pipActive)native('window',{action:'pip'});}
    if(e.key==='F5'){e.preventDefault();native('window',{action:'reload'});}
  });
  document.addEventListener('mousedown',e=>{if(pipActive&&e.button===0&&!e.target.closest('button'))native('window',{action:'drag',screenX:e.screenX,screenY:e.screenY});});
  document.addEventListener('click',e=>{
    const button=e.target.closest?.('#bili-space-video-download');
    const cancel=e.target.closest?.('#bili-space-download-cancel');if(cancel){e.preventDefault();e.stopPropagation();if(cancel.disabled)return;downloadCancelling=true;cancel.disabled=true;cancel.textContent='取消中';const label=$('#bili-space-download-progress');if(label)label.textContent='正在取消下载…';native('downloader',{action:'cancel'});return;}
    if(!button)return;
    e.preventDefault();e.stopPropagation();requestDownload();
  },true);
  window.BiliSpace={toggleDanmakuList,acceptExtensions,acceptDevLog,fullReadyAt,tourBackdrop,offerClipboardVideo,clipboardVideoTarget,refreshMessageUnread,acceptUpdateStatus,videoLinkCopied,pauseForTray,restoreFromTray,setPlayerVolume,acceptSearchHistory,beginNavigation,showAccountCard,hideAccountCard,surfaceRevealed,beginVideoLoading,finishVideoLoading,cancelVideoLoading,revealFade,chromeActive,chromeStep,tabShown,tabHidden,setMemoryPressure,homeBubble,ctrlHome,proxyStatus,proxyState,proxyToast(text){if(!CONTENT_VIEW)toast(text);},pluginsChanged(){if(shadow&&!$('#settings',shadow).hidden&&currentTab==='plugins')renderSettings();},
    openSettings,closeSettings,update,markAds,requestPip,setLoading,refreshAccount,syncRoute,checkProxyRegion,
    downloaderStatus(info){
      downloaderInfo={...downloaderInfo,...(info||{})};
      const line=$('#downloader-status',shadow);if(line)line.textContent=downloaderInfo.message||'';
      const button=$('#bili-space-video-download');if(button)button.hidden=!downloadShown();
    },
    acceptDownloadQueue(value){window.BiliDesktop44?.acceptQueue(value);},
    resolveQueuedDownload(item){return window.BiliDesktop44?.resolveQueuedDownload(item);},
    mediaCommand(command){window.BiliDesktop44?.mediaCommand(command);},
    openLoginPanel(){accountsController?.openLogin();},
    closeLoginPanel(){accountsController?.closeLogin();},
    acceptAccountState(state){if(state.event==='login'||state.event==='signed-out'){accountRequest?.abort();accountRequest=null;accountChecked=0;accountProfile=null;renderAccountCard();}accountsController?.accept(state);},
    acceptCommunityState(state){window.BiliCommunity44?.acceptState(state);},
    downloadProgress,
    downloadPhase(text){const button=$('#bili-space-video-download');if(!downloadCancelling&&button?.dataset.state==='busy'){$('span',button).textContent=String(text||'下载中');downloadDisplay(text==='合并中'?'下载完成 · 正在合并音视频…':String(text||'下载中'));}},
    downloadStarted(){const button=$('#bili-space-video-download');if(button?.dataset.state==='busy'){downloadCancelling=false;$('span',button).textContent='下载中';const cancel=$('#bili-space-download-cancel');if(cancel){cancel.dataset.started='true';cancel.hidden=false;cancel.disabled=false;}downloadDisplay('0% · 0 B/s · 预计剩余 计算中');}},
    downloadResult(result){settleDownload(Boolean(result?.ok),String(result?.message||''));},
    downloaderNotice(text){toast(String(text||''));},
    bossHotkeyConflict(){if(!CONTENT_VIEW)toast('Alt+Q 已被占用，老板键未开启');},
    commentImageSaveResult(ok){if(!CONTENT_VIEW)toast(ok?'图片已保存':'图片保存失败');},
    acceptConfig(next,ack,origin){if(origin===VIEW_ID&&ack<revision)return;const langBefore=uiLanguage();Object.assign(PREFS,next);applyPreferences();if(uiLanguage()!==langBefore)setLanguage(uiLanguage());scheduleHomeLayout();},
    setPip(on){
      pipActive=on;document.documentElement.dataset.bsPip=String(on);root.style.display=on?'none':'';syncPipPresentation();
      // Upstream hosts use inline all:initial!important; a stylesheet cannot override it.
      if(on){
        $$('[id^="__bilibili_thread_ripper_"]').forEach(el=>{pipHiddenHosts.set(el,[el.style.getPropertyValue('display'),el.style.getPropertyPriority('display')]);el.style.setProperty('display','none','important');});
      }else{
        for(const [el,[value,priority]] of pipHiddenHosts){if(value)el.style.setProperty('display',value,priority);else el.style.removeProperty('display');}pipHiddenHosts.clear();
      }
    },
    rememberComment,textSaved,setWebFullscreen,setSwipeActive,swipeChromeKey,setCornerReveal,setImmersive,offerCrashReport,prewarmShown,prewarmState,revealSwipeHeader,testUpNotify,openSwipe,closeSwipe,openFeedback,feedbackResult,clearSearchBusy,setPageZoom,openWhatsNew,showShare,shareCopied,acceptNews,rollFeed,setPageScrolled,scrollPageTop,
    setFullscreen(on){if(!on){holdPlayer(false);if(originalView)leaveOriginal();}fullActive=on;document.documentElement.dataset.bsFull=String(on);root.style.display=on?'none':'';},
    emitPipDanmaku(items,time){for(const item of items)pipDanmaku.emit(item,time);},
    get state(){return {headerBrand:{shown:brandShown,moving:brandMotion.length>0},pipDanmaku:{active:!!pipDanmaku.timer,status:pipDanmaku.status,font:pipDanmaku.font||0,comments:pipDanmaku.active.length},prefs:{...PREFS},status,headerSurfaceReady,videoLoadingEvents:[...videoLoadingEvents],audioBoost:PREFS.volumeBoost,soundBalance:{enabled:!!PREFS.soundBalance,status:playbackVideo()?.dataset.bsBalance||'waiting',gainDb:audioGraphs.get(playbackVideo())?.balanceDb||0},audioState:playbackVideo()?.dataset.bsAudio||'native',frames:gpu?.frames||0,stopped:gpu?.stopped??true,pip:pipActive,full:fullActive,route:pageKind(),loading:$('.search',shadow).getAttribute('aria-busy')==='true',ads:$$('[data-bs-ad=true]').length,proxy:proxyInfo,interpolation:interpolator?{frames:interpolator.frames,generated:interpolator.generated,stopped:interpolator.stopped,status:interpolator.status}:null};}
  };
  const route44=()=>({url:currentVideoLink(),title:$('.video-title,h1')?.textContent||document.title});
  window.BiliDesktop44?.install({native,getVideo:playbackVideo,getRoute:route44,getAccountId:()=>String(accountProfile?.mid||''),wbiQuery:downloadWbiQuery,chooseStreams:chooseDownloadStreams});
  window.BiliSpacePlugins?.start({getVideo:playbackVideo,getPrefs:()=>PREFS,toast,update,getShadow:()=>shadow,view:CHROME_VIEW?'header':'page',navigate:url=>{if(CHROME_VIEW)native('navigate',{url});else location.href=url;}});
  window.BiliCommunity44?.install({native,getVideo:playbackVideo,getRoute:route44,getAccountId:()=>String(accountProfile?.mid||''),parseDanmaku:parsePipDanmaku,wbiQuery:downloadWbiQuery,disableDanmaku:true});
  window.addEventListener('pagehide',()=>{window.BiliDesktop44?.stop();window.BiliCommunity44?.stop();});
  window.addEventListener('pageshow',e=>{if(e.persisted){brandMotion.forEach(a=>{a.onfinish=null;a.cancel();});brandMotion=[];brandShown=undefined;brandStateRequested=false;syncHeaderBrand();categoryMotion.forEach(a=>{a.onfinish=null;a.cancel();});categoryMotion=[];categoryShown=undefined;syncCategoryVisibility();navigationMotion.forEach(a=>{a.onfinish=null;a.cancel();});navigationMotion=[];navigationState=undefined;navigationMask=undefined;navigationRequested=false;syncNavigationControls();}native('navigation-state',{action:'read'});window.BiliDesktop44?.start();window.BiliCommunity44?.start();});
  if(typeof RUNTIME!=='undefined'&&RUNTIME.testing)window.BiliSpace.nvidiaRtx=()=>({rtx:hasNvidiaRtx(),from:nvidiaRtxFrom,actual:srActual()});
  if(typeof RUNTIME!=='undefined'&&RUNTIME.testing)window.BiliSpace.highEnergy=()=>({points:[...hiState.points],key:hiState.key,find:findHighEnergy,merge:mergeDanmaku});
  if(typeof RUNTIME!=='undefined'&&RUNTIME.testing)window.BiliSpace.enhancer=()=>gpu&&{trace:gpu.trace,frames:gpu.frames,generated:gpu.generated,sourceFrames:gpu.sourceFrames,repeats:gpu.repeats||0,aiTrace:gpu.aiTrace,ai:{active:!!gpu.aiActive,off:!!gpu.aiOff,internal:gpu.aiInternal&&gpu.aiInternal.w+'x'+gpu.aiInternal.h,gpuMs:gpu.rife?.gpuMs||0,loaded:!!gpu.rife,error:gpu.rifeError||'',made:gpu.aiMade||0,cost:gpu.aiCost||0,queued:gpu.aiQueue?.length||0,pool:gpu.aiCount||0},detail:gpu.detail||1,detailDrops:gpu.detailDrops,planIn:gpu.plan_&&[gpu.plan_.inW,gpu.plan_.inH,gpu.plan_.outW,gpu.plan_.outH],sourceFps:(gpu.aiGaps?.length||gpu.sourceGaps)?Math.round(1/VideoEnhancer.steady(gpu.aiGaps?.length?gpu.aiGaps:gpu.sourceGaps)):0,anime:gpu.anime,plan:gpu.plan_,shown:gpu.shown,stopped:gpu.stopped,status:gpu.status,sr:gpu.sr,fi:gpu.fi,video:gpu.video,interpolating:!!gpu.interpolating,history:gpu.history,clockOffset:gpu.clockOffset};
  // Right Shift on its own (pressed and released with nothing else, outside text fields) opens the floating panels.
  {let lone=false;document.addEventListener('keydown',e=>{lone=e.code==='ShiftRight'&&!e.repeat;},true);
   document.addEventListener('keyup',e=>{if(e.code!=='ShiftRight'||!lone||!PREFS.clickGui)return;lone=false;const t=e.composedPath()[0];if(t?.closest?.('input,textarea,select,[contenteditable="true"]'))return;
     if(CHROME_VIEW)openClickGui();else native('open-settings',{tab:''});},true);}
  native('updates',{action:'status'});startI18n();scheduleLanguagePicker();scheduleOnboarding();scheduleFarewell();scheduleWhatsNew();scheduleMarketTip();startNews();if(CONTENT_VIEW){native('page-zoom');installHomeLayoutRecorder();}
  if(!CONTENT_VIEW||pageKind()!=='video')loadOfficialSearchHistory();
  // A video page carries its own loading cover from here on, so its tab can be shown now (about 0.8 s sooner than
  // waiting for the load event); the cover stays until the video itself is ready.
  if(document.readyState==='complete'||(CONTENT_VIEW&&pageKind()==='video'&&$('#bs-video-loading')))window.__bsPaintReady?.();
  // 视频一开始播放就让这个标签显示出来：登录后的视频页很重，等整页加载完会比起播晚好几秒，
  // 用户就只能听着声音看上一页的加载动画（反馈：声音先出、画面晚四五秒）
  if(CONTENT_VIEW&&!window.__bsPlayReveal){window.__bsPlayReveal=true;document.addEventListener('playing',e=>{if(e.target instanceof HTMLMediaElement){window.__bsPaintReady?.();if($('#bs-video-loading'))settleVideoLoading();}},true);}
  diagnostic('Bili-Space ready');
}
if(document.documentElement)prepareShell();else{const earlyShell=new MutationObserver(()=>{if(document.documentElement){earlyShell.disconnect();prepareShell();}});earlyShell.observe(document,{childList:true});}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',boot,{once:true});else boot();
