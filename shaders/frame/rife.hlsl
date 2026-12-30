// RIFE 4.25 lite（Practical-RIFE，MIT，Copyright (c) 2021 hzwer）的 D3D11 实现，网络结构照 vs-rife 的 IFNet_HDv3_v4_25_lite.py（MIT）。
// 中间结果按「4 个通道一组 × 高 × 宽」放在半精度缓冲区里；画面、特征和光流放在贴图里，按光流取值时用显卡自带的双线性采样。
// 每个入口单独编译：fxc /D NAME
cbuffer Shape:register(b0){uint ci,h,w,co;uint oh,ow,stride,flags;uint wofs,bofs,beta,extra;float gain;uint3 rest;};
SamplerState smooth:register(s0);

float4 finish(float4 v,float4 bias,float4 scale,float4 before){
    v+=bias;
    if(flags&2)v=v*scale+before;
    if(flags&1)v=v>0?v:v*.2;
    return v;
}

#if defined(CONV)||defined(CONV_TILE)||defined(CONV_POINT)
#ifdef FROM_PICTURE
Texture2D<float4> src:register(t0);
float4 take(uint c,int2 p){return src.Load(int3(p,0));}
#else
Buffer<float4> src:register(t0);
float4 take(uint c,int2 p){return src[(c*h+p.y)*w+p.x];}
#endif
Buffer<float4> weight:register(t1);
RWBuffer<float4> dst:register(u0);
void put(uint2 p,uint z,float4 v){
    const uint o=(z*oh+p.y)*ow+p.x;
    dst[o]=finish(v,weight[bofs+z],(flags&2)?weight[beta+z]:1,(flags&2)?take(z,p):0);
}
#endif

#ifdef CONV
// 3×3 卷积，一个线程算一个像素的 4 个输出通道；权重少的放在常量区，读起来最快
#ifdef SMALL
cbuffer Weights:register(b1){float4 quick[4096];};
#define W(i) quick[i]
#else
#define W(i) weight[wofs+(i)]
#endif
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=ow||g.y>=oh)return;
    const int2 from=int2(g.xy*stride)-1;
    float4 sum=0;
    [loop]for(uint c=0;c<ci;c++){
        const uint base=(g.z*ci+c)*36;
        [unroll]for(uint k=0;k<9;k++){
            const int2 p=from+int2(k%3,k/3);
            const float4 v=all(p>=0)&&p.x<int(w)&&p.y<int(h)?take(c,p):0;
            const uint i=base+k*4;
            sum+=v.x*W(i)+v.y*W(i+1)+v.z*W(i+2)+v.w*W(i+3);
        }
    }
    put(g.xy,g.z,sum);
}
#endif

#ifdef CONV_TILE
// 通道多的 3×3 卷积（步长 1）：一组线程算 16×8 个像素的 8 个通道，带一圈边的小块和权重先搬进共享内存，只读一次
groupshared float4 tile[360];
groupshared float4 share[144];
[numthreads(8,8,1)] void main(uint3 l:SV_GroupThreadID,uint li:SV_GroupIndex,uint3 g:SV_GroupID){
    const int2 from=int2(g.xy*uint2(16,8))-1;
    const uint lx=l.x*2,ly=l.y,oz=g.z*2;
    float4 a0=0,a1=0,b0=0,b1=0;
    [loop]for(uint c0=0;c0<ci;c0+=2){
        uint t;
        for(t=li;t<360;t+=64){
            const uint c=c0+t/180,r=t%180;const int2 p=from+int2(r%18,r/18);
            tile[t]=c<ci&&all(p>=0)&&p.x<int(w)&&p.y<int(h)?take(c,p):0;
        }
        for(t=li;t<144;t+=64){
            const uint c=c0+t/72,r=t%72,z=oz+((r>>2)&1);
            share[t]=c<ci&&z<co?weight[wofs+(z*ci+c)*36+(r>>3)*4+(r&3)]:0;
        }
        GroupMemoryBarrierWithGroupSync();
        [unroll]for(uint c=0;c<2;c++)[unroll]for(uint k=0;k<9;k++){
            const uint ti=c*180+(ly+k/3)*18+lx+k%3,s=c*72+k*8;
            const float4 v=tile[ti],u=tile[ti+1];
            const float4x4 m0=float4x4(share[s],share[s+1],share[s+2],share[s+3]),m1=float4x4(share[s+4],share[s+5],share[s+6],share[s+7]);
            a0+=mul(v,m0);a1+=mul(v,m1);b0+=mul(u,m0);b1+=mul(u,m1);
        }
        GroupMemoryBarrierWithGroupSync();
    }
    const uint2 at=g.xy*uint2(16,8)+uint2(lx,ly);
    if(at.y>=oh)return;
    if(at.x<ow){put(at,oz,a0);if(oz+1<co)put(at,oz+1,a1);}
    if(at.x+1<ow){put(at+uint2(1,0),oz,b0);if(oz+1<co)put(at+uint2(1,0),oz+1,b1);}
}
#endif

