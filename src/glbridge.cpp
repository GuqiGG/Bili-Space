#include "glbridge.h"

#include <QtGlobal>

#ifdef Q_OS_WIN
#include <windows.h>
#include <d3d11.h>
#include <GL/gl.h>
#include <d3d11_4.h>
#include <dxgi1_2.h>
#include <QCoreApplication>
#include <QDir>
#include <wrl/client.h>
using Microsoft::WRL::ComPtr;

static constexpr GLenum FRAMEBUFFER = 0x8D40, COLOR0 = 0x8CE0, COMPLETE = 0x8CD5, WRITE_DISCARD = 2;

// ---- ANGLE 这条路。界面和它各用各的 D3D11 设备，画面放在两边共享的一张里，先后用栅栏排好
struct GlBridge::Egl {
    using Any = void *;
    HMODULE egl = nullptr, gles = nullptr;
    Any display = nullptr, context = nullptr, image = nullptr, maker = nullptr;
    Any(WINAPI *proc)(const char *) = nullptr;
    unsigned(WINAPI *current)(Any, Any, Any, Any) = nullptr;
    Any(WINAPI *createImage)(Any, Any, unsigned, Any, const int *) = nullptr;
    unsigned(WINAPI *destroyImage)(Any, Any) = nullptr;
    unsigned(WINAPI *destroyContext)(Any, Any) = nullptr;
    unsigned(WINAPI *terminate)(Any) = nullptr;
    unsigned(WINAPI *release)(Any) = nullptr;
    void(WINAPI *target)(unsigned, Any) = nullptr;
    void(WINAPI *genTextures)(int, unsigned *) = nullptr;
    void(WINAPI *deleteTextures)(int, const unsigned *) = nullptr;
    void(WINAPI *bindTexture)(unsigned, unsigned) = nullptr;
    void(WINAPI *genFrames)(int, unsigned *) = nullptr;
    void(WINAPI *deleteFrames)(int, const unsigned *) = nullptr;
    void(WINAPI *bindFrame)(unsigned, unsigned) = nullptr;
    void(WINAPI *attach)(unsigned, unsigned, unsigned, unsigned, int) = nullptr;
    unsigned(WINAPI *check)(unsigned) = nullptr;
    void(WINAPI *clearColor)(float, float, float, float) = nullptr;
    void(WINAPI *clear)(unsigned) = nullptr;
    void(WINAPI *flush)() = nullptr;
    ComPtr<ID3D11Device5> mine, theirs;
    ComPtr<ID3D11DeviceContext4> mineNow, theirsNow;
    ComPtr<ID3D11Texture2D> sheet;
    // 我画完了；他用完了
    ComPtr<ID3D11Fence> drawnMine, drawnTheirs, seenMine, seenTheirs;
    UINT64 drawn = 0, seen = 0;
};

