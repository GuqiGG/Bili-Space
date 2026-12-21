#pragma once
// Browser extensions (Chrome/Edge extensions) loaded into the client's WebView2 profile.
// Userscripts can only do a part of what real extensions do (no background pages, no web requests), so extensions are
// imported as they are: an unpacked folder, a .zip or a .crx. They run in every page of the client. Nothing here ever
// opens a browser window: an extension's options page opens inside the client, and pages a script tries to open as a
// new window are already kept in the client by the NewWindowRequested handlers.
namespace ext {

// ---- environment options: switches extension support on ----
struct Options final:ICoreWebView2EnvironmentOptions,ICoreWebView2EnvironmentOptions6{
    ULONG refs=1;
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id,void** out) override{
        if(id==IID_IUnknown||id==__uuidof(ICoreWebView2EnvironmentOptions)){*out=static_cast<ICoreWebView2EnvironmentOptions*>(this);AddRef();return S_OK;}
        if(id==__uuidof(ICoreWebView2EnvironmentOptions6)){*out=static_cast<ICoreWebView2EnvironmentOptions6*>(this);AddRef();return S_OK;}
        *out=nullptr;return E_NOINTERFACE;}
    ULONG STDMETHODCALLTYPE AddRef() override{return ++refs;}
    ULONG STDMETHODCALLTYPE Release() override{ULONG n=--refs;if(!n)delete this;return n;}
    static HRESULT text(LPWSTR* out,const wchar_t* s){size_t n=(wcslen(s)+1)*sizeof(wchar_t);*out=static_cast<LPWSTR>(CoTaskMemAlloc(n));if(!*out)return E_OUTOFMEMORY;memcpy(*out,s,n);return S_OK;}
    // empty: the WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS the host sets keep working
    HRESULT STDMETHODCALLTYPE get_AdditionalBrowserArguments(LPWSTR* v) override{return text(v,L"");}
    HRESULT STDMETHODCALLTYPE put_AdditionalBrowserArguments(LPCWSTR) override{return S_OK;}
    HRESULT STDMETHODCALLTYPE get_Language(LPWSTR* v) override{return text(v,L"");}
    HRESULT STDMETHODCALLTYPE put_Language(LPCWSTR) override{return S_OK;}
    HRESULT STDMETHODCALLTYPE get_TargetCompatibleBrowserVersion(LPWSTR* v) override{return text(v,L"120.0.2210.55");}
    HRESULT STDMETHODCALLTYPE put_TargetCompatibleBrowserVersion(LPCWSTR) override{return S_OK;}
    HRESULT STDMETHODCALLTYPE get_AllowSingleSignOnUsingOSPrimaryAccount(BOOL* v) override{*v=FALSE;return S_OK;}
    HRESULT STDMETHODCALLTYPE put_AllowSingleSignOnUsingOSPrimaryAccount(BOOL) override{return S_OK;}
    HRESULT STDMETHODCALLTYPE get_AreBrowserExtensionsEnabled(BOOL* v) override{*v=TRUE;return S_OK;}
    HRESULT STDMETHODCALLTYPE put_AreBrowserExtensionsEnabled(BOOL) override{return S_OK;}
};

std::filesystem::path folder(){return dataPath/L"extensions";}
ICoreWebView2Profile7* profile(){
    if(!homeTab||!homeTab->view)return nullptr;ICoreWebView2_13* v13{};if(FAILED(homeTab->view->QueryInterface(__uuidof(ICoreWebView2_13),reinterpret_cast<void**>(&v13))))return nullptr;
    ICoreWebView2Profile* p{};v13->get_Profile(&p);v13->Release();if(!p)return nullptr;ICoreWebView2Profile7* p7{};p->QueryInterface(__uuidof(ICoreWebView2Profile7),reinterpret_cast<void**>(&p7));p->Release();return p7;}

