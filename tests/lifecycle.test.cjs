const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs');const {app}=require('./ui-harness.cjs');
test('video homepage uses filled television glyph',()=>{const a=app({url:'https://www.bilibili.com/video/BV1cjHK6GEJE',html:'<body><div class="left-container"></div></body>'});try{assert.ok(a.w.document.querySelector('#bili-space-video-home .bs-tv rect[fill="currentColor"]'));}finally{a.close();}});
test('close overlay requests native completion and does not duplicate',async()=>{const a=app();try{a.w.BiliSpace.beginClose();a.w.BiliSpace.beginClose();assert.equal(a.w.document.querySelectorAll('#bs-close-animation').length,1);await new Promise(r=>setTimeout(r,25));assert.ok(a.messages.some(m=>m.action==='close-ready'));}finally{a.close();}});
test('startup motion has easing and reduced motion fallback',()=>{const html=fs.readFileSync('assets/startup.html','utf8');assert.match(html,/cubic-bezier/);assert.match(html,/prefers-reduced-motion/);assert.match(html,/rotate\(360deg\)/);});
test('Windows starts home navigation after the splash entrance, keeping the preview and fallback timers',()=>{
  const html=fs.readFileSync('assets/startup.html','utf8');
  const native=fs.readFileSync('src/main.cpp','utf8');
  const entrance=html.match(/animation:\s*appear\s+(\d+)ms/);
  const delay=native.match(/lifecyclePreview\s*\?\s*1200\s*:\s*(\d+)/);
  assert.ok(entrance && delay);
  assert.equal(Number(delay[1]),Number(entrance[1]));
  assert.ok(native.includes('SetTimer(windowHandle,73,2500,nullptr)'));
});
