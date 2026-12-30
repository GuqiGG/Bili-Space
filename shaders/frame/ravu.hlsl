// RAVU-Lite-AR r3 的 D3D11 移植。原作：bjin/mpv-prescalers（https://github.com/bjin/mpv-prescalers，ravu-lite-ar-r3.hook）。
// 原作者：Bin Jin（bjin）。本文件和 assets/ai/ravu-lite-ar-r3.lut 按原作的许可：GNU Lesser General Public License 第 3 版或更新版本
// （LGPL-3.0-or-later）发布，全文见 assets/ai/licenses/ravu.LICENSE。它独立于 Bili-Space 的其他代码，可以单独替换后重新编译。
// 做法和原作一样：看 5×5 的亮度梯度判断边缘方向和强度，从查找表取权重，一次算出 2×2 四个新像素，再做防振铃。
// 原作只处理亮度；这里颜色用双线性插值，再把亮度换成 RAVU 算出的结果。
Texture2D<float4> src:register(t0);
Buffer<float4> table:register(t1);
RWTexture2D<unorm float4> dst:register(u0);
SamplerState smooth:register(s0);
static const float3 K=float3(.2126,.7152,.0722);
static float3 abd=0;
static float4 lo=0,hi=0,lo2=0,hi2=0;
void gather(float x,float y,float weight){x*=.5;y*=.5;abd+=float3(x*x,x*y,y*y)*weight;}
void limit(float4 w,float p,float q){
    w=max(w,0);float4 c=float4(.1+p,1.1-p,.1+q,1.1-q);const float4 once=c;
    c*=c;c*=c;c*=c;c*=c;c*=c;
    hi+=c.x*w+c.z*w.wzyx;lo+=c.y*w+c.w*w.wzyx;c*=once;
    hi2+=c.x*w+c.z*w.wzyx;lo2+=c.y*w+c.w*w.wzyx;
}
[numthreads(8,8,1)] void main(uint3 id:SV_DispatchThreadID){
    uint sw,sh;src.GetDimensions(sw,sh);
    if(id.x>=sw||id.y>=sh)return;
    const int2 p=int2(id.xy),edge=int2(sw,sh)-1;
    float l[25];
    [unroll]for(int dx=-2;dx<=2;dx++)[unroll]for(int dy=-2;dy<=2;dy++)l[(dx+2)*5+dy+2]=dot(src.Load(int3(clamp(p+int2(dx,dy),0,edge),0)).rgb,K);
    gather(l[11]-l[1],l[7]-l[5],0.1018680644198163);
    gather(l[12]-l[2],l[8]-l[6],0.11543163961422666);
    gather(l[13]-l[3],l[9]-l[7],0.1018680644198163);
    gather(l[16]-l[6],l[12]-l[10],0.11543163961422666);
    gather(l[17]-l[7],l[13]-l[11],0.13080118386382833);
    gather(l[18]-l[8],l[14]-l[12],0.11543163961422666);
    gather(l[21]-l[11],l[17]-l[15],0.1018680644198163);
    gather(l[22]-l[12],l[18]-l[16],0.11543163961422666);
    gather(l[23]-l[13],l[19]-l[17],0.1018680644198163);
    const float a=abd.x,b=abd.y,d=abd.z,T=a+d,D=a*d-b*b,delta=sqrt(max(T*T/4-D,0)),L1=T/2+delta,L2=T/2-delta,s1=sqrt(L1),s2=sqrt(max(L2,0)),pi=3.141592653589793;
    float theta=0;
    if(abs(b)>=1.192092896e-7){theta=atan2(L1-a,b)+pi;theta-=pi*floor(theta/pi);}
    const float mu=s1+s2>=1.192092896e-7?(s1-s2)/(s1+s2):0;
    const float angle=floor(theta*24/pi),strength=s1>=.016?(s1>=.05?3:2):(s1>=.004?1:0),coherence=mu>=.5?2:(mu>=.25?1:0);
    const uint row=uint(clamp((angle*4+strength)*3+coherence,0,287))*13;
    float4 sum=0,w;
    w=table[row+0];sum+=l[0]*w+l[24]*w.wzyx;
    w=table[row+1];sum+=l[1]*w+l[23]*w.wzyx;
    w=table[row+2];sum+=l[2]*w+l[22]*w.wzyx;limit(w,l[2],l[22]);
    w=table[row+3];sum+=l[3]*w+l[21]*w.wzyx;
    w=table[row+4];sum+=l[4]*w+l[20]*w.wzyx;
    w=table[row+5];sum+=l[5]*w+l[19]*w.wzyx;
    w=table[row+6];sum+=l[6]*w+l[18]*w.wzyx;limit(w,l[6],l[18]);
    w=table[row+7];sum+=l[7]*w+l[17]*w.wzyx;limit(w,l[7],l[17]);
    w=table[row+8];sum+=l[8]*w+l[16]*w.wzyx;limit(w,l[8],l[16]);
    w=table[row+9];sum+=l[9]*w+l[15]*w.wzyx;
    w=table[row+10];sum+=l[10]*w+l[14]*w.wzyx;limit(w,l[10],l[14]);
    w=table[row+11];sum+=l[11]*w+l[13]*w.wzyx;limit(w,l[11],l[13]);
    w=table[row+12];sum+=l[12]*w;
    // 正中间那个点只有一份
    {const float4 only=max(w,0);float2 c=float2(.1+l[12],1.1-l[12]);const float2 once=c;c*=c;c*=c;c*=c;c*=c;c*=c;hi+=c.x*only;lo+=c.y*only;c*=once;hi2+=c.x*only;lo2+=c.y*only;}
    lo=1.1-lo2/lo;hi=hi2/hi-.1;
    sum=lerp(sum,clamp(sum,lo,hi),.8);
    [unroll]for(uint k=0;k<4;k++){
        const uint2 o=uint2(k/2,k%2);
        const float3 c=src.SampleLevel(smooth,(float2(p)+.25+.5*float2(o))/float2(sw,sh),0).rgb;
        dst[id.xy*2+o]=float4(saturate(c+(sum[k]-dot(c,K))),1);
    }
}