void report(const std::string& event="",const std::string& message=""){
    auto send=[event,message](json list){executeEverywhere("window.BiliSpace?.acceptExtensions?.("+json{{"items",list},{"event",event},{"message",message},{"supported",true}}.dump()+")");};
    auto p=profile();if(!p){executeEverywhere("window.BiliSpace?.acceptExtensions?.("+json{{"items",json::array()},{"supported",false}}.dump()+")");return;}
    auto h=callback<ICoreWebView2ProfileGetBrowserExtensionsCompletedHandler,HRESULT,ICoreWebView2BrowserExtensionList*>([send](HRESULT hr,ICoreWebView2BrowserExtensionList* list){
        json items=json::array();if(SUCCEEDED(hr)&&list){UINT count{};list->get_Count(&count);
            for(UINT i=0;i<count&&i<64;i++){ICoreWebView2BrowserExtension* e{};if(FAILED(list->GetValueAtIndex(i,&e))||!e)continue;
                LPWSTR id{},name{};BOOL on{};e->get_Id(&id);e->get_Name(&name);e->get_IsEnabled(&on);
                items.push_back({{"id",id?utf8(id):""},{"name",name?utf8(name):""},{"enabled",bool(on)}});CoTaskMemFree(id);CoTaskMemFree(name);e->Release();}}
        send(items);return S_OK;});
    p->GetBrowserExtensions(h);h->Release();p->Release();
}

// .crx = a small header in front of a zip; the zip part is unpacked with Windows' own tar.exe (Windows 10 1803+)
bool unzip(const std::filesystem::path& zip,const std::filesystem::path& to){
    std::filesystem::create_directories(to);wchar_t sys[MAX_PATH]{};GetSystemDirectoryW(sys,MAX_PATH);
    std::wstring cmd=L"\""+std::wstring(sys)+L"\\tar.exe\" -xf \""+zip.wstring()+L"\" -C \""+to.wstring()+L"\"";
    STARTUPINFOW si{sizeof(si)};si.dwFlags=STARTF_USESHOWWINDOW;si.wShowWindow=SW_HIDE;PROCESS_INFORMATION pi{};
    if(!CreateProcessW(nullptr,cmd.data(),nullptr,nullptr,FALSE,CREATE_NO_WINDOW,nullptr,nullptr,&si,&pi))return false;
    WaitForSingleObject(pi.hProcess,60000);DWORD code=1;GetExitCodeProcess(pi.hProcess,&code);CloseHandle(pi.hThread);CloseHandle(pi.hProcess);return code==0;}
std::filesystem::path manifestRoot(const std::filesystem::path& dir){
    if(std::filesystem::exists(dir/L"manifest.json"))return dir;std::error_code ec;
    for(auto& e:std::filesystem::directory_iterator(dir,ec))if(e.is_directory()&&std::filesystem::exists(e.path()/L"manifest.json"))return e.path();
    return {};}
std::filesystem::path unpack(const std::filesystem::path& source){
    namespace fs=std::filesystem;std::error_code ec;
    auto dest=folder()/(L"ext-"+std::to_wstring(GetTickCount64()));
    if(fs::is_directory(source)){if(!fs::exists(source/L"manifest.json"))throw std::runtime_error("这个文件夹里没有 manifest.json，不是浏览器扩展");
        fs::create_directories(dest);fs::copy(source,dest,fs::copy_options::recursive|fs::copy_options::overwrite_existing,ec);if(ec)throw std::runtime_error("复制扩展失败");return dest;}
    std::ifstream f(source,std::ios::binary);std::string bytes((std::istreambuf_iterator<char>(f)),{});
    if(bytes.size()<16||bytes.size()>200*1024*1024)throw std::runtime_error("扩展文件无效");
    size_t offset=0;auto u32=[&](size_t at){return uint32_t(uint8_t(bytes[at]))|uint32_t(uint8_t(bytes[at+1]))<<8|uint32_t(uint8_t(bytes[at+2]))<<16|uint32_t(uint8_t(bytes[at+3]))<<24;};
    if(bytes.compare(0,4,"Cr24")==0){auto version=u32(4);offset=version==3?12+size_t(u32(8)):16+size_t(u32(8))+size_t(u32(12));if(offset>=bytes.size())throw std::runtime_error("扩展文件无效");}
    if(bytes.compare(offset,2,"PK")!=0)throw std::runtime_error("只支持 .crx、.zip 或解压后的扩展文件夹");
    fs::create_directories(folder());auto zip=folder()/(L"import-"+std::to_wstring(GetTickCount64())+L".zip");
    {std::ofstream o(zip,std::ios::binary);o.write(bytes.data()+offset,std::streamsize(bytes.size()-offset));}
    bool ok=unzip(zip,dest);fs::remove(zip,ec);if(!ok)throw std::runtime_error("解压扩展失败");
    auto root=manifestRoot(dest);if(root.empty())throw std::runtime_error("压缩包里没有 manifest.json，不是浏览器扩展");return root;}

