#pragma once
#include <QSize>
#include <QtGlobal>
#include <memory>

#ifdef Q_OS_WIN
struct ID3D11Device;
struct ID3D11Texture2D;

// libmpv 只会往 OpenGL 里画，界面用的是 D3D11。有两条路让两边用同一块显存，不用拷来拷去：
// 一条是 ANGLE（旁边有 libEGL.dll 时）：它把 OpenGL 翻成 D3D11，不用叫醒显卡的 OpenGL 驱动，
// 解码也直接用 D3D11，画面从头到尾都在显存里，不用再带上 CUDA。省下几百 MB。
// 另一条是显卡驱动自带的共享功能（WGL_NV_DX_interop），前一条走不通时用。
// 所有函数都要在 Qt 的渲染线程上调用。
class GlBridge {
public:
    // 显卡驱动不支持时返回空
    static std::unique_ptr<GlBridge> open(ID3D11Device *device);
    ~GlBridge();

    void *resolve(const char *name) const;
    // 走的是不是 ANGLE
    bool direct() const { return bool(m_egl); }
    // deep：10 位的，放 HDR 画面
    bool resize(QSize size, bool deep = false);
    ID3D11Texture2D *texture() const { return m_texture; }
    // 开始画，返回帧缓冲编号；0 表示失败
    unsigned begin();
    void end();
    // 用完把环境让出来，不影响别人
    struct Current {
        explicit Current(const GlBridge &bridge);
        ~Current();
        const GlBridge *m_bridge = nullptr;
    };

private:
    GlBridge() = default;
    void drop();
    struct Egl;
    std::unique_ptr<Egl> m_egl;
    static std::unique_ptr<GlBridge> openEgl(ID3D11Device *device);
    struct Calls;
    std::unique_ptr<Calls> m_calls;
    void *m_window = nullptr, *m_dc = nullptr, *m_context = nullptr, *m_library = nullptr, *m_shared = nullptr, *m_object = nullptr;
    ID3D11Device *m_device = nullptr;
    ID3D11Texture2D *m_texture = nullptr;
    unsigned m_frame = 0, m_name = 0;
    QSize m_size;
    bool m_deep = false;
};
#else
class QOpenGLFramebufferObject;
class QQuickWindow;

// Mac 和 Linux 上界面自己就是用 OpenGL 画的，libmpv 直接画进界面那一套环境里的一张贴图，不用搬。
// 所有函数都要在 Qt 的渲染线程上、它的环境开着的时候调用
class GlBridge {
public:
    // 界面没用 OpenGL 时返回空
    static std::unique_ptr<GlBridge> open(QQuickWindow *window);
    ~GlBridge();
    void *resolve(const char *name) const;
    bool resize(QSize size, bool deep = false);
    // 贴图编号
    unsigned texture() const;
    unsigned begin();
    void end();
    // 用完把 OpenGL 的各种状态摆回 Qt 要的样子
    struct Current {
        explicit Current(const GlBridge &bridge);
        ~Current();
    };

private:
    GlBridge() = default;
    std::unique_ptr<QOpenGLFramebufferObject> m_sheet;
    QQuickWindow *m_window = nullptr;
    QSize m_size;
    bool m_deep = false;
};
#endif
