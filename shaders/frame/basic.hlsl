// 画质增强里通用的小步骤。每个入口单独编译：fxc /D NAME
cbuffer Shape:register(b0){float2 from,to;float amount,time;float2 rest;};
SamplerState smooth:register(s0);
static const float3 K=float3(.299,.587,.114);

#ifdef SCALE
// 放大：双三次（九次采样），再按局部对比度锐化，不超出周围的明暗范围，所以没有白边。缩小时改成四点平均
Texture2D<float4> src:register(t0);
RWTexture2D<unorm float4> dst:register(u0);
float3 cubic(float2 uv){
    const float2 p=uv*from-.5,f=frac(p),base=floor(p)+.5;
    const float2 w0=f*(-.5+f*(1-.5*f)),w1=1+f*f*(-2.5+1.5*f),w2=f*(.5+f*(2-1.5*f)),w3=f*f*(-.5+.5*f),w12=w1+w2;
    const float2 t[3]={(base-1)/from,(base+w2/w12)/from,(base+2)/from},w[3]={w0,w12,w3};
    float3 c=0;
    [unroll]for(uint y=0;y<3;y++)[unroll]for(uint x=0;x<3;x++)c+=src.SampleLevel(smooth,float2(t[x].x,t[y].y),0).rgb*w[x].x*w[y].y;
    return c;
}
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(any(float2(g.xy)>=to))return;
    const float2 uv=(float2(g.xy)+.5)/to;
    if(from.x>to.x*1.01){
        const float2 d=.25/to;
        dst[g.xy]=(src.SampleLevel(smooth,uv-d,0)+src.SampleLevel(smooth,uv+float2(d.x,-d.y),0)+src.SampleLevel(smooth,uv+float2(-d.x,d.y),0)+src.SampleLevel(smooth,uv+d,0))*.25;
        return;
    }
    const float2 px=1/from;const float3 c=cubic(uv);
    const float3 n=src.SampleLevel(smooth,uv-float2(0,px.y),0).rgb,s=src.SampleLevel(smooth,uv+float2(0,px.y),0).rgb,e=src.SampleLevel(smooth,uv+float2(px.x,0),0).rgb,w=src.SampleLevel(smooth,uv-float2(px.x,0),0).rgb;
    const float3 low=min(min(min(n,s),min(e,w)),c),high=max(max(max(n,s),max(e,w)),c);
    const float3 much=amount*sqrt(saturate(min(low,1-high)/max(high,.001)));
    dst[g.xy]=float4(saturate(clamp(c+(c-(n+s+e+w)*.25)*much*2,low,high)),1);
}
#endif

#ifdef POLISH
// 超分的最后一步，在要显示的大小上把细节提出来：细的（一个像素）和粗一点的（三个像素）各提一次。
// 很弱的起伏当成噪点和压缩痕迹不管，本来就很强的边少提一点，提过头的收回到周围的明暗范围附近，所以不会有白边
Texture2D<float4> src:register(t0);
RWTexture2D<unorm float4> dst:register(u0);
float at(float2 p){return dot(src.SampleLevel(smooth,p/to,0).rgb,K);}
float lift(float d,float weak,float knee){const float m=abs(d);return d*smoothstep(weak*.4,weak*1.6,m)/(1+m*knee);}
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(any(float2(g.xy)>=to))return;
    const float2 p=float2(g.xy)+.5;const float3 c=src.Load(int3(g.xy,0)).rgb;const float y=dot(c,K);
    const float n=at(p+float2(0,-1)),s=at(p+float2(0,1)),w=at(p+float2(-1,0)),e=at(p+float2(1,0));
    const float a=at(p+float2(-1,-1)),b=at(p+float2(1,-1)),d=at(p+float2(-1,1)),f=at(p+float2(1,1));
    const float near=(y*4+(n+s+w+e)*2+a+b+d+f)/16;
    float far=0;
    [unroll]for(uint i=0;i<8;i++){float sn,cs;sincos(i*.7853982+.39,sn,cs);far+=at(p+float2(cs,sn)*3.2);}
    far=(far+near*4)/12;
    const float low=min(min(min(n,s),min(w,e)),min(min(min(a,b),min(d,f)),y)),high=max(max(max(n,s),max(w,e)),max(max(max(a,b),max(d,f)),y));
    const float add=amount*(4.2*lift(y-near,.005,6)+2.2*lift(near-far,.007,5)),room=.065*amount;
    const float to_=clamp(y+add,max(low-room,0),min(high+room,1));
    dst[g.xy]=float4(saturate(c+(to_-y)),1);
}
#endif

#ifdef SPREAD
// 动画模型最后一步：网络算出的差值摊成 2×2 个像素，加到双线性放大的原图上。amount 是 1 时三种颜色共用一份差值
Texture2D<float4> src:register(t0);Texture2D<float4> r:register(t1);Texture2D<float4> g3:register(t2);Texture2D<float4> b:register(t3);
RWTexture2D<unorm float4> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(any(float2(g.xy)>=to))return;
    const int3 at=int3(g.xy>>1,0);const uint pick=(g.y&1)*2+(g.x&1);
    float3 add=r.Load(at)[pick];
    if(amount>1)add=float3(add.r,g3.Load(at)[pick],b.Load(at)[pick]);
    dst[g.xy]=float4(saturate(src.SampleLevel(smooth,(float2(g.xy)+.5)/to,0).rgb+add),1);
}
#endif

