#define wWinMain testedApplicationMain
#ifndef TARGET_CPP
#define TARGET_CPP "../src/main.cpp"
#endif
#include TARGET_CPP
#undef wWinMain
#include <iostream>

namespace {
class ConfigMessage final : public ICoreWebView2WebMessageReceivedEventArgs {
    std::wstring body;
public:
    explicit ConfigMessage(const json& value) : body(wide(json{{"type","config"},{"value",value}}.dump())) {}
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID,void**) override {return E_NOINTERFACE;}
    ULONG STDMETHODCALLTYPE AddRef() override {return 1;}
    ULONG STDMETHODCALLTYPE Release() override {return 1;}
    HRESULT STDMETHODCALLTYPE get_Source(LPWSTR* source) override {return copy(L"https://www.bilibili.com/",source);}
    HRESULT STDMETHODCALLTYPE get_WebMessageAsJson(LPWSTR* result) override {return copy(body,result);}
    HRESULT STDMETHODCALLTYPE TryGetWebMessageAsString(LPWSTR*) override {return E_NOTIMPL;}
private:
    static HRESULT copy(const std::wstring& text, LPWSTR* result){
        const auto bytes=(text.size()+1)*sizeof(wchar_t);
        *result=static_cast<LPWSTR>(CoTaskMemAlloc(bytes));
        if(!*result)return E_OUTOFMEMORY;
        std::memcpy(*result,text.c_str(),bytes);
        return S_OK;
    }
};

struct TempProfile {
    fs::path path=fs::temp_directory_path()/(L"BiliSpaceCloseProbe-"+std::to_wstring(GetCurrentProcessId()));
    TempProfile(){if(!fs::create_directory(path))throw std::runtime_error("Temporary profile already exists");}
    ~TempProfile(){std::error_code error;fs::remove_all(path,error);}
};

void require(bool condition, const char* message){if(!condition)throw std::runtime_error(message);}
void reloadSettings(){config=defaults();gm=json::object();firstRun=true;loadSettings();}
}

int main(){
    try{
        TempProfile profile;
        dataPath=profile.path;
        reloadSettings();
        require(firstRun&&closeToTray(),"A fresh profile must default to tray");
        gm={{"local","test value"}};

        ConfigMessage exit({{"closeAction","exit"},{"srFps",120}});
        receive(&exit);
        require(!configDirty,"A valid closeAction change must be written before the debounce timer");
        reloadSettings();
        require(!firstRun&&!closeToTray()&&config.at("closeAction")=="exit","Exit choice must survive startup reload");
        require(config.at("srFps")==120,"Other config values in the same patch must survive");
        require(gm.at("local")=="test value","Existing settings payload must survive");

        ConfigMessage tray(json{{"closeAction","tray"}});
        receive(&tray);
        reloadSettings();
        require(closeToTray(),"Tray choice must survive startup reload");

        trayExitRequested=true;
        require(!closeToTray()&&config.at("closeAction")=="tray","A one-time tray exit must not change the close preference");
        trayExitRequested=false;

        ConfigMessage volume(json{{"volumeBoost",150}});
        receive(&volume);
        require(configDirty,"The ordinary setting should wait for the debounce timer");
        require(proc(nullptr,WM_QUERYENDSESSION,0,0)==TRUE,"Windows must be allowed to end the session");
        require(!configDirty,"Querying end of session must flush pending config");
        reloadSettings();
        require(closeToTray()&&config.at("volumeBoost")==150,"Startup must restore the saved tray and volume settings");

        // Lock the destination against replacement to check that an interrupted write keeps the old settings.
        const auto settings=dataPath/L"settings.json";
        HANDLE locked=CreateFileW(settings.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
        require(locked!=INVALID_HANDLE_VALUE,"Could not lock test settings");
        receive(&exit);
        CloseHandle(locked);
        require(configDirty&&json::parse(read(settings)).at("config").at("closeAction")=="tray","A failed replace must retain the old file and pending change");
        proc(nullptr,WM_ENDSESSION,FALSE,0);
        require(configDirty,"A canceled end of session must leave pending config intact");
        proc(nullptr,WM_ENDSESSION,TRUE,0);
        require(!configDirty,"Confirmed end of session must retry the pending save");
        reloadSettings();
        require(config.at("closeAction")=="exit","Startup must restore the close choice after the retry");

        auto legacy=json::parse(read(settings));
        legacy["config"].erase("closeAction");
        {std::ofstream file(settings,std::ios::binary);file<<legacy.dump();}
        reloadSettings();
        require(!firstRun&&closeToTray(),"A legacy profile missing closeAction must default to tray");
        std::cout<<"Tray persistence checks passed (no windows created)\n";
    }catch(const std::exception& error){
        std::cerr<<error.what()<<'\n';
        return 1;
    }
}
