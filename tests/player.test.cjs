const test=require('node:test'),assert=require('node:assert/strict'),fs=require('fs');const {app}=require('./ui-harness.cjs');
test('player bar contains no experimental enhancement controls',()=>{const a=app();try{assert.equal(a.w.document.querySelector('.bs-player-tool'),null);assert.equal(a.w.document.querySelector('.bs-sr-toggle,.bs-fi-toggle'),null);}finally{a.close();}});
test('settings retain typed FI/SR choices and explicit experimental warning',()=>{const a=app();try{a.w.BiliSpace.openSettings();const s=a.w.document.querySelector('#bili-space-root').shadowRoot;s.querySelector('[data-tab=play]').click();assert.match(s.textContent,/测试功能/);assert.ok(s.querySelector('[data-pref=srMode]'));assert.ok(s.querySelector('[data-pref=fiMode]'));assert.ok(s.querySelector('[data-pref=srModel]'));const fps=s.querySelector('[data-pref=fiFps]');fps.value='120';fps.dispatchEvent(new a.w.Event('input',{bubbles:true}));assert.equal(a.w.BiliSpace.state.prefs.fiFps,120);}finally{a.close();}});
test('settings panel remains resizable',()=>{const a=app();try{assert.match(a.w.document.querySelector('#bili-space-root').shadowRoot.querySelector('style').textContent,/\.dialog\{[^}]*resize:both/);}finally{a.close();}});
test('old enabled experiments are reset once and enabling warns of flashing',()=>{const a=app({config:{fiMode:'rife',srMode:'quality'}});try{assert.equal(a.w.BiliSpace.state.prefs.fiMode,'off');assert.equal(a.w.BiliSpace.state.prefs.srMode,'off');a.w.BiliSpace.update({srMode:'quality'});const s=a.w.document.querySelector('#bili-space-root').shadowRoot;assert.match(s.querySelector('#toast').textContent,/测试功能/);assert.match(s.querySelector('#toast').textContent,/闪烁/);}finally{a.close();}});

test('NVIDIA 超分 hands the picture to the driver: without an RTX card it says so, 自动 falls back to our own 性能 mode',()=>{
  const a=app({config:{experimentalControlsV1:true}});try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot;
    a.w.BiliSpace.update({srMode:'nvidia'});assert.match(s.querySelector('#toast').textContent,/没有检测到 NVIDIA RTX 显卡/);
    a.w.BiliSpace.update({srMode:'auto'});assert.match(s.querySelector('#toast').textContent,/测试功能/);assert.equal(a.w.BiliSpace.state.prefs.srMode,'auto');}finally{a.close();}});

test('an RTX card is recognised by its device id even when its name was changed',()=>{
  const source=require('node:fs').readFileSync('assets/enhance.js','utf8'),start=source.indexOf('function nvidiaRtxFrom('),end=source.indexOf('function hasNvidiaRtx(');
  const from=require('node:vm').runInNewContext(source.slice(start,end)+';nvidiaRtxFrom',{});
  // 改名成 GTX 750 Ti 的 RTX 5070（设备编号 0x2F04）
  assert.equal(from('ANGLE (NVIDIA, NVIDIA GeForce GTX 750 Ti (0x00002F04) Direct3D11 vs_5_0 ps_5_0, D3D11)'),true);
  assert.equal(from('ANGLE (NVIDIA, NVIDIA GeForce RTX 4070 (0x00002786) Direct3D11 vs_5_0 ps_5_0, D3D11)'),true);
  assert.equal(from('ANGLE (NVIDIA, NVIDIA GeForce RTX 2060 (0x00001F08) Direct3D11)'),true);
  // 真的 GTX 750 Ti（0x1380）、GTX 1660（0x2184）、AMD、Intel 都不是
  assert.equal(from('ANGLE (NVIDIA, NVIDIA GeForce GTX 750 Ti (0x00001380) Direct3D11)'),false);
  assert.equal(from('ANGLE (NVIDIA, NVIDIA GeForce GTX 1660 (0x00002184) Direct3D11)'),false);
  assert.equal(from('ANGLE (AMD, AMD Radeon RX 7800 XT (0x0000747E) Direct3D11)'),false);
  assert.equal(from('ANGLE (Intel, Intel(R) UHD Graphics 770 (0x00004680) Direct3D11)'),false);
  assert.equal(from('nvidia ','blackwell'),true);assert.equal(from('','')||false,false);
});

test('with frame generation on, 自动 uses our own super-resolution and an explicit NVIDIA choice warns that the driver cannot reach the picture',()=>{
  const a=app({config:{experimentalControlsV1:true}});try{const s=a.w.document.querySelector('#bili-space-root').shadowRoot;
    a.w.BiliSpace.update({srMode:'nvidia'});a.w.BiliSpace.update({fiMode:'rife'});assert.match(s.querySelector('#toast').textContent,/补帧开着时 NVIDIA 超分不生效/);
    a.w.BiliSpace.update({srMode:'auto'});assert.doesNotMatch(s.querySelector('#toast').textContent,/NVIDIA 超分不生效/);}finally{a.close();}});