std::unique_ptr<GlBridge> GlBridge::openEgl(ID3D11Device *device) {
    static const auto folder = qEnvironmentVariable("BILI_ANGLE", QCoreApplication::applicationDirPath());
    const auto load = [](const char *name) { return LoadLibraryExW(reinterpret_cast<LPCWSTR>(QDir::toNativeSeparators(folder + "/" + name).utf16()), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH); };
    std::unique_ptr<GlBridge> self(new GlBridge);
    self->m_egl = std::make_unique<Egl>();
    auto &e = *self->m_egl;
    e.gles = load("libGLESv2.dll");
    e.egl = load("libEGL.dll");
    if (!e.egl || !e.gles) return nullptr;
    e.proc = reinterpret_cast<decltype(e.proc)>(GetProcAddress(e.egl, "eglGetProcAddress"));
    if (!e.proc) return nullptr;
    bool ok = true;
    const auto find = [&](auto &into, const char *name) { ok = (into = reinterpret_cast<std::remove_reference_t<decltype(into)>>(self->resolve(name))) && ok; };
    unsigned(WINAPI *initialize)(Egl::Any, int *, int *) = nullptr;
    unsigned(WINAPI *choose)(Egl::Any, const int *, Egl::Any *, int, int *) = nullptr;
    unsigned(WINAPI *bindApi)(unsigned) = nullptr;
    Egl::Any(WINAPI *platform)(unsigned, Egl::Any, const int *) = nullptr;
    Egl::Any(WINAPI *wrap)(int, void *, const intptr_t *) = nullptr;
    Egl::Any(WINAPI *createContext)(Egl::Any, Egl::Any, Egl::Any, const int *) = nullptr;
    find(initialize, "eglInitialize"); find(choose, "eglChooseConfig"); find(bindApi, "eglBindAPI"); find(platform, "eglGetPlatformDisplayEXT"); find(wrap, "eglCreateDeviceANGLE"); find(createContext, "eglCreateContext");
    find(e.release, "eglReleaseDeviceANGLE"); find(e.current, "eglMakeCurrent"); find(e.createImage, "eglCreateImageKHR"); find(e.destroyImage, "eglDestroyImageKHR"); find(e.destroyContext, "eglDestroyContext"); find(e.terminate, "eglTerminate");
    find(e.target, "glEGLImageTargetTexture2DOES"); find(e.genTextures, "glGenTextures"); find(e.deleteTextures, "glDeleteTextures"); find(e.bindTexture, "glBindTexture"); find(e.genFrames, "glGenFramebuffers"); find(e.deleteFrames, "glDeleteFramebuffers");
    find(e.bindFrame, "glBindFramebuffer"); find(e.attach, "glFramebufferTexture2D"); find(e.check, "glCheckFramebufferStatus"); find(e.clearColor, "glClearColor"); find(e.clear, "glClear"); find(e.flush, "glFlush");
    if (!ok) return nullptr;

    // 同一块显卡上另开一个设备，带解码功能
    ComPtr<IDXGIDevice> card;
    ComPtr<IDXGIAdapter> adapter;
    ComPtr<ID3D11Device> fresh;
    if (FAILED(device->QueryInterface(IID_PPV_ARGS(&card))) || FAILED(card->GetAdapter(&adapter))) return nullptr;
    const D3D_FEATURE_LEVEL level = D3D_FEATURE_LEVEL_11_0;
    if (FAILED(D3D11CreateDevice(adapter.Get(), D3D_DRIVER_TYPE_UNKNOWN, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT | D3D11_CREATE_DEVICE_VIDEO_SUPPORT, &level, 1, D3D11_SDK_VERSION, &fresh, nullptr, nullptr))) return nullptr;
    ComPtr<ID3D11DeviceContext> a, b;
    if (FAILED(fresh.As(&e.mine)) || FAILED(device->QueryInterface(IID_PPV_ARGS(&e.theirs)))) return nullptr;
    e.mine->GetImmediateContext(&a);
    e.theirs->GetImmediateContext(&b);
    if (FAILED(a.As(&e.mineNow)) || FAILED(b.As(&e.theirsNow))) return nullptr;
    // 解码的线程也会用它
    if (ComPtr<ID3D11Multithread> guard; SUCCEEDED(a.As(&guard))) guard->SetMultithreadProtected(TRUE);
    const auto fence = [&](ComPtr<ID3D11Fence> &here, ComPtr<ID3D11Fence> &there) {
        HANDLE handle = nullptr;
        if (FAILED(e.mine->CreateFence(0, D3D11_FENCE_FLAG_SHARED, IID_PPV_ARGS(&here))) || FAILED(here->CreateSharedHandle(nullptr, GENERIC_ALL, nullptr, &handle))) return false;
        const bool good = SUCCEEDED(e.theirs->OpenSharedFence(handle, IID_PPV_ARGS(&there)));
        CloseHandle(handle);
        return good;
    };
    if (!fence(e.drawnMine, e.drawnTheirs) || !fence(e.seenMine, e.seenTheirs)) return nullptr;

    e.maker = wrap(0x33A1 /* EGL_D3D11_DEVICE_ANGLE */, fresh.Get(), nullptr);
    if (!e.maker) return nullptr;
    e.display = platform(0x313F /* EGL_PLATFORM_DEVICE_EXT */, e.maker, nullptr);
    if (!e.display || !initialize(e.display, nullptr, nullptr)) return nullptr;
    bindApi(0x30A0);
    const int want[]{0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, 0x3040, 0x40, 0x3038};
    Egl::Any config = nullptr;
    int count = 0;
    if (!choose(e.display, want, &config, 1, &count) || !count) return nullptr;
    const int version[]{0x3098, 3, 0x3038};
    e.context = createContext(e.display, config, nullptr, version);
    if (!e.context || !e.current(e.display, nullptr, nullptr, e.context)) return nullptr;
    e.current(e.display, nullptr, nullptr, nullptr);
    self->m_device = device;
    device->AddRef();
    return self;
}

