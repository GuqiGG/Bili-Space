// 单文件版的外壳。整个软件文件夹压缩以后接在它后面，第一次打开解到 %LOCALAPPDATA%\Bili-Space\app，
// 以后直接开那里面的。不用 Qt、不带运行库。打包见 tools/release.py onefile
//
// 文件末尾 64 字节：「BILIPACK」 数据从哪开始(8) 多长(8) 校验值 SHA-256(32) 块数(4) 空(4)
// 数据：每块 原来多长(8) 压缩后多长(8) 压缩内容。各块解开连在一起是：
//   每个文件 名字多长(4) 名字(UTF-8) 内容多长(8) 内容，名字长度是 0 就结束
#include <windows.h>
#include <tlhelp32.h>
#include <bcrypt.h>
#include <commctrl.h>
#include <compressapi.h>
#include <shlobj.h>

#include <atomic>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

using std::wstring;
using Bytes = std::vector<unsigned char>;

static constexpr wchar_t title[] = L"Bili-Space";
static const char mark[] = "BILIPACK";

static int fail(const wstring &why) {
    if (!GetEnvironmentVariableW(L"BILI_ONEFILE_DIR", nullptr, 0)) MessageBoxW(nullptr, why.c_str(), title, MB_ICONERROR);
    return 1;
}

static wstring wide(const char *text, size_t size) {
    wstring out(size_t(MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, int(size), nullptr, 0)), 0);
    MultiByteToWideChar(CP_UTF8, 0, text, int(size), out.data(), int(out.size()));
    return out;
}

static bool there(const wstring &path) { return GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES; }

static bool sha(const unsigned char *data, size_t size, unsigned char out[32]) {
    BCRYPT_ALG_HANDLE kind = nullptr;
    BCRYPT_HASH_HANDLE sum = nullptr;
    bool fine = !BCryptOpenAlgorithmProvider(&kind, BCRYPT_SHA256_ALGORITHM, nullptr, 0) && !BCryptCreateHash(kind, &sum, nullptr, 0, nullptr, 0, 0);
    for (size_t at = 0; fine && at < size; at += 1 << 24) fine = !BCryptHashData(sum, const_cast<unsigned char *>(data + at), ULONG(min(size - at, size_t(1) << 24)), 0);
    fine = fine && !BCryptFinishHash(sum, out, 32, 0);
    if (sum) BCryptDestroyHash(sum);
    if (kind) BCryptCloseAlgorithmProvider(kind, 0);
    return fine;
}

static std::string slurp(const wstring &path) {
    const HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    if (file == INVALID_HANDLE_VALUE) return {};
    char text[4096];
    DWORD size = 0;
    ReadFile(file, text, sizeof text, &size, nullptr);
    CloseHandle(file);
    return {text, size};
}

static bool store(const wstring &path, const void *data, unsigned long long size) {
    const HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    bool fine = true;
    for (unsigned long long at = 0; fine && at < size;) {
        DWORD done = 0;
        fine = WriteFile(file, static_cast<const char *>(data) + at, DWORD(min(size - at, 1ull << 26)), &done, nullptr) && done;
        at += done;
    }
    return CloseHandle(file) && fine;
}

