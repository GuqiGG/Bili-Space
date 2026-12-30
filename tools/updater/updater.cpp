// Bili-Space 的更新程序。不用 Qt，单独一个小文件：软件退出以后由它来换掉软件的文件，装完再打开。
// 用法：Bili-Space-Update.exe 软件的进程号 软件文件夹 安装包 校验值 版本 装完要不要打开(1/0) 准备好了通知谁
#include <windows.h>
#include <bcrypt.h>
#include <shellapi.h>

#include <cstdio>
#include <string>
#include <vector>

using std::string;
using std::wstring;

static wstring here; // 更新程序所在的文件夹，结果和日志写在这儿

static string narrow(const wstring &text) {
    const int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), int(text.size()), nullptr, 0, nullptr, nullptr);
    string out(size_t(size), 0);
    WideCharToMultiByte(CP_UTF8, 0, text.data(), int(text.size()), out.data(), size, nullptr, nullptr);
    return out;
}

static void save(const wstring &name, const string &text, bool more = false) {
    const HANDLE file = CreateFileW((here + L"\\" + name).c_str(), more ? FILE_APPEND_DATA : GENERIC_WRITE, FILE_SHARE_READ, nullptr, more ? OPEN_ALWAYS : CREATE_ALWAYS, 0, nullptr);
    if (file == INVALID_HANDLE_VALUE) return;
    DWORD done = 0;
    WriteFile(file, text.data(), DWORD(text.size()), &done, nullptr);
    CloseHandle(file);
}

static void note(const string &line) {
    SYSTEMTIME t;
    GetSystemTime(&t);
    char stamp[40];
    snprintf(stamp, sizeof stamp, "%04d-%02d-%02dT%02d:%02d:%02dZ updater: ", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond);
    save(L"update.log", stamp + line + "\n", true);
}

// 这里的话都是写死的，不含引号，直接拼就行
static int finish(bool good, const string &message, const wstring &version) {
    save(L"install-result.json", string("{\"success\":") + (good ? "true" : "false") + ",\"version\":\"" + narrow(version) + "\",\"message\":\"" + message + "\"}");
    note(good ? "installed " + narrow(version) : "failed: " + message);
    return good ? 0 : 1;
}

static string digest(const wstring &path) {
    const HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
    if (file == INVALID_HANDLE_VALUE) return {};
    BCRYPT_ALG_HANDLE kind = nullptr;
    BCRYPT_HASH_HANDLE sum = nullptr;
    string out;
    if (!BCryptOpenAlgorithmProvider(&kind, BCRYPT_SHA256_ALGORITHM, nullptr, 0) && !BCryptCreateHash(kind, &sum, nullptr, 0, nullptr, 0, 0)) {
        std::vector<unsigned char> block(1 << 20);
        DWORD size = 0;
        bool fine = true;
        while ((fine = ReadFile(file, block.data(), DWORD(block.size()), &size, nullptr) != 0) && size) BCryptHashData(sum, block.data(), size, 0);
        unsigned char raw[32];
        if (fine && !BCryptFinishHash(sum, raw, sizeof raw, 0))
            for (const auto b : raw) { char two[3]; snprintf(two, sizeof two, "%02x", b); out += two; }
    }
    if (sum) BCryptDestroyHash(sum);
    if (kind) BCryptCloseAlgorithmProvider(kind, 0);
    CloseHandle(file);
    return out;
}

static HANDLE start(const wstring &program, const wstring &arguments, const wstring &folder, bool hidden) {
    STARTUPINFOW how{};
    how.cb = sizeof how;
    if (hidden) { how.dwFlags = STARTF_USESHOWWINDOW; how.wShowWindow = SW_HIDE; }
    PROCESS_INFORMATION child{};
    wstring line = L"\"" + program + L"\" " + arguments;
    if (!CreateProcessW(program.c_str(), line.data(), nullptr, nullptr, FALSE, 0, nullptr, folder.c_str(), &how, &child)) return nullptr;
    CloseHandle(child.hThread);
    return child.hProcess;
}

