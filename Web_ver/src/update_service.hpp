#pragma once
#include "update_policy.hpp"
constexpr UINT updateReplyMessage=WM_APP+82;
bool updateRequired=false,updateChecked=false,updateBusy=false,updateGateShown=false,updateGateNavigationPending=false;
json updateState={{"status","idle"},{"message","尚未检查更新"}};
std::string ignoredUpdateVersion;
std::string updateNoticeShownVersion;
fs::path readyUpdatePackage;
// Set when a verified package should be installed after the user quits (a small update, or 稍后 on a big one).
bool installUpdateOnExit=false;
bool updateGateOrigin(const std::wstring& uri){return updateGateShown&&(uri==L"about:blank"||uri.rfind(L"data:text/html;charset=utf-8;base64,",0)==0);}
std::string updateFileHash(const fs::path& file);
#ifdef BILI_UPDATE_TEST
INTERNET_PORT updateTestPort=0;
#endif
json appInfo(){return {{"name","Bili-Space"},{"version",appVersion},{"author",appAuthor},{"updateUrl","https://bili.gvqi.top/updates/windows-x64.json"}};}
void updateLog(const std::string& message){
    try{fs::create_directories(dataPath/L"updates");SYSTEMTIME t{};GetSystemTime(&t);char stamp[32];snprintf(stamp,sizeof(stamp),"%04d-%02d-%02dT%02d:%02d:%02dZ",t.wYear,t.wMonth,t.wDay,t.wHour,t.wMinute,t.wSecond);std::ofstream(dataPath/L"updates/update.log",std::ios::app|std::ios::binary)<<stamp<<" "<<message<<'\n';}catch(...){}
}
void saveUpdateJson(const fs::path& file,const json& value){auto tmp=file;tmp+=L".tmp";{std::ofstream f(tmp,std::ios::binary);f<<value.dump(2);if(!f)throw std::runtime_error("无法保存更新状态");}if(!MoveFileExW(tmp.c_str(),file.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH))throw std::runtime_error("无法写入更新状态");}
// Only a big update that is already downloaded asks; a small one never interrupts.
json updatePayload(){auto payload=updateState;payload["onExit"]=installUpdateOnExit;payload["prompt"]=payload.value("available",false)&&!payload.value("required",false)&&!payload.value("ignored",false)&&!payload.value("silent",false)&&payload.value("ready",false)&&!installUpdateOnExit&&payload.value("version",std::string{})!=updateNoticeShownVersion;return payload;}
void pushUpdateState(){const auto payload=updatePayload();executeEverywhere("window.BiliSpace?.acceptUpdateStatus("+payload.dump()+");window.renderUpdate?.("+payload.dump()+")");}
void showRequiredUpdate(){
    if(!webview||updateGateShown)return;updateGateShown=true;startupTarget.clear();KillTimer(windowHandle,73);cancelDownload();execute("document.querySelectorAll('video,audio').forEach(v=>v.pause())");
    auto html=read(root/L"assets/update-required.html"),payload=updateState.dump();size_t pos=0;while((pos=payload.find('<',pos))!=std::string::npos){payload.replace(pos,1,"\\u003c");pos+=6;}
    html+="<script>renderUpdate("+payload+");</script>";
    surfaceWaiting=false;KillTimer(windowHandle,75);KillTimer(windowHandle,76);if(controller)controller->put_IsVisible(TRUE);updateGateNavigationPending=true;webview->NavigateToString(wide(html).c_str());
}
bool loadRequiredUpdate(){
    try{fs::create_directories(dataPath/L"updates");try{ignoredUpdateVersion=json::parse(read(dataPath/L"updates/preferences.json")).value("ignoredVersion",std::string{});}catch(...){}
        auto value=validateUpdate(json::parse(read(dataPath/L"updates/required.json")),appVersion);if(value["required"]==true){updateState=value;updateState["status"]="required";updateState["message"]="此版本已停止支持，请更新后继续使用";updateRequired=true;return true;}
        std::error_code ec;fs::remove(dataPath/L"updates/required.json",ec);
    }catch(...){}return false;
}
void updateReply(json result){auto p=new json(std::move(result));if(!PostMessageW(windowHandle,updateReplyMessage,0,reinterpret_cast<LPARAM>(p)))delete p;}
constexpr ULONGLONG updateDownloadTimeoutMs=30ULL*60*1000;
struct UpdateRetry : std::runtime_error {
    DWORD delay;
    explicit UpdateRetry(const std::string& message,DWORD delayMs=0):std::runtime_error(message),delay(delayMs){}
};
[[noreturn]] void updateNetworkError(const char* message,DWORD error){
    switch(error){
        case ERROR_WINHTTP_TIMEOUT:
        case ERROR_WINHTTP_NAME_NOT_RESOLVED:
        case ERROR_WINHTTP_CANNOT_CONNECT:
        case ERROR_WINHTTP_CONNECTION_ERROR:
        case ERROR_WINHTTP_RESEND_REQUEST:
            throw UpdateRetry(message);
        default:throw std::runtime_error(message);
    }
}
struct UpdateHttp{
    HINTERNET session{},connection{},request{};
    ~UpdateHttp(){if(request)WinHttpCloseHandle(request);if(connection)WinHttpCloseHandle(connection);if(session)WinHttpCloseHandle(session);}
    DWORD open(const std::string& url,const std::wstring& packageHeaders={}){
        const std::string manifest="https://bili.gvqi.top/updates/windows-x64.json";if(url!=manifest&&url!="https://raw.githubusercontent.com/GuqiGG/Bili-Space/master/update-site/public/updates/windows-x64.json"&&!trustedUpdatePackage(url)&&!std::regex_match(url,std::regex(R"(https://github\.com/GuqiGG/Bili-Space/releases/download/v[0-9]+\.[0-9]+\.[0-9]+/Bili-Space-[0-9]+\.[0-9]+\.[0-9]+-Setup\.exe)")))throw std::runtime_error("更新地址不可信");
        session=WinHttpOpen(L"Bili-Space/0.1.43",WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,WINHTTP_NO_PROXY_NAME,WINHTTP_NO_PROXY_BYPASS,0);if(!session)throw std::runtime_error("更新网络初始化失败");WinHttpSetTimeouts(session,5000,5000,15000,15000);
        std::wstring next=wide(url);
        for(int hop=0;hop<6;hop++){
            URL_COMPONENTS u{};u.dwStructSize=sizeof(u);u.dwHostNameLength=DWORD(-1);u.dwUrlPathLength=DWORD(-1);u.dwExtraInfoLength=DWORD(-1);u.dwUserNameLength=DWORD(-1);u.dwPasswordLength=DWORD(-1);
            if(!WinHttpCrackUrl(next.c_str(),0,0,&u)||u.nScheme!=INTERNET_SCHEME_HTTPS||u.nPort!=443||u.dwUserNameLength||u.dwPasswordLength)throw std::runtime_error("更新重定向不可信");
            std::wstring host(u.lpszHostName,u.dwHostNameLength),path(u.lpszUrlPath,u.dwUrlPathLength);if(u.dwExtraInfoLength)path.append(u.lpszExtraInfo,u.dwExtraInfoLength);
            if(host!=L"bili.gvqi.top"&&host!=L"raw.githubusercontent.com"&&host!=L"github.com"&&host!=L"release-assets.githubusercontent.com")throw std::runtime_error("更新重定向主机不可信");
            INTERNET_PORT port=443;DWORD flags=WINHTTP_FLAG_SECURE;
#ifdef BILI_UPDATE_TEST
            if(updateTestPort){host=L"127.0.0.1";port=updateTestPort;flags=0;}
#endif
            connection=WinHttpConnect(session,host.c_str(),port,0);
            if(connection)request=WinHttpOpenRequest(connection,L"GET",path.c_str(),nullptr,WINHTTP_NO_REFERER,WINHTTP_DEFAULT_ACCEPT_TYPES,flags);
            if(!request)updateNetworkError("更新连接失败",GetLastError());
            DWORD redirects=WINHTTP_OPTION_REDIRECT_POLICY_NEVER;
            if(!WinHttpSetOption(request,WINHTTP_OPTION_REDIRECT_POLICY,&redirects,sizeof(redirects)))throw std::runtime_error("更新重定向配置失败");
            const auto headers=L"Cache-Control: no-cache\r\n"+packageHeaders;
            if(!WinHttpSendRequest(request,headers.c_str(),DWORD(-1),nullptr,0,0,0)||!WinHttpReceiveResponse(request,nullptr))updateNetworkError("无法连接更新服务器",GetLastError());
            DWORD code{},n=sizeof(code);
            if(!WinHttpQueryHeaders(request,WINHTTP_QUERY_STATUS_CODE|WINHTTP_QUERY_FLAG_NUMBER,nullptr,&code,&n,nullptr))throw std::runtime_error("更新响应无效");
            if(code==200||(!packageHeaders.empty()&&(code==206||code==416)))return code;
            if(code==408||code==429||code==500||code==502||code==503||code==504){
                const auto retryAfter=downloadHeader(request,WINHTTP_QUERY_RETRY_AFTER);
                DWORD seconds=0;
                for(const auto digit:retryAfter){
                    if(digit<L'0'||digit>L'9'){seconds=0;break;}
                    seconds=std::min(5UL,seconds*10+DWORD(digit-L'0'));
                }
                const DWORD delay=seconds*1000;
                throw UpdateRetry("更新服务器返回 HTTP "+std::to_string(code),delay);
            }
            if(code!=301&&code!=302&&code!=303&&code!=307&&code!=308)throw std::runtime_error("更新服务器返回 HTTP "+std::to_string(code));
            next=downloadHeader(request,WINHTTP_QUERY_LOCATION);
            if(next.empty())throw std::runtime_error("更新重定向无效");
            WinHttpCloseHandle(request);request=nullptr;WinHttpCloseHandle(connection);connection=nullptr;
        }
        throw std::runtime_error("更新重定向次数过多");
    }
    unsigned long long stream(unsigned long long limit,const std::function<void(const char*,DWORD)>& write,ULONGLONG start=GetTickCount64()){
        char buffer[65536];
        unsigned long long count=0;
        while(true){
            if(GetTickCount64()-start>=updateDownloadTimeoutMs)throw UpdateRetry("更新下载超时");
            DWORD n{};
            if(!WinHttpReadData(request,buffer,sizeof(buffer),&n))updateNetworkError("更新数据读取失败",GetLastError());
            if(!n)return count;
            if(n>limit-count)throw std::runtime_error("更新数据超过声明大小");
            write(buffer,n);
            count+=n;
        }
    }
};
struct UpdateHash{
    BCRYPT_ALG_HANDLE alg{};BCRYPT_HASH_HANDLE hash{};std::vector<unsigned char> object;
    ~UpdateHash(){if(hash)BCryptDestroyHash(hash);if(alg)BCryptCloseAlgorithmProvider(alg,0);}
    void start(){DWORD size{},n{};if(BCryptOpenAlgorithmProvider(&alg,BCRYPT_SHA256_ALGORITHM,nullptr,0)<0||BCryptGetProperty(alg,BCRYPT_OBJECT_LENGTH,reinterpret_cast<PUCHAR>(&size),sizeof(size),&n,0)<0)throw std::runtime_error("SHA256 初始化失败");object.resize(size);if(BCryptCreateHash(alg,&hash,object.data(),size,nullptr,0,0)<0)throw std::runtime_error("SHA256 初始化失败");}
    void add(const char* p,DWORD n){if(BCryptHashData(hash,reinterpret_cast<PUCHAR>(const_cast<char*>(p)),n,0)<0)throw std::runtime_error("SHA256 校验失败");}
    std::string finish(){unsigned char digest[32];if(BCryptFinishHash(hash,digest,32,0)<0)throw std::runtime_error("SHA256 校验失败");std::string result;const char hex[]="0123456789abcdef";for(auto b:digest){result+=hex[b>>4];result+=hex[b&15];}return result;}
};
bool updatePackageMatches(const fs::path& file,unsigned long long size,const std::string& sha256){
    return fs::is_regular_file(file)&&fs::file_size(file)==size&&updateFileHash(file)==sha256;
}
// 几个更新源都通过校验后合成一个：取版本最高的；同一版本缺安装包地址时从别的源补上；任何一个源要求强制更新都算数
// （0.1.39 修过：较新的备用源把网站的强制更新要求覆盖掉）。tests/native_property_probe.cpp 用随机清单测它。
json mergeUpdates(const std::vector<json>& candidates){
    json selected;bool requiredByAnySource=false;
    for(const auto& candidate:candidates){requiredByAnySource=requiredByAnySource||candidate.value("required",false);
        if(selected.is_null()||releaseVersion(candidate.at("version"))>releaseVersion(selected.at("version")))selected=candidate;
        else if(candidate.at("version")==selected.at("version")&&!selected.contains("setupUrl")&&candidate.contains("setupUrl")){for(auto key:{"setupUrl","setupSize","setupSha256"})selected[key]=candidate[key];}
    }
    if(!selected.is_null()&&requiredByAnySource&&selected.value("available",false)){selected["required"]=true;selected["force"]=true;}
    return selected;
}
void startUpdateCheck(){
    if(updateBusy)return;updateBusy=true;updateChecked=true;updateState["busy"]=true;updateState["message"]="正在检查更新…";pushUpdateState();updateLog("check started");
    std::thread([]{try{
        std::vector<json> candidates;std::string error;
        for(auto url:{"https://bili.gvqi.top/updates/windows-x64.json","https://raw.githubusercontent.com/GuqiGG/Bili-Space/master/update-site/public/updates/windows-x64.json"}){
            try{UpdateHttp http;http.open(url);std::string bytes;http.stream(256*1024,[&](const char* p,DWORD n){bytes.append(p,n);});candidates.push_back(validateUpdate(json::parse(bytes),appVersion));
            }catch(const std::exception& e){error=e.what();}
        }
        json selected=mergeUpdates(candidates);
        if(selected.is_null())throw std::runtime_error(error.empty()?"更新服务器不可用":error);
        selected["ready"]=false;
        if(selected.value("available",false)&&selected.contains("setupUrl"))try{
            auto package=dataPath/L"updates"/wide("Bili-Space-"+selected.at("version").get<std::string>()+"-Setup.exe");
            if(updatePackageMatches(package,selected.at("setupSize").get<unsigned long long>(),selected.at("setupSha256").get<std::string>()))selected["ready"]=true;
        }catch(...){}
        updateReply({{"event","checked"},{"manifest",selected}});
    }catch(const std::exception& e){updateReply({{"event","error"},{"message",e.what()}});}}).detach();
}
fs::path downloadUpdatePackage(const json& manifest){
    const auto version=manifest.at("version").get<std::string>();
    const auto url=manifest.at("setupUrl").get<std::string>();
    const auto sha256=manifest.at("setupSha256").get<std::string>();
    const auto expected=manifest.at("setupSize").get<unsigned long long>();
    const json identity={{"version",version},{"url",url},{"sha256",sha256},{"size",expected}};
    const auto directory=dataPath/L"updates";
    fs::create_directories(directory);
    const auto target=directory/wide("Bili-Space-"+version+"-Setup.exe");
    auto part=target;part+=L".part";
    const auto checkpoint=downloadResumePath(part);
    auto lockPath=target;lockPath+=L".lock";
    auto closeLock=[](void* handle){CloseHandle(handle);};
    // A second client using the same profile must not append to or promote our partial file.
    auto lockHandle=CreateFileW(lockPath.c_str(),GENERIC_WRITE|DELETE,0,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_TEMPORARY|FILE_FLAG_DELETE_ON_CLOSE,nullptr);
    if(lockHandle==INVALID_HANDLE_VALUE)throw std::runtime_error("无法取得更新包下载锁");
    std::unique_ptr<void,decltype(closeLock)> lock(lockHandle,closeLock);
    if(updatePackageMatches(target,expected,sha256))return target;

    bool matchingCheckpoint=false;
    try{
        matchingCheckpoint=fs::is_regular_file(checkpoint)&&fs::file_size(checkpoint)<16384&&json::parse(read(checkpoint))==identity;
    }catch(const json::exception&){}
    if(!matchingCheckpoint){
        fs::remove(part);
        saveDownloadCheckpoint(checkpoint,identity);
    }
    const auto started=GetTickCount64();
    constexpr int maxAttempts=4;
    for(int attempt=0;attempt<maxAttempts;attempt++){
        if(GetTickCount64()-started>=updateDownloadTimeoutMs)throw std::runtime_error("更新下载超时");
        try{
            auto offset=fs::exists(part)?fs::file_size(part):0;
            if(offset>expected){fs::remove(part);offset=0;}
            bool resumed=offset>0;
            if(offset<expected){
                UpdateHttp http;
                std::wstring headers=L"Accept-Encoding: identity\r\n";
                if(offset)headers+=L"Range: bytes="+std::to_wstring(offset)+L"-\r\n";
                const auto code=http.open(url,headers);
                const auto range=downloadHeader(http.request,WINHTTP_QUERY_CONTENT_RANGE);
                if(offset&&(code==416||(code==206&&range!=L"bytes "+std::to_wstring(offset)+L"-"+std::to_wstring(expected-1)+L"/"+std::to_wstring(expected)))){
                    fs::remove(part);
                    throw UpdateRetry("更新续传范围无效，正在重新下载");
                }
                if(code==200){offset=0;resumed=false;}
                else if(code!=206||!offset)throw std::runtime_error("更新续传响应无效");
                const auto encoding=downloadHeader(http.request,WINHTTP_QUERY_CONTENT_ENCODING);
                const auto length=downloadHeader(http.request,WINHTTP_QUERY_CONTENT_LENGTH);
                const auto remaining=expected-offset;
                if((!encoding.empty()&&_wcsicmp(encoding.c_str(),L"identity")!=0)||(!length.empty()&&length!=std::to_wstring(remaining))){
                    if(resumed){fs::remove(part);throw UpdateRetry("更新续传响应无效，正在重新下载");}
                    throw std::runtime_error("更新包响应大小或编码无效");
                }
                if(resumed)updateLog("download resumes at "+std::to_string(offset));
                std::ofstream out(part,std::ios::binary|(resumed?std::ios::app:std::ios::trunc));
                if(!out)throw std::runtime_error("无法创建更新包文件");
                auto count=offset;
                auto last=GetTickCount64();
                unsigned long long received{};
                try{
                    received=http.stream(remaining,[&](const char* p,DWORD n){
                        out.write(p,n);
                        if(!out)throw std::runtime_error("写入更新包失败");
                        count+=n;
                        if(GetTickCount64()-last>=400){
                            last=GetTickCount64();
                            updateReply({{"event","progress"},{"message","下载更新包 "+std::to_string(count*100/expected)+"%"}});
                        }
                    },started);
                }catch(const UpdateRetry&){
                    out.close();
                    if(!out){fs::remove(part);throw std::runtime_error("写入更新包失败");}
                    throw;
                }catch(...){
                    out.close();
                    fs::remove(part);
                    throw;
                }
                out.close();
                if(!out){fs::remove(part);throw std::runtime_error("写入更新包失败");}
                if(received!=remaining)throw UpdateRetry("更新包下载未完成");
            }
            // The manifest digest binds both the persisted prefix and the response, even if the CDN URL changed.
            if(!updatePackageMatches(part,expected,sha256)){
                fs::remove(part);
                if(resumed&&attempt+1<maxAttempts)throw UpdateRetry("更新断点校验失败，正在重新下载");
                fs::remove(checkpoint);
                throw std::runtime_error("更新包大小或 SHA256 不匹配，已拒绝使用");
            }
            if(!MoveFileExW(part.c_str(),target.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH))throw std::runtime_error("无法保存更新包");
            std::error_code cleanupError;
            fs::remove(checkpoint,cleanupError);
            return target;
        }catch(const UpdateRetry& e){
            if(attempt+1==maxAttempts||GetTickCount64()-started>=updateDownloadTimeoutMs)throw;
            updateLog("download attempt "+std::to_string(attempt+1)+" failed: "+e.what());
            Sleep(std::max(e.delay,DWORD(500U<<attempt)));
        }
    }
    throw std::runtime_error("更新包下载未完成");
}
void startUpdateDownload(){
    if(updateBusy||!updateState.value("available",false))return;if(!updateState.contains("setupUrl")){updateState["message"]="此更新源尚未提供软件内安装包，请稍后重新检查";pushUpdateState();return;}auto manifest=updateState;updateBusy=true;updateState["busy"]=true;updateState["message"]="正在下载更新包并校验 SHA256…";pushUpdateState();updateLog("download started "+manifest.value("version",std::string{}));
    std::thread([manifest]{try{
        const auto target=downloadUpdatePackage(validateUpdate(manifest,appVersion));
        updateReply({{"event","ready"},{"path",utf8(target.wstring())}});
    }catch(const std::exception& e){updateReply({{"event","error"},{"message",e.what()}});}}).detach();
}
void acceptUpdate(const json& reply){
    const auto event=reply.value("event",std::string{});if(event=="progress"){updateState["message"]=reply.value("message",std::string{});pushUpdateState();return;}
    updateBusy=false;updateState["busy"]=false;
    if(event=="checked"){
        auto value=reply.at("manifest");bool required=value.at("required").get<bool>();
        // 更新通道：稳定版只跟大更新，标着「小更新」（silent）的版本跳过；必须更新的版本两个通道都会装
        if(!required&&value.value("available",false)&&value.value("silent",false)&&config.value("updateChannel",std::string())=="stable"){
            value["available"]=false;value["ready"]=false;value["skippedByChannel"]=true;updateLog("stable channel skips "+value.value("version",std::string()));}
        try{if(required)saveUpdateJson(dataPath/L"updates/required.json",value);else{std::error_code ec;fs::remove(dataPath/L"updates/required.json",ec);}}catch(const std::exception& e){updateLog(e.what());}
        const bool wasRequired=updateRequired;updateRequired=required;readyUpdatePackage.clear();updateState=value;updateState["busy"]=false;updateState["ignored"]=!required&&value["version"]==ignoredUpdateVersion;
        updateState["status"]=required?"required":value["available"]==true?"available":"current";
        updateState["message"]=required?"必须更新后才能继续使用":value.value("skippedByChannel",false)?"稳定版通道：已跳过小更新 "+value.value("version",std::string())+"，等下一个大更新":value["available"]==true?(updateState["ignored"]==true?"已忽略此版本，可手动下载":"发现新版本"):"当前已是最新版本";
        if(value.value("ready",false)&&value.value("available",false)){readyUpdatePackage=dataPath/L"updates"/wide("Bili-Space-"+value.at("version").get<std::string>()+"-Setup.exe");updateState["message"]="更新已就绪，点击安装并重启。";if(value.value("silent",false)&&!updateState.value("ignored",false))installUpdateOnExit=true;}
        updateLog(std::string(required?"required ":"checked ")+value.at("version").get<std::string>());if(required)showRequiredUpdate();else if(wasRequired){updateGateShown=false;if(webview)webview->Navigate(L"https://www.bilibili.com/");}
        // Everything that is not required downloads by itself; nothing restarts on its own.
        if(!required&&value.value("available",false)&&!value.value("ready",false)&&!updateState.value("ignored",false)&&updateState.contains("setupUrl")&&!testing){pushUpdateState();startUpdateDownload();return;}
    }else if(event=="ready"){readyUpdatePackage=wide(reply.at("path").get<std::string>());updateState["ready"]=true;updateState["message"]="更新已就绪，点击安装并重启。";updateLog("download verified "+utf8(readyUpdatePackage.filename().wstring()));
        if(updateState.value("silent",false)){installUpdateOnExit=true;updateState["message"]="小更新已下载，下次打开客户端时就是新版本。";updateLog("silent update waits for exit");}}
    else{updateState["message"]=reply.value("message",std::string("更新失败"));updateState["status"]=updateRequired?"required":"error";updateLog("error "+updateState["message"].get<std::string>());}
    pushUpdateState();
}
#include "update_install.hpp"
void updateAction(const std::string& action,const std::string& version={}){
    if(action=="status"){
        if(!updateChecked)try{auto result=json::parse(read(dataPath/L"updates/install-result.json"));if(!result.value("success",false))updateState["message"]="上次更新未完成："+result.value("message",std::string{});}catch(...){}
        pushUpdateState();if(!updateChecked&&!testing)startUpdateCheck();
    }
    else if(action=="check")startUpdateCheck();
    else if(action=="notice-shown"&&version==updateState.value("version",std::string{}))updateNoticeShownVersion=version;
    else if(action=="download")startUpdateDownload();
    else if(action=="ignore"&&!updateRequired&&!updateBusy&&updateState.value("available",false)){ignoredUpdateVersion=updateState.at("version").get<std::string>();try{saveUpdateJson(dataPath/L"updates/preferences.json",{{"ignoredVersion",ignoredUpdateVersion}});updateState["ignored"]=true;updateState["message"]="已忽略此版本，后续新版本仍会提醒";updateLog("ignored "+ignoredUpdateVersion);}catch(...){updateState["message"]="保存忽略设置失败";}pushUpdateState();}
    else if(action=="install")startUpdateInstall();
    else if(action=="later"&&!readyUpdatePackage.empty()&&updateState.value("ready",false)){installUpdateOnExit=true;updateState["message"]="退出客户端时会自动安装，下次打开就是新版本。";updateLog("update deferred to exit");pushUpdateState();}
    else if(action=="log"){updateLog("log viewed");ShellExecuteW(windowHandle,L"open",(dataPath/L"updates/update.log").c_str(),nullptr,nullptr,SW_SHOWNORMAL);}
    else if(action=="exit")PostMessageW(windowHandle,WM_CLOSE,0,0);
}
