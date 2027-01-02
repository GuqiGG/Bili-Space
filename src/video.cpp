#ifndef NOMINMAX
#define NOMINMAX
#endif
#include "video.h"
#include "api.h"
#include "glbridge.h"
#include "hdr.h"
#include "mpvlib.h"
#include "net/relay.h"
#ifdef Q_OS_WIN
#include "frame/enhancer.h"
#endif

#include <QDir>
#include <QDebug>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <private/qquickwindow_p.h>
#include <QSGRendererInterface>
#include <QSGTexture>
#include <QTimer>
#include <atomic>
#include <cmath>
#include <utility>

#ifdef Q_OS_WIN
#include <d3d11.h>
#include <dxgi.h>
#else
#include <QGuiApplication>
class Enhancer {};
struct EnhanceWish {};
#endif

// libmpv 从它自己的线程喊人，这里转到界面线程
class VideoBell : public QObject {
    Q_OBJECT
public:
    std::atomic<bool> dirty = false;
    // 一份视频同时只能画在一个窗口里
    std::atomic<bool> taken = false;
    static void rang(void *self) { emit static_cast<VideoBell *>(self)->events(); }
    static void drew(void *self) {
        auto *bell = static_cast<VideoBell *>(self);
        if (!bell->dirty.exchange(true)) emit bell->frame();
    }
signals:
    void events();
    void frame();
    // 增强开起来了，或者开不了
    void boosted(std::shared_ptr<Enhancer> enhancer);
    void lost();
};

// 画视频用的一块。和 QSGImageNode 一样，只是多认得 HDR：进来的是 PQ，画出去是「扩展 sRGB」，见 shaders/pq.frag
class PaneShader : public QSGMaterialShader {
public:
    PaneShader() {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/pq.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/pq.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *now, QSGMaterial *before) override;
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture, QSGMaterial *now, QSGMaterial *before) override;
};
class PaneMaterial : public QSGMaterial {
public:
    PaneMaterial() { setFlag(NoBatching); }
    QSGTexture *texture = nullptr;
    // 0 是普通画面；HDR 时是普通白的尼特数
    float white = 0;
    QSGMaterialType *type() const override { static QSGMaterialType kind; return &kind; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new PaneShader; }
    int compare(const QSGMaterial *other) const override {
        const auto *it = static_cast<const PaneMaterial *>(other);
        if (texture != it->texture) return texture < it->texture ? -1 : 1;
        return white == it->white ? 0 : white < it->white ? -1 : 1;
    }
};
bool PaneShader::updateUniformData(RenderState &state, QSGMaterial *now, QSGMaterial *) {
    auto *bytes = state.uniformData()->data();
    if (state.isMatrixDirty()) { const auto matrix = state.combinedMatrix(); memcpy(bytes, matrix.constData(), 64); }
    const auto white = static_cast<PaneMaterial *>(now)->white;
    const float rest[]{state.opacity(), white > 0 ? 1.f : 0.f, white > 0 ? white : 1.f};
    memcpy(bytes + 64, rest, sizeof rest);
    return true;
}
void PaneShader::updateSampledImage(RenderState &state, int, QSGTexture **texture, QSGMaterial *now, QSGMaterial *) {
    auto *mine = static_cast<PaneMaterial *>(now)->texture;
    mine->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
    *texture = mine;
}
class Pane : public QSGGeometryNode {
public:
    Pane() : m_shape(QSGGeometry::defaultAttributes_TexturedPoint2D(), 4) {
        setGeometry(&m_shape);
        setMaterial(&m_paint);
    }
    void setTexture(QSGTexture *texture) {
        texture->setFiltering(QSGTexture::Linear);
        texture->setHorizontalWrapMode(QSGTexture::ClampToEdge);
        texture->setVerticalWrapMode(QSGTexture::ClampToEdge);
        m_paint.texture = texture;
        shape();
        markDirty(DirtyMaterial);
    }
    void setRect(const QRectF &rect) { if (rect != m_rect) { m_rect = rect; shape(); } }
    // 只画贴图的左边这么多，对比的时候用
    void setPart(qreal part) { if (part != m_part) { m_part = part; shape(); } }
    void setWhite(double white) { if (float(white) != m_paint.white) { m_paint.white = float(white); markDirty(DirtyMaterial); } }

private:
    void shape() {
        if (!m_paint.texture) return;
        auto from = m_paint.texture->normalizedTextureSubRect();
        from.setWidth(from.width() * m_part);
        QSGGeometry::updateTexturedRectGeometry(&m_shape, m_rect, from);
        markDirty(DirtyGeometry);
    }
    QSGGeometry m_shape;
    PaneMaterial m_paint;
    QRectF m_rect;
    qreal m_part = 1;
};

