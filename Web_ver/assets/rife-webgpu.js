// RIFE 4.25 lite（Practical-RIFE，MIT，Copyright (c) 2021 hzwer）的 WebGPU 实现：在显卡上算两帧之间任意时刻的中间帧。
// 权重是 vs-rife（MIT）打包的官方 flownet_v4.25.lite.pkl，转成半精度放在 assets/ai/rife-v4.25-lite.f16.bin，清单在同名 .json。
// 网络结构照 IFNet_HDv3_v4_25_lite.py：5 个 IFBlock 从粗到细估计双向光流，最后按遮罩混合两张按光流挪过的画面。
// 数据都在显卡缓冲区里，按「通道 × 高 × 宽」排列；画面尺寸补到 128 的倍数（这个模型的要求），补出来的地方填 0，和 vs-rife 一样。
(()=>{
const WG=8;
const SHADERS={
// 卷积：一个线程算一个像素的 4 个输出通道。可选：乘 beta 再加残差（ResConv）、LeakyReLU(0.2)。输出写到目标缓冲区的某个通道位置（拼接用）。
conv:`struct P{cin:u32,h:u32,w:u32,cout:u32,oh:u32,ow:u32,k:u32,stride:u32,pad:u32,dil:u32,wofs:u32,bofs:u32,flags:u32,betaofs:u32,outc:u32,pad2:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(2) var<storage,read> wt:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){
 if(g.x>=p.ow||g.y>=p.oh){return;} let oc0=g.z*4u;let kk=p.k*p.k;let hw=p.h*p.w;var acc=vec4f(0.);
 let iy0=i32(g.y*p.stride)-i32(p.pad);let ix0=i32(g.x*p.stride)-i32(p.pad);
 for(var ci=0u;ci<p.cin;ci++){let cb=ci*hw;
  for(var ky=0u;ky<p.k;ky++){let iy=iy0+i32(ky*p.dil);if(iy<0||iy>=i32(p.h)){continue;}
   for(var kx=0u;kx<p.k;kx++){let ix=ix0+i32(kx*p.dil);if(ix<0||ix>=i32(p.w)){continue;}
    let v=src[cb+u32(iy)*p.w+u32(ix)];let wi=p.wofs+(oc0*p.cin+ci)*kk+ky*p.k+kx;let st=p.cin*kk;
    acc+=v*vec4f(wt[wi],select(0.,wt[wi+st],oc0+1u<p.cout),select(0.,wt[wi+2u*st],oc0+2u<p.cout),select(0.,wt[wi+3u*st],oc0+3u<p.cout));}}}
 let ohw=p.oh*p.ow;let o=g.y*p.ow+g.x;
 for(var j=0u;j<4u;j++){let oc=oc0+j;if(oc>=p.cout){break;}var v=acc[j]+wt[p.bofs+oc];
  if((p.flags&2u)!=0u){v=v*wt[p.betaofs+oc]+src[oc*ohw+o];}
  if((p.flags&1u)!=0u){v=select(.2*v,v,v>0.);}
  dst[(p.outc+oc)*ohw+o]=v;}}`,
// 步长 1 的 3×3 卷积（ResConv 等，最耗时的部分）：工作组 8×8 个像素，每个线程算 8 个输出通道。
// 每次把 4 个输入通道、带一圈边的 10×10 小块搬进共享内存，输入只读一次；权重重排成 [输入通道][3×3][输出通道]，一次读 4 个输出通道。
conv1:`struct P{cin:u32,h:u32,w:u32,cout:u32,oh:u32,ow:u32,k:u32,stride:u32,pad:u32,dil:u32,wofs:u32,bofs:u32,flags:u32,betaofs:u32,outc:u32,ocp:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(2) var<storage,read> wt:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;@group(0) @binding(4) var<storage,read> wv:array<vec4f>;
var<workgroup> tile:array<f32,720>;var<workgroup> sw:array<vec4f,72>;
@compute @workgroup_size(8,8,1) fn main(@builtin(local_invocation_id) l:vec3u,@builtin(local_invocation_index) li:u32,@builtin(workgroup_id) wg:vec3u){
 let hw=p.h*p.w;let bx=i32(wg.x*16u)-1;let by=i32(wg.y*8u)-1;let ocq=p.ocp/4u;
 var a0=vec4f(0.);var a1=vec4f(0.);var b0=vec4f(0.);var b1=vec4f(0.);let lx=l.x*2u;let ly=l.y;
 for(var c0=0u;c0<p.cin;c0+=4u){
  for(var t=li;t<720u;t+=64u){let c=t/180u;let r=t%180u;let ty=by+i32(r/18u);let tx=bx+i32(r%18u);let ci=c0+c;
   tile[t]=select(0.,src[ci*hw+u32(clamp(ty,0,i32(p.h)-1))*p.w+u32(clamp(tx,0,i32(p.w)-1))],ci<p.cin&&ty>=0&&ty<i32(p.h)&&tx>=0&&tx<i32(p.w));}
  for(var t=li;t<72u;t+=64u){let c=t/18u;let r=t%18u;let ci=c0+c;sw[t]=select(vec4f(0.),wv[p.wofs+(ci*9u+r/2u)*ocq+wg.z*2u+(r&1u)],ci<p.cin);}
  workgroupBarrier();
  for(var c=0u;c<4u;c++){
   for(var k=0u;k<9u;k++){let ti=c*180u+(ly+k/3u)*18u+lx+k%3u;let v0=tile[ti];let v1=tile[ti+1u];let w0=sw[c*18u+k*2u];let w1=sw[c*18u+k*2u+1u];
    a0+=v0*w0;a1+=v0*w1;b0+=v1*w0;b1+=v1*w1;}}
  workgroupBarrier();}
 let gy=wg.y*8u+ly;let ohw=p.oh*p.ow;let oc0=wg.z*8u;
 for(var q=0u;q<2u;q++){let gx=wg.x*16u+lx+q;if(gx>=p.ow||gy>=p.oh){continue;}let o=gy*p.ow+gx;
  for(var j=0u;j<8u;j++){let oc=oc0+j;if(oc>=p.cout){break;}
   var v=select(select(b1[(j+4u)%4u],b0[j%4u],j<4u),select(a1[(j+4u)%4u],a0[j%4u],j<4u),q==0u)+wt[p.bofs+oc];
   if((p.flags&2u)!=0u){v=v*wt[p.betaofs+oc]+src[oc*ohw+o];}
   if((p.flags&1u)!=0u){v=select(.2*v,v,v>0.);}
   dst[(p.outc+oc)*ohw+o]=v;}}}`,
// 像素少、通道多的卷积（前几个 IFBlock 只有几个到几百个像素、96–192 个通道）：一个工作组算一个像素的 4 个输出通道，
// 64 个线程分摊「输入通道 × 3×3」的累加，最后在共享内存里汇总。否则只开得出几十个工作组，每个线程串行累加上千次，显卡大部分闲着。
convk:`struct P{cin:u32,h:u32,w:u32,cout:u32,oh:u32,ow:u32,k:u32,stride:u32,pad:u32,dil:u32,wofs:u32,bofs:u32,flags:u32,betaofs:u32,outc:u32,ocp:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(2) var<storage,read> wt:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;@group(0) @binding(4) var<storage,read> wv:array<vec4f>;
var<workgroup> part:array<vec4f,64>;
@compute @workgroup_size(64,1,1) fn main(@builtin(local_invocation_index) li:u32,@builtin(workgroup_id) wg:vec3u){
 let pix=wg.x+wg.y*65535u;if(pix>=p.oh*p.ow){return;}let oy=pix/p.ow;let ox=pix%p.ow;let g4=wg.z;let ocq=p.ocp/4u;let hw=p.h*p.w;var acc=vec4f(0.);
 let n=p.cin*9u;
 for(var t=li;t<n;t+=64u){let ci=t/9u;let k=t%9u;let iy=i32(oy*p.stride+k/3u)-i32(p.pad);let ix=i32(ox*p.stride+k%3u)-i32(p.pad);
  if(iy>=0&&iy<i32(p.h)&&ix>=0&&ix<i32(p.w)){acc+=src[ci*hw+u32(iy)*p.w+u32(ix)]*wv[p.wofs+t*ocq+g4];}}
 part[li]=acc;workgroupBarrier();
 for(var s=32u;s>0u;s>>=1u){if(li<s){part[li]+=part[li+s];}workgroupBarrier();}
 if(li==0u){let ohw=p.oh*p.ow;let o=oy*p.ow+ox;let sum=part[0];
  for(var j=0u;j<4u;j++){let oc=g4*4u+j;if(oc>=p.cout){break;}var v=sum[j]+wt[p.bofs+oc];
   if((p.flags&2u)!=0u){v=v*wt[p.betaofs+oc]+src[oc*ohw+o];}
   if((p.flags&1u)!=0u){v=select(.2*v,v,v>0.);}
   dst[(p.outc+oc)*ohw+o]=v;}}}`,
// 反卷积 4×4、步长 2、补边 1：输出是输入的两倍大。权重形状 [cin, cout, 4, 4]。
convt:`struct P{cin:u32,h:u32,w:u32,cout:u32,oh:u32,ow:u32,wofs:u32,bofs:u32,ocp:u32,x:u32,y:u32,z:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(2) var<storage,read> wt:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;@group(0) @binding(4) var<storage,read> wv:array<vec4f>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){
 if(g.x>=p.ow||g.y>=p.oh){return;} let oc0=g.z*4u;let hw=p.h*p.w;let ocq=p.ocp/4u;var acc=vec4f(0.);
 // 每个输出像素只有 2×2 个卷积核位置对得上输入：ky 和 y+1 同奇偶
 let ky0=(g.y+1u)&1u;let kx0=(g.x+1u)&1u;
 for(var a=0u;a<2u;a++){let ky=ky0+2u*a;let ty=i32(g.y)+1-i32(ky);if(ty<0){continue;}let iy=u32(ty)/2u;if(iy>=p.h){continue;}
  for(var b=0u;b<2u;b++){let kx=kx0+2u*b;let tx=i32(g.x)+1-i32(kx);if(tx<0){continue;}let ix=u32(tx)/2u;if(ix>=p.w){continue;}
   let o=iy*p.w+ix;let k=ky*4u+kx;for(var ci=0u;ci<p.cin;ci++){acc+=src[ci*hw+o]*wv[p.wofs+(ci*16u+k)*ocq+g.z];}}}
 let ohw=p.oh*p.ow;for(var j=0u;j<4u;j++){let oc=oc0+j;if(oc>=p.cout){break;}dst[oc*ohw+g.y*p.ow+g.x]=acc[j]+wt[p.bofs+oc];}}`,
// 像素重排（PixelShuffle 2）：c×4 个通道的半尺寸 → c 个通道的全尺寸。
shuffle:`struct P{c:u32,h:u32,w:u32,x:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){
 let ow=p.w*2u;let oh=p.h*2u;if(g.x>=ow||g.y>=oh||g.z>=p.c){return;}
 let ic=g.z*4u+(g.y&1u)*2u+(g.x&1u);dst[g.z*oh*ow+g.y*ow+g.x]=src[ic*p.h*p.w+(g.y>>1u)*p.w+(g.x>>1u)];}`,
// 双线性缩放（align_corners=false，和 F.interpolate 一样），同时乘一个系数，并把 n 个通道从源的第 sc 个搬到目标的第 dc 个（拼接）。
resize:`struct P{h:u32,w:u32,oh:u32,ow:u32,n:u32,sc:u32,dc:u32,dctot:u32,mul:f32,x:u32,y:u32,z:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){
 if(g.x>=p.ow||g.y>=p.oh||g.z>=p.n){return;}
 let sy=max((f32(g.y)+.5)*f32(p.h)/f32(p.oh)-.5,0.);let sx=max((f32(g.x)+.5)*f32(p.w)/f32(p.ow)-.5,0.);
 let y0=min(u32(sy),p.h-1u);let x0=min(u32(sx),p.w-1u);let y1=min(y0+1u,p.h-1u);let x1=min(x0+1u,p.w-1u);let ly=sy-f32(y0);let lx=sx-f32(x0);
 let b=(p.sc+g.z)*p.h*p.w;let v=(src[b+y0*p.w+x0]*(1.-lx)+src[b+y0*p.w+x1]*lx)*(1.-ly)+(src[b+y1*p.w+x0]*(1.-lx)+src[b+y1*p.w+x1]*lx)*ly;
 dst[(p.dc+g.z)*p.oh*p.ow+g.y*p.ow+g.x]=v*p.mul;}`,
// 按光流挪画面（grid_sample，bilinear，border，align_corners=true）：在 (x+fx, y+fy) 取值，越界贴边。
warp:`struct P{h:u32,w:u32,n:u32,fc:u32,dc:u32,x:u32,y:u32,z:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(2) var<storage,read> flow:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){
 if(g.x>=p.w||g.y>=p.h||g.z>=p.n){return;}let hw=p.h*p.w;let o=g.y*p.w+g.x;
 let sx=clamp(f32(g.x)+flow[p.fc*hw+o],0.,f32(p.w-1u));let sy=clamp(f32(g.y)+flow[(p.fc+1u)*hw+o],0.,f32(p.h-1u));
 let x0=u32(floor(sx));let y0=u32(floor(sy));let x1=min(x0+1u,p.w-1u);let y1=min(y0+1u,p.h-1u);let lx=sx-f32(x0);let ly=sy-f32(y0);let b=g.z*hw;
 dst[(p.dc+g.z)*hw+o]=(src[b+y0*p.w+x0]*(1.-lx)+src[b+y0*p.w+x1]*lx)*(1.-ly)+(src[b+y1*p.w+x0]*(1.-lx)+src[b+y1*p.w+x1]*lx)*ly;}`,
// 小工具：mode 0 填常数（时间 t）；mode 1 加法（flow += fd）；mode 2 最后的混合 out = a·σ(m) + b·(1−σ(m))
ew:`struct P{n:u32,mode:u32,dc:u32,x:u32,v:f32,y:u32,z:u32,q:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> a:array<f32>;@group(0) @binding(2) var<storage,read> b:array<f32>;
@group(0) @binding(3) var<storage,read_write> dst:array<f32>;@group(0) @binding(4) var<storage,read> m:array<f32>;
@compute @workgroup_size(64,1,1) fn main(@builtin(global_invocation_id) g:vec3u){let i=g.x+g.y*65535u*64u;if(i>=p.n){return;}
 if(p.mode==0u){dst[p.dc+i]=p.v;}else if(p.mode==1u){dst[i]=a[i]+b[i];}
 else{let hw=p.n/3u;let s=1./(1.+exp(-m[i%hw]));dst[i]=a[i]*s+b[i]*(1.-s);}}`,
// 视频帧纹理 → 3 通道缓冲区（补边的地方填 0）；结果缓冲区 → 纹理
load:`struct P{w:u32,h:u32,pw:u32,ph:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var tex:texture_2d<f32>;@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){if(g.x>=p.pw||g.y>=p.ph){return;}
 var c=vec3f(0.);if(g.x<p.w&&g.y<p.h){c=clamp(textureLoad(tex,vec2u(g.x,g.y),0).rgb,vec3f(0.),vec3f(1.));}
 let hw=p.pw*p.ph;let o=g.y*p.pw+g.x;dst[o]=c.r;dst[hw+o]=c.g;dst[2u*hw+o]=c.b;}`,
// 原图缩小到网络的内部尺寸（四点平均，缩到三分之一也不太出锯齿），补边填 0
down:`struct P{w:u32,h:u32,pw:u32,ph:u32,W:u32,H:u32,x:u32,y:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var tex:texture_2d<f32>;@group(0) @binding(2) var samp:sampler;@group(0) @binding(3) var<storage,read_write> dst:array<f32>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){if(g.x>=p.pw||g.y>=p.ph){return;}
 var c=vec3f(0.);if(g.x<p.w&&g.y<p.h){let d=.25/vec2f(f32(p.w),f32(p.h));let uv=(vec2f(g.xy)+.5)/vec2f(f32(p.w),f32(p.h));
  c=clamp((textureSampleLevel(tex,samp,uv+vec2f(-d.x,-d.y),0.).rgb+textureSampleLevel(tex,samp,uv+vec2f(d.x,-d.y),0.).rgb+textureSampleLevel(tex,samp,uv+vec2f(-d.x,d.y),0.).rgb+textureSampleLevel(tex,samp,uv+vec2f(d.x,d.y),0.).rgb)*.25,vec3f(0.),vec3f(1.));}
 let hw=p.pw*p.ph;let o=g.y*p.pw+g.x;dst[o]=c.r;dst[hw+o]=c.g;dst[2u*hw+o]=c.b;}`,
// 小图上算出的光流和遮罩放大回原尺寸，直接挪两张原图再混合：补出来的帧是原图的清晰度，网络只在小图上算
merge:`struct P{w:u32,h:u32,pw:u32,ph:u32,W:u32,H:u32,x:u32,y:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var ta:texture_2d<f32>;@group(0) @binding(2) var tb:texture_2d<f32>;@group(0) @binding(3) var samp:sampler;
@group(0) @binding(4) var<storage,read> flow:array<f32>;@group(0) @binding(5) var<storage,read> mask:array<f32>;@group(0) @binding(6) var out:texture_storage_2d<rgba16float,write>;
fn lo(c:u32,sx:f32,sy:f32)->f32{let x0=u32(clamp(floor(sx),0.,f32(p.w-1u)));let y0=u32(clamp(floor(sy),0.,f32(p.h-1u)));let x1=min(x0+1u,p.w-1u);let y1=min(y0+1u,p.h-1u);
 let lx=clamp(sx-f32(x0),0.,1.);let ly=clamp(sy-f32(y0),0.,1.);let b=c*p.pw*p.ph;
 return (flow[b+y0*p.pw+x0]*(1.-lx)+flow[b+y0*p.pw+x1]*lx)*(1.-ly)+(flow[b+y1*p.pw+x0]*(1.-lx)+flow[b+y1*p.pw+x1]*lx)*ly;}
fn lm(sx:f32,sy:f32)->f32{let x0=u32(clamp(floor(sx),0.,f32(p.w-1u)));let y0=u32(clamp(floor(sy),0.,f32(p.h-1u)));let x1=min(x0+1u,p.w-1u);let y1=min(y0+1u,p.h-1u);
 let lx=clamp(sx-f32(x0),0.,1.);let ly=clamp(sy-f32(y0),0.,1.);
 return (mask[y0*p.pw+x0]*(1.-lx)+mask[y0*p.pw+x1]*lx)*(1.-ly)+(mask[y1*p.pw+x0]*(1.-lx)+mask[y1*p.pw+x1]*lx)*ly;}
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){if(g.x>=p.W||g.y>=p.H){return;}
 let k=vec2f(f32(p.w)/f32(p.W),f32(p.h)/f32(p.H));let s=(vec2f(g.xy)+.5)*k-.5;let up=1./k;
 let f0=vec2f(lo(0u,s.x,s.y),lo(1u,s.x,s.y))*up;let f1=vec2f(lo(2u,s.x,s.y),lo(3u,s.x,s.y))*up;let m=1./(1.+exp(-lm(s.x,s.y)));
 let size=vec2f(f32(p.W),f32(p.H));let px=vec2f(g.xy)+.5;
 let a=textureSampleLevel(ta,samp,(px+f0)/size,0.).rgb;let b=textureSampleLevel(tb,samp,(px+f1)/size,0.).rgb;
 textureStore(out,vec2u(g.xy),vec4f(a*m+b*(1.-m),1.));}`,
store:`struct P{w:u32,h:u32,pw:u32,ph:u32};
@group(0) @binding(0) var<uniform> p:P;@group(0) @binding(1) var<storage,read> src:array<f32>;@group(0) @binding(3) var out:texture_storage_2d<rgba16float,write>;
@compute @workgroup_size(${WG},${WG},1) fn main(@builtin(global_invocation_id) g:vec3u){if(g.x>=p.w||g.y>=p.h){return;}
 let hw=p.pw*p.ph;let o=g.y*p.pw+g.x;textureStore(out,vec2u(g.x,g.y),vec4f(src[o],src[hw+o],src[2u*hw+o],1.));}`};

function f16ToF32(u16){const out=new Float32Array(u16.length);for(let i=0;i<u16.length;i++){const h=u16[i],s=h&0x8000?-1:1,e=(h>>10)&31,f=h&1023;out[i]=e===0?s*f*5.960464477539063e-8:e===31?(f?NaN:s*Infinity):s*(1+f/1024)*2**(e-15);}return out;}

async function create(device,weightsF16,manifest){
  const W=f16ToF32(new Uint16Array(weightsF16)),index=new Map(manifest.map(m=>[m.name,m]));
  const wbuf=device.createBuffer({size:W.byteLength,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});device.queue.writeBuffer(wbuf,0,W);
  const off=name=>{const m=index.get(name);if(!m)throw Error('RIFE 权重缺少 '+name);return m.offset;};
  // 3×3 卷积的权重重排成 [输入通道][3×3][输出通道（补到 8 的倍数）]，着色器一次读 4 个输出通道
  const reorder=new Map();let total=0;for(const m of manifest)if(m.shape.length===4&&m.shape[2]===3&&!/cnn3|lastconv/.test(m.name)){const [co,ci]=m.shape,ocp=Math.ceil(co/8)*8;reorder.set(m.name,{ofs:total/4,ocp,co,ci,src:m.offset});total+=ci*9*ocp;}
  for(const m of manifest)if(m.shape.length===4&&m.shape[2]===4&&/cnn3|lastconv/.test(m.name)){const [ci,co]=m.shape,ocp=Math.ceil(co/4)*4;reorder.set(m.name,{ofs:total/4,ocp,co,ci,src:m.offset,t:true});total+=ci*16*ocp;}
  const WV=new Float32Array(Math.max(4,total));for(const r of reorder.values())for(let o=0;o<r.co;o++)for(let c=0;c<r.ci;c++){if(r.t)for(let k=0;k<16;k++)WV[r.ofs*4+(c*16+k)*r.ocp+o]=W[r.src+(c*r.co+o)*16+k];else for(let k=0;k<9;k++)WV[r.ofs*4+(c*9+k)*r.ocp+o]=W[r.src+(o*r.ci+c)*9+k];}
  const wvbuf=device.createBuffer({size:WV.byteLength,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});device.queue.writeBuffer(wvbuf,0,WV);
  const pipes={};for(const [k,code] of Object.entries(SHADERS)){const module=device.createShaderModule({code});pipes[k]=await device.createComputePipelineAsync({layout:'auto',compute:{module,entryPoint:'main'}});}
  const S=GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_SRC|GPUBufferUsage.COPY_DST;
  const buf=n=>device.createBuffer({size:Math.max(16,n*4),usage:S});
  const uni=(words)=>{const b=device.createBuffer({size:Math.max(16,Math.ceil(words.length/4)*16),usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});const a=new ArrayBuffer(b.size),u=new Uint32Array(a),f=new Float32Array(a);words.forEach((v,i)=>{if(typeof v==='object')f[i]=v.f;else u[i]=v;});device.queue.writeBuffer(b,0,a);return b;};
  const group=(pipe,entries)=>device.createBindGroup({layout:pipe.getBindGroupLayout(0),entries:Object.entries(entries).map(([binding,resource])=>({binding:Number(binding),resource:resource instanceof GPUBuffer?{buffer:resource}:resource}))});
  const plans=new Map();

  // 每种画面尺寸一份计划：所有中间缓冲区和派发都提前建好，补帧时只按顺序派发
  // scale：光流在几分之一的分辨率上估计（RIFE 官方处理高分辨率的办法），按光流挪画面还是全分辨率。0.5 时最耗时的一层成本降到四分之一
  function plan(w,h,scale=1){
    const m=128/scale,pw=Math.ceil(w/m)*m,ph=Math.ceil(h/m)*m,key=pw+'x'+ph+'@'+scale;if(plans.has(key))return plans.get(key);
    const N=pw*ph,ops=[],add=(pipe,u,binds,x,y,z)=>ops.push({pipe:pipes[pipe],group:group(pipes[pipe],{0:uni(u),...binds}),x,y,z});
    const dx=(n)=>Math.ceil(n/WG);
    const conv=(src,dst,cin,hh,ww,name,cout,stride,k,flags,outc=0,beta=null)=>{const oh=Math.floor((hh+2*(k===3?1:0)-k)/stride)+1,ow=Math.floor((ww+2*(k===3?1:0)-k)/stride)+1;
      const r=reorder.get(name+'.weight');
      if(k===3&&r&&oh*ow<=128)add('convk',[cin,hh,ww,cout,oh,ow,k,stride,1,1,r.ofs,off(name+'.bias'),flags,beta?off(beta):0,outc,r.ocp],{1:src,2:wbuf,3:dst,4:wvbuf},Math.min(65535,oh*ow),Math.ceil(oh*ow/65535),Math.ceil(cout/4));
      else if(stride===1&&k===3&&r)add('conv1',[cin,hh,ww,cout,oh,ow,k,1,1,1,r.ofs,off(name+'.bias'),flags,beta?off(beta):0,outc,r.ocp],{1:src,2:wbuf,3:dst,4:wvbuf},Math.ceil(ow/16),dx(oh),Math.ceil(cout/8));
      else add('conv',[cin,hh,ww,cout,oh,ow,k,stride,k===3?1:0,1,off(name+'.weight'),off(name+'.bias'),flags,beta?off(beta):0,outc,0],{1:src,2:wbuf,3:dst},dx(ow),dx(oh),Math.ceil(cout/4));return [oh,ow];};
    const resize=(src,dst,hh,ww,oh,ow,n,sc,dc,mul)=>add('resize',[hh,ww,oh,ow,n,sc,dc,0,{f:mul},0,0,0],{1:src,3:dst},dx(ow),dx(oh),n);
    const warp=(src,flow,dst,n,fc,dc)=>add('warp',[ph,pw,n,fc,dc,0,0,0],{1:src,2:flow,3:dst},dx(pw),dx(ph),n);
    const ew=(mode,a,b,dst,n,v=0,dc=0,m=null)=>add('ew',[n,mode,dc,0,{f:v},0,0,0],{1:a,2:b,3:dst,4:m||a},Math.min(65535,Math.ceil(n/64)),Math.ceil(n/64/65535),1);
    // 每一帧的输入：3 通道画面 + Head 编码的 4 通道特征（同一帧和前后两帧配对时只算一次）
    const P={w0:w,h0:h,pw,ph,img0:buf(3*N),img1:buf(3*N),f0:buf(4*N),f1:buf(4*N),out:buf(3*N),ops};
    // ---- Head：3→16（半尺寸）→16→16→4（反卷积回全尺寸）
    const hA=buf(16*N/4),hB=buf(16*N/4);
    P.encode=(img,feat)=>{const save=ops.length;
      conv(img,hA,3,ph,pw,'encode.cnn0',16,2,3,1);conv(hA,hB,16,ph/2,pw/2,'encode.cnn1',16,1,3,1);conv(hB,hA,16,ph/2,pw/2,'encode.cnn2',16,1,3,1);
      const rt=reorder.get('encode.cnn3.weight');add('convt',[16,ph/2,pw/2,4,ph,pw,rt.ofs,off('encode.cnn3.bias'),rt.ocp,0,0,0],{1:hA,2:wbuf,3:feat,4:wvbuf},dx(pw),dx(ph),1);
      return ops.splice(save);};
    // ---- 5 个 IFBlock
    const cat=buf(28*N),flow=buf(4*N),fd=buf(4*N),mask=buf(N),feat=buf(8*N),w0=buf(3*N),w1=buf(3*N),tmp13=buf(13*N);
    const xs=buf(28*N),a=buf(96*N/4),fA=buf(192*N/16),fB=buf(192*N/16),tB=buf(52*N/4),uB=buf(13*N);
    const tplane=buf(N);P.tplane=tplane;
    const blocks=[[15,192,32],[28,128,16],[28,96,8],[28,64,4],[28,24,1]].map(([a,b,s])=>[a,b,s/scale]);
    blocks.forEach(([cin,c,s],i)=>{const name='block'+i,bh=ph/s,bw=pw/s;
      // 拼输入
      if(i===0){resize(P.img0,cat,ph,pw,ph,pw,3,0,0,1);resize(P.img1,cat,ph,pw,ph,pw,3,0,3,1);resize(P.f0,cat,ph,pw,ph,pw,4,0,6,1);resize(P.f1,cat,ph,pw,ph,pw,4,0,10,1);resize(tplane,cat,ph,pw,ph,pw,1,0,14,1);}
      else{resize(w0,cat,ph,pw,ph,pw,3,0,0,1);resize(w1,cat,ph,pw,ph,pw,3,0,3,1);warp(P.f0,flow,cat,4,0,6);warp(P.f1,flow,cat,4,2,10);
        resize(tplane,cat,ph,pw,ph,pw,1,0,14,1);resize(mask,cat,ph,pw,ph,pw,1,0,15,1);resize(feat,cat,ph,pw,ph,pw,8,0,16,1);}
      const xin=i===0?15:24;resize(cat,xs,ph,pw,bh,bw,xin,0,0,1);if(i>0)resize(flow,xs,ph,pw,bh,bw,4,0,24,1/s);
      const [h1,w1_]=conv(xs,a,cin,bh,bw,name+'.conv0.0.0',c/2,2,3,1);const [h2,w2]=conv(a,fA,c/2,h1,w1_,name+'.conv0.1.0',c,2,3,1);
      let src=fA,dst=fB;for(let r=0;r<8;r++){conv(src,dst,c,h2,w2,`${name}.convblock.${r}.conv`,c,1,3,3,0,`${name}.convblock.${r}.beta`);[src,dst]=[dst,src];}
      const rl=reorder.get(name+'.lastconv.0.weight');add('convt',[c,h2,w2,52,h2*2,w2*2,rl.ofs,off(name+'.lastconv.0.bias'),rl.ocp,0,0,0],{1:src,2:wbuf,3:tB,4:wvbuf},dx(w2*2),dx(h2*2),13);
      add('shuffle',[13,h2*2,w2*2,0],{1:tB,3:uB},dx(w2*4),dx(h2*4),13);
      // 放大回全尺寸：前 4 个通道是光流，要乘 s；第 5 个是遮罩；后 8 个是特征
      const target=i===0?flow:fd;resize(uB,target,bh,bw,ph,pw,4,0,0,s);resize(uB,mask,bh,bw,ph,pw,1,4,0,1);resize(uB,feat,bh,bw,ph,pw,8,5,0,1);
      if(i>0)ew(1,flow,fd,tmp13,4*N),resize(tmp13,flow,ph,pw,ph,pw,4,0,0,1);
      warp(P.img0,flow,w0,3,0,0);warp(P.img1,flow,w1,3,2,0);});
    ew(2,w0,w1,P.out,3*N,0,0,mask);P.flow=flow;P.mask=mask;
    P.blend=ops.pop();P.mainOps=ops.splice(0);
plans.set(key,P);return P;
  }
  const run=(encoder,list,ts)=>{const pass=encoder.beginComputePass(ts?{timestampWrites:ts}:undefined);for(const o of list){pass.setPipeline(o.pipe);pass.setBindGroup(0,o.group);pass.dispatchWorkgroups(o.x,o.y,o.z);}pass.end();};
  const dummy=buf(4),samp=device.createSampler({magFilter:'linear',minFilter:'linear',addressModeU:'clamp-to-edge',addressModeV:'clamp-to-edge'});
  // 时间 t 量化到 1/64：每种取值的「填常数」派发只建一次（最多 63 个），不会越播越多
  const fillT=(P,t)=>{const q=Math.max(1,Math.min(63,Math.round(t*64)));P.fills=P.fills||new Map();if(!P.fills.has(q)){const N=P.pw*P.ph;
    P.fills.set(q,[{pipe:pipes.ew,group:group(pipes.ew,{0:uni([N,0,0,0,{f:q/64},0,0,0]),1:dummy,2:dummy,3:P.tplane,4:dummy}),x:Math.min(65535,Math.ceil(N/64)),y:Math.ceil(N/64/65535),z:1}]);}return P.fills.get(q);};
  // 帧缓冲池：每个槽位放一帧的画面和特征，读纹理和算特征的派发在槽位第一次用到时建好
  const SLOTS=8;
  const slotFor=P=>{P.slots=P.slots||[];let s=P.slots.find(x=>!x.busy);if(!s){if(P.slots.length>=SLOTS)return null;const N=P.pw*P.ph;s={img:buf(3*N),feat:buf(4*N),busy:false,loads:new WeakMap()};s.encode=P.encode(s.img,s.feat);P.slots.push(s);}return s;};
  const stores=new WeakMap();
  // 显卡自己打时间戳量补一张的真实计算时间（每 20 张量一次），不含排队等待；显卡不支持就是 0
  const canTime=device.features?.has?.('timestamp-query');let timed=0,reading=false,gpuMs=0,qs=null,qr=null,qm=null;const perPlan=new Map();
  const timing=(encoder,P)=>{if(!canTime||reading||++timed%20)return null;if(!qs){qs=device.createQuerySet({type:'timestamp',count:2});qr=device.createBuffer({size:16,usage:GPUBufferUsage.QUERY_RESOLVE|GPUBufferUsage.COPY_SRC});qm=device.createBuffer({size:16,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.MAP_READ});}
    reading=true;return {ts:{querySet:qs,beginningOfPassWriteIndex:0,endOfPassWriteIndex:1},after(){encoder.resolveQuerySet(qs,0,2,qr,0);encoder.copyBufferToBuffer(qr,0,qm,0,16);
      setTimeout(()=>qm.mapAsync(GPUMapMode.READ).then(()=>{const t=new BigInt64Array(qm.getMappedRange());const ms=Number(t[1]-t[0])/1e6;qm.unmap();if(ms>0&&ms<1000){gpuMs=gpuMs?gpuMs*.7+ms*.3:ms;if(P){const o=perPlan.get(P)||0;perPlan.set(P,o?o*.7+ms*.3:ms);}}}).catch(()=>{}).finally(()=>{reading=false;}),0);}};};
  return {
    slots:SLOTS,plan,
    // 大画面用：原图（W×H 的纹理）缩到 w×h 交给网络，补出来的帧按原尺寸合成。w、h 不超过原图
    prepareScaled(encoder,texture,W,H,w,h){const P=plan(w,h),s=slotFor(P);if(!s)return null;s.busy=true;
      run(encoder,[{pipe:pipes.down,group:group(pipes.down,{0:uni([w,h,P.pw,P.ph,W,H,0,0]),1:texture.createView(),2:samp,3:s.img}),x:Math.ceil(P.pw/WG),y:Math.ceil(P.ph/WG),z:1},...s.encode]);
      return {slot:s,w,h,W,H,P,release(){s.busy=false;}};},
    interpolateScaled(encoder,a,b,t,out,texA,texB){const P=a.P,N=P.pw*P.ph;
      encoder.copyBufferToBuffer(a.slot.img,0,P.img0,0,3*N*4);encoder.copyBufferToBuffer(b.slot.img,0,P.img1,0,3*N*4);encoder.copyBufferToBuffer(a.slot.feat,0,P.f0,0,4*N*4);encoder.copyBufferToBuffer(b.slot.feat,0,P.f1,0,4*N*4);
      const key=a.W+'x'+a.H;P.mergeUni=P.mergeUni||{};const u=P.mergeUni[key]||(P.mergeUni[key]=uni([a.w,a.h,P.pw,P.ph,a.W,a.H,0,0]));
      const m={pipe:pipes.merge,group:group(pipes.merge,{0:u,1:texA.createView(),2:texB.createView(),3:samp,4:P.flow,5:P.mask,6:out.createView()}),x:Math.ceil(a.W/WG),y:Math.ceil(a.H/WG),z:1};
      const tm=timing(encoder,P);run(encoder,[...fillT(P,t),...P.mainOps,m],tm?.ts);tm?.after();},
    // 某个内部尺寸实测的补一张耗时（毫秒），没量过是 0
    gpuMsAt(w,h){for(const [P,ms] of perPlan)if(P.w0===w&&P.h0===h)return ms;return 0;},
    // 一帧画面准备好（读纹理、算特征）。返回的句柄可以和前后两帧分别配对，用完 release()；池满了返回 null
    prepare(encoder,texture,w,h,scale=1){const P=plan(w,h,scale),s=slotFor(P);if(!s)return null;s.busy=true;
      let load=s.loads.get(texture);if(!load){load={pipe:pipes.load,group:group(pipes.load,{0:uni([w,h,P.pw,P.ph]),1:texture.createView(),3:s.img}),x:Math.ceil(P.pw/WG),y:Math.ceil(P.ph/WG),z:1};s.loads.set(texture,load);}
      run(encoder,[load,...s.encode]);return {slot:s,w,h,P,release(){s.busy=false;}};},
    // 在 a、b 两帧之间的 t（0–1）处补一帧，写进 out 纹理（rgba16float，要有 STORAGE_BINDING 用法）
    interpolate(encoder,a,b,t,out){const P=a.P,N=P.pw*P.ph;
      encoder.copyBufferToBuffer(a.slot.img,0,P.img0,0,3*N*4);encoder.copyBufferToBuffer(b.slot.img,0,P.img1,0,3*N*4);encoder.copyBufferToBuffer(a.slot.feat,0,P.f0,0,4*N*4);encoder.copyBufferToBuffer(b.slot.feat,0,P.f1,0,4*N*4);
      let st=stores.get(out);if(!st||st.P!==P){st={P,op:{pipe:pipes.store,group:group(pipes.store,{0:uni([a.w,a.h,P.pw,P.ph]),1:P.out,3:out.createView()}),x:Math.ceil(a.w/WG),y:Math.ceil(a.h/WG),z:1}};stores.set(out,st);}
      const tm=timing(encoder);run(encoder,[...fillT(P,t),...P.mainOps,P.blend,st.op],tm?.ts);tm?.after();},
    get gpuMs(){return gpuMs;},
    // 测试用：直接喂两张「通道 × 高 × 宽」的浮点画面（尺寸已经是 128 的倍数），读回结果
    async debug(img0,img1,t,h,w,scale=1){const P=plan(w,h,scale),N=P.pw*P.ph;device.queue.writeBuffer(P.img0,0,img0);device.queue.writeBuffer(P.img1,0,img1);
      const e=device.createCommandEncoder();run(e,P.encode(P.img0,P.f0));run(e,P.encode(P.img1,P.f1));run(e,[...fillT(P,t),...P.mainOps,P.blend]);
      const rb=device.createBuffer({size:3*N*4,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.MAP_READ});e.copyBufferToBuffer(P.out,0,rb,0,3*N*4);device.queue.submit([e.finish()]);
      await rb.mapAsync(GPUMapMode.READ);const r=new Float32Array(rb.getMappedRange().slice(0));rb.unmap();rb.destroy();return r;},
    // 测试用：每个派发单独计时（要 timestamp-query），按着色器种类汇总
    async profile(h,w){const P=plan(w,h),ops=[...fillT(P,.5),...P.mainOps],n=ops.length,qs=device.createQuerySet({type:'timestamp',count:2*n}),
      rb=device.createBuffer({size:16*n,usage:GPUBufferUsage.QUERY_RESOLVE|GPUBufferUsage.COPY_SRC}),mb=device.createBuffer({size:16*n,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.MAP_READ}),e=device.createCommandEncoder();
      ops.forEach((o,i)=>{const pass=e.beginComputePass({timestampWrites:{querySet:qs,beginningOfPassWriteIndex:2*i,endOfPassWriteIndex:2*i+1}});pass.setPipeline(o.pipe);pass.setBindGroup(0,o.group);pass.dispatchWorkgroups(o.x,o.y,o.z);pass.end();});
      e.resolveQuerySet(qs,0,2*n,rb,0);e.copyBufferToBuffer(rb,0,mb,0,16*n);device.queue.submit([e.finish()]);await mb.mapAsync(GPUMapMode.READ);const t=new BigInt64Array(mb.getMappedRange());
      const by={};ops.forEach((o,i)=>{const k=Object.keys(pipes).find(k=>pipes[k]===o.pipe);by[k]=(by[k]||0)+Number(t[2*i+1]-t[2*i])/1e6;});mb.unmap();return by;},
    async time(h,w,n=10,scale=1){const P=plan(w,h,scale);const go=()=>{const e=device.createCommandEncoder();run(e,[...fillT(P,.5),...P.mainOps]);device.queue.submit([e.finish()]);};go();await device.queue.onSubmittedWorkDone();
      const t0=performance.now();for(let i=0;i<n;i++)go();await device.queue.onSubmittedWorkDone();return (performance.now()-t0)/n;}
  };
}
(typeof window!=='undefined'?window:globalThis).BiliRife={create};
})();