std::filesystem::path pick(bool directory){
    IFileOpenDialog* d{};if(FAILED(CoCreateInstance(CLSID_FileOpenDialog,nullptr,CLSCTX_INPROC_SERVER,IID_IFileOpenDialog,reinterpret_cast<void**>(&d))))return {};
    DWORD o{};d->GetOptions(&o);d->SetOptions(o|FOS_FORCEFILESYSTEM|(directory?FOS_PICKFOLDERS:0));
    d->SetTitle(directory?L"选择解压后的浏览器扩展文件夹（包含 manifest.json）":L"选择浏览器扩展（.crx 或 .zip）");
    if(!directory){COMDLG_FILTERSPEC spec[]={{L"浏览器扩展",L"*.crx;*.zip"}};d->SetFileTypes(1,spec);}
    std::filesystem::path result;if(SUCCEEDED(d->Show(windowHandle))){IShellItem* item{};if(SUCCEEDED(d->GetResult(&item))){PWSTR p{};if(SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH,&p))){result=p;CoTaskMemFree(p);}item->Release();}}
    d->Release();return result;}

void remember(const std::string& id,const std::filesystem::path& root);
void install(const std::filesystem::path& root){
    auto p=profile();if(!p){report("error","当前 WebView2 运行库不支持浏览器扩展，请更新 Microsoft Edge WebView2");return;}
    auto h=callback<ICoreWebView2ProfileAddBrowserExtensionCompletedHandler,HRESULT,ICoreWebView2BrowserExtension*>([root](HRESULT hr,ICoreWebView2BrowserExtension* e){
        if(FAILED(hr)||!e){report("error","这个扩展无法载入（可能用了客户端不支持的权限）");return S_OK;}
        LPWSTR name{},id{};e->get_Name(&name);e->get_Id(&id);std::string n=name?utf8(name):"扩展";if(id)remember(utf8(id),root);CoTaskMemFree(name);CoTaskMemFree(id);log("extensions: added "+n);report("added",n);return S_OK;});
    p->AddBrowserExtension(root.c_str(),h);h->Release();p->Release();}

template<class F> void withExtension(const std::string& id,F f){
    auto p=profile();if(!p)return;
    auto h=callback<ICoreWebView2ProfileGetBrowserExtensionsCompletedHandler,HRESULT,ICoreWebView2BrowserExtensionList*>([id,f](HRESULT hr,ICoreWebView2BrowserExtensionList* list){
        if(SUCCEEDED(hr)&&list){UINT count{};list->get_Count(&count);for(UINT i=0;i<count;i++){ICoreWebView2BrowserExtension* e{};if(FAILED(list->GetValueAtIndex(i,&e))||!e)continue;
            LPWSTR eid{};e->get_Id(&eid);bool match=eid&&utf8(eid)==id;CoTaskMemFree(eid);if(match){f(e);e->Release();return S_OK;}e->Release();}}
        report("error","没有找到这个扩展");return S_OK;});
    p->GetBrowserExtensions(h);h->Release();p->Release();}

// 扩展的 ID 由 WebView2 按目录算出来，从目录推不回 ID。所以导入时记下「ID → 目录」（installed.json），打开选项页时按 ID 找。
// 以前导入的没有记录：按扩展名称（含 __MSG_ 多语言名）去匹配 manifest，只有唯一一个对得上才用（issue #42：以前拿第一个有选项页的扩展，装了几个就会打开错的）。
std::filesystem::path registry(){return folder()/L"installed.json";}
json installed(){try{auto j=json::parse(read(registry()));return j.is_object()?j:json::object();}catch(...){return json::object();}}
void remember(const std::string& id,const std::filesystem::path& root){auto j=installed();j[id]=utf8(root.wstring());std::error_code ec;std::filesystem::create_directories(folder(),ec);std::ofstream(registry(),std::ios::binary)<<j.dump(1);}
std::string manifestName(const std::filesystem::path& dir,const json& m){
    std::string name=m.value("name",std::string{});
    if(name.rfind("__MSG_",0)==0&&name.size()>8&&name.ends_with("__")){
        auto key=name.substr(6,name.size()-8);auto lower=[](std::string t){for(auto& c:t)c=char(tolower((unsigned char)c));return t;};
        for(const auto& lang:{m.value("default_locale",std::string{"en"}),std::string{"zh_CN"},std::string{"en"}}){
            try{auto msgs=json::parse(read(dir/L"_locales"/wide(lang)/L"messages.json"));for(auto& [k,v]:msgs.items())if(lower(k)==lower(key)&&v.is_object()&&v.contains("message"))return v["message"].get<std::string>();}catch(...){}}
    }
    return name;}