// 渲染线程这一边：每次界面要画之前，如果有新的一帧，就让 libmpv 画进共享的那块显存
class VideoNode : public QSGNode {
public:
    VideoNode(std::shared_ptr<mpv_handle> mpv, std::shared_ptr<VideoBell> bell, QQuickWindow *window) : m_mpv(std::move(mpv)), m_bell(std::move(bell)), m_window(window) {
        setFlag(UsePreprocess);
        m_bell->taken = true;
        m_bell->dirty = false;
        m_image = new Pane;
        m_image->setFlag(OwnedByParent);
        const auto api = Mpv::get();
#ifdef Q_OS_WIN
        const auto face = window->rendererInterface();
        const auto device = face->graphicsApi() == QSGRendererInterface::Direct3D11 ? static_cast<ID3D11Device *>(face->getResource(window, QSGRendererInterface::DeviceResource)) : nullptr;
        if (device) m_bridge = GlBridge::open(device);
        m_device = device;
#else
        m_bridge = GlBridge::open(window);
#endif
        if (m_bridge) {
            const GlBridge::Current current(*m_bridge);
            mpv_opengl_init_params gl{[](void *bridge, const char *name) { return static_cast<GlBridge *>(bridge)->resolve(name); }, m_bridge.get()};
            mpv_render_param display{};
#if defined(Q_OS_LINUX)
            // 告诉它画面在哪个桌面上，显卡解码才能不拷来拷去
            if (const auto *x = qGuiApp->nativeInterface<QNativeInterface::QX11Application>()) display = {MPV_RENDER_PARAM_X11_DISPLAY, x->display()};
#if QT_CONFIG(wayland)
            else if (const auto *w = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>()) display = {MPV_RENDER_PARAM_WL_DISPLAY, w->display()};
#endif
#endif
            mpv_render_param params[]{{MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)}, {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &gl}, display, {}};
            if (api->render_context_create(&m_render, m_mpv.get(), params) < 0) m_render = nullptr;
        }
        // 驱动不支持共享：让它画进内存再上传，慢一些但是能看
        if (!m_render) {
            m_bridge.reset();
            mpv_render_param params[]{{MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_SW)}, {}};
            if (api->render_context_create(&m_render, m_mpv.get(), params) < 0) m_render = nullptr;
        }
        if (m_render) api->render_context_set_update_callback(m_render, &VideoBell::drew, m_bell.get());
    }
    ~VideoNode() override {
        if (m_render) {
            const auto api = Mpv::get();
            api->render_context_set_update_callback(m_render, nullptr, nullptr);
            if (m_bridge) {
                const GlBridge::Current current(*m_bridge);
                api->render_context_free(m_render);
            } else api->render_context_free(m_render);
        }
#ifdef Q_OS_WIN
        if (m_enhancer) emit m_bell->boosted(nullptr);
        m_enhancer = nullptr;
        delete m_left;
#endif
        delete m_image;
        delete m_owned;
        m_bell->taken = false;
    }
    bool hardware() const { return m_bridge != nullptr; }

    // wish 是想要的增强，video 是片源的显示尺寸
    // white：0 是普通画面，不然是 HDR，数字是普通白的尼特数
    void place(const QRectF &rect, qreal dpr, const EnhanceWish &wish, QSize video, bool paused, qreal split, double delay, int reveal, double white) {
        m_delay = delay;
        const bool deep = white > 0 && m_bridge, turned = std::exchange(m_deep, deep) != deep;
        m_white = deep ? white : 0;
        // 换了几位的，旧画面还是旧的画法，等新的来了再一起换
        if (!turned) m_image->setWhite(m_white);
#ifdef Q_OS_WIN
        const bool want = (wish.super || wish.fill) && m_bridge && !video.isEmpty();
        if (!(wish == m_wish)) m_failed = false;
        m_wish = wish;
        if (want && !m_failed) {
            if (!m_enhancer) {
                m_enhancer = Enhancer::open(m_device, [bell = m_bell] { emit bell->frame(); });
                m_failed = !m_enhancer;
                if (m_failed) emit m_bell->lost();
                emit m_bell->boosted(m_enhancer);
            }
            if (m_enhancer) {
                // 只要视频本身，黑边由后面的底色露出来
                const QSizeF fit = QSizeF(video).scaled(rect.size(), Qt::KeepAspectRatio);
                const QRectF spot(rect.x() + (rect.width() - fit.width()) / 2, rect.y() + (rect.height() - fit.height()) / 2, fit.width(), fit.height());
                const auto even = [](double v) { return qMax(2, qRound(v / 2) * 2); };
                const QSize shown(even(fit.width() * dpr), even(fit.height() * dpr)), canvas = wish.super && video.height() <= qMax(1088, shown.height()) ? video : shown;
                m_enhancer->wish(wish, shown);
                m_enhancer->hold(paused);
                if (std::exchange(m_reveal, reveal) != reveal) m_enhancer->reveal();
                m_paused = paused;
                if (canvas != m_size || !m_boosted || turned) {
                    m_boosted = true;
                    m_size = canvas;
                    m_resized = true;
                    const GlBridge::Current current(*m_bridge);
                    if (!m_bridge->resize(canvas, deep)) return;
                    if (!m_sheet) show(lend(m_bridge->texture(), canvas));
                }
                m_image->setRect(spot);
                m_spot = spot;
                m_split = split;
                return;
            }
        }
        if (m_boosted) {
            // 关掉：先换回 libmpv 直接画的画面，再放掉那条线程
            m_boosted = false;
            m_size = {};
            m_sheet = nullptr;
            // 新画面接上以后再扔，show 里清
            compare(nullptr);
            m_retired = std::move(m_sheets);
            m_sheets.clear();
            m_enhancer = nullptr;
            emit m_bell->boosted(nullptr);
        }
#endif
        const QSize size(qMax(2, qRound(rect.width() * dpr)), qMax(2, qRound(rect.height() * dpr)));
        if (size != m_size || turned) {
            m_size = size;
            m_resized = true;
            if (m_bridge) {
                const GlBridge::Current current(*m_bridge);
                if (!m_bridge->resize(size, deep)) return;
                show(canvas(size));
            } else {
                m_memory = QImage(size, QImage::Format_RGB32);
                m_memory.fill(Qt::black);
                show(m_window->createTextureFromImage(m_memory, QQuickWindow::TextureIsOpaque));
            }
        }
        m_image->setRect(rect);
    }

    // 有新的一帧：说一声。画面被别的东西当贴图用的时候（礼物特效），不说那一层就不重画，停在第一帧
    void wake() { if (m_bell->dirty.load() && m_image->parent()) m_image->markDirty(DirtyMaterial); }

    void preprocess() override {
#ifdef Q_OS_WIN
        // 增强开着时，每次都问一下现在该显示哪张
        struct Later { VideoNode *self; ~Later() { self->present(); } } later{this};
#endif
        if (!m_render || m_size.isEmpty()) return;
        const bool fresh = m_bell->dirty.exchange(false);
        if (!fresh && !m_resized) return;
        const auto api = Mpv::get();
        int wait = 0;
        if (m_bridge) {
            const GlBridge::Current current(*m_bridge);
            const auto news = api->render_context_update(m_render);
            mpv_render_frame_info next{};
            if (m_boosted && (news & MPV_RENDER_UPDATE_FRAME)) api->render_context_get_info(m_render, {MPV_RENDER_PARAM_NEXT_FRAME_INFO, &next});
            const auto frame = m_bridge->begin();
            if (!frame) return;
            mpv_opengl_fbo target{int(frame), m_size.width(), m_size.height(), m_deep ? 0x8059 : 0x8058};
            mpv_render_param params[]{{MPV_RENDER_PARAM_OPENGL_FBO, &target}, {MPV_RENDER_PARAM_BLOCK_FOR_TARGET_TIME, &wait}, {}};
            api->render_context_render(m_render, params);
            m_bridge->end();
#ifdef Q_OS_WIN
            if (m_boosted) {
                const bool newer = (next.flags & MPV_RENDER_FRAME_INFO_PRESENT) && !(next.flags & MPV_RENDER_FRAME_INFO_REDRAW), still = !next.target_time;
                // 重画同一张：只有暂停着，或者还没画面可看的时候才要
                if (newer || (m_paused && m_resized) || !m_sheet) {
                    // 头文件说单位是微秒，实际给的是纳秒；差得离谱就按微秒算
                    const auto clock = api->get_time_ns(m_mpv.get());
                    const auto when = qAbs(next.target_time - clock) < 10'000'000'000 ? next.target_time : next.target_time * 1000;
                    m_enhancer->feed(m_bridge->texture(), m_size, Enhancer::now() + double(when - clock) / 1e9 + m_delay, still || !newer);
                }
            }
#endif
        } else {
            api->render_context_update(m_render);
            int size[]{m_size.width(), m_size.height()};
            size_t stride = size_t(m_memory.bytesPerLine());
            mpv_render_param params[]{{MPV_RENDER_PARAM_SW_SIZE, size}, {MPV_RENDER_PARAM_SW_FORMAT, const_cast<char *>("bgr0")}, {MPV_RENDER_PARAM_SW_STRIDE, &stride}, {MPV_RENDER_PARAM_SW_POINTER, m_memory.bits()}, {MPV_RENDER_PARAM_BLOCK_FOR_TARGET_TIME, &wait}, {}};
            api->render_context_render(m_render, params);
            show(m_window->createTextureFromImage(m_memory, QQuickWindow::TextureIsOpaque));
        }
        m_resized = false;
        m_image->markDirty(DirtyMaterial);
    }

