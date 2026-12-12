#pragma once
// 让任务管理器把 WebView2 算进 Bili-Space 里。
// Windows 11 的任务管理器按父进程归组，但有个例外（TaskManagerDataLayer.dll 的 AggregateEntitiesByAncestry）：子进程的程序名
// 和父进程不同、又有任何一个可见的顶层窗口，就单独成一组。我们用合成方式嵌入网页，WebView2 为每个网页建一个可见的顶层
// 窗口（透明、不可激活、不出现在任务栏），正好踩中，于是内存全跑到「WebView2 Manager」名下。
// 把这些窗口挂到我们自己的一个 1×1 全透明容器下面，它们就不再是顶层窗口。容器放在屏幕原点，窗口坐标和屏幕坐标保持一致，
// 输入法候选框、下拉菜单的位置不受影响；画面走 DirectComposition，本来就不靠这些窗口显示。
namespace taskGroup {
HWND host{};
HWND ensureHost(){
    if(host&&IsWindow(host))return host;
    static bool registered=false;if(!registered){WNDCLASSW c{};c.lpfnWndProc=DefWindowProcW;c.hInstance=GetModuleHandleW(nullptr);c.lpszClassName=L"BiliSpaceWebHost";registered=RegisterClassW(&c)!=0;}
    host=CreateWindowExW(WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE|WS_EX_LAYERED|WS_EX_TRANSPARENT,L"BiliSpaceWebHost",L"",WS_POPUP,0,0,1,1,nullptr,nullptr,GetModuleHandleW(nullptr),nullptr);
    if(host){SetLayeredWindowAttributes(host,0,0,LWA_ALPHA);ShowWindow(host,SW_SHOWNOACTIVATE);}
    return host;
}
struct Search{DWORD pid;RECT client;std::vector<HWND> found;};
// 只认铺满客户区、没有主人的网页宿主窗口；下拉菜单、提示气泡也是同一个窗口类，但大小不同，不动它们。
BOOL CALLBACK inspect(HWND hwnd,LPARAM p){
    auto& search=*reinterpret_cast<Search*>(p);DWORD pid{};GetWindowThreadProcessId(hwnd,&pid);if(pid!=search.pid||GetWindow(hwnd,GW_OWNER))return TRUE;
    wchar_t name[32]{};GetClassNameW(hwnd,name,32);if(wcscmp(name,L"Chrome_WidgetWin_1")!=0)return TRUE;
    const LONG ex=GetWindowLongW(hwnd,GWL_EXSTYLE),need=WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE|WS_EX_LAYERED;if((ex&need)!=need)return TRUE;
    RECT r{};GetWindowRect(hwnd,&r);const int dw=abs((r.right-r.left)-(search.client.right-search.client.left)),dh=abs((r.bottom-r.top)-(search.client.bottom-search.client.top));
    if(dw<=4&&dh<=4)search.found.push_back(hwnd);return TRUE;
}
void adopt(){
    if(!homeTab||!homeTab->view||!windowHandle||IsIconic(windowHandle))return;
    UINT32 pid{};if(FAILED(homeTab->view->get_BrowserProcessId(&pid))||!pid)return;
    Search search{pid,{},{}};GetClientRect(windowHandle,&search.client);EnumWindows(inspect,reinterpret_cast<LPARAM>(&search));if(search.found.empty())return;
    const HWND parent=ensureHost();if(!parent)return;int done=0;for(HWND hwnd:search.found)if(SetParent(hwnd,parent))done++;
    if(testing)log("web windows moved under the client: "+std::to_string(done)+"/"+std::to_string(search.found.size()));
}
}