#ifdef STIR
// 和上一张比，每一小块里有几个点明显变了。整张平均看不出鼠标、小字这种只占一点点的动静
Texture2D<float4> now:register(t0);Texture2D<float4> old:register(t1);
RWBuffer<float> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    const uint2 grid=uint2(48,27);
    if(any(g.xy>=grid))return;
    const int2 a=int2(float2(g.xy)*from/grid),b=int2(float2(g.xy+1)*from/grid);const int gap=max(1,(b.y-a.y)/20);
    uint n=0;
    for(int y=a.y;y<b.y;y+=gap)for(int x=a.x;x<b.x;x+=gap)n+=abs(dot(now.Load(int3(x,y,0)).rgb-old.Load(int3(x,y,0)).rgb,K))>.08;
    dst[g.y*grid.x+g.x]=n;
}
#endif

#ifdef THUMB
// 48×27 的亮度缩略图：判断重复帧、换镜头
Texture2D<float4> src:register(t0);
RWBuffer<float> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=48||g.y>=27)return;
    float sum=0;
    [unroll]for(uint j=0;j<8;j++)[unroll]for(uint i=0;i<8;i++){
        const float2 p=(float2(g.xy)+(float2(i,j)+.5)/8)/float2(48,27);
        sum+=dot(src.Load(int3(min(p*from,from-1),0)).rgb,K);
    }
    dst[g.y*48+g.x]=sum/64;
}
#endif

#if defined(COARSE)||defined(FINE)
// 光流（省显卡的补帧）：b 上每一小块，在 a 上找最像的位置。先在 32 像素的块上大范围找，再在 16 像素的块上细调
Texture2D<float4> a:register(t0);Texture2D<float4> b:register(t1);Texture2D<float4> rough:register(t2);
RWTexture2D<float4> dst:register(u0);
float luma(Texture2D<float4> t,float2 p){return dot(t.SampleLevel(smooth,p/from,0).rgb,K);}
float cost(float2 center,float size,float2 d){
    float s=0;const float gap=size/6;
    [unroll]for(int y=0;y<6;y++)[unroll]for(int x=0;x<6;x++){const float2 o=center+(float2(x,y)-2.5)*gap;s+=abs(luma(b,o)-luma(a,o+d));}
    return s/36+length(d)*.0004;
}
[numthreads(8,8,1)] void main(uint3 id:SV_DispatchThreadID){
    uint W,H;dst.GetDimensions(W,H);
    if(id.x>=W||id.y>=H)return;
    float2 best=0;
#ifdef COARSE
    const float2 center=(float2(id.xy)+.5)*32;float least=cost(center,32,0);const float still=least;
    [loop]for(int y=-8;y<=8;y++)[loop]for(int x=-8;x<=8;x++){const float2 d=float2(x,y)*8;const float c=cost(center,32,d);if(c<least){least=c;best=d;}}
    if(least>still-.004){best=0;least=still;}
#else
    const float2 center=(float2(id.xy)+.5)*16;uint cw,ch;rough.GetDimensions(cw,ch);
    const int2 mine=int2(id.xy/2),edge=int2(cw,ch)-1;
    float2 mean=0;int x,y;
    [unroll]for(y=-1;y<=1;y++)[unroll]for(x=-1;x<=1;x++)mean+=rough.Load(int3(clamp(mine+int2(x,y),0,edge),0)).xy;
    mean/=9;
    const float still=cost(center,16,0);float least=still+length(mean)*.004;
    [loop]for(y=-1;y<=1;y++)[loop]for(x=-1;x<=1;x++){const float2 d=rough.Load(int3(clamp(mine+int2(x,y),0,edge),0)).xy;const float c=cost(center,16,d)+length(d-mean)*.004;if(c<least){least=c;best=d;}}
    [loop]for(uint r=0;r<2;r++){const float gap=r==0?4:1;const float2 around=best;
        [loop]for(y=-2;y<=2;y++)[loop]for(x=-2;x<=2;x++){const float2 d=around+float2(x,y)*gap;const float c=cost(center,16,d)+length(d-mean)*.004;if(c<least){least=c;best=d;}}}
    if(least>still-.003){best=0;least=still;}
#endif
    dst[id.xy]=float4(best,least,1);
}
#endif

#ifdef BLEND
// 光流补帧：两张画面沿着运动挪到要显示的那一刻再混合；对不上的地方（遮挡、换镜头）用离得近的那张真画面，不乱猜
Texture2D<float4> a:register(t0);Texture2D<float4> b:register(t1);Texture2D<float4> field:register(t2);
RWTexture2D<unorm float4> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(any(float2(g.xy)>=to))return;
    const float2 uv=(float2(g.xy)+.5)/to;const float4 m=field.SampleLevel(smooth,uv,0);const float2 d=m.xy/from;
    const float3 wa=a.SampleLevel(smooth,uv+time*d,0).rgb,wb=b.SampleLevel(smooth,uv-(1-time)*d,0).rgb;
    const float3 near=time<.5?a.Load(int3(g.xy,0)).rgb:b.Load(int3(g.xy,0)).rgb;
    const float trust=(1-smoothstep(.03,.09,m.z))*(1-smoothstep(.05,.16,length(wa-wb)));
    dst[g.xy]=float4(lerp(near,lerp(wa,wb,time),trust),1);
}
#endif