private:
#ifdef Q_OS_WIN
    // libmpv 画的那张
    QSGTexture *canvas(QSize size) const { return lend(m_bridge->texture(), size); }
    // 把一张 D3D11 的画面借给界面用
    QSGTexture *lend(ID3D11Texture2D *picture, QSize size) const {
        D3D11_TEXTURE2D_DESC about{};
        picture->GetDesc(&about);
        if (about.Format == DXGI_FORMAT_R10G10B10A2_UNORM) return QQuickWindowPrivate::get(m_window)->createTextureFromNativeTexture(quint64(picture), 0, about.Format, size, {});
        return QNativeInterface::QSGD3D11Texture::fromNative(picture, m_window, size);
    }
#else
    QSGTexture *canvas(QSize size) const { return QNativeInterface::QSGOpenGLTexture::fromNative(m_bridge->texture(), m_window, size); }
#endif
    void show(QSGTexture *texture) {
        m_image->setTexture(texture);
        m_image->setWhite(m_white);
        if (!m_image->parent()) appendChildNode(m_image);
        delete std::exchange(m_owned, texture);
#ifdef Q_OS_WIN
        m_retired.clear();
#endif
    }
#ifdef Q_OS_WIN
    void present() {
        if (!m_boosted || !m_enhancer || m_failed) return;
        Enhancer::SheetPtr raw;
        const auto sheet = m_enhancer->pick(m_split > 0 ? &raw : nullptr);
        if (m_enhancer->broken()) {
            m_failed = true;
            emit m_bell->lost();
            emit m_bell->boosted(nullptr);
            return;
        }
        if (sheet && sheet != m_sheet) {
            m_image->setTexture(wrap(sheet));
            m_image->setWhite(sheet->deep ? m_white : 0);
            if (!m_image->parent()) appendChildNode(m_image);
            m_sheet = sheet;
        }
        compare(raw);
        m_image->markDirty(DirtyMaterial);
        // 补帧每次刷新都要换画面；只超分时有排着队的才接着画
        if ((m_wish.fill && !m_paused) || m_enhancer->pending()) emit m_bell->frame();
    }
    QSGTexture *wrap(const Enhancer::SheetPtr &sheet) {
        // 换过尺寸以后，旧画面不会再来了
        if (!m_sheets.count(sheet->id)) std::erase_if(m_sheets, [](const auto &one) { return one.second.second.expired(); });
        auto &mine = m_sheets[sheet->id];
        if (!mine.first) mine = {std::unique_ptr<QSGTexture>(lend(sheet->theirs.Get(), QSize(sheet->mine.w, sheet->mine.h))), sheet};
        return mine.first.get();
    }
    // 左右对比：左边一截盖上没增强过的画面
    void compare(const Enhancer::SheetPtr &raw) {
        if (!raw || m_split <= 0) {
            if (m_left) {
                removeChildNode(m_left);
                delete std::exchange(m_left, nullptr);
                m_raw = nullptr;
            }
            return;
        }
        const bool first = !m_left;
        if (first) {
            m_left = new Pane;
        }
        if (raw != m_raw) m_left->setTexture(wrap(raw));
        m_left->setWhite(raw->deep ? m_white : 0);
        m_raw = raw;
        m_left->setRect(QRectF(m_spot.topLeft(), QSizeF(m_spot.width() * m_split, m_spot.height())));
        m_left->setPart(m_split);
        if (first) appendChildNode(m_left);
    }
    Pane *m_left = nullptr;
    QRectF m_spot;
    qreal m_split = 0;
    std::shared_ptr<Enhancer> m_enhancer;
    Enhancer::SheetPtr m_sheet, m_raw;
    // 每张共享画面在界面这边的包装。增强的画面由这里管，不归 m_owned
    std::map<int, std::pair<std::unique_ptr<QSGTexture>, std::weak_ptr<Enhancer::Sheet>>> m_sheets, m_retired;
    EnhanceWish m_wish;
    bool m_failed = false, m_paused = false;
