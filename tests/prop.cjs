// 小型性质测试工具：固定种子的随机输入，失败时自动缩小反例，不引入依赖。
// check(名字, 生成器, 性质)：跑很多次随机输入，性质返回 false 或抛错就报出最小的反例和种子。
// exhaustive(名字, 全部取值, 性质)：在有界范围内逐个检查，范围内等于证明。
const fs=require('node:fs'),vm=require('node:vm');

function rng(seed){let a=seed>>>0;return ()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return ((t^t>>>14)>>>0)/4294967296;};}
const none=function*(){};
const G={
  int:(lo,hi)=>({gen:r=>lo+Math.floor(r()*(hi-lo+1)),shrink:function*(v){const t=lo<=0&&hi>=0?0:lo;if(v===t)return;yield t;for(let d=Math.trunc((v-t)/2);d;d=Math.trunc(d/2))yield v-d;}}),
  float:(lo,hi)=>({gen:r=>lo+r()*(hi-lo),shrink:function*(v){const t=lo<=0&&hi>=0?0:lo;if(v!==t)yield t;if(v!==Math.round(v)&&Math.round(v)>=lo&&Math.round(v)<=hi)yield Math.round(v);}}),
  bool:()=>({gen:r=>r()<.5,shrink:function*(v){if(v)yield false;}}),
  constant:v=>({gen:()=>v,shrink:none}),
  elements:list=>({gen:r=>list[Math.floor(r()*list.length)],shrink:function*(v){const i=list.indexOf(v);for(let j=0;j<i;j++)yield list[j];}}),
  oneOf:(...gens)=>({gen:r=>gens[Math.floor(r()*gens.length)].gen(r),shrink:none}),
  // 按权重混合：[[权重, 生成器], ...]
  frequency:pairs=>{const total=pairs.reduce((s,[w])=>s+w,0);return {gen:r=>{let x=r()*total;for(const [w,g] of pairs){if((x-=w)<0)return g.gen(r);}return pairs.at(-1)[1].gen(r);},shrink:none};},
  string:(alphabet,min=0,max=12)=>{const chars=[...alphabet];return {gen:r=>{const n=min+Math.floor(r()*(max-min+1));let s='';for(let i=0;i<n;i++)s+=chars[Math.floor(r()*chars.length)];return s;},
    shrink:function*(v){const c=[...v];if(c.length>min){yield c.slice(0,min).join('');for(let i=0;i<c.length;i++)yield [...c.slice(0,i),...c.slice(i+1)].join('');}for(let i=0;i<c.length;i++)if(c[i]!==chars[0])yield [...c.slice(0,i),chars[0],...c.slice(i+1)].join('');}};},
  array:(g,min=0,max=10)=>({gen:r=>{const n=min+Math.floor(r()*(max-min+1));return Array.from({length:n},()=>g.gen(r));},
    shrink:function*(v){if(v.length>min){yield v.slice(0,min);for(let i=0;i<v.length;i++)yield [...v.slice(0,i),...v.slice(i+1)];}for(let i=0;i<v.length;i++)for(const s of g.shrink(v[i]))yield [...v.slice(0,i),s,...v.slice(i+1)];}}),
  tuple:(...gens)=>({gen:r=>gens.map(g=>g.gen(r)),shrink:function*(v){for(let i=0;i<gens.length;i++)for(const s of gens[i].shrink(v[i]))yield [...v.slice(0,i),s,...v.slice(i+1)];}}),
  record:shape=>{const keys=Object.keys(shape);return {gen:r=>Object.fromEntries(keys.map(k=>[k,shape[k].gen(r)])),shrink:function*(v){for(const k of keys)for(const s of shape[k].shrink(v[k]))yield {...v,[k]:s};}};},
  // 映射后的值不能再缩小，所以缩小时从源值重新映射
  map:(g,f)=>({gen:r=>{const s=g.gen(r);return wrap(f(s),s);},shrink:function*(v){if(!(v&&typeof v==='object'&&SOURCE in v))return;for(const s of g.shrink(v[SOURCE]))yield wrap(f(s),s);}}),
};
const SOURCE=Symbol('source');
function wrap(value,source){if(value&&typeof value==='object'){try{Object.defineProperty(value,SOURCE,{value:source,enumerable:false});}catch{}}else if(typeof value!=='undefined'){return Object.assign(Object(value),{[SOURCE]:source,valueOf(){return value;}});}return value;}
const unwrap=v=>v instanceof String||v instanceof Number||v instanceof Boolean?v.valueOf():v;

