#include "preview.h"

#include <QQuickWindow>
#include <QSGImageNode>

#ifdef Q_OS_WIN
#include <QLibrary>
#include <windows.h>
#include <mfapi.h>
#include <mfmediaengine.h>
#include <wincodec.h>

template<class T> static void drop(T *&p) {
    if (p) p->Release();
    p = nullptr;
}

// 解码器的通知从别的线程来，这里都不用：每一帧自己去问它有没有新画面
class Preview::Notify : public IMFMediaEngineNotify {
public:
    STDMETHODIMP QueryInterface(REFIID id, void **out) override {
        if (id != __uuidof(IMFMediaEngineNotify) && id != __uuidof(IUnknown)) return *out = nullptr, E_NOINTERFACE;
        *out = static_cast<IMFMediaEngineNotify *>(this);
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return ULONG(InterlockedIncrement(&m_refs)); }
    STDMETHODIMP_(ULONG) Release() override {
        const auto left = InterlockedDecrement(&m_refs);
        if (!left) delete this;
        return ULONG(left);
    }
    STDMETHODIMP EventNotify(DWORD, DWORD_PTR, DWORD) override { return S_OK; }

private:
    virtual ~Notify() = default;
    LONG m_refs = 1;
};

// 有的 Windows（N 版）没有这套解码器，动态加载，没有就只看封面
static decltype(&MFCreateAttributes) startMedia() {
    static const auto create = [] {
        const auto start = reinterpret_cast<decltype(&MFStartup)>(QLibrary::resolve("mfplat", "MFStartup"));
        return start && SUCCEEDED(start(MF_VERSION, MFSTARTUP_LITE)) ? reinterpret_cast<decltype(&MFCreateAttributes)>(QLibrary::resolve("mfplat", "MFCreateAttributes")) : nullptr;
    }();
    return create;
}

void Preview::open() {
    const auto attributes = startMedia();
    if (!attributes) return;
    IMFMediaEngineClassFactory *factory = nullptr;
    IMFAttributes *options = nullptr;
    auto *notify = new Notify;
    if (SUCCEEDED(CoCreateInstance(CLSID_MFMediaEngineClassFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory))) && SUCCEEDED(attributes(&options, 2))) {
        options->SetUnknown(MF_MEDIA_ENGINE_CALLBACK, notify);
        options->SetUINT32(MF_MEDIA_ENGINE_VIDEO_OUTPUT_FORMAT, DXGI_FORMAT_B8G8R8A8_UNORM);
        factory->CreateInstance(0, options, &m_engine);
    }
    drop(options);
    drop(factory);
    notify->Release();
    if (!m_engine) return;
    m_engine->SetMuted(TRUE);
    m_engine->SetLoop(TRUE);
    m_engine->SetAutoPlay(TRUE);
    const auto address = SysAllocString(reinterpret_cast<const wchar_t *>(m_source.utf16()));
    m_engine->SetSource(address);
    SysFreeString(address);
    m_engine->Play();
    m_timer.start();
}

void Preview::close() {
    m_timer.stop();
    if (m_engine) m_engine->Shutdown();
    drop(m_engine);
    drop(m_bitmap);
    drop(m_wic);
    m_size = {};
}

void Preview::tick() {
    LONGLONG at = 0;
    if (!m_engine || m_engine->OnVideoStreamTick(&at) != S_OK) return;
    if (!m_bitmap) {
        DWORD w = 0, h = 0;
        if (FAILED(m_engine->GetNativeVideoSize(&w, &h)) || !w || !h) return;
        // 不用比显示的地方更大
        const auto dpr = window() ? window()->effectiveDevicePixelRatio() : 1.;
        const double k = qMin(1., width() * dpr / w);
        m_size = {qMax(2, int(w * k)), qMax(2, int(h * k))};
        if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&m_wic))) || FAILED(m_wic->CreateBitmap(UINT(m_size.width()), UINT(m_size.height()), GUID_WICPixelFormat32bppBGR, WICBitmapCacheOnDemand, &m_bitmap))) return close();
    }
    const RECT all{0, 0, m_size.width(), m_size.height()};
    const MFARGB black{0, 0, 0, 255};
    if (FAILED(m_engine->TransferVideoFrame(m_bitmap, nullptr, &all, &black))) return;
    if (m_frame.size() != m_size) m_frame = QImage(m_size, QImage::Format_RGB32);
    if (FAILED(m_bitmap->CopyPixels(nullptr, UINT(m_frame.bytesPerLine()), UINT(m_frame.sizeInBytes()), m_frame.bits()))) return;
    m_fresh = true;
    update();
    if (const int s = int(m_engine->GetCurrentTime()); s != m_seconds) { m_seconds = s; emit secondsChanged(); }
    if (!m_ready) { m_ready = true; emit readyChanged(); }
}
#else
void Preview::open() {}
void Preview::close() {}
void Preview::tick() {}
#endif

Preview::Preview(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    m_timer.setTimerType(Qt::PreciseTimer);
    m_timer.setInterval(15);
    connect(&m_timer, &QTimer::timeout, this, &Preview::tick);
}

Preview::~Preview() { close(); }

void Preview::setSource(const QString &source) {
    if (source == m_source) return;
    close();
    m_source = source;
    m_seconds = 0;
    m_frame = {};
    if (m_ready) { m_ready = false; emit readyChanged(); }
    emit sourceChanged();
    emit secondsChanged();
    update();
    // 只放网上的视频地址，不碰本地文件
    if (source.startsWith("https://") || source.startsWith("http://")) open();
}

QSGNode *Preview::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    auto *node = static_cast<QSGImageNode *>(old);
    if (m_frame.isNull()) {
        delete node;
        return nullptr;
    }
    if (!node) {
        node = window()->createImageNode();
        node->setOwnsTexture(true);
        node->setFiltering(QSGTexture::Linear);
        m_fresh = true;
    }
    if (m_fresh) node->setTexture(window()->createTextureFromImage(m_frame, QQuickWindow::TextureIsOpaque));
    m_fresh = false;
    node->setRect(boundingRect());
    return node;
}