#endif
    bool m_boosted = false;
    double m_delay = 0;
    int m_reveal = 0;
#ifdef Q_OS_WIN
    ID3D11Device *m_device = nullptr;
#endif
    std::shared_ptr<mpv_handle> m_mpv;
    std::shared_ptr<VideoBell> m_bell;
    QQuickWindow *m_window;
    std::unique_ptr<GlBridge> m_bridge;
    mpv_render_context *m_render = nullptr;
    Pane *m_image;
    bool m_deep = false;
    double m_white = 0;
    QSGTexture *m_owned = nullptr;
    QImage m_memory;
    QSize m_size;
    bool m_resized = false;
};

// 网页的音量是线性的，libmpv 的是三次方；换算以后同样的数字一样响，200 就是两倍
static double loudness(double percent) { return 100 * std::cbrt(percent / 100); }

VideoView::VideoView(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    if (Hdr::here) connect(Hdr::here, &Hdr::changed, this, [this] { glow(); if (m_glow) update(); });
    m_report.setInterval(500);
    m_level.setInterval(100);
    connect(&m_level, &QTimer::timeout, this, &VideoView::level);
    connect(&m_report, &QTimer::timeout, this, [this] {
#ifdef Q_OS_WIN
        if (const auto enhancer = m_enhancer.lock()) {
            m_facts["enhance"] = enhancer->facts();
            emit factsChanged();
        }
#endif
    });
}

VideoView::~VideoView() {
    if (m_mpv) Mpv::get()->set_wakeup_callback(m_mpv.get(), nullptr, nullptr);
}

// 先量响度，再加减音量，最后压一压突然的大声。量在前面，不受后两步影响
static constexpr auto balancer = "@bal:lavfi=[astats=metadata=1:reset=1:measure_perchannel=none:measure_overall=RMS_level,volume=volume=0dB,acompressor=threshold=0.16:ratio=4:attack=3:release=250:knee=2.8]";

void VideoView::setBalanced(bool balanced) {
    if (balanced == m_balanced) return;
    m_balanced = balanced;
    m_energy = m_heard = m_gain = 0;
    if (m_mpv) Mpv::get()->set_property_string(m_mpv.get(), "af", balanced ? balancer : "");
    if (balanced) m_level.start(); else m_level.stop();
    emit balancedChanged();
}

// 响度是最近几秒没静音部分的平均，变大时跟得快，变小时跟得慢；目标和快慢都照旧版
void VideoView::level() {
    const double dt = qBound(0., m_listened.isValid() ? m_listened.restart() / 1000. : (m_listened.start(), 0.), .25);
    if (!m_mpv || !m_ready || m_paused || m_waiting || m_ended || m_seeking) return;
    char *text = nullptr;
    if (Mpv::get()->get_property(m_mpv.get(), "af-metadata/bal/by-key/lavfi.astats.Overall.RMS_level", MPV_FORMAT_STRING, &text) < 0 || !text) return;
    const double db = QByteArray(text).toDouble();
    Mpv::get()->free(text);
    const double square = std::isfinite(db) && db < 0 ? std::pow(10, db / 10) : 0;
    if (square >= 1e-5) {
        if (m_energy <= 0) { m_energy = square; m_heard = 0; }
        m_heard += dt;
        m_energy += (square - m_energy) * (1 - std::exp(-dt / (square > m_energy ? .8 : 4)));
    }
    if (m_heard <= .6) return;
    const double loud = std::sqrt(m_energy);
    if (loud < .003) return;
    const double want = qBound(-15., 20 * std::log10(.08 / loud), 12.), before = m_gain;
    m_gain += (want - m_gain) * (1 - std::exp(-dt / (want < m_gain ? .18 : 1.8)));
    if (qAbs(m_gain - before) > .005) command({"af-command", "bal", "volume", QString::number(m_gain, 'f', 2) + "dB"});
    m_facts["balance"] = m_gain;
}

