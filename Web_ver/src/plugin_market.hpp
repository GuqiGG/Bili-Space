#pragma once
// Plugin market client (server: plugin-server/). The settings page only names what it wants; addresses, the uploader's
// key and the plugin's code stay on this side. Requests run on a worker thread, everything that touches plugins,
// settings or windows happens back on the UI thread in marketArrived.
constexpr UINT pluginMarketMessage=WM_APP+174;
inline std::string marketBase(){
    if(testing){wchar_t v[256]{};if(GetEnvironmentVariableW(L"BILI_TEST_PLUGIN_MARKET",v,256))return utf8(v);} // 只在测试
    return "https://bili.gvqi.top/plugins";
}
// Who uploaded a plugin is proven with a random key made at the first upload and kept encrypted for this Windows user;
// the server stores only its hash. create=false: an empty string when nothing was ever uploaded from here.
inline std::string marketKey(bool create){
    static std::mutex mutex;std::lock_guard<std::mutex> lock(mutex);static const std::regex valid("[a-f0-9]{64}");
    const auto saved=readSecrets("__market");
    if(saved.contains("key")&&saved["key"].is_string()&&std::regex_match(saved["key"].get<std::string>(),valid))return saved["key"].get<std::string>();
    if(!create)return {};
    unsigned char bytes[32]{};if(BCryptGenRandom(nullptr,bytes,sizeof(bytes),BCRYPT_USE_SYSTEM_PREFERRED_RNG)!=0)throw std::runtime_error("无法生成上传者密钥");
    std::string key;static const char hex[]="0123456789abcdef";for(auto b:bytes){key+=hex[b>>4];key+=hex[b&15];}
    writeSecrets("__market",{{"key",key}});return key;
}
inline std::string urlEncode(const std::string& s){std::string out;static const char hex[]="0123456789ABCDEF";for(unsigned char c:s){if(isalnum(c)||c=='-'||c=='_'||c=='.'||c=='~')out+=char(c);else{out+='%';out+=hex[c>>4];out+=hex[c&15];}}return out;}
inline json marketCall(const std::string& method,const std::string& path,const json& body,const std::string& key){
    json headers={{"Content-Type","application/json"}};if(!key.empty())headers["Authorization"]="Bearer "+key;
    json r;try{r=nativeHttp({{"url",marketBase()+path},{"method",method},{"headers",headers},{"body",body.is_null()?std::string{}:body.dump()},{"timeout",20000}});}
    catch(const std::exception&){throw std::runtime_error("连不上插件市场，请检查网络后重试");}
    const int status=r.value("status",0);const auto text=r.value("text",std::string{});json out;
    try{out=json::parse(text);}catch(...){}
    if(status<200||status>=300){
        const auto why=out.is_object()?pluginField(out,"error",600):std::string{};
        throw std::runtime_error(!why.empty()?why:status==404?"插件市场还没开放":"插件市场出错了（"+std::to_string(status)+"），请稍后再试");
    }
    if(!out.is_object())throw std::runtime_error("插件市场还没开放");
    return out;
}
// Writes a downloaded plugin into the plugin folder. A plugin the user imported from a file is never replaced.
inline std::string marketInstall(const json& p){
    const auto id=pluginField(p,"id",64),name=pluginField(p,"name",80);
    if(!pluginIdValid(id)||name.empty()||!p.contains("code")||!p["code"].is_string())throw std::runtime_error("插件市场返回的内容不对");
    const auto code=p["code"].get<std::string>();if(code.empty()||code.size()>512*1024)throw std::runtime_error("插件市场返回的内容不对");
    if(const auto risk=pluginRisk(code);!risk.empty())throw std::runtime_error("疑似恶意插件，已拒绝安装（"+risk+"）");
    std::error_code ec;const auto target=pluginsDirectory()/wide(id);const bool present=fs::exists(target,ec);
    bool same=false;
    if(present){
        json old;try{old=json::parse(read(target/L"plugin.json"));}catch(...){}
        if(!old.is_object()||!old.contains("market")||old["market"]!=true)throw std::runtime_error("你已经导入过 id 相同的插件「"+id+"」，先删除它才能安装市场里的");
        same=read(target/L"main.js")==code;
    }else{
        size_t count=0;for(auto& e:fs::directory_iterator(pluginsDirectory(),ec))if(e.is_directory())count++;
        if(count>=32)throw std::runtime_error("最多安装 32 个插件，先删掉不用的");
    }
    json manifest={{"id",id},{"name",name},{"version",pluginField(p,"version",32)},{"description",pluginField(p,"description",300)},{"author",pluginField(p,"author",60)},{"main","main.js"},{"market",true}};
    if(p.contains("native")&&p["native"]==true)manifest["grant"]="native";
    ec.clear();fs::create_directories(target,ec);
    auto put=[&](const wchar_t* file,const std::string& bytes){std::ofstream f(target/file,std::ios::binary|std::ios::trunc);f<<bytes;f.close();if(!f)throw std::runtime_error("写入插件失败");};
    put(L"main.js",code);put(L"plugin.json",manifest.dump(2));
    return pluginsActivate(id,!same);
}
inline void marketReply(json r){pluginsBroadcast("window.BiliSpacePlugins?.reply?.("+r.dump(-1,' ',false,json::error_handler_t::replace)+","+json(pluginToken()).dump()+")");}
inline void marketArrived(LPARAM lp){
    std::unique_ptr<json> r(reinterpret_cast<json*>(lp));if(!r)return;
    if(r->value("ok",false)&&r->value("op",std::string{})=="install"){
        json done={{"request",(*r)["request"]},{"ok",true}};
        try{const auto name=marketInstall((*r)["result"]);done["result"]={{"name",name}};log("plugin installed from the market: "+(*r)["result"].value("id",std::string{}));}
        catch(const std::exception& e){done["ok"]=false;done["error"]=e.what();}
        marketReply(done);return;
    }
    marketReply(*r);
}
inline void marketRequest(const json& m){
    const auto request=m.value("request",std::string{}),op=m.value("op",std::string{});if(request.empty()||request.size()>40)return;
    const json a=m.contains("args")&&m["args"].is_object()?m["args"]:json::object();
    auto text=[&a](const char* key){return a.contains(key)&&a[key].is_string()?a[key].get<std::string>():std::string{};};
    const auto id=text("id");std::string method="GET",path;json body;bool sign=false,make=false;
    try{
        if(op=="list"){path="?q="+urlEncode(text("q").substr(0,180))+"&sort="+(text("sort")=="hot"?"hot":"new")+"&page="+std::to_string(std::clamp(a.value("page",1),1,100000));if(a.value("mine",false))path+="&mine=1";sign=true;}
        else if(!pluginIdValid(id))throw std::runtime_error("插件 id 无效");
        else if(op=="install")path="/"+id+"/download";
        else if(op=="remove"){method="DELETE";path="/"+id;sign=true;}
        else if(op=="report"){method="POST";path="/"+id+"/report";body={{"reason",text("reason")}};}
        else if(op=="upload"){
            const auto def=pluginDefinition(id);if(def.is_null())throw std::runtime_error("找不到这个插件，或者它没有通过检查");
            if(def.value("market",false))throw std::runtime_error("这是从市场安装的插件，不能再上传");
            std::error_code ec;size_t files=0;for(auto& e:fs::recursive_directory_iterator(pluginsDirectory()/wide(id),ec))if(e.is_regular_file())files++;
            if(files>2)throw std::runtime_error("市场只收单个 .js 文件的插件，这个插件还带了别的文件");
            method="POST";sign=make=true;body={{"id",id},{"name",text("name")},{"description",text("description")},{"version",text("version")},{"author",text("author")},{"code",def.value("code",std::string{})}};
        }else throw std::runtime_error("未知操作");
    }catch(const std::exception& e){marketReply({{"request",request},{"ok",false},{"error",e.what()}});return;}
    std::thread([=]{
        json out={{"request",request},{"op",op}};
        try{out["result"]=marketCall(method,path,body,sign?marketKey(make):std::string{});out["ok"]=true;}catch(const std::exception& e){out["ok"]=false;out["error"]=e.what();}
        auto p=new json(std::move(out));if(!PostMessageW(windowHandle,pluginMarketMessage,0,reinterpret_cast<LPARAM>(p)))delete p;
    }).detach();
}
