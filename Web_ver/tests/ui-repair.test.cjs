const test=require('node:test'),assert=require('node:assert/strict');
const {app}=require('./ui-harness.cjs');
test('back invokes native history and personalization combines header and progress controls',()=>{
 const a=app();try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot;
 a.w.__bsAcceptNavigationState({back:true,forward:false,visible:0});s.querySelector('.history-back').click();assert(a.messages.some(m=>m.type==='window'&&m.action==='back'));
 a.w.BiliSpace.openSettings();assert(s.querySelector('[data-tab=header]'));assert(!s.querySelector('[data-tab=progress]'));
 // 个性化拆成了几页：顶栏和首页的选项在「顶栏与首页」，进度条在「外观」
 s.querySelector('[data-tab=header]').click();for(const key of ['headerUpload','logoAutoHide'])assert(s.querySelector(`[data-pref=${key}]`),key);s.querySelector('[data-tab=home]').click();assert(s.querySelector('[data-pref=feedColumns]'),'feedColumns');
 s.querySelector('[data-tab=appearance]').click();assert(s.querySelector('[data-pref=progressHeight]'),'progressHeight');
 assert.equal(s.querySelector('.upload').parentNode,s);
 // The setting is a minimum: the page is 1024 CSS px wide here, where auto gives 3; 8 still shows 8, 2 shows auto's 3.
 a.w.BiliSpace.update({headerUpload:false,feedColumns:3});assert(s.querySelector('.upload').hidden);
 assert.match(a.w.document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:3}/);
 a.w.BiliSpace.update({feedColumns:8});assert.match(a.w.document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:8}/);
 a.w.BiliSpace.update({feedColumns:2});assert.match(a.w.document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:3}/);
 a.w.BiliSpace.update({feedColumns:0});assert.equal(a.w.document.documentElement.style.getPropertyValue('--bs-feed-columns'),'');
 }finally{a.close();}
});
test('fixed home columns override the automatic minimum with page cleanup off',()=>{
 const a=app({config:{hideAds:false,feedColumns:8}});try{
 const {document}=a.w,root=document.documentElement;
 assert.equal(root.dataset.bsFixedFeed,'false');
 a.w.BiliSpace.update({feedFixedColumns:2});
 assert.equal(root.dataset.bsFixedFeed,'true');
 assert.match(document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:2}/);
 a.w.BiliSpace.update({feedFixedColumns:0});
 assert.equal(root.dataset.bsFixedFeed,'false');
 assert.match(document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:8}/);
 }finally{a.close();}
});
test('floating home channels expand on activation and close when disabled',()=>{
 const a=app({html:'<main class="bili-feed4-layout"></main><div class="header-channel"><div class="header-channel-fixed"><div class="header-channel-fixed-arrow"></div></div></div>'});try{
 const {document}=a.w,button=document.querySelector('.header-channel-fixed-arrow');
 assert.equal(button.getAttribute('aria-expanded'),'false');
 button.dispatchEvent(new a.w.MouseEvent('mouseenter'));
 assert.equal(button.getAttribute('aria-expanded'),'false');
 button.click();assert.equal(button.getAttribute('aria-expanded'),'true');
 a.w.BiliSpace.update({showChannels:false});
 assert.equal(button.getAttribute('aria-expanded'),'false');
 assert.equal(a.w.getComputedStyle(button.closest('.header-channel')).display,'none');
 a.w.BiliSpace.update({showChannels:true});
 button.dispatchEvent(new a.w.KeyboardEvent('keydown',{key:'Enter',bubbles:true}));
 assert.equal(button.getAttribute('aria-expanded'),'true');
 document.body.click();assert.equal(button.getAttribute('aria-expanded'),'false');
 }finally{a.close();}
});
test('fixed playback speed is opt-in and restores previous speed',()=>{
 const a=app({url:'https://www.bilibili.com/video/BV1xx411c7mD',html:'<div id="bilibili-player"><video></video></div>'});try{
 const video=a.w.document.querySelector('video');video.playbackRate=1.5;
 a.w.BiliSpace.update({fixedPlaybackSpeed:true});assert.equal(video.playbackRate,2);
 video.playbackRate=1;video.dispatchEvent(new a.w.Event('ratechange'));assert.equal(video.playbackRate,2);
 a.w.BiliSpace.update({fixedPlaybackSpeed:false});assert.equal(video.playbackRate,1.5);
 }finally{a.close();}
});
test('Windows Alt+Q is off by default and reports a rejected registration',()=>{
 const a=app();try{
 const shadow=a.w.document.querySelector('#bili-space-root').shadowRoot;
 a.w.BiliSpace.openSettings();shadow.querySelector('[data-tab=window]').click();
 const setting=shadow.querySelector('[data-pref=bossHotkey]');
 assert.ok(setting);assert.equal(setting.checked,false);
 setting.click();const requested=a.messages.filter(message=>message.type==='config').at(-1);
 assert.equal(requested.value.bossHotkey,true);
 a.w.BiliSpace.bossHotkeyConflict();
 a.w.BiliSpace.acceptConfig({bossHotkey:false},requested.revision,requested.origin);
 assert.equal(shadow.querySelector('[data-pref=bossHotkey]').checked,false);
 assert.match(shadow.querySelector('#toast').textContent,/Alt\+Q/);
 }finally{a.close();}
});
test('logo hides outside home by default and the preference restores it',()=>{
 const a=app({url:'https://search.bilibili.com/all?keyword=test'});try{
 const s=a.w.document.querySelector('#bili-space-root').shadowRoot;assert(s.querySelector('.brand-label').hidden);
 a.w.BiliSpace.update({logoAutoHide:false});assert.equal(s.querySelector('.brand-label').hidden,false);
 assert.equal(a.w.BiliCommunity44.instance.o.disableDanmaku,true);
 }finally{a.close();}
});
test('reused search cards discard stale advertising markers',async()=>{
 const a=app({url:'https://search.bilibili.com/all?keyword=test',html:'<body><div class="bili-video-card" data-bs-ad="true"><span class="bili-video-card__stats--text">广告</span></div></body>'});try{
 const card=a.w.document.querySelector('.bili-video-card');assert.equal(card.dataset.bsAd,'true');
 await new Promise(r=>setTimeout(r,250));
 card.querySelector('span').firstChild.data='123 次播放';
 await new Promise(r=>setTimeout(r,300));assert.equal(card.dataset.bsAd,undefined);
 }finally{a.close();}
});
test('a setting changed in another view applies even after this view saved its own changes',()=>{
 const a=app();try{
 for(let i=0;i<5;i++)a.w.BiliSpace.update({volumeBoost:100+i});
 const mine=a.messages.filter(m=>m.type==='config').pop();assert(mine.origin);
 a.w.BiliSpace.acceptConfig({feedColumns:8},1,'otherview1');
 assert.match(a.w.document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:8}/);
 // an echo of this view's own older change is still skipped
 a.w.BiliSpace.acceptConfig({feedColumns:2},mine.revision-1,mine.origin);
 assert.match(a.w.document.getElementById('bs-ui-scale').textContent,/--bs-feed-columns:8}/);
 }finally{a.close();}
});