bool VideoView::start() {
    if (m_mpv) return true;
    const auto api = Mpv::get();
    if (!api) return false;
    const auto handle = api->create();
    if (!handle) return false;
    const std::pair<const char *, const char *> options[]{
        {"config", "no"}, {"load-scripts", "no"}, {"ytdl", "no"}, {"osc", "no"}, {"terminal", "no"}, {"input-default-bindings", "no"},
        {"vo", "libmpv"}, {"hwdec", "auto"}, {"idle", "yes"}, {"keep-open", "yes"}, {"hr-seek", "yes"},
        {"sub-auto", "no"}, {"audio-file-auto", "no"}, {"cover-art-auto", "no"}, {"audio-client-name", "Bili-Space"}, {"volume-max", "200"},
        {"cache", "yes"}, {"demuxer-max-bytes", thrifty ? "48MiB" : "150MiB"}, {"demuxer-max-back-bytes", thrifty ? "16MiB" : "60MiB"}, {"demuxer-readahead-secs", "60"}, {"network-timeout", "15"},
        {"user-agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}, {"referrer", "https://www.bilibili.com/"}, {"stream-lavf-o", "reconnect=1,reconnect_streamed=1,reconnect_delay_max=4"},
    };
    for (const auto &[name, value] : options) api->set_option_string(handle, name, value);
    if (!shelf.isEmpty()) {
        QDir().mkpath(shelf);
        api->set_option_string(handle, "gpu-shader-cache", "yes");
        api->set_option_string(handle, "gpu-shader-cache-dir", QDir::toNativeSeparators(shelf).toUtf8().constData());
    }
    if (m_balanced) api->set_option_string(handle, "af", balancer);
    if (silent) {
        api->set_option_string(handle, "ao", "null");
        // 测内存时换解码方式和缓存大小
        if (const auto way = qgetenv("BILI_HWDEC"); !way.isEmpty()) api->set_option_string(handle, "hwdec", way.constData());
        if (const auto most = qgetenv("BILI_CACHE"); !most.isEmpty()) { api->set_option_string(handle, "demuxer-max-bytes", most.constData()); api->set_option_string(handle, "demuxer-max-back-bytes", "8MiB"); }
    }
    if (api->initialize(handle) < 0) {
        api->terminate_destroy(handle);
        return false;
    }
    Relay::get()->attach(api, handle);
    m_mpv = std::shared_ptr<mpv_handle>(handle, [api](mpv_handle *h) { api->terminate_destroy(h); });
    m_bell = std::shared_ptr<VideoBell>(new VideoBell, [](VideoBell *bell) { bell->deleteLater(); });
    connect(m_bell.get(), &VideoBell::events, this, &VideoView::drain, Qt::QueuedConnection);
    connect(m_bell.get(), &VideoBell::frame, this, [this] { if (m_layered) update(); else if (window()) window()->update(); }, Qt::QueuedConnection);
    connect(m_bell.get(), &VideoBell::boosted, this, [this](std::shared_ptr<Enhancer> enhancer) {
        m_enhancer = enhancer;
        if (enhancer) m_report.start();
        else {
            m_report.stop();
            m_facts.remove("enhance");
            emit factsChanged();
        }
        retime();
        update();
    }, Qt::QueuedConnection);
    connect(m_bell.get(), &VideoBell::lost, this, [this] { m_denied = true; retime(); emit enhanceLost(); }, Qt::QueuedConnection);
    if (qEnvironmentVariableIsSet("BILI_MPV_LOG")) api->request_log_messages(handle, "v");
    for (const auto name : {"time-pos", "duration", "demuxer-cache-time"}) api->observe_property(handle, 0, name, MPV_FORMAT_DOUBLE);
    for (const auto name : {"pause", "paused-for-cache", "seeking", "eof-reached"}) api->observe_property(handle, 0, name, MPV_FORMAT_FLAG);
    for (const auto name : {"hwdec-current", "video-codec", "video-params/pixelformat", "video-params/gamma"}) api->observe_property(handle, 1, name, MPV_FORMAT_STRING);
    for (const auto name : {"width", "height", "dwidth", "dheight", "container-fps", "frame-drop-count", "decoder-frame-drop-count", "avsync"}) api->observe_property(handle, 1, name, MPV_FORMAT_DOUBLE);
    // 测试时核对音画对不对得上
    if (silent) api->observe_property(handle, 1, "audio-pts", MPV_FORMAT_DOUBLE);
    api->set_wakeup_callback(handle, &VideoBell::rang, m_bell.get());
    set("volume", loudness(m_volume));
    set("mute", m_muted);
    set("speed", m_speed);
    // 设置可能在播放器建好之前就定了，那时没地方设，这里一定要重新设一遍
    m_late = -1;
    retime();
    update();
    return true;
}

void VideoView::set(const char *name, double value) { if (m_mpv) Mpv::get()->set_property(m_mpv.get(), name, MPV_FORMAT_DOUBLE, &value); }
void VideoView::set(const char *name, bool value) {
    int flag = value;
    if (m_mpv) Mpv::get()->set_property(m_mpv.get(), name, MPV_FORMAT_FLAG, &flag);
}

void VideoView::command(const QStringList &words) {
    if (!m_mpv) return;
    QList<QByteArray> bytes;
    for (const auto &word : words) bytes << word.toUtf8();
    QList<const char *> list;
    for (const auto &word : std::as_const(bytes)) list << word.constData();
    list << nullptr;
    Mpv::get()->command_async(m_mpv.get(), 0, list.data());
}

bool VideoView::open(const QString &video, const QString &audio, double start) {
    // 只放网上的地址；测试用本机的假服务器
    const auto allowed = [](const QString &address) {
        const QUrl url(address);
        return url.scheme() == "https" || url.scheme() == "http";
    };
    return allowed(video) && (audio.isEmpty() || allowed(audio)) && load(video, audio, start);
}

bool VideoView::openWide(const QStringList &videos, const QStringList &audios, double start) {
    const auto video = Relay::get()->add(videos, false), audio = audios.isEmpty() ? QString() : Relay::get()->add(audios, true);
    if (video.isEmpty() || (audio.isEmpty() && !audios.isEmpty())) return open(videos.value(0), audios.value(0), start);
    return load(video, audio, start);
}

bool VideoView::load(const QString &video, const QString &audio, double start) {
    if (!this->start()) return false;
    m_opening = true;
    m_position = m_buffered = m_floor = start;
    m_since.invalidate();
    m_energy = m_heard = 0;
    if (m_ready) { m_ready = false; emit readyChanged(); }
    if (m_ended) { m_ended = false; emit endedChanged(); }
    if (!m_waiting) { m_waiting = true; emit waitingChanged(); }
    emit positionChanged();
    // 长度前缀的写法，地址里有逗号、引号也不会拆开
    const auto quoted = [](const QString &text) { return QStringLiteral("%%1%%2").arg(text.toUtf8().size()).arg(text); };
    QStringList options{"start=" + QString::number(start, 'f', 3)};
    if (!audio.isEmpty()) options << "audio-files-set=" + quoted(audio);
    options << QStringLiteral("loop-file=") + (m_looping ? "inf" : "no");
    m_pending = {"loadfile", video, "replace", "-1", options.join(',')};
    if (m_canvas) command(std::exchange(m_pending, {}));
    set("pause", m_paused);
    return true;
}

QStringList VideoView::codecs() const {
    static const QStringList known = [] {
        QStringList out{"avc"};
#ifdef Q_OS_WIN
        ID3D11Device *device = nullptr;
        ID3D11VideoDevice *video = nullptr;
        if (SUCCEEDED(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_VIDEO_SUPPORT, nullptr, 0, D3D11_SDK_VERSION, &device, nullptr, nullptr)) && SUCCEEDED(device->QueryInterface(IID_PPV_ARGS(&video)))) {
            // HEVC_VLD_MAIN 和 AV1_VLD_PROFILE0
            const GUID hevc{0x5b11d51b, 0x2f4c, 0x4452, {0xbc, 0xc3, 0x09, 0xf2, 0xa1, 0x16, 0x0c, 0xc0}}, av1{0xb8be4ccb, 0xcf53, 0x46ba, {0x8d, 0x59, 0xd6, 0xb8, 0xa6, 0xda, 0x5d, 0x2a}};
            BOOL yes = FALSE;
            if (SUCCEEDED(video->CheckVideoDecoderFormat(&hevc, DXGI_FORMAT_NV12, &yes)) && yes) out << "hevc";
            yes = FALSE;
            if (SUCCEEDED(video->CheckVideoDecoderFormat(&av1, DXGI_FORMAT_NV12, &yes)) && yes) out << "av1";
        }
        if (video) video->Release();
        if (device) device->Release();
#endif
        return out;
    }();
    return known;
}