using Create = HGLRC(WINAPI *)(HDC, HGLRC, const int *);
struct GlBridge::Calls {
    HANDLE(WINAPI *open)(void *) = nullptr;
    BOOL(WINAPI *close)(HANDLE) = nullptr;
    HANDLE(WINAPI *join)(HANDLE, void *, GLuint, GLenum, GLenum) = nullptr;
    BOOL(WINAPI *part)(HANDLE, HANDLE) = nullptr;
    BOOL(WINAPI *lock)(HANDLE, GLint, HANDLE *) = nullptr;
    BOOL(WINAPI *unlock)(HANDLE, GLint, HANDLE *) = nullptr;
    void(APIENTRY *genFrames)(GLsizei, GLuint *) = nullptr;
    void(APIENTRY *deleteFrames)(GLsizei, const GLuint *) = nullptr;
    void(APIENTRY *bindFrame)(GLenum, GLuint) = nullptr;
    void(APIENTRY *attach)(GLenum, GLenum, GLenum, GLuint, GLint) = nullptr;
    GLenum(APIENTRY *check)(GLenum) = nullptr;
};


GlBridge::Current::Current(const GlBridge &bridge) : m_bridge(&bridge) {
    if (bridge.m_egl) bridge.m_egl->current(bridge.m_egl->display, nullptr, nullptr, bridge.m_egl->context); else wglMakeCurrent(HDC(bridge.m_dc), HGLRC(bridge.m_context));
}
GlBridge::Current::~Current() {
    if (m_bridge->m_egl) m_bridge->m_egl->current(m_bridge->m_egl->display, nullptr, nullptr, nullptr); else wglMakeCurrent(nullptr, nullptr);
}

void *GlBridge::resolve(const char *name) const {
    if (m_egl) {
        if (auto *found = reinterpret_cast<void *>(GetProcAddress(m_egl->egl, name))) return found;
        if (auto *found = m_egl->proc(name)) return found;
        return reinterpret_cast<void *>(GetProcAddress(m_egl->gles, name));
    }
    const auto found = reinterpret_cast<void *>(wglGetProcAddress(name));
    // 老函数要从系统的 opengl32 里找
    const auto value = reinterpret_cast<intptr_t>(found);
    return value > 3 || value < -1 ? found : reinterpret_cast<void *>(GetProcAddress(HMODULE(m_library), name));
}

