// 原生代码的性质测试：固定种子的随机输入（失败时打印种子、第几次和输入），加上几处有界穷举。
// 和别的探针一样把整个 main.cpp 包含进来直接调函数；Windows CI 由 scripts/test_accounts50_native.ps1 编译运行。
#define wWinMain testedApplicationMain
#include "../src/main.cpp"
#undef wWinMain
#include <iostream>
#include <random>

static std::mt19937_64 gen(0x5eed);
static int failures=0;
static size_t pick(size_t n){return std::uniform_int_distribution<size_t>(0,n-1)(gen);}
static int between(int lo,int hi){return std::uniform_int_distribution<int>(lo,hi)(gen);}
static bool chance(double p){return std::uniform_real_distribution<double>(0,1)(gen)<p;}
// 按整个字符取（多字节的汉字不会被拆开）
static std::string word(const std::string& alphabet,int lo,int hi){std::vector<std::string> units;for(size_t i=0;i<alphabet.size();){size_t n=(unsigned char)alphabet[i]<0x80?1:(unsigned char)alphabet[i]<0xe0?2:(unsigned char)alphabet[i]<0xf0?3:4;units.push_back(alphabet.substr(i,n));i+=n;}
    std::string s;int n=between(lo,hi);for(int i=0;i<n;i++)s+=units[pick(units.size())];return s;}
template<class... A> static std::string any(A... v){const std::string list[]={std::string(v)...};return list[pick(sizeof...(v))];}
template<class F> static void property(const char* name,int runs,F body){
    for(int run=0;run<runs;run++){std::string shown;
        try{if(!body(shown)){std::cerr<<"FAIL "<<name<<" run "<<run<<": "<<shown<<"\n";failures++;return;}}
        catch(const std::exception& e){std::cerr<<"THROW "<<name<<" run "<<run<<": "<<e.what()<<" | "<<shown<<"\n";failures++;return;}
        catch(...){std::cerr<<"THROW "<<name<<" run "<<run<<" | "<<shown<<"\n";failures++;return;}}
    std::cout<<"ok "<<name<<" ("<<runs<<" runs)\n";}

static std::wstring host(const std::wstring& u){auto s=u.find(L"://");if(s==std::wstring::npos)return {};auto h=u.substr(s+3);return h.substr(0,h.find_first_of(L"/?#"));}

