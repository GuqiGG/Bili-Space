const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
// 顶栏视图也带 data-bs-page=dynamic；它的 html 是透明的，body 底色会铺满整个画布，把下面的动态页整个盖成黑色。
test('dynamic dark page background never applies to the header view',()=>{
 const src=fs.readFileSync(path.join(__dirname,'..','assets','enhance.js'),'utf8');
 const rules=src.split('\n').filter(l=>/html\[data-bs-theme=dark\]\[data-bs-page=dynamic\][^{]*body\b[^{]*\{[^}]*background/.test(l));
 assert.ok(rules.length>0,'dynamic dark body rule exists');
 for(const rule of rules){const selectors=rule.slice(0,rule.indexOf('{')).split(',');
  for(const s of selectors)assert.match(s,/:not\(\[data-bs-chrome-view\]\)/,s);}
});