// 装好的那份里写着版本号，对得上才算成功
static bool installed(const wstring &folder, const wstring &version) {
    const HANDLE file = CreateFileW((folder + L"\\assets\\app-info.json").c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    char text[8192];
    DWORD size = 0;
    ReadFile(file, text, sizeof text, &size, nullptr);
    CloseHandle(file);
    string flat;
    for (DWORD i = 0; i < size; ++i) if (!isspace(static_cast<unsigned char>(text[i]))) flat += text[i];
    return flat.find("\"version\":\"" + narrow(version) + "\"") != string::npos;
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    int count = 0;
    const auto args = CommandLineToArgvW(GetCommandLineW(), &count);
    if (!args || count != 8) return 2;
    const DWORD who = wcstoul(args[1], nullptr, 10);
    const wstring folder = args[2], package = args[3], version = args[5], event = args[7];
    const string sum = narrow(args[4]);
    const bool reopen = args[6][0] == L'1';
    wchar_t self[32768];
    GetModuleFileNameW(nullptr, self, 32768);
    here = self;
    here.resize(here.find_last_of(L'\\'));
    const auto program = folder + L"\\Bili-Space.exe";
    // 引号会把命令行拆开；软件文件夹不能是一整个盘
    if (folder.size() < 4 || folder.find(L'"') != wstring::npos || package.find(L'"') != wstring::npos || folder.back() == L'\\' || GetFileAttributesW(program.c_str()) == INVALID_FILE_ATTRIBUTES) return finish(false, "安装目录无效", version);
    if (package != here + L"\\Bili-Space-" + version + L"-Setup.exe") return finish(false, "安装包路径无效", version);
    if (sum.size() != 64 || digest(package) != sum) return finish(false, "安装包已改变，拒绝安装", version);

    // 装的时候又点开软件：它看到这个就先退，等装完由这里打开
    const HANDLE busy = CreateMutexW(nullptr, TRUE, L"Local\\BiliSpaceUpdateInstalling"), wanted = CreateEventW(nullptr, TRUE, FALSE, L"Local\\BiliSpaceUpdateWanted");
    if (const HANDLE app = OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, who)) {
        wchar_t name[32768];
        DWORD size = 32768;
        // 进程号会被别的程序接着用，看一眼是不是 Bili-Space
        const bool ours = !QueryFullProcessImageNameW(app, 0, name, &size) || !_wcsicmp(wcsrchr(name, L'\\') + 1, L"Bili-Space.exe");
        if (const HANDLE ready = OpenEventW(EVENT_MODIFY_STATE, FALSE, event.c_str())) { SetEvent(ready); CloseHandle(ready); }
        const auto left = ours ? WaitForSingleObject(app, 60000) : WAIT_OBJECT_0;
        CloseHandle(app);
        if (left != WAIT_OBJECT_0) return finish(false, "客户端未退出，已取消安装", version);
    }
    DWORD code = 1;
    for (int turn = 0; turn < 2 && code; ++turn) {
        if (turn) Sleep(2000); // 刚退出时有的文件还没放开，再来一次
        // 等的时候文件可能被换过，动手前再核对一遍
        if (digest(package) != sum) return finish(false, "安装包已改变，拒绝安装", version);
        const HANDLE setup = start(package, L"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=\"" + folder + L"\" /LOG=\"" + here + L"\\install.log\"", here, true);
        if (!setup) { finish(false, "无法启动安装程序", version); break; }
        const auto over = WaitForSingleObject(setup, 10 * 60 * 1000);
        GetExitCodeProcess(setup, &code);
        CloseHandle(setup);
        if (over != WAIT_OBJECT_0) return finish(false, "安装仍在进行，请查看安装日志", version);
        note("setup returned " + std::to_string(code));
    }
    const bool good = !code && installed(folder, version);
    finish(good, good ? "更新完成" : code ? "安装未完成，安装器返回 " + std::to_string(code) : "安装后版本校验失败", version);
    if (good) DeleteFileW(package.c_str());
    if (busy) { ReleaseMutex(busy); CloseHandle(busy); }
    if (reopen || (wanted && WaitForSingleObject(wanted, 0) == WAIT_OBJECT_0)) {
        const HANDLE app = start(program, L"", folder, false);
        note(app ? "reopened" : "could not reopen");
        if (app) CloseHandle(app);
    }
    if (wanted) CloseHandle(wanted);
    return good ? 0 : 1;
}