int wmain(){
    // ---------- 版本号：长度 5 以内的「数字和点」穷举，接受的都是规范写法（没有前导零，三段） ----------
    {size_t checked=0;std::string alphabet="0123456789.";
     std::function<void(std::string)> walk=[&](std::string s){
        if(!s.empty()){checked++;bool ok=true;std::array<int,3> v{};try{v=releaseVersion(s);}catch(...){ok=false;}
            if(ok&&std::to_string(v[0])+"."+std::to_string(v[1])+"."+std::to_string(v[2])!=s){std::cerr<<"FAIL version canonical: "<<s<<"\n";failures++;}}
        if(s.size()<5)for(char c:alphabet)walk(s+c);};
     walk("");std::cout<<"ok 版本号穷举 "<<checked<<" 个字符串\n";}

    // ---------- 更新清单：任何一处被改坏都拒绝；接受的「需要强制更新」一定「有更新」 ----------
    auto manifest=[&](int a,int b,int c,int ma,int mb,int mc,bool force){const auto v=std::to_string(a)+"."+std::to_string(b)+"."+std::to_string(c);
        json m={{"schema",1},{"appId","bili-space"},{"platform","windows-x64"},{"version",v},{"minimumSupportedVersion",std::to_string(ma)+"."+std::to_string(mb)+"."+std::to_string(mc)},{"force",force},
            {"downloadUrl","https://bili.gvqi.top/releases/Bili-Space-"+v+"-win64.zip"},{"sha256",std::string(64,'a')},{"size",1000},{"changelog",json::array({"x"})}};
        if(chance(.5)){m["setupUrl"]="https://github.com/GuqiGG/Bili-Space/releases/download/v"+v+"/Bili-Space-"+v+"-Setup.exe";m["setupSha256"]=std::string(64,'b');m["setupSize"]=2000;}
        return m;};
    property("更新清单的结论自洽",4000,[&](std::string& shown)->bool{
        int a=between(0,2),b=between(0,3),c=between(0,3),ma=between(0,2),mb=between(0,3),mc=between(0,3);const bool force=chance(.3);
        const std::string installed=std::to_string(between(0,2))+"."+std::to_string(between(0,3))+"."+std::to_string(between(0,3));
        json m=manifest(a,b,c,ma,mb,mc,force);shown=m.dump()+" installed "+installed;json r;
        try{r=validateUpdate(m,installed);}catch(const std::runtime_error&){return std::array{ma,mb,mc}>std::array{a,b,c};} // 只有最低版本高于最新版本时才该拒绝
        const bool newer=releaseVersion(m["version"].get<std::string>())>releaseVersion(installed);
        return r["available"]==newer&&(!r["required"].get<bool>()||r["available"].get<bool>())&&r["required"]==(newer&&(force||releaseVersion(installed)<releaseVersion(m["minimumSupportedVersion"].get<std::string>())));
    });
    property("改坏的更新清单一律拒绝",4000,[&](std::string& shown)->bool{
        json m=manifest(between(0,5),between(0,9),between(0,9),0,0,0,false);
        static const char* keys[]={"schema","appId","platform","version","downloadUrl","sha256","size","changelog","force","setupUrl","setupSha256","setupSize","silent"};
        const std::string key=keys[pick(std::size(keys))];if(!m.contains(key)&&key.rfind("setup",0)==0)return true;
        const int how=between(0,3);
        if(how==0)m[key]=nullptr;else if(how==1)m[key]=12345;else if(how==2)m[key]=json::array();
        else if(m.contains(key)&&m[key].is_string()){auto s=m[key].get<std::string>();if(s.empty())return true;s[pick(s.size())]='^';m[key]=s;}else m[key]="x";
        shown=key+" -> "+m[key].dump();
        if((key=="silent"&&how==2)||((key=="size"||key=="setupSize")&&how==1))return true; // 这两种改法本身合法
        try{validateUpdate(m,"0.0.1");}catch(const std::exception&){return true;}
        // 改了还能通过的只允许：force 和 silent 换成别的布尔值以外的东西不行；setup 字段被删掉是允许的
        return false;
    });
    property("更新源合并：任何一个源要求强制就强制，结果和源的顺序无关",3000,[&](std::string& shown)->bool{
        std::vector<json> list;const int n=between(1,3);std::string installed="0.1."+std::to_string(between(0,4));
        for(int i=0;i<n;i++){try{list.push_back(validateUpdate(manifest(0,between(1,2),between(0,4),0,between(0,1),between(0,4),chance(.3)),installed));}catch(...){}}
        if(list.empty())return true;json all=json(list);shown=all.dump()+" installed "+installed;
        auto x=mergeUpdates(list);std::reverse(list.begin(),list.end());auto y=mergeUpdates(list);
        bool anyRequired=false,anyAvailable=false;std::array<int,3> best{};for(auto& c:list){anyRequired|=c["required"].get<bool>();anyAvailable|=c["available"].get<bool>();best=std::max(best,releaseVersion(c["version"].get<std::string>()));}
        return x["version"]==y["version"]&&x["required"]==y["required"]&&releaseVersion(x["version"].get<std::string>())==best&&(!anyRequired||x["required"]==true)&&x["available"]==anyAvailable;
    });

    // ---------- 地址信任：信任的地址只会落在白名单站点上，没有账号密码和端口 ----------
    property("trusted 只信白名单",20000,[&](std::string& shown)->bool{
        const std::string u=any("https://","http://","HTTPS://","https:/","")+any("www.bilibili.com","t.bilibili.com","passport.bilibili.com","evil.com","www.bilibili.com.evil.com","www.bilibili.com@evil.com","bili-space.local","www.bilibili.com:444")+any("/","","?","#","\\")+word("abc/.?#@:%\\",0,10);
        shown=u;const auto w=wide(u);if(!trusted(w))return true;const auto h=host(w);
        static const std::set<std::wstring> ok={L"www.bilibili.com",L"search.bilibili.com",L"space.bilibili.com",L"live.bilibili.com",L"t.bilibili.com",L"passport.bilibili.com",L"account.bilibili.com",L"message.bilibili.com",L"manga.bilibili.com",L"bili-space.local"};
        return w.rfind(L"https://",0)==0&&ok.count(h)&&h.find(L'@')==std::wstring::npos&&h.find(L':')==std::wstring::npos;
    });

    // ---------- 视频地址：补尾斜杠只加一个「/」，可以重复做，视频键不变；有键的地址一定可信 ----------
    property("视频键和补斜杠",20000,[&](std::string& shown)->bool{
        const std::string id="BV"+word("0123456789abcdefXYZ",10,10);
        const std::string u=any("https://www.bilibili.com","https://www.bilibili.com/zh-Hans","http://www.bilibili.com","https://m.bilibili.com","https://live.bilibili.com")+any("/video/"+id,"/bangumi/play/ep123","/123456","/video/"+id.substr(0,9),"/")+any("","/","?p=2","?t=3#x","#reply","/?p=1&t=2")+word("?&#=/a",0,3);
        shown=u;const auto w=wide(u),key=videoTabKey(w);if(key.empty())return videoNavigationUrl(w,key)==w;
        if(!trusted(w))return false;
        const auto once=videoNavigationUrl(w,key),twice=videoNavigationUrl(once,key);
        if(twice!=once||videoTabKey(once)!=key)return false;
        if(once==w)return true;if(once.size()!=w.size()+1)return false;
        size_t i=0;while(i<w.size()&&w[i]==once[i])i++;return once[i]==L'/'&&once.substr(i+1)==w.substr(i);
    });

    // ---------- 首页预加载（0.99.1 修过：失败后不重试、绿勾误报）：随机事件序列对照参考模型 ----------
    property("预加载状态机",3000,[&](std::string& shown)->bool{
        const std::wstring urls[]={L"https://www.bilibili.com/video/BV1cjHK6GEJE/#bs-prewarm",L"https://www.bilibili.com/video/BV1xx411c7mD/#bs-prewarm",L"https://passport.bilibili.com/login"};
        Tab t;std::optional<UINT64> modelNav;std::wstring modelKey;bool modelReady=false;UINT64 nextId=1;std::vector<UINT64> issued;
        for(int step=0;step<between(1,25);step++){const int op=between(0,3);
            if(op==0){const auto& u=urls[pick(2)];clearPrewarm(&t);t.prewarmKey=videoTabKey(u);const UINT64 id=nextId++;issued.push_back(id);startPrewarmNavigation(&t,id,u,false);
                modelKey=videoTabKey(u);modelNav=id;modelReady=false;shown+=" begin"+std::to_string(id);}
            else if(op==1&&!issued.empty()){const UINT64 id=issued[pick(issued.size())];const bool ok=chance(.7);const int status=any("200","200","404","503")==std::string("200")?200:503;const auto& src=urls[pick(3)];
                const bool expect=modelNav&&*modelNav==id&&ok&&status<400&&videoTabKey(src)==modelKey;
                if(modelNav&&*modelNav==id){modelNav.reset();if(expect)modelReady=true;else{modelKey.clear();modelReady=false;}}
                const bool got=finishPrewarmNavigation(&t,id,ok,status,src);shown+=" finish"+std::to_string(id)+(ok?"ok":"fail")+std::to_string(status);
                if(got!=expect)return false;}
            else if(op==2&&!issued.empty()){const UINT64 id=issued.back();startPrewarmNavigation(&t,id,urls[pick(3)],true);shown+=" redirect";}
            else if(op==3){const auto& src=urls[pick(3)];checkPrewarmSource(&t,src);if(modelReady&&videoTabKey(src)!=modelKey){modelKey.clear();modelReady=false;modelNav.reset();}shown+=" source";}
            if(t.prewarmReady!=modelReady||t.prewarmKey!=modelKey||(t.prewarmReady&&t.prewarmKey.empty()))return false;}
        return true;
    });
    property("预加载的加载方式",20000,[&](std::string& shown)->bool{
        const auto a=wide("https://www.bilibili.com/video/BV"+word("ab",10,10)+any("","/")+any("","#bs-prewarm","#x"));const auto b=wide("https://www.bilibili.com/video/BV"+word("ab",10,10)+any("","/")+any("","#bs-prewarm","#x"));
        shown=utf8(a)+" "+utf8(b);const auto page=[](const std::wstring& u){return u.substr(0,u.find(L'#'));};const auto r=prewarmLoad(a,b);
        return r==(page(a)!=page(b)?PrewarmLoad::navigate:a==b?PrewarmLoad::reload:PrewarmLoad::none);
    });

    // ---------- 精简页面的请求拦截：只拦三个上报和广告域名，播放、接口、登录永远不拦 ----------
    property("请求拦截只拦该拦的",30000,[&](std::string& shown)->bool{
        config["slimPages"]=chance(.85);config["hideAds"]=chance(.5);
        const std::string u=any("https://","http://","")+any("data.bilibili.com","cm.bilibili.com","s1.hdslb.com","api.bilibili.com","www.bilibili.com","passport.bilibili.com","upos-sz-mirrorcos.bilivideo.com","i0.hdslb.com","s1.hdslb.com.evil","x.data.bilibili.com")+any("/","")+any("bfs/seed/log/report/","bfs/cm/cm-sdk/","bfs/seed/jinkela/short/watchlater-pip/","bfs/static/","x/web-interface/nav","log/web")+word("abc?/.",0,6);
        shown=u+(config["slimPages"].get<bool>()?" slim":"")+(config["hideAds"].get<bool>()?" ads":"");
        if(!localShell::unwanted(u))return true;
        if(!config["slimPages"].get<bool>()||u.rfind("https://",0)!=0)return false;
        const auto h=u.substr(8,u.find('/',8)-8);
        return h=="data.bilibili.com"||(h=="cm.bilibili.com"&&config["hideAds"].get<bool>())||(h=="s1.hdslb.com"&&u.find("/bfs/static/")==std::string::npos);
    });

    // ---------- 启动导航记录（0.99.1）：来自网页的记录，随机 JSON 不会让校验崩溃，接受的都在边界内 ----------
    auto randomItem=[&](){json it={{"k",any("link","box","text","min","max","close","x")},{"x",between(-5,2100)},{"y",between(-5,1300)},{"w",between(-1,2100)},{"h",between(-1,500)}};
        if(chance(.7))it["bg"]=any("#fff","#123456","rgba(1, 2, 3, 0.5)","rgb(300, 0, 0)","red","#12345","");
        if(chance(.6)){it["t"]=any("首页","动态","a\u202eb"," ","","很长很长很长很长很长很长很长很长的字");it["tx"]=between(-5,2000);it["ty"]=between(-5,1200);it["c"]=any("#eee","#xyz");it["fs"]=between(0,50);}
        if(chance(.5))it["href"]=any("https://www.bilibili.com/","https://t.bilibili.com/x/y","https://evil.com/","https://www.bilibili.com/?a=1","https://www.bilibili.com//x","https://www.bilibili.com/#swipe","https://www.bilibili.com/../x");
        if(chance(.2)){it["ix"]=between(0,2000);it["iy"]=between(0,1200);it["iw"]=between(0,300);it["ih"]=between(0,300);it["sw"]=between(0,8);}
        if(chance(.2))it["u"]=chance(.5);if(chance(.1))it["rad"]=between(-5,300);return it;};
    property("启动导航记录的校验",20000,[&](std::string& shown)->bool{
        const bool header=chance(.5);json j={{"v",chance(.9)?homeStart::formatVersion:2},{"w",between(100,2000)},{"h",between(100,1200)},{"dpr",any("1","1.5","0.1","9")=="1"?1.0:1.5},{"theme",any("dark","light","blue")},{"lang",any("zh-CN","en","xx")},{"items",json::array()}};
        if(!header)j["page"]=any("#161618","#16161880","");for(int i=0,n=between(0,6);i<n;i++)j["items"].push_back(randomItem());
        shown=j.dump();homeStart::Part p;if(!homeStart::part(j,header,p))return true;
        for(const auto& it:p.items){
            if(it.r.left<0||it.r.top<0||it.r.right<=it.r.left||it.r.bottom<=it.r.top||it.r.right>p.w+2||it.r.bottom>p.h+2)return false;
            if(!header&&(it.kind!=homeStart::Kind::link&&it.kind!=homeStart::Kind::box))return false;
            if(!it.href.empty()&&(!trusted(it.href)||it.href.find(L'?')!=std::wstring::npos||it.href.find(L"..")!=std::wstring::npos))return false;
            if(it.text.size()>16||it.text.find(L'\u202e')!=std::wstring::npos)return false;}
        return true;
    });

    // ---------- 搜索历史、公告：随机输入不崩溃，清理结果再清理一次不变 ----------
    property("搜索历史清理",20000,[&](std::string& shown)->bool{
        json v=json::array();for(int i=0,n=between(0,30);i<n;i++){const int t=between(0,4);v.push_back(t==0?json(12):t==1?json(nullptr):json(word("ab\r\n\t 字",0,6)));}
        if(chance(.05))v=json::object();shown=v.dump();const auto c=cleanSearchHistory(v);
        if(c.size()>20||cleanSearchHistory(c)!=c)return false;std::set<std::string> seen;
        for(const auto& x:c){const auto s=x.get<std::string>();if(s.empty()||s.find_first_of("\r\n\t")!=std::string::npos||!seen.insert(s).second)return false;}
        return true;
    });
    property("公告清理",20000,[&](std::string& shown)->bool{
        std::string raw=chance(.3)?word("{}[]\":,abc0123 ",0,40):json({{"items",json::array({{{"id",any("a","a b","")},{"title",word("ab",0,90)},{"text","x"},{"until",any("2026-01-01","x")},{"minVersion",any("0.1","x")},{"platforms",any("windows","[\"windows\"]")}}})}}).dump();
        if(chance(.2))raw=raw.substr(0,pick(raw.size()+1));shown=raw;const auto out=cleanNews(raw);return out.is_array()&&out.size()<=10;
    });

    // ---------- 下载文件名（0.99.2）：任何标题都得到 Windows 能保存的名字 ----------
    property("下载文件名合法",20000,[&](std::string& shown)->bool{
        const std::string t=chance(.2)?any("CON","nul","Com1","aux.","LPT9 ","  ","...",""):word("ab字😀 .<>:\"/\\|?*\x01",0,130);shown=t;const auto n=downloadFileName(t);
        if(n.empty()||n.size()>200)return false;for(const wchar_t c:n)if(c<32||std::wstring(L"<>:\"/\\|?*").find(c)!=std::wstring::npos)return false;
        if(n.back()==L' '||n.back()==L'.')return false;
        static const std::wregex reserved(LR"(^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|\s|$))",std::regex::icase);if(std::regex_search(n,reserved))return false;
        for(size_t i=0;i<n.size();i++){if(n[i]>=0xd800&&n[i]<=0xdbff){if(i+1>=n.size()||n[i+1]<0xdc00||n[i+1]>0xdfff)return false;i++;}else if(n[i]>=0xdc00&&n[i]<=0xdfff)return false;}
        return true;});
    // ---------- 扩展页面（issue #42）：只放行点过「选项」的扩展自己的页面 ----------
    property("扩展页面只放行打开过的",20000,[&](std::string& shown)->bool{
        ext::openedExtensions={L"abcdefghijklmnopabcdefghijklmnop"};
        const std::string u=any("chrome-extension://","https://","chrome-extension:/")+any("abcdefghijklmnopabcdefghijklmnop","pppppppppppppppppppppppppppppppp","abcdefghijklmnopabcdefghijklmno","abcdefghijklmnopabcdefghijklmnopx")+any("","/","/options.html","@evil.com/","?x")+word("ab/.",0,6);
        shown=u;const bool ok=ext::extensionPageAllowed(wide(u));
        return !ok||(u.rfind("chrome-extension://abcdefghijklmnopabcdefghijklmnop",0)==0&&(u.size()==51||u[51]=='/'));});

    std::cout<<(failures?"FAILED ":"all passed ")<<failures<<"\n";return failures?1:0;
}