void VideoView::close() {
    m_pending.clear();
    command({"stop"});
    if (m_ready) { m_ready = false; emit readyChanged(); }
}

void VideoView::seek(double seconds) {
    const double to = qBound(0., seconds, qMax(0., m_duration - .05));
    if (!m_mpv || m_duration <= 0) return;
    command({"seek", QString::number(to, 'f', 3), "absolute+exact"});
    if (m_ended) { m_ended = false; emit endedChanged(); }
    m_seeking = true;
    m_position = m_floor = to;
    m_since.invalidate();
    emit positionChanged();
}

void VideoView::sync(double position) {
    m_position = position;
    m_since.start();
}

bool VideoView::held() const { return m_bell && m_bell->taken; }

double VideoView::clock() const {
    if (!m_since.isValid() || m_paused || m_waiting || m_ended || m_seeking) return m_position;
    // 太久没更新说明卡住了，不能一直往前推
    return m_position + qMin(.25, m_since.nsecsElapsed() / 1e9) * m_speed;
}

void VideoView::setPaused(bool paused) {
    if (paused == m_paused) return;
    if (!paused && m_ended) seek(0);
    m_position = clock();
    m_since.invalidate();
    m_paused = paused;
    set("pause", paused);
    if (boosted()) update();
    emit pausedChanged();
}
void VideoView::setSpeed(double speed) {
    speed = qBound(.1, speed, 8.);
    if (qFuzzyCompare(speed, m_speed)) return;
    m_position = clock();
    if (m_since.isValid()) m_since.start();
    m_speed = speed;
    set("speed", speed);
    if (m_late > 0) set("audio-delay", m_late * speed);
    if (boosted()) update();
    emit speedChanged();
}
void VideoView::setVolume(double volume) {
    volume = qBound(0., volume, 200.);
    if (qFuzzyCompare(volume + 1, m_volume + 1)) return;
    m_volume = volume;
    set("volume", loudness(volume));
    emit volumeChanged();
}
void VideoView::setMuted(bool muted) {
    if (muted == m_muted) return;
    m_muted = muted;
    set("mute", muted);
    emit mutedChanged();
}
void VideoView::setLooping(bool looping) {
    if (looping == m_looping) return;
    m_looping = looping;
    if (m_mpv) Mpv::get()->set_property_string(m_mpv.get(), "loop-file", looping ? "inf" : "no");
    emit loopingChanged();
}