std::unique_ptr<GlBridge> GlBridge::open(ID3D11Device *device) {
    if (auto direct = openEgl(device)) return direct;
    std::unique_ptr<GlBridge> self(new GlBridge);
    self->m_library = GetModuleHandleW(L"opengl32");
    self->m_window = CreateWindowExW(0, L"STATIC", L"", WS_POPUP, 0, 0, 1, 1, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
    if (!self->m_window) return nullptr;
    const auto dc = GetDC(HWND(self->m_window));
    self->m_dc = dc;
    PIXELFORMATDESCRIPTOR format{};
    format.nSize = sizeof format;
    format.nVersion = 1;
    format.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
    format.cColorBits = 32;
    if (!SetPixelFormat(dc, ChoosePixelFormat(dc, &format), &format)) return nullptr;
    // 先开一个旧式环境，才能拿到开新式环境的函数
    const auto old = wglCreateContext(dc);
    if (!old || !wglMakeCurrent(dc, old)) return nullptr;
    const auto create = reinterpret_cast<Create>(wglGetProcAddress("wglCreateContextAttribsARB"));
    const int wanted[]{0x2091, 3, 0x2092, 3, 0x9126, 1, 0};
    self->m_context = create ? create(dc, nullptr, wanted) : nullptr;
    wglMakeCurrent(nullptr, nullptr);
    wglDeleteContext(old);
    if (!self->m_context) return nullptr;

    const Current current(*self);
    self->m_calls = std::make_unique<Calls>();
    auto &call = *self->m_calls;
    bool ok = true;
    const auto find = [&](auto &into, const char *name) { ok = (into = reinterpret_cast<std::remove_reference_t<decltype(into)>>(self->resolve(name))) && ok; };
    find(call.open, "wglDXOpenDeviceNV");
    find(call.close, "wglDXCloseDeviceNV");
    find(call.join, "wglDXRegisterObjectNV");
    find(call.part, "wglDXUnregisterObjectNV");
    find(call.lock, "wglDXLockObjectsNV");
    find(call.unlock, "wglDXUnlockObjectsNV");
    find(call.genFrames, "glGenFramebuffers");
    find(call.deleteFrames, "glDeleteFramebuffers");
    find(call.bindFrame, "glBindFramebuffer");
    find(call.attach, "glFramebufferTexture2D");
    find(call.check, "glCheckFramebufferStatus");
    if (!ok) return nullptr;
    self->m_shared = call.open(device);
    if (!self->m_shared) return nullptr;
    self->m_device = device;
    device->AddRef();
    return self;
}

void GlBridge::drop() {
    if (m_egl) {
        auto &e = *m_egl;
        if (m_frame) e.deleteFrames(1, &m_frame);
        if (m_name) e.deleteTextures(1, &m_name);
        if (e.image) e.destroyImage(e.display, e.image);
        if (m_texture) m_texture->Release();
        e.sheet.Reset();
        e.image = nullptr;
        m_texture = nullptr;
        m_frame = m_name = 0;
        return;
    }
    if (m_object) m_calls->part(m_shared, m_object);
    if (m_frame) m_calls->deleteFrames(1, &m_frame);
    if (m_name) glDeleteTextures(1, &m_name);
    if (m_texture) m_texture->Release();
    m_object = nullptr;
    m_texture = nullptr;
    m_frame = m_name = 0;
}

GlBridge::~GlBridge() {
    if (m_egl) {
        auto &e = *m_egl;
        if (e.context) {
            { const Current current(*this); drop(); }
            e.destroyContext(e.display, e.context);
        }
        if (e.display) e.terminate(e.display);
        if (e.maker) e.release(e.maker);
        if (m_device) m_device->Release();
        return;
    }
    if (m_context) {
        const Current current(*this);
        if (m_calls) drop();
        if (m_shared) m_calls->close(m_shared);
    }
    if (m_context) wglDeleteContext(HGLRC(m_context));
    if (m_dc) ReleaseDC(HWND(m_window), HDC(m_dc));
    if (m_window) DestroyWindow(HWND(m_window));
    if (m_device) m_device->Release();
}

bool GlBridge::resize(QSize size, bool deep) {
    if (size == m_size && deep == m_deep && (m_object || m_texture)) return true;
    drop();
    m_size = size;
    m_deep = deep;
    if (m_egl) {
        auto &e = *m_egl;
        D3D11_TEXTURE2D_DESC shape{};
        shape.Width = UINT(size.width());
        shape.Height = UINT(size.height());
        shape.MipLevels = shape.ArraySize = shape.SampleDesc.Count = 1;
        shape.Format = deep ? DXGI_FORMAT_R10G10B10A2_UNORM : DXGI_FORMAT_R8G8B8A8_UNORM;
        shape.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
        shape.MiscFlags = D3D11_RESOURCE_MISC_SHARED | D3D11_RESOURCE_MISC_SHARED_NTHANDLE;
        if (FAILED(e.mine->CreateTexture2D(&shape, nullptr, &e.sheet))) return false;
        ComPtr<IDXGIResource1> share;
        HANDLE handle = nullptr;
        if (FAILED(e.sheet.As(&share)) || FAILED(share->CreateSharedHandle(nullptr, DXGI_SHARED_RESOURCE_READ | DXGI_SHARED_RESOURCE_WRITE, nullptr, &handle))) return false;
        const bool opened = SUCCEEDED(e.theirs->OpenSharedResource1(handle, IID_PPV_ARGS(&m_texture)));
        CloseHandle(handle);
        if (!opened) return false;
        const int none[]{0x3038};
        e.image = e.createImage(e.display, nullptr, 0x3484 /* EGL_D3D11_TEXTURE_ANGLE */, e.sheet.Get(), none);
        if (!e.image) return false;
        e.genTextures(1, &m_name);
        e.bindTexture(0x0DE1, m_name);
        e.target(0x0DE1, e.image);
        e.genFrames(1, &m_frame);
        e.bindFrame(FRAMEBUFFER, m_frame);
        e.attach(FRAMEBUFFER, COLOR0, 0x0DE1, m_name, 0);
        const bool ready = e.check(FRAMEBUFFER) == COMPLETE;
        e.clearColor(0, 0, 0, 1);
        e.clear(0x4000);
        e.bindFrame(FRAMEBUFFER, 0);
        e.bindTexture(0x0DE1, 0);
        e.flush();
        return ready;
    }
    D3D11_TEXTURE2D_DESC shape{};
    shape.Width = UINT(size.width());
    shape.Height = UINT(size.height());
    shape.MipLevels = shape.ArraySize = shape.SampleDesc.Count = 1;
    shape.Format = deep ? DXGI_FORMAT_R10G10B10A2_UNORM : DXGI_FORMAT_R8G8B8A8_UNORM;
    shape.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
    if (FAILED(m_device->CreateTexture2D(&shape, nullptr, &m_texture))) return false;
    glGenTextures(1, &m_name);
    m_object = m_calls->join(m_shared, m_texture, m_name, GL_TEXTURE_2D, WRITE_DISCARD);
    if (!m_object) return false;
    m_calls->genFrames(1, &m_frame);
    if (!m_calls->lock(m_shared, 1, &m_object)) return false;
    m_calls->bindFrame(FRAMEBUFFER, m_frame);
    m_calls->attach(FRAMEBUFFER, COLOR0, GL_TEXTURE_2D, m_name, 0);
    const bool ready = m_calls->check(FRAMEBUFFER) == COMPLETE;
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    m_calls->bindFrame(FRAMEBUFFER, 0);
    m_calls->unlock(m_shared, 1, &m_object);
    return ready;
}

unsigned GlBridge::begin() {
    if (m_egl) {
        // 等界面把上一张用完再往里画
        auto &e = *m_egl;
        e.theirsNow->Signal(e.seenTheirs.Get(), ++e.seen);
        e.mineNow->Wait(e.seenMine.Get(), e.seen);
        return m_frame;
    }
    return m_object && m_calls->lock(m_shared, 1, &m_object) ? m_frame : 0;
}
void GlBridge::end() {
    if (m_egl) {
        auto &e = *m_egl;
        e.flush();
        e.mineNow->Signal(e.drawnMine.Get(), ++e.drawn);
        e.mineNow->Flush();
        e.theirsNow->Wait(e.drawnTheirs.Get(), e.drawn);
        return;
    }
    m_calls->unlock(m_shared, 1, &m_object);
}
#else
#include <QOpenGLContext>
#include <QOpenGLFramebufferObject>
#include <QOpenGLFunctions>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <rhi/qrhi.h>

GlBridge::Current::Current(const GlBridge &bridge) { if (auto *rhi = bridge.m_window->rhi()) rhi->makeThreadLocalNativeContextCurrent(); }
GlBridge::Current::~Current() { if (QOpenGLContext::currentContext()) QQuickOpenGLUtils::resetOpenGLState(); }

std::unique_ptr<GlBridge> GlBridge::open(QQuickWindow *window) {
    if (!window->rhi() || window->rendererInterface()->graphicsApi() != QSGRendererInterface::OpenGL || !window->rhi()->makeThreadLocalNativeContextCurrent() || !QOpenGLContext::currentContext()) return nullptr;
    std::unique_ptr<GlBridge> self(new GlBridge);
    self->m_window = window;
    return self;
}
GlBridge::~GlBridge() {
    if (m_sheet && m_window->rhi()) m_window->rhi()->makeThreadLocalNativeContextCurrent();
}
void *GlBridge::resolve(const char *name) const {
    auto *context = QOpenGLContext::currentContext();
    return context ? reinterpret_cast<void *>(context->getProcAddress(name)) : nullptr;
}
bool GlBridge::resize(QSize size, bool deep) {
    if (m_sheet && size == m_size && deep == m_deep) return true;
    m_size = size;
    m_deep = deep;
    QOpenGLFramebufferObjectFormat format;
    format.setInternalTextureFormat(deep ? 0x8059 /* GL_RGB10_A2 */ : 0x8058 /* GL_RGBA8 */);
    m_sheet = std::make_unique<QOpenGLFramebufferObject>(size, format);
    if (!m_sheet->isValid() || !m_sheet->bind()) return false;
    auto *gl = QOpenGLContext::currentContext()->functions();
    gl->glClearColor(0, 0, 0, 1);
    gl->glClear(GL_COLOR_BUFFER_BIT);
    m_sheet->release();
    return true;
}
unsigned GlBridge::texture() const { return m_sheet ? m_sheet->texture() : 0; }
unsigned GlBridge::begin() { return m_sheet ? m_sheet->handle() : 0; }
// 交给显卡就行，同一条队列里前后有序
void GlBridge::end() { if (auto *context = QOpenGLContext::currentContext()) context->functions()->glFlush(); }
#endif