static void wipe(const wstring &folder) {
    WIN32_FIND_DATAW one;
    const HANDLE list = FindFirstFileW((folder + L"\\*").c_str(), &one);
    if (list == INVALID_HANDLE_VALUE) return;
    do {
        const wstring name = one.cFileName;
        if (name == L"." || name == L"..") continue;
        const auto path = folder + L"\\" + name;
        // 碰到链接只删链接，不进去
        if ((one.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && !(one.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) wipe(path);
        else if (one.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) RemoveDirectoryW(path.c_str());
        else DeleteFileW(path.c_str());
    } while (FindNextFileW(list, &one));
    FindClose(list);
    RemoveDirectoryW(folder.c_str());
}

// app-info.json 里的版本号，变成能比大小的数
static unsigned long long versionOf(const std::string &text) {
    auto at = text.find("\"version\"");
    if (at == std::string::npos || (at = text.find('"', text.find(':', at))) == std::string::npos) return 0;
    unsigned long long out = 0;
    int parts = 0;
    unsigned long long now = 0;
    for (++at; at < text.size() && parts < 3; ++at) {
        if (isdigit(static_cast<unsigned char>(text[at]))) now = now * 10 + unsigned(text[at] - '0');
        else { out = (out << 20) | (now & 0xfffff); now = 0; ++parts; if (text[at] != '.') break; }
    }
    while (parts++ < 3) out <<= 20;
    return out;
}

static int launch(const wstring &folder, const wchar_t *arguments) {
    STARTUPINFOW how{};
    how.cb = sizeof how;
    PROCESS_INFORMATION child{};
    const auto program = folder + L"\\Bili-Space.exe";
    wstring line = L"\"" + program + L"\" " + arguments;
    if (!CreateProcessW(program.c_str(), line.data(), nullptr, nullptr, TRUE, 0, nullptr, folder.c_str(), &how, &child)) return fail(L"打不开 Bili-Space，错误 " + std::to_wstring(GetLastError()));
    AllowSetForegroundWindow(child.dwProcessId);
    DWORD code = 0;
    // 自动测试要等它跑完
    if (GetEnvironmentVariableW(L"BILI_ONEFILE_DIR", nullptr, 0)) { WaitForSingleObject(child.hProcess, INFINITE); GetExitCodeProcess(child.hProcess, &code); }
    CloseHandle(child.hThread);
    CloseHandle(child.hProcess);
    return int(code);
}

struct Pack { const unsigned char *data = nullptr; unsigned long long size = 0; unsigned blocks = 0; const unsigned char *sum = nullptr; };

static std::atomic<int> progress{0};

// 解到 folder。回来的是原因，空的就是成了
static wstring unpack(const Pack &pack, const wstring &folder) {
    unsigned char sum[32];
    if (!sha(pack.data, size_t(pack.size), sum) || memcmp(sum, pack.sum, 32)) return L"文件不完整，请重新下载";
    struct Block { const unsigned char *data; unsigned long long full, packed; Bytes out; };
    std::vector<Block> blocks;
    for (unsigned long long at = 0; blocks.size() < pack.blocks;) {
        unsigned long long head[2];
        if (at + 16 > pack.size) return L"文件不完整，请重新下载";
        memcpy(head, pack.data + at, 16);
        at += 16;
        if (head[1] > pack.size - at || head[0] > 1ull << 28) return L"文件不完整，请重新下载";
        blocks.push_back({pack.data + at, head[0], head[1], {}});
        at += head[1];
    }
    // 几块同时解，快很多
    std::atomic<size_t> next{0};
    std::atomic<bool> bad{false};
    std::vector<std::thread> hands;
    for (unsigned i = 0; i < min(max(1u, std::thread::hardware_concurrency()), 6u); ++i)
        hands.emplace_back([&] {
            for (size_t n; !bad && (n = next++) < blocks.size();) {
                auto &block = blocks[n];
                DECOMPRESSOR_HANDLE engine = nullptr;
                SIZE_T got = 0;
                try { block.out.resize(size_t(block.full)); } catch (...) { bad = true; return; }
                if (!CreateDecompressor(COMPRESS_ALGORITHM_LZMS, nullptr, &engine) || !Decompress(engine, block.data, SIZE_T(block.packed), block.out.data(), SIZE_T(block.full), &got) || got != block.full) bad = true;
                if (engine) CloseDecompressor(engine);
                progress += int(60 / blocks.size());
            }
        });
    for (auto &hand : hands) hand.join();
    if (bad) return L"解不开，可能是内存不够或者文件不完整";
    Bytes all;
    unsigned long long total = 0;
    for (const auto &block : blocks) total += block.full;
    all.reserve(size_t(total));
    for (auto &block : blocks) { all.insert(all.end(), block.out.begin(), block.out.end()); Bytes().swap(block.out); }
    SHCreateDirectoryExW(nullptr, folder.c_str(), nullptr);
    for (size_t at = 0;;) {
        unsigned name = 0;
        unsigned long long size = 0;
        if (at + 4 > all.size()) return L"文件不完整，请重新下载";
        memcpy(&name, &all[at], 4);
        at += 4;
        if (!name) break;
        if (name > 1000 || at + name + 8 > all.size()) return L"文件不完整，请重新下载";
        auto path = wide(reinterpret_cast<const char *>(&all[at]), name);
        at += name;
        memcpy(&size, &all[at], 8);
        at += 8;
        if (size > all.size() - at || path.empty() || path.find(L"..") != wstring::npos || path.find(L':') != wstring::npos || path[0] == L'/' || path[0] == L'\\') return L"文件不完整，请重新下载";
        for (auto &c : path) if (c == L'/') c = L'\\';
        const auto target = folder + L"\\" + path;
        SHCreateDirectoryExW(nullptr, target.substr(0, target.find_last_of(L'\\')).c_str(), nullptr);
        if (!store(target, all.data() + at, size)) return L"写不进去，可能是硬盘满了，或者被杀毒软件拦了：\n" + target;
        at += size_t(size);
        progress = 60 + int(40 * at / all.size());
    }
    return {};
}

// 第一次打开要解几秒，给个小窗口看进度
static wstring withWindow(const Pack &pack, const wstring &folder) {
    wstring why;
    std::atomic<bool> done{false};
    std::thread work([&] { why = unpack(pack, folder); done = true; });
    HWND box = nullptr, bar = nullptr;
    if (!GetEnvironmentVariableW(L"BILI_ONEFILE_DIR", nullptr, 0)) {
        SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
        INITCOMMONCONTROLSEX kinds{sizeof kinds, ICC_PROGRESS_CLASS};
        InitCommonControlsEx(&kinds);
        WNDCLASSW kind{};
        kind.lpfnWndProc = [](HWND w, UINT m, WPARAM a, LPARAM b) -> LRESULT { return m == WM_CLOSE ? 0 : DefWindowProcW(w, m, a, b); };
        kind.hInstance = GetModuleHandleW(nullptr);
        kind.lpszClassName = L"BiliSpaceOnefile";
        kind.hbrBackground = reinterpret_cast<HBRUSH>(COLOR_WINDOW + 1);
        kind.hIcon = LoadIconW(kind.hInstance, MAKEINTRESOURCEW(1));
        kind.hCursor = LoadCursorW(nullptr, IDC_ARROW);
        RegisterClassW(&kind);
        const double k = GetDpiForSystem() / 96.;
        const int w = int(340 * k), h = int(120 * k);
        box = CreateWindowExW(0, kind.lpszClassName, title, WS_OVERLAPPED | WS_CAPTION, (GetSystemMetrics(SM_CXSCREEN) - w) / 2, (GetSystemMetrics(SM_CYSCREEN) - h) / 2, w, h, nullptr, nullptr, kind.hInstance, nullptr);
        const HWND words = CreateWindowExW(0, L"STATIC", L"第一次打开，正在准备…", WS_CHILD | WS_VISIBLE, int(20 * k), int(14 * k), int(290 * k), int(22 * k), box, nullptr, kind.hInstance, nullptr);
        bar = CreateWindowExW(0, PROGRESS_CLASSW, nullptr, WS_CHILD | WS_VISIBLE, int(20 * k), int(44 * k), int(286 * k), int(10 * k), box, nullptr, kind.hInstance, nullptr);
        SendMessageW(words, WM_SETFONT, reinterpret_cast<WPARAM>(CreateFontW(-int(13 * k), 0, 0, 0, 400, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Microsoft YaHei UI")), TRUE);
        ShowWindow(box, SW_SHOW);
    }
    while (!done) {
        MSG message;
        while (PeekMessageW(&message, nullptr, 0, 0, PM_REMOVE)) { TranslateMessage(&message); DispatchMessageW(&message); }
        if (bar) SendMessageW(bar, PBM_SETPOS, WPARAM(progress.load()), 0);
        MsgWaitForMultipleObjects(0, nullptr, FALSE, 40, QS_ALLINPUT);
    }
    work.join();
    if (box) DestroyWindow(box);
    return why;
}

// 关掉从这个文件夹里开的软件。先请它自己退（新版本会听，东西都存好），六秒还没退就直接结束
static void retire(const wstring &folder) {
    std::vector<HANDLE> alive;
    PROCESSENTRY32W one{sizeof one};
    const HANDLE all = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    for (BOOL more = Process32FirstW(all, &one); more; more = Process32NextW(all, &one)) {
        const HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_TERMINATE | SYNCHRONIZE, FALSE, one.th32ProcessID);
        if (!process) continue;
        wchar_t path[32768];
        DWORD size = 32768;
        const auto inside = folder + L"\\";
        if (!QueryFullProcessImageNameW(process, 0, path, &size) || size <= inside.size() || CompareStringOrdinal(path, int(inside.size()), inside.c_str(), int(inside.size()), TRUE) != CSTR_EQUAL) { CloseHandle(process); continue; }
        if (const HANDLE ask = OpenEventW(EVENT_MODIFY_STATE, FALSE, (L"BiliSpaceNative.Quit." + std::to_wstring(one.th32ProcessID)).c_str())) {
            SetEvent(ask);
            CloseHandle(ask);
            WaitForSingleObject(process, 6000);
        }
        alive.push_back(process);
    }
    CloseHandle(all);
    for (const HANDLE process : alive) {
        if (WaitForSingleObject(process, 0) == WAIT_TIMEOUT) { TerminateProcess(process, 0); WaitForSingleObject(process, 3000); }
        CloseHandle(process);
    }
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR arguments, int) {
    wchar_t self[32768], base[32768];
    GetModuleFileNameW(nullptr, self, 32768);
    const HANDLE file = CreateFileW(self, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    LARGE_INTEGER size{};
    if (file == INVALID_HANDLE_VALUE || !GetFileSizeEx(file, &size)) return fail(L"读不了自己的文件");
    const HANDLE map = CreateFileMappingW(file, nullptr, PAGE_READONLY, 0, 0, nullptr);
    const auto *all = map ? static_cast<const unsigned char *>(MapViewOfFile(map, FILE_MAP_READ, 0, 0, 0)) : nullptr;
    if (!all || size.QuadPart < 64) return fail(L"读不了自己的文件");
    const auto *foot = all + size.QuadPart - 64;
    Pack pack;
    unsigned long long from = 0;
    memcpy(&from, foot + 8, 8);
    memcpy(&pack.size, foot + 16, 8);
    memcpy(&pack.blocks, foot + 56, 4);
    pack.sum = foot + 24;
    if (memcmp(foot, mark, 8) || from + pack.size + 64 != static_cast<unsigned long long>(size.QuadPart) || !pack.blocks || pack.blocks > 64) return fail(L"文件不完整，请重新下载");
    pack.data = all + from;

    if (!GetEnvironmentVariableW(L"BILI_ONEFILE_DIR", base, 32768) && !GetEnvironmentVariableW(L"LOCALAPPDATA", base, 32768)) return fail(L"找不到 LOCALAPPDATA 文件夹");
    const auto home = wstring(base) + L"\\Bili-Space", folder = home + L"\\app", fresh = home + L"\\app.new", old = home + L"\\app.old";
    // 两个一起点开时，后一个等前一个解完
    const HANDLE turn = CreateMutexW(nullptr, FALSE, L"Local\\BiliSpaceOnefile");
    if (turn) WaitForSingleObject(turn, 120000);
    const auto ready = there(folder + L"\\Bili-Space.exe");
    const std::string mine(reinterpret_cast<const char *>(pack.sum), 32);
    // 是同一份就直接开；软件自己更新过、里面的比这份新，也直接开。这份的版本写在打包时的 app.version 里，跟在校验值后面
    const auto note = slurp(folder + L"\\onefile.id");
    wchar_t own[64]{};
    LoadStringW(nullptr, 1, own, 64);
    std::string ownText = "\"version\":\"";
    for (const wchar_t *c = own; *c; ++c) ownText += char(*c);
    ownText += '"';
    if (!ready || (note != mine && versionOf(slurp(folder + L"\\assets\\app-info.json")) <= versionOf(ownText))) {
        wipe(fresh);
        wipe(old);
        const auto why = withWindow(pack, fresh);
        if (!why.empty()) { wipe(fresh); return fail(why); }
        store(fresh + L"\\onefile.id", mine.data(), mine.size());
        // 点了右上角关闭其实是缩在托盘里，用户多半不知道。旧的开着文件夹照样挪得走，但新的一打开就会把窗口让给它，
        // 看到的还是旧的。所以不管挪不挪得动，都先关掉它再换
        if (ready) retire(folder);
        bool moved = !ready || MoveFileW(folder.c_str(), old.c_str());
        for (int i = 0; !moved && i < 20; ++i) { Sleep(100); moved = MoveFileW(folder.c_str(), old.c_str()); }
        // 还是挪不动（别的程序占着），先开旧的，下次再换
        if (!moved) { wipe(fresh); if (turn) ReleaseMutex(turn); return launch(folder, arguments); }
        if (!MoveFileW(fresh.c_str(), folder.c_str())) { if (ready) MoveFileW(old.c_str(), folder.c_str()); return fail(L"放不进 " + folder); }
        wipe(old);
    }
    if (turn) { ReleaseMutex(turn); CloseHandle(turn); }
    UnmapViewOfFile(all);
    CloseHandle(map);
    CloseHandle(file);
    return launch(folder, arguments);
}