void VideoView::drain() {
    if (!m_mpv) return;
    const auto api = Mpv::get();
    bool moved = false, facts = false, sized = false;
    const auto stall = [this](bool on) {
        m_stalled = on;
        const bool waiting = m_opening || m_stalled;
        if (waiting != m_waiting) { m_waiting = waiting; emit waitingChanged(); }
    };
    while (const auto event = api->wait_event(m_mpv.get(), 0)) {
        if (event->event_id == MPV_EVENT_NONE) break;
        if (event->event_id == MPV_EVENT_LOG_MESSAGE) {
            const auto log = static_cast<mpv_event_log_message *>(event->data);
            qInfo().noquote() << "mpv" << log->prefix << QString::fromUtf8(log->text).trimmed();
        } else if (event->event_id == MPV_EVENT_PLAYBACK_RESTART) {
            m_seeking = false;
            m_opening = false;
            if (m_paused && boosted()) {
                ++m_reveal;
                update();
            }
            stall(m_stalled);
            sync(m_position);
            if (!m_ready) { m_ready = true; emit readyChanged(); }
        } else if (event->event_id == MPV_EVENT_END_FILE) {
            const auto end = static_cast<mpv_event_end_file *>(event->data);
            if (end->reason == MPV_END_FILE_REASON_ERROR) {
                m_opening = false;
                emit failed(QString::fromUtf8(api->error_string(end->error)));
            }
        } else if (event->event_id == MPV_EVENT_PROPERTY_CHANGE) {
            const auto change = static_cast<mpv_event_property *>(event->data);
            const QLatin1String name(change->name);
            const bool some = change->format != MPV_FORMAT_NONE;
            const double number = change->format == MPV_FORMAT_DOUBLE ? *static_cast<double *>(change->data) : 0;
            const bool flag = change->format == MPV_FORMAT_FLAG && *static_cast<int *>(change->data);
            if (event->reply_userdata == 1) {
                m_facts[QString(name)] = change->format == MPV_FORMAT_STRING ? QVariant(QString::fromUtf8(*static_cast<char **>(change->data))) : some ? QVariant(number) : QVariant();
                facts = true;
                sized = sized || name == "dwidth" || name == "dheight" || name == "container-fps";
            } else if (name == "time-pos") {
                // 增强开着时画面是提前拿出来的，屏幕上还是之前那张
                if (some && !m_seeking && !m_opening) { sync(qMax(m_floor, number - behind() * m_speed)); moved = true; }
            } else if (name == "duration") {
                if (some && number != m_duration) { m_duration = number; emit durationChanged(); }
            } else if (name == "demuxer-cache-time") {
                if (some) { m_buffered = number; emit bufferedChanged(); }
            } else if (name == "paused-for-cache") stall(flag);
            else if (name == "seeking") {
                if (flag) { m_seeking = true; m_since.invalidate(); }
            } else if (name == "eof-reached") {
                if (flag != m_ended) {
                    m_ended = flag;
                    if (flag) { m_position = m_duration; m_since.invalidate(); moved = true; }
                    emit endedChanged();
                }
            }
        }
    }
    if (moved) emit positionChanged();
    if (facts) {
        glow();
        // 增强要等知道画面多大才能开
        if (sized) update();
        emit factsChanged();
    }
}

bool VideoView::boosted() const { return !m_enhancer.expired(); }

// 补帧要先看到后面一张才能算中间的，所以画面晚一点显示，声音也推迟同样多，对得上
// 只看想不想补帧，不等它真的开起来：开播前就推迟好，不然第一声刚出来又要重新对一次，会卡一下。
// 开不了的（没有共享显存、显卡不行）才不推迟
double VideoView::delay() const { return m_enhance.value("fi", "off").toString() != "off" && !m_denied && m_facts.value("shared", true).toBool() ? .12 : 0; }

double VideoView::behind() const {
#ifdef Q_OS_WIN
    if (const auto enhancer = m_enhancer.lock()) return enhancer->behind();
#endif
    return 0;
}

