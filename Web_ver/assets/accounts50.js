/* Account metadata is public; credentials remain in the native browser store. */
(()=>{
window.installBiliAccounts=({shadow,native,refreshAccount,hideAccountCard,toast,isCaptchaVisible})=>{
 const card=shadow.querySelector('#account-card'),account=shadow.querySelector('.account');let profile=null,state={items:[],active:'',busy:false},loginTimer,loginTimeout,adding=false,remembered='',profileKey='';
 const node=(tag,cls,text)=>{const e=document.createElement(tag);e.className=cls;if(text!==undefined)e.textContent=text;return e;};
 const swap=node('button','account-switch');swap.type='button';swap.title='管理账号';swap.setAttribute('aria-label','管理账号');swap.setAttribute('aria-expanded','false');swap.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 8h15l-4-4M20 16H5l4 4"/></svg>';
 const head=card.querySelector('.account-card-head'),heading=node('div','account-heading-top');heading.append(head.querySelector('.account-name'),swap);head.prepend(heading);
 const manager=node('section','account-manager');manager.hidden=true;manager.setAttribute('aria-label','已保存的账号');card.append(manager);
 const panel=node('section','bili-space-login-mount');panel.id='bili-space-login-mount';panel.hidden=true;panel.setAttribute('role','dialog');panel.setAttribute('aria-modal','false');panel.setAttribute('aria-label','登录 B站');document.documentElement.append(panel);
 const loginProgressSelector='body > .toast__mask:has(.toast__img_loading)';
 let sdkPromise,instance,visibilityObserver,progressObserver,loginProgress=null,sdkSucceeded=false,pendingLoginReload=false;
 let loginAttempt=0;
 const portalStyle=node('style','');portalStyle.id='bili-space-mini-login-style';portalStyle.textContent=`
 #bili-space-login-mount{position:fixed;right:24px;top:calc(var(--bs-header-height,58px) + 10px);width:min(680px,calc(100vw - 32px));max-height:calc(100vh - var(--bs-header-height,58px) - 30px);overflow:auto;overscroll-behavior:contain;pointer-events:auto;z-index:2147483200;border:1px solid var(--line);border-radius:16px;background:var(--bg);color:var(--ink);box-shadow:0 24px 80px #0005;font-family:var(--font,sans-serif)}#bili-space-login-mount[hidden]{display:none!important}#bili-space-login-mount *{box-sizing:border-box}#bili-space-login-mount .bili-mini-mask{position:static!important;inset:auto!important;width:100%!important;height:auto!important;background:none!important;overflow:visible!important}#bili-space-login-mount .bili-mini-content-wp{position:relative!important;inset:auto!important;transform:none!important;width:100%!important;min-width:0!important;height:auto!important;min-height:0!important;margin:0!important;padding:28px 22px 20px!important;background:var(--bg)!important;color:var(--ink)!important;box-shadow:none!important;border-radius:16px!important}#bili-space-login-mount .bili-mini-content-wp::before,#bili-space-login-mount .bili-mini-content-wp::after{display:none!important}#bili-space-login-mount .bili-mini-close-icon{position:absolute!important;right:12px!important;top:12px!important;filter:none!important;color:var(--muted)!important}#bili-space-login-mount .login-scan-wp{width:180px!important;margin:12px 18px 0 0!important;flex:0 0 180px!important}#bili-space-login-mount .bili-mini-login-right-wp{width:calc(100% - 220px)!important;min-width:0!important;margin:12px 0 0!important}#bili-space-login-mount .bili-mini-line{background:var(--line)!important;margin-inline:14px!important}#bili-space-login-mount .login-scan-title,#bili-space-login-mount .login-tab-item,#bili-space-login-mount .form_info{color:var(--ink)!important}#bili-space-login-mount .login-scan-desc,#bili-space-login-mount .login-sns-title,#bili-space-login-mount .login-sns-name,#bili-space-login-mount .login-agreement-wp{color:var(--muted)!important}#bili-space-login-mount .active-tab,#bili-space-login-mount .link_word,#bili-space-login-mount .clickable{color:var(--accent)!important}#bili-space-login-mount .tab__form,#bili-space-login-mount .form__item{width:100%!important;min-width:0!important;background:var(--field)!important;border-color:var(--line)!important}#bili-space-login-mount input{background:transparent!important;color:var(--ink)!important;min-width:0!important;max-width:100%!important}#bili-space-login-mount input::placeholder{color:var(--muted)!important}#bili-space-login-mount .form__separator-line,#bili-space-login-mount .login-tab-line{background:var(--line)!important}#bili-space-login-mount .btn_wp{width:100%!important;gap:12px!important}#bili-space-login-mount .btn_other{background:var(--field)!important;color:var(--ink)!important;border-color:var(--line)!important}#bili-space-login-mount .btn_primary{background:var(--accent)!important;color:#fff!important;border:0!important}#bili-space-login-mount .btn_primary.disabled{opacity:.5!important}#bili-space-login-mount .login-sns-wp,#bili-space-login-mount .login-sns-content{width:100%!important;max-width:100%!important}#bili-space-login-mount .login-sns-content{display:flex!important;justify-content:space-around!important;gap:8px!important}#bili-space-login-mount .login-sns-item{width:auto!important;min-width:0!important;flex:1!important;margin:0!important}#bili-space-login-mount .login-sns-name{font-size:11px!important;white-space:nowrap!important}#bili-space-login-mount .login-agreement-wp{width:100%!important;max-width:100%!important;margin:20px 0 0!important;font-size:11px!important;line-height:1.8!important}#bili-space-login-mount .login-scan-box{background:#fff!important;padding:7px!important;border:1px solid #ffffff35!important;border-radius:10px!important}#bili-space-login-mount .login-client-qr-code{background:#fff!important}#bili-space-login-mount .dialog__body{background:var(--bg)!important;color:var(--ink)!important}#bili-space-login-mount .body__captcha-input{border-color:var(--line)!important}.native-login-loading{padding:32px 24px;color:var(--muted);font-size:13px}.native-login-loading button{margin-left:12px;border:0;background:none;color:var(--accent);cursor:pointer}
 @media(max-width:650px){#bili-space-login-mount{right:12px;width:calc(100vw - 24px)}#bili-space-login-mount .bili-mini-content-wp{display:flex!important;flex-wrap:wrap!important;justify-content:center!important;padding:28px 18px 18px!important}#bili-space-login-mount .login-scan-wp{width:100%!important;flex-basis:100%!important;margin:0 0 20px!important}#bili-space-login-mount .bili-mini-login-right-wp{width:100%!important;flex:none!important;margin:0!important}#bili-space-login-mount .bili-mini-line{display:none!important}#bili-space-login-mount .login-sns-name{font-size:10px!important}}

 #bili-space-login-mount{border-color:transparent!important;box-shadow:var(--elevation-panel,0 18px 48px #0005,0 0 22px #ffffff04)!important;background-image:var(--surface-sheen)}#bili-space-login-mount .bili-mini-content-wp{display:grid!important;grid-template-columns:180px minmax(0,1fr)!important;column-gap:20px!important;row-gap:20px!important;padding:30px 22px 20px!important}#bili-space-login-mount .login-scan-wp{grid-column:1;grid-row:1;position:static!important;width:180px!important;margin:0!important;display:flex!important;flex-direction:column;align-items:center}#bili-space-login-mount .bili-mini-login-right-wp{grid-column:2;grid-row:1;position:static!important;width:100%!important;margin:0!important;min-width:0!important}#bili-space-login-mount .bili-mini-line{display:none!important}#bili-space-login-mount .login-agreement-wp{grid-column:1/-1;grid-row:2;position:static!important;inset:auto!important;transform:none!important;width:100%!important;margin:0!important;text-align:center!important}#bili-space-login-mount .login-scan-desc,#bili-space-login-mount .login-scan-desc *{position:static!important;color:var(--muted)!important;line-height:1.65!important}#bili-space-login-mount .login-pwd-wp,#bili-space-login-mount .login-sms-wp{width:100%!important}#bili-space-login-mount .tab__form{border-color:transparent!important;box-shadow:var(--elevation-control)!important}#bili-space-login-mount .form__item{border-color:transparent!important}#bili-space-login-mount input{box-shadow:none!important;-webkit-box-shadow:none!important;appearance:none!important;-webkit-text-fill-color:var(--ink)!important}#bili-space-login-mount input::placeholder{-webkit-text-fill-color:var(--muted)!important}#bili-space-login-mount input:-webkit-autofill{box-shadow:0 0 0 1000px var(--field) inset!important;-webkit-text-fill-color:var(--ink)!important}#bili-space-login-mount .btn_other,#bili-space-login-mount .btn_primary{border-color:transparent!important;box-shadow:var(--elevation-control)!important}#bili-space-login-mount .bili-mini-close-icon{filter:invert(.65)!important}#bili-space-login-mount .login-tab-item{font-size:16px!important}#bili-space-login-mount .login-scan-title{font-size:16px!important}
 @media(max-width:650px){#bili-space-login-mount .bili-mini-content-wp{display:grid!important;grid-template-columns:minmax(0,1fr)!important;padding:28px 18px 18px!important}#bili-space-login-mount .login-scan-wp{grid-column:1;grid-row:1;width:100%!important}#bili-space-login-mount .bili-mini-login-right-wp{grid-column:1;grid-row:2}#bili-space-login-mount .login-agreement-wp{grid-column:1;grid-row:3}}
 [data-bs-login-progress]:has(.toast__img_loading),[data-bs-login-progress]:has(.toast__img_loading) *{pointer-events:none!important}
 [data-bs-login-progress="dismissed"]:has(.toast__img_loading),#bili-space-login-mount[data-bs-login-completing]{display:none!important}
 `;(document.head||document.documentElement).append(portalStyle);
 function applyTheme(){const computed=getComputedStyle(shadow.host);for(const key of ['--bg','--panel','--field','--ink','--muted','--line','--accent','--font','--elevation-control','--elevation-panel','--surface-sheen'])panel.style.setProperty(key,computed.getPropertyValue(key));panel.style.setProperty('--bs-header-height',getComputedStyle(document.documentElement).getPropertyValue('--bs-header-height')||'58px');}
 function loadSDK(){
  if(typeof window.MiniLogin==='function')return Promise.resolve();
  if(sdkPromise)return sdkPromise;
  sdkPromise=new Promise((resolve,reject)=>{
    // The page can be torn down while the SDK is still loading: navigation, window close
    // or test teardown. Every callback bails out instead of touching a dead document.
    const alive=()=>{try{return Boolean(window&&window.document);}catch{return false;}};
    const script=document.createElement('script');
    script.src='https://s1.hdslb.com/bfs/seed/jinkela/short/mini-login-v2/miniLogin.umd.min.js';
    script.referrerPolicy='no-referrer';
    const timer=setTimeout(()=>{
      if(!alive())return;
      try{script.remove();}catch{}
      sdkPromise=null;reject(Error('登录组件加载超时'));
    },12000);
    script.onload=()=>{clearTimeout(timer);if(!alive())return;if(typeof window.MiniLogin==='function')resolve();else{sdkPromise=null;reject(Error('登录组件暂不可用'));}};
    script.onerror=()=>{clearTimeout(timer);if(!alive())return;try{script.remove();}catch{}sdkPromise=null;reject(Error('登录组件加载失败'));};
    (document.head||document.documentElement).append(script);
  });
  return sdkPromise;
 }
 const style=node('style','');style.textContent=`
 .account-card-head{position:relative;padding:0;min-width:0;flex:1;align-items:flex-start;gap:6px}.account-heading-top{display:flex;align-items:center;gap:10px;width:100%;min-width:0}.account-heading-top .account-name{min-width:0;flex:1;max-width:100%;line-height:24px}.account-switch{position:static;flex:0 0 32px;width:32px;height:32px;padding:7px;line-height:0;border:0;border-radius:8px;background:var(--field);color:var(--muted);display:grid;place-items:center}.account-switch svg{width:18px;height:18px}.account-switch:hover,.account-switch[aria-expanded=true]{color:var(--accent)}.account-card[data-manage=true] .account-stats{display:none}.account-manager{border-top:1px solid var(--line);padding-top:14px;margin-top:14px}.account-manager[hidden]{display:none!important}.account-manager-title{font-size:11px;color:var(--muted);margin:0 0 10px}.account-row{display:flex;align-items:center;gap:10px;width:100%;padding:9px;border:0;border-radius:9px;background:none;color:var(--ink);text-align:left}.account-row:hover{background:var(--field)}.account-row img{width:28px;height:28px;border-radius:50%;object-fit:cover}.account-row-label{min-width:0;flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:12px}.account-row-current{font-size:10px;color:var(--accent)}.account-manager-actions{display:flex;gap:8px;margin-top:12px}.account-manager-actions button{flex:1;border:1px solid var(--line);border-radius:8px;padding:8px 6px;background:var(--field);color:var(--ink);font-size:11px}.account-manager-actions .account-add{color:var(--accent)}.account-manager-note{font-size:10px;line-height:1.7;color:var(--muted);margin:10px 0 0}.account-manager button:disabled{opacity:.5;cursor:wait}
 `;
 shadow.append(style);
 function post(action,extra={}){native('accounts',{action,profile:profile?{mid:String(profile.mid),uname:profile.uname,face:profile.face}:{},...extra});}
 function draw(){manager.replaceChildren(node('p','account-manager-title','已保存的账号'));for(const item of state.items||[]){const row=node('button','account-row');row.type='button';row.disabled=!!state.busy;if(item.face){try{const u=new URL(item.face,location.href);if(/(^|\.)(hdslb|biliimg)\.com$/i.test(u.hostname)&&['http:','https:'].includes(u.protocol)){u.protocol='https:';const img=node('img','');img.alt='';img.src=u.href;img.referrerPolicy='no-referrer';row.append(img);}}catch{}}
   row.append(node('span','account-row-label',item.uname||'B站账号'));if(String(item.mid)===String(profile?.mid||state.active))row.append(node('span','account-row-current','当前'));row.onclick=()=>post('switch',{mid:String(item.mid)});manager.append(row);}
  if(!state.items?.length)manager.append(node('p','account-manager-note','登录后会安全保存在这台电脑上。'));
  const actions=node('div','account-manager-actions'),add=node('button','account-add','＋ 添加账号'),logout=node('button','account-logout','退出当前账号');add.type=logout.type='button';add.disabled=logout.disabled=!!state.busy;logout.hidden=!profile;add.onclick=()=>{adding=true;post('add');};logout.onclick=()=>post('logout');actions.append(add,logout);manager.append(actions,node('p','account-manager-note','登录资料保存在本机，不会发送给其他服务。'));
 }
 function watchLoginProgress(){
  if(loginTimeout)return;
  loginTimeout=setTimeout(()=>{closeLogin(true);toast('登录失败，请重试');},20000);
 }
 function observeLoginProgress(){
  const body=document.body;
  const update=()=>{
   const current=body.querySelector(loginProgressSelector);
   if(current===loginProgress)return;
   loginProgress=current;
   if(!current){if(!sdkSucceeded){clearTimeout(loginTimeout);loginTimeout=null;}return;}
   current.dataset.bsLoginProgress=panel.hidden?'dismissed':'active';
   if(!panel.hidden)watchLoginProgress();
  };
  progressObserver=new MutationObserver(update);
  progressObserver.observe(body,{subtree:true,childList:true,attributes:true,attributeFilter:['class']});
  update();
 }
 function closeLogin(focus=false,fromSDK=false){
  if(panel.hidden)return;
  panel.hidden=true;
  delete panel.dataset.bsLoginCompleting;
  loginAttempt++;
  account.setAttribute('aria-expanded','false');
  visibilityObserver?.disconnect();
  clearInterval(loginTimer);
  clearTimeout(loginTimeout);
  loginTimer=loginTimeout=null;
  if(loginProgress)loginProgress.dataset.bsLoginProgress='dismissed';
  sdkSucceeded=false;
  if(adding){adding=false;post('cancel-add');}
  if(!fromSDK)instance?.closeComponent();
  if(focus)account.focus();
 }
 async function openLogin(){
  if(!panel.hidden&&loginTimer)return;
  const attempt=++loginAttempt;
  hideAccountCard();
  panel.hidden=false;
  applyTheme();
  account.setAttribute('aria-expanded','true');
  let loading=panel.querySelector('.native-login-loading');
  if(!instance&&!loading){loading=node('div','native-login-loading','正在加载官方登录组件…');panel.append(loading);}
  try{
   await loadSDK();
   if(attempt!==loginAttempt)return;
   if(!instance){
    instance=new window.MiniLogin({el:'#bili-space-login-mount',themeColor:getComputedStyle(shadow.host).getPropertyValue('--accent').trim()||'#fb7299',isShowThirdLogin:true});
    instance.addEventListener?.('success',()=>{
     if(panel.hidden)return;
     // MiniLogin removes its form before the site confirms the new session.
     sdkSucceeded=true;
     panel.dataset.bsLoginCompleting='';
     watchLoginProgress();
     refreshAccount(true);
    });
    instance.addEventListener?.('cancel',()=>{if(!sdkSucceeded)closeLogin(true,true);});
   }
   loading?.remove();
   if(!progressObserver)observeLoginProgress();
   instance.showComponent();
   visibilityObserver?.disconnect();
   visibilityObserver=new MutationObserver(()=>{
    const mask=panel.querySelector('.bili-mini-mask');
    if(!sdkSucceeded&&mask?.style.display==='none')closeLogin(false,true);
   });
   visibilityObserver.observe(panel,{subtree:true,attributes:true,attributeFilter:['style']});
   clearInterval(loginTimer);
   loginTimer=setInterval(()=>{if(!document.hidden)refreshAccount(true);},1800);
  }catch(error){
   if(attempt!==loginAttempt)return;
   loading=loading||node('div','native-login-loading');
   loading.textContent=error.message+'，请重试。';
   const retry=node('button','','重试');
   retry.onclick=openLogin;
   loading.append(retry);
   if(!loading.isConnected)panel.append(loading);
  }
 }
 swap.onclick=()=>{manager.hidden=!manager.hidden;card.dataset.manage=String(!manager.hidden);swap.setAttribute('aria-expanded',String(!manager.hidden));if(!manager.hidden){draw();post('list');}};
 panel.addEventListener('click',e=>{if(e.target.closest('.bili-mini-close-icon'))closeLogin(true);});
 account.addEventListener('click',e=>{if(!profile){e.preventDefault();e.stopImmediatePropagation();openLogin();}},{capture:true});
 document.addEventListener('keydown',e=>{
  if(e.key!=='Escape'||panel.hidden||isCaptchaVisible()||(!sdkSucceeded&&!e.composedPath().includes(panel)))return;
  e.preventDefault();e.stopPropagation();closeLogin(true);
 });
 document.addEventListener('pointerdown',e=>{
  if(panel.hidden||sdkSucceeded)return;
  const path=e.composedPath();
  if(!path.includes(panel)&&!path.includes(account)&&!isCaptchaVisible())closeLogin();
 },{capture:true,passive:true});
 window.addEventListener('pagehide',()=>{closeLogin();progressObserver?.disconnect();progressObserver=null;});draw();post('list');
 // The native host answers asynchronously; by then the page may already be gone
 // (navigation, window close, test teardown). Rebuilding the card from a dead
 // document throws inside a promise nobody can catch, so bail out first.
 const pageAlive=()=>{try{return Boolean(shadow&&shadow.isConnected&&window.document&&window.document.body);}catch{return false;}};
 return {openLogin,closeLogin,applyTheme,acceptLoginProfile(value){if(adding&&value?.isLogin&&!panel.hidden)post('remember',{profile:{mid:String(value.mid),uname:value.uname,face:value.face}});},setProfile(value){if(!pageAlive())return;if(adding){if(value&&!panel.hidden)post('remember',{profile:{mid:String(value.mid),uname:value.uname,face:value.face}});return;}const key=JSON.stringify(value?{mid:value.mid,uname:value.uname,face:value.face}:null),changed=key!==profileKey;profileKey=key;profile=value;if(value&&String(value.mid)!==remembered){remembered=String(value.mid);post('remember');}if(value&&!panel.hidden){adding=false;closeLogin();toast('登录成功');pendingLoginReload=true;}if(changed)draw();},accept(value){if(!pageAlive())return;state=value||state;if(state.event==='saved'&&pendingLoginReload){pendingLoginReload=false;native('window',{action:'reload'});}if(state.message)toast(state.message);if(state.event==='added'||state.event==='add-restored'){adding=false;pendingLoginReload=false;closeLogin();remembered='';refreshAccount(true);}if(state.event==='login-add'){adding=true;openLogin();}if(state.event==='login'){profile=null;remembered='';refreshAccount(true);openLogin();}if(state.event==='error')adding=false;draw();},isAdding:()=>adding,isLoginOpen:()=>!panel.hidden};
};
})();