function holds(prop,value){try{return prop(unwrap(value))!==false?null:'returned false';}catch(e){return e?.message||String(e);}}
function check(name,gen,prop,{runs=400,seed=Number(process.env.PROP_SEED)||0x5eed}={}){
  const r=rng(seed^hash(name));
  for(let i=0;i<runs;i++){
    let value=gen.gen(r),why=holds(prop,value);if(!why)continue;
    // 贪心缩小：找到更小且仍失败的值就换过去，直到没有更小的
    for(let steps=0,better=true;better&&steps<2000;steps++){better=false;for(const s of gen.shrink(value)){const w=holds(prop,s);if(w){value=s;why=w;better=true;break;}}}
    const shown=JSON.stringify(unwrap(value),(k,v)=>typeof v==='number'&&!Number.isFinite(v)?String(v):v);
    throw new Error(`性质「${name}」不成立（第 ${i+1} 次，种子 ${seed}）\n反例：${shown}\n原因：${why}`);
  }
  return runs;
}
async function holdsAsync(prop,value){try{return (await prop(unwrap(value)))!==false?null:'returned false';}catch(e){return e?.message||String(e);}}
async function checkAsync(name,gen,prop,{runs=100,seed=Number(process.env.PROP_SEED)||0x5eed}={}){
  const r=rng(seed^hash(name));
  for(let i=0;i<runs;i++){
    let value=gen.gen(r),why=await holdsAsync(prop,value);if(!why)continue;
    for(let steps=0,better=true;better&&steps<300;steps++){better=false;for(const s of gen.shrink(value)){const w=await holdsAsync(prop,s);if(w){value=s;why=w;better=true;break;}}}
    throw new Error(`性质「${name}」不成立（第 ${i+1} 次，种子 ${seed}）\n反例：${JSON.stringify(unwrap(value))}\n原因：${why}`);
  }
  return runs;
}
function exhaustive(name,values,prop){let n=0;for(const v of values){const why=holds(prop,v);if(why)throw new Error(`性质「${name}」在有界范围内不成立\n反例：${JSON.stringify(v)}\n原因：${why}`);n++;}return n;}
function hash(s){let h=2166136261;for(const c of String(s))h=Math.imul(h^c.codePointAt(0),16777619);return h>>>0;}

// 从源码里按名字切出顶层函数和常量，放进一个干净的上下文里执行。globals 补上它们用到的外部名字。
function extract(file,names,globals={},prelude=''){
  const src=fs.readFileSync(file,'utf8').replace(/\r\n/g,'\n');const parts=[];
  for(const name of names){
    const m=new RegExp('(^|\\n)((?:async\\s+)?function\\s+'+name+'\\s*\\(|(?:const|let)\\s+'+name+'\\s*=)').exec(src);if(!m)throw new Error('找不到 '+name+' in '+file);
    const start=m.index+m[1].length;parts.push(src.slice(start,end(src,start)));
  }
  const ctx=vm.createContext({URL,URLSearchParams,Math,JSON,Number,String,Array,Object,Set,Map,RegExp,Error,Symbol,...globals});
  return vm.runInContext(prelude+'\n'+parts.join('\n')+'\n;({'+names.join(',')+'})',ctx);
}
// 声明的结尾：第一个括号层级回到 0 的「}」或「;」之后的换行。认得字符串、模板和注释；正则字面量里不能有不配对的括号。
function end(s,i){let depth=0,q=null,seen=false,prev='(';
  for(;i<s.length;i++){const c=s[i];
    if(q){if(c==='\\'){i++;continue;}if(c===q)q=null;continue;}
    if(c==='/'&&s[i+1]==='/'){i=s.indexOf('\n',i)-1;continue;}if(c==='/'&&s[i+1]==='*'){i=s.indexOf('*/',i)+1;continue;}
    if(c==='"'||c==="'"||c==='`'){q=c;prev='a';continue;}
    // 正则字面量：前一个有效字符是运算符或开括号时，「/」开始一个正则，跳到它的结尾（认得转义和字符类）
    if(c==='/'&&('(,=:[!&|?{};+-*%<>~^'.includes(prev)||/\b(?:return|typeof|case|in|of|void|delete|throw)\s*$/.test(s.slice(Math.max(0,i-12),i)))){let k=i+1,cls=false;for(;k<s.length;k++){const d=s[k];if(d==='\\'){k++;continue;}if(d==='[')cls=true;else if(d===']')cls=false;else if(d==='/'&&!cls)break;}i=k;prev='a';continue;}
    if(!/\s/.test(c))prev=c;
    if('({['.includes(c)){depth++;seen=true;}else if(')}]'.includes(c)){depth--;if(depth===0&&c==='}'&&seen){const nl=s.indexOf('\n',i);const rest=s.slice(i+1,nl<0?s.length:nl);if(!/^\s*[).,?:&|+\-*]/.test(rest))return i+1;}}
    else if(c===';'&&depth===0&&seen)return i+1;
    else if(c==='\n'&&depth===0&&seen)return i;}
  return s.length;}
module.exports={G,check,checkAsync,exhaustive,extract,rng};