// 选项页；没有选项页的扩展，设置常放在点工具栏图标弹出的小窗里（action / browser_action 的 default_popup）。
// 客户端没有扩展图标，就把这个弹出页当选项页打开（反馈：HDR 扩展点「选项」提示没有选项页）
std::string optionsPage(const std::filesystem::path& dir){
    try{auto m=json::parse(read(dir/L"manifest.json"));
        auto usable=[&](std::string o){while(!o.empty()&&o[0]=='/')o.erase(0,1);const auto file=o.substr(0,o.find_first_of("?#"));
            return !file.empty()&&o.find("..")==std::string::npos&&std::filesystem::exists(dir/wide(file))?o:std::string{};};
        std::string o=m.contains("options_ui")&&m["options_ui"].is_object()?m["options_ui"].value("page",std::string{}):m.value("options_page",std::string{});
        if(auto page=usable(o);!page.empty())return page;
        for(const char* k:{"action","browser_action","page_action"})if(m.contains(k)&&m[k].is_object()&&m[k].contains("default_popup")&&m[k]["default_popup"].is_string())
            if(auto page=usable(m[k]["default_popup"].get<std::string>());!page.empty())return page;}catch(...){}
    return {};}
std::filesystem::path extensionRoot(const std::string& id,const std::string& name){
    namespace fs=std::filesystem;auto j=installed();
    if(j.contains(id)&&j[id].is_string()){fs::path d=wide(j[id].get<std::string>());if(fs::exists(d/L"manifest.json"))return d;}
    std::vector<fs::path> same;std::error_code ec;
    for(auto& e:fs::recursive_directory_iterator(folder(),ec)){if(e.path().filename()!=L"manifest.json")continue;
        try{auto d=e.path().parent_path();if(manifestName(d,json::parse(read(e.path())))==name)same.push_back(d);}catch(...){}}
    if(same.size()==1){remember(id,same[0]);return same[0];}
    return {};}
std::set<std::wstring> openedExtensions; // 用户点过「选项」的扩展：只有它们自己的页面可以在客户端里打开
bool extensionPageAllowed(const std::wstring& uri){
    if(uri.rfind(L"chrome-extension://",0)!=0||uri.size()<19+32)return false;
    const auto id=uri.substr(19,32);return (uri.size()==19+32||uri[19+32]==L'/')&&openedExtensions.count(id);}
void openOptions(const std::string& id){
    if(id.size()!=32||id.find_first_not_of("abcdefghijklmnop")!=std::string::npos)return;
    withExtension(id,[id](ICoreWebView2BrowserExtension* e){
        LPWSTR raw{};e->get_Name(&raw);const std::string name=raw?utf8(raw):"";CoTaskMemFree(raw);
        const auto root=extensionRoot(id,name);const auto page=root.empty()?std::string{}:optionsPage(root);
        if(page.empty()){report("error",root.empty()?"找不到这个扩展的文件，请移除后重新导入":"这个扩展没有选项页");return;}
        openedExtensions.insert(wide(id));log("extensions: options "+name);
        if(homeTab&&homeTab->view){homeTab->view->Navigate(wide("chrome-extension://"+id+"/"+page).c_str());activateTab(homeTab);}});}

void action(const json& m){
    auto a=m.value("action",std::string{}),id=m.value("id",std::string{});
    try{
        if(a=="list"){report();return;}
        if(a=="import-file"||a=="import-folder"){auto src=testing&&m.contains("path")?std::filesystem::path(wide(m.value("path",std::string{}))):pick(a=="import-folder"); // 测试版可以直接给路径，不弹选文件窗口
            if(src.empty())return;install(unpack(src));return;}
        if(a=="toggle"){bool on=m.value("enabled",true);withExtension(id,[on](ICoreWebView2BrowserExtension* e){auto h=callback<ICoreWebView2BrowserExtensionEnableCompletedHandler,HRESULT>([](HRESULT){report();return S_OK;});e->Enable(on?TRUE:FALSE,h);h->Release();});return;}
        if(a=="remove"){withExtension(id,[](ICoreWebView2BrowserExtension* e){auto h=callback<ICoreWebView2BrowserExtensionRemoveCompletedHandler,HRESULT>([](HRESULT hr){report(SUCCEEDED(hr)?"removed":"error",SUCCEEDED(hr)?"":"移除失败");return S_OK;});e->Remove(h);h->Release();});return;}
        if(a=="options"){openOptions(id);return;}
    }catch(const std::exception& e){report("error",e.what());}
}
}