#ifdef CONV_POINT
// 像素很少、通道很多的 3×3 卷积：一组线程只算一个像素的 4 个通道，大家分着加，最后汇总
groupshared float4 part[64];
[numthreads(64,1,1)] void main(uint li:SV_GroupIndex,uint3 g:SV_GroupID){
    if(g.x>=oh*ow)return;
    const uint2 at=uint2(g.x%ow,g.x/ow);
    float4 sum=0;
    for(uint t=li;t<ci*9;t+=64){
        const uint c=t/9,k=t%9;const int2 p=int2(at*stride)-1+int2(k%3,k/3);
        if(all(p>=0)&&p.x<int(w)&&p.y<int(h)){
            const float4 v=take(c,p);const uint i=wofs+(g.y*ci+c)*36+k*4;
            sum+=v.x*weight[i]+v.y*weight[i+1]+v.z*weight[i+2]+v.w*weight[i+3];
        }
    }
    part[li]=sum;
    GroupMemoryBarrierWithGroupSync();
    if(li==0){
        float4 all4=0;
        for(uint i=0;i<64;i++)all4+=part[i];
        put(at,g.y,all4);
    }
}
#endif

#ifdef GROW
// 4×4 反卷积，步长 2，补边 1：输出是输入的两倍大
Buffer<float4> src:register(t0);
Buffer<float4> weight:register(t1);
#ifdef SMALL
cbuffer Weights:register(b1){float4 quick[4096];};
#define W(i) quick[i]
#else
#define W(i) weight[wofs+(i)]
#endif
#ifdef TO_PICTURE
RWTexture2D<float4> dst:register(u0);
#else
RWBuffer<float4> dst:register(u0);
#endif
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=ow||g.y>=oh)return;
    // 每个输出像素只有 2×2 个卷积核位置对得上输入
    const uint2 first=(g.xy+1)&1;
    float4 sum=0;
    [unroll]for(uint a=0;a<2;a++)[unroll]for(uint b=0;b<2;b++){
        const uint2 k=first+2*uint2(b,a);const int2 t=int2(g.xy)+1-int2(k);
        if(t.x<0||t.y<0)continue;
        const uint2 p=uint2(t)/2;
        if(p.x>=w||p.y>=h)continue;
        [loop]for(uint c=0;c<ci;c++){
            const float4 v=src[(c*h+p.y)*w+p.x];const uint i=((g.z*ci+c)*16+k.y*4+k.x)*4;
            sum+=v.x*W(i)+v.y*W(i+1)+v.z*W(i+2)+v.w*W(i+3);
        }
    }
    sum+=weight[bofs+g.z];
#ifdef TO_PICTURE
    dst[g.xy]=sum;
#else
    dst[(g.z*oh+g.y)*ow+g.x]=sum;
#endif
}
#endif

#ifdef SHUFFLE
// 像素重排：每 4 个通道摊成 2×2 个像素。前 4 个通道是光流，第 5 个是遮罩，后面 8 个是特征
Buffer<float4> src:register(t0);
RWTexture2D<float4> o0:register(u0);RWTexture2D<float4> o1:register(u1);RWTexture2D<float4> o2:register(u2);RWTexture2D<float4> o3:register(u3);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=w*2||g.y>=h*2)return;
    const uint at=(g.y>>1)*w+(g.x>>1),size=h*w;const uint2 odd=g.xy&1;const uint pick=odd.y*2+odd.x;
    float v[16];
    [unroll]for(uint i=0;i<16;i++)v[i]=i<13&&i<co?src[i*size+at][pick]:0;
    o0[g.xy]=float4(v[0],v[1],v[2],v[3]);o1[g.xy]=float4(v[4],v[5],v[6],v[7]);
    if(co>5){o2[g.xy]=float4(v[8],v[9],v[10],v[11]);o3[g.xy]=float4(v[12],0,0,0);}
}
#endif