// 片源是 HDR，窗口也是 HDR 输出：让 libmpv 别压成普通画面，按这块屏幕最亮能到多少来画。
// 杜比视界、HDR10、HLG 都由它换成同一种（PQ、BT.2020）
void VideoView::glow() {
    const auto curve = m_facts["video-params/gamma"].toString();
    const bool bright = Hdr::here && Hdr::here->minds(window()) && isVisible() && (curve == "pq" || curve == "hlg");
    // 换片子、调进度时片源信息会空一下，还在放就先不动，免得来回切
    if (bright != m_bright && !(m_bright && curve.isEmpty() && m_opening)) {
        m_bright = bright;
        if (Hdr::here) Hdr::here->want(this, bright);
    }
    const bool want = m_bright && Hdr::here->live();
    const double peak = want ? Hdr::here->peak() : 0;
    if (want == m_glow && qFuzzyCompare(peak + 1, m_peak + 1)) return;
    m_glow = want;
    m_peak = peak;
    if (m_mpv) {
        const auto put = [&](const char *name, const QByteArray &value) { Mpv::get()->set_property_string(m_mpv.get(), name, value.constData()); };
        put("target-trc", want ? QByteArray("pq") : QByteArray("auto"));
        put("target-prim", want ? QByteArray("bt.2020") : QByteArray("auto"));
        put("target-peak", want ? QByteArray::number(qRound(peak)) : QByteArray("auto"));
    }
    m_facts["deep"] = want;
    update();
}

void VideoView::retime() {
    // 平时到点才画；增强开着时让 libmpv 提前交出来（它最多提前一帧）
    set("video-timing-offset", boosted() ? .1 : 0.);
    if (m_late == delay()) return;
    m_late = delay();
    set("audio-delay", m_late * m_speed);
    update();
    // 中途开关：声音要挪一下，原地重新对一次最干净
    if (m_ready && !m_ended) seek(clock());
}

void VideoView::setEnhance(const QVariantMap &enhance) {
    if (enhance == m_enhance) return;
    m_enhance = enhance;
    // 换了设置就再试一次
    m_denied = false;
    retime();
    update();
    emit enhanceChanged();
}

bool VideoView::rtx() const {
#ifdef Q_OS_WIN
    static const bool yes = [] {
        Com<IDXGIFactory1> factory;
        Com<IDXGIAdapter> first;
        DXGI_ADAPTER_DESC about{};
        return SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(&factory))) && SUCCEEDED(factory->EnumAdapters(0, &first)) && SUCCEEDED(first->GetDesc(&about)) && Gpu::rtx(about.VendorId, about.DeviceId, QString::fromWCharArray(about.Description));
    }();
    return yes;
#else
    return false;
#endif
}

void VideoView::itemChange(ItemChange change, const ItemChangeData &value) {
    if (change == ItemVisibleHasChanged) glow();
    if (change == ItemSceneChange && value.window && value.window != m_home) {
        // 旧窗口要再画一次才会放手。那边可能刚画上、消息还没到，所以不看 m_canvas，搬过就算丢过
        if (m_home) { m_home->update(); m_canvas = false; m_lost = true; }
        m_home = value.window;
        glow();
        update();
    }
    QQuickItem::itemChange(change, value);
}

QSGNode *VideoView::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    auto *node = static_cast<VideoNode *>(old);
    if (!m_mpv || width() < 2 || height() < 2) {
        delete node;
        if (m_canvas) QMetaObject::invokeMethod(this, [this] { m_canvas = false; m_lost = true; }, Qt::QueuedConnection);
        return nullptr;
    }
    if (!node) {
        // 刚从别的窗口搬过来，那边还没放手，过一会儿再来
        if (m_bell->taken) {
            QMetaObject::invokeMethod(this, [this] { QTimer::singleShot(5, this, [this] { update(); }); }, Qt::QueuedConnection);
            return nullptr;
        }
        node = new VideoNode(m_mpv, m_bell, window());
        QMetaObject::invokeMethod(this, [this, hardware = node->hardware(), where = QPointer<QQuickWindow>(window())] {
            // 消息到的时候又搬走了，这次不算
            if (window() != where) return;
            m_canvas = true;
            m_facts["shared"] = hardware;
            retime();
            emit factsChanged();
            if (!m_pending.isEmpty()) command(std::exchange(m_pending, {}));
            else if (m_lost) {
                // 画布没了的时候 libmpv 会关掉画面只出声音，关一下再开就回来了
                Mpv::get()->set_property_string(m_mpv.get(), "vid", "no");
                Mpv::get()->set_property_string(m_mpv.get(), "vid", "auto");
            }
            m_lost = false;
            emit landed();
        }, Qt::QueuedConnection);
    }
    EnhanceWish wish;
#ifdef Q_OS_WIN
    const auto sr = m_enhance["sr"].toString(), fi = m_enhance["fi"].toString();
    wish.way = sr == "rtx" ? Upscale::Rtx : sr == "anime" ? Upscale::Anime : sr == "general" ? Upscale::General : Upscale::Plain;
    wish.super = wish.way != Upscale::Plain;
    wish.fine = m_enhance["fine"].toBool();
    wish.scale = qMax(1., m_enhance.value("scale", 3).toDouble());
    wish.fill = fi == "rife" ? EnhanceWish::Smart : fi == "flow" ? EnhanceWish::Flow : EnhanceWish::None;
    wish.most = m_enhance.value("fps", 120).toDouble();
    wish.file = m_facts["container-fps"].toDouble() * m_speed;
    if (const auto *screen = window()->screen()) wish.refresh = screen->refreshRate();
    wish.deep = m_glow;
#endif
    node->place(boundingRect(), window()->effectiveDevicePixelRatio(), wish, QSize(m_facts["dwidth"].toInt(), m_facts["dheight"].toInt()), m_paused, m_enhance["split"].toDouble(), delay(), m_reveal, m_glow ? Hdr::here->white() : 0);
    node->wake();
    return node;
}

#include "video.moc"
