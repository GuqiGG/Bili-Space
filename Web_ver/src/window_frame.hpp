#pragma once
// 窗口外框的大圆角（macOS 那种）。Windows 11 自己的圆角固定约 8 像素、调不大，所以让窗口按像素透明：
// 四个角上什么都不画，合成层（页面、顶栏）整体裁成圆角矩形；底色和启动画面用同一个形状，边缘抗锯齿。
// 最大化、全屏、贴边分屏时是直角。阴影仍是系统画的。只在 Windows 11、合成方式嵌入时启用，其余情况外框不变。
namespace frame{
constexpr float cornerDip=24.f;
bool on=false;IDCompositionRectangleClip* clip{};int clipW=-1,clipH=-1,clipR=-1;
bool windows11(){
    using Version=LONG(WINAPI*)(OSVERSIONINFOW*);static const bool yes=[]{auto f=reinterpret_cast<Version>(GetProcAddress(GetModuleHandleW(L"ntdll.dll"),"RtlGetVersion"));OSVERSIONINFOW v{sizeof(v)};return f&&f(&v)==0&&v.dwMajorVersion>=10&&v.dwBuildNumber>=22000;}();return yes;
}
// 按像素透明：给系统一个空的模糊区域，窗口底面的透明度就生效了（不会真的模糊）
void enable(HWND hwnd){
    if(!windows11()||!comp::hostingWanted())return;
    DWM_BLURBEHIND blur{};blur.dwFlags=DWM_BB_ENABLE|DWM_BB_BLURREGION;blur.fEnable=TRUE;blur.hRgnBlur=CreateRectRgn(0,0,-1,-1);
    on=SUCCEEDED(DwmEnableBlurBehindWindow(hwnd,&blur));DeleteObject(blur.hRgnBlur);
    // 系统在窗口最上面一行像素画着标题栏的边（深灰细线），角变透明后会在圆角旁边露出一截。边框往客户区伸 1 像素后这一行也按透明处理，线就没了
    if(on){const MARGINS top{0,0,1,0};DwmExtendFrameIntoClientArea(hwnd,&top);}
}
int radius(HWND hwnd,int w,int h){
    if(!on||full||IsZoomed(hwnd)||w<=0||h<=0)return 0;
    using Arranged=BOOL(WINAPI*)(HWND);static auto arranged=reinterpret_cast<Arranged>(GetProcAddress(GetModuleHandleW(L"user32.dll"),"IsWindowArranged"));
    if(arranged&&arranged(hwnd))return 0;
    return std::min(int(std::lround(cornerDip*windowDpiScale(hwnd))),std::min(w,h)/4);
}
// 圆角里某个像素被盖住多少（0–255）；x、y 从角上往里数
BYTE cover(int x,int y,int r){
    const double dx=r-(x+.5),dy=r-(y+.5);if(dx<=0||dy<=0)return 255;
    return BYTE(std::lround(255*std::clamp(r-std::sqrt(dx*dx+dy*dy)+.5,0.,1.)));
}
// 合成层的圆角裁剪没有抗锯齿（设了柔和边缘也一样，实测是台阶）。窗口底面是自己逐像素画的，可以平滑，所以外轮廓由底面画：
// 页面的角多收 2 像素，角上露出不到 1 像素的底面，颜色和页面底色一样，看不出接缝
constexpr int inset=2;
uint32_t premultiplied(COLORREF c,BYTE a){return uint32_t(a)<<24|uint32_t(GetRValue(c)*a/255)<<16|uint32_t(GetGValue(c)*a/255)<<8|uint32_t(GetBValue(c)*a/255);}
struct Dib{HDC dc{};HBITMAP bitmap{};HGDIOBJ previous{};uint32_t* pixels{};int w=0,h=0;
    Dib(HDC like,int width,int height):w(width),h(height){
        BITMAPINFO info{};info.bmiHeader={sizeof(BITMAPINFOHEADER),width,-height,1,32,BI_RGB};void* bits{};
        dc=CreateCompatibleDC(like);if(dc)bitmap=CreateDIBSection(dc,&info,DIB_RGB_COLORS,&bits,nullptr,0);pixels=static_cast<uint32_t*>(bits);if(bitmap)previous=SelectObject(dc,bitmap);}
    ~Dib(){if(previous)SelectObject(dc,previous);if(bitmap)DeleteObject(bitmap);if(dc)DeleteDC(dc);}
    Dib(const Dib&)=delete;Dib& operator=(const Dib&)=delete;
    explicit operator bool()const{return pixels!=nullptr;}
};
// 普通 GDI 画出来的像素透明度是 0，在透明窗口上等于没画：整张补成不透明，四角按圆角收掉
void seal(Dib& d,int r){
    GdiFlush();for(int i=0;i<d.w*d.h;++i)d.pixels[i]|=0xFF000000u;
    for(int y=0;y<r;++y)for(int x=0;x<r;++x){const BYTE a=cover(x,y,r);if(a==255)continue;
        for(int i:{y*d.w+x,y*d.w+d.w-1-x,(d.h-1-y)*d.w+x,(d.h-1-y)*d.w+d.w-1-x}){const auto p=d.pixels[i];d.pixels[i]=premultiplied(RGB(p>>16&255,p>>8&255,p&255),a);}}
}
// 整个客户区涂成一种不透明的底色，四角留圆。角上从不先涂满再擦掉，不会闪
void fill(HWND hwnd,HDC dc,COLORREF color){
    RECT c{};GetClientRect(hwnd,&c);const int w=c.right,h=c.bottom,r=radius(hwnd,w,h);
    Dib one(dc,1,1);if(!on||!one){auto b=CreateSolidBrush(color);FillRect(dc,&c,b);DeleteObject(b);return;}
    one.pixels[0]=premultiplied(color,255);
    StretchBlt(dc,r,0,w-2*r,h,one.dc,0,0,1,1,SRCCOPY);
    if(!r)return;
    StretchBlt(dc,0,r,r,h-2*r,one.dc,0,0,1,1,SRCCOPY);StretchBlt(dc,w-r,r,r,h-2*r,one.dc,0,0,1,1,SRCCOPY);
    Dib tile(dc,r,r);if(!tile)return;
    for(int corner=0;corner<4;++corner){const bool right=corner&1,bottom=corner&2;
        for(int y=0;y<r;++y)for(int x=0;x<r;++x)tile.pixels[y*r+x]=premultiplied(color,cover(right?r-1-x:x,bottom?r-1-y:y,r));
        GdiFlush();BitBlt(dc,right?w-r:0,bottom?h-r:0,r,r,tile.dc,0,0,SRCCOPY);}
}
// 合成层跟着窗口大小裁成圆角矩形；大小和半径都没变就什么都不做
void update(HWND hwnd){
    if(!on||!comp::ready||!comp::root||IsIconic(hwnd))return;
    RECT c{};GetClientRect(hwnd,&c);const int w=c.right,h=c.bottom,r=radius(hwnd,w,h);
    if(w==clipW&&h==clipH&&r==clipR)return;
    if(r&&!clip&&FAILED(comp::device->CreateRectangleClip(&clip)))return;
    const bool shape=r!=clipR;clipW=w;clipH=h;clipR=r;
    if(!r)comp::root->SetClip(static_cast<IDCompositionClip*>(nullptr));
    else{
        const float f=float(r+inset);clip->SetLeft(0.f);clip->SetTop(0.f);clip->SetRight(float(w));clip->SetBottom(float(h));
        clip->SetTopLeftRadiusX(f);clip->SetTopLeftRadiusY(f);clip->SetTopRightRadiusX(f);clip->SetTopRightRadiusY(f);
        clip->SetBottomLeftRadiusX(f);clip->SetBottomLeftRadiusY(f);clip->SetBottomRightRadiusX(f);clip->SetBottomRightRadiusY(f);
        comp::root->SetClip(clip);
    }
    comp::device->Commit();
    if(shape)RedrawWindow(hwnd,nullptr,nullptr,RDW_INVALIDATE|RDW_ERASE);
}
void shutdown(){if(clip){clip->Release();clip=nullptr;}clipW=clipH=clipR=-1;}
}