#ifdef GATHER
// 把一层网络要的输入直接在小尺寸上拼出来：先在原尺寸的 4 个点上取值再平均，和「拼好再缩小」结果一样，省掉几十张原尺寸的中间图
// w、h 是补边后的画面，ow、oh 是这一层的尺寸，stride 是缩小的倍数，gain 是时间
Texture2D<float4> a:register(t0);Texture2D<float4> b:register(t1);Texture2D<float4> fa:register(t2);Texture2D<float4> fb:register(t3);
Texture2D<float4> flow:register(t4);Texture2D<float> mask:register(t5);
Texture2D<float4> u1:register(t6);Texture2D<float4> u2:register(t7);Texture2D<float4> u3:register(t8);
RWBuffer<float4> dst:register(u0);
cbuffer Time:register(b2){float time;float3 none;};
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=ow||g.y>=oh)return;
    const float2 size=float2(w,h);
    float4 s0=0,s1=0,s2=0,s3=0,s4=0,s5=0,s6=0;
    const uint taps=stride>1?4:1;const uint2 from=stride>1?g.xy*stride+stride/2-1:g.xy;
    [loop]for(uint i=0;i<taps;i++){
        const uint2 p=from+uint2(i&1,i>>1);
        const float2 uv=(float2(p)+.5)/size;
#ifdef FIRST
        const float3 ca=a.Load(int3(p,0)).rgb,cb=b.Load(int3(p,0)).rgb;
        const float4 xa=fa.Load(int3(p,0)),xb=fb.Load(int3(p,0));
#else
        const float4 f=flow.Load(int3(p,0));const float2 ua=uv+f.xy/size,ub=uv+f.zw/size;
        const float3 ca=a.SampleLevel(smooth,ua,0).rgb,cb=b.SampleLevel(smooth,ub,0).rgb;
        const float4 xa=fa.SampleLevel(smooth,ua,0),xb=fb.SampleLevel(smooth,ub,0);
        const float4 m=u1.SampleLevel(smooth,uv,0),n=u2.SampleLevel(smooth,uv,0);
        s4+=float4(m.yzw,n.x);s5+=float4(n.yzw,u3.SampleLevel(smooth,uv,0).x);s6+=f/stride;s3.w+=mask.Load(int3(p,0));
#endif
        s0+=float4(ca,cb.r);s1+=float4(cb.gb,xa.xy);s2+=float4(xa.zw,xb.xy);s3.xy+=xb.zw;
    }
    const uint o=g.y*ow+g.x,n=oh*ow;const float part=1./taps;
    dst[o]=s0*part;dst[n+o]=s1*part;dst[2*n+o]=s2*part;dst[3*n+o]=float4(s3.xy*part,time,s3.w*part);
#ifndef FIRST
    dst[4*n+o]=s4*part;dst[5*n+o]=s5*part;dst[6*n+o]=s6*part;
#endif
}
#endif

#ifdef ADVANCE
// 这一层算出的光流放大回原尺寸，加到总的光流上；遮罩直接换新的
Texture2D<float4> old:register(t0);Texture2D<float4> u0:register(t1);Texture2D<float4> u1:register(t2);
RWTexture2D<float4> flow:register(u0);RWTexture2D<float> mask:register(u1);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=w||g.y>=h)return;
    const float2 uv=(float2(g.xy)+.5)/float2(w,h);
    flow[g.xy]=(flags&1?0:old.Load(int3(g.xy,0)))+u0.SampleLevel(smooth,uv,0)*gain;
    mask[g.xy]=u1.SampleLevel(smooth,uv,0).x;
}
#endif

#ifdef REDUCE
// 原图缩到网络的内部尺寸（ow×oh），四点平均；补边（到 w×h）填 0
Texture2D<float4> src:register(t0);
RWTexture2D<float4> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    if(g.x>=w||g.y>=h)return;
    float3 c=0;
    if(g.x<ow&&g.y<oh){
        const float2 d=.25/float2(ow,oh),uv=(float2(g.xy)+.5)/float2(ow,oh);
        c=(src.SampleLevel(smooth,uv-d,0).rgb+src.SampleLevel(smooth,uv+float2(d.x,-d.y),0).rgb+src.SampleLevel(smooth,uv+float2(-d.x,d.y),0).rgb+src.SampleLevel(smooth,uv+d,0).rgb)*.25;
    }
    dst[g.xy]=float4(c,1);
}
#endif

#ifdef MERGE
// 小图上算出的光流和遮罩放大到成品尺寸，直接挪两张原图再混合：补出来的帧是原图的清晰度
Texture2D<float4> a:register(t0);Texture2D<float4> b:register(t1);Texture2D<float4> flow:register(t2);Texture2D<float> mask:register(t3);
RWTexture2D<unorm float4> dst:register(u0);
[numthreads(8,8,1)] void main(uint3 g:SV_DispatchThreadID){
    uint W,H;dst.GetDimensions(W,H);
    if(g.x>=W||g.y>=H)return;
    const float2 size=float2(W,H),uv=(float2(g.xy)+.5)/size,inner=float2(ow,oh),low=min(uv*inner,inner-.5)/float2(w,h);
    const float4 f=flow.SampleLevel(smooth,low,0);
    const float m=1/(1+exp(-mask.SampleLevel(smooth,low,0)));
    dst[g.xy]=float4(lerp(b.SampleLevel(smooth,uv+f.zw/inner,0).rgb,a.SampleLevel(smooth,uv+f.xy/inner,0).rgb,m),1);
}
#endif
