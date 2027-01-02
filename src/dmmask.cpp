#include "dmmask.h"
#include "api.h"

#include <QNetworkReply>
#include <QPainter>
#include <QQuickWindow>
#include <QRunnable>
#include <QSGTexture>
#include <QSGTextureProvider>
#include <QSvgRenderer>
#include <QThreadPool>
#include <QtEndian>
#ifdef Q_OS_WIN
#include <QtZlib/zlib.h>
#else
#include <zlib.h>
#endif
#include <algorithm>

class MaskTexture : public QSGTextureProvider {
public:
    std::unique_ptr<QSGTexture> held;
    QSGTexture *texture() const override { return held.get(); }
    void take(QSGTexture *texture) {
        held.reset(texture);
        if (held) held->setFiltering(QSGTexture::Linear);
        emit textureChanged();
    }
};

static constexpr qint64 MOST = 32 * 1024 * 1024;

static QByteArray inflated(const QByteArray &data) {
    z_stream stream{};
    if (inflateInit2(&stream, 16 + MAX_WBITS) != Z_OK) return {};
    QByteArray out;
    char block[65536];
    stream.next_in = reinterpret_cast<Bytef *>(const_cast<char *>(data.constData()));
    stream.avail_in = uInt(data.size());
    int state = Z_OK;
    while (state == Z_OK && out.size() < MOST) {
        stream.next_out = reinterpret_cast<Bytef *>(block);
        stream.avail_out = sizeof block;
        state = inflate(&stream, Z_NO_FLUSH);
        out.append(block, qsizetype(sizeof block - stream.avail_out));
    }
    inflateEnd(&stream);
    return state == Z_STREAM_END ? out : QByteArray();
}

QList<DanmakuMask::Frame> DanmakuMask::unpack(const QByteArray &zipped) {
    const auto data = inflated(zipped);
    QList<Frame> out;
    for (qsizetype at = 0; at + 12 <= data.size();) {
        const auto size = qFromBigEndian<qint32>(data.constData() + at);
        const auto time = qFromBigEndian<qint64>(data.constData() + at + 4);
        if (size <= 0 || at + 12 + size > data.size()) break;
        const auto text = QByteArrayView(data).sliced(at + 12, size);
        const auto comma = text.indexOf(',');
        if (comma > 0) out << Frame{time, QByteArray::fromBase64(text.sliced(comma + 1).toByteArray())};
        at += 12 + size;
    }
    return out;
}

DanmakuMask::DanmakuMask(QQuickItem *parent) : QQuickItem(parent) { setFlag(ItemHasContents); }

void DanmakuMask::setVideo(VideoView *video) {
    if (video == m_video) return;
    m_video = video;
    emit videoChanged();
}
void DanmakuMask::setAddress(const QString &address) {
    if (address == m_address) return;
    m_address = address;
    ++m_turn;
    m_parts.clear();
    m_shown = -1;
    m_opened = false;
    setReady(false);
    emit addressChanged();
}
void DanmakuMask::setOn(bool on) {
    if (on == m_on) return;
    m_on = on;
    if (!on) { m_shown = -1; setReady(false); }
    emit onChanged();
}
void DanmakuMask::setReady(bool ready) {
    if (ready == m_ready) return;
    m_ready = ready;
    emit readyChanged();
}

void DanmakuMask::itemChange(ItemChange change, const ItemChangeData &value) {
    if (change == ItemSceneChange) {
        disconnect(m_frame);
        if (value.window) m_frame = connect(value.window, &QQuickWindow::afterAnimating, this, &DanmakuMask::tick);
        m_shown = -1;
    }
    QQuickItem::itemChange(change, value);
}

void DanmakuMask::range(qint64 from, qint64 to, std::function<void(const QByteArray &)> done) {
    QUrl url(m_address.startsWith("//") ? "https:" + m_address : m_address);
    const auto host = url.host().toLower();
    // 只认 B站自己的服务器；测试时是本机
    const bool local = !Api::mirror.isEmpty() && host == Api::mirror.host();
    if (!local && (!(host.endsWith(".bilivideo.com") || host.endsWith(".hdslb.com") || host.endsWith(".bilibili.com")))) return done({});
    if (local) url.setScheme("http"); else url.setScheme("https");
    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
    request.setRawHeader("Referer", "https://www.bilibili.com/");
    request.setRawHeader("Range", "bytes=" + QByteArray::number(from) + "-" + QByteArray::number(to - 1));
    request.setTransferTimeout(15000);
    auto *reply = m_net.get(request);
    connect(reply, &QNetworkReply::finished, this, [reply, from, to, done = std::move(done), turn = m_turn, this] {
        reply->deleteLater();
        if (turn != m_turn) return;
        auto data = reply->error() == QNetworkReply::NoError ? reply->readAll() : QByteArray();
        // 服务器不认范围时会给整个文件
        if (reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200) data = data.mid(from, to - from);
        done(data);
    });
}

// 开头 16 字节：MASK、版本、编码、段数；后面每段 16 字节：开始毫秒、在文件里的位置
void DanmakuMask::open() {
    m_opened = true;
    range(0, 16, [this](const QByteArray &head) {
        if (head.size() < 16 || !head.startsWith("MASK") || head[8] != 2) return;
        const auto count = qFromBigEndian<qint32>(head.constData() + 12);
        if (count < 2 || count > 20000) return;
        range(16, 16 + 16 * qint64(count), [this, count](const QByteArray &table) {
            if (table.size() < 16 * qsizetype(count)) return;
            for (int i = 0; i + 1 < count; ++i) {
                const auto *at = table.constData() + 16 * i;
                Part part{qFromBigEndian<qint64>(at), qFromBigEndian<qint64>(at + 16), qFromBigEndian<qint64>(at + 8), qFromBigEndian<qint64>(at + 24), {}};
                if (part.end <= part.begin || part.end - part.begin > MOST) return m_parts.clear();
                m_parts << part;
            }
            // 最后一段的结尾不知道，给它留到片尾
            if (!m_parts.isEmpty()) m_parts.last().to = std::numeric_limits<qint64>::max();
        });
    });
}

void DanmakuMask::need(int index) {
    if (index < 0 || index >= m_parts.size() || m_parts[index].asked) return;
    m_parts[index].asked = true;
    range(m_parts[index].begin, m_parts[index].end, [this, index, turn = m_turn](const QByteArray &data) {
        if (data.isEmpty()) return;
        // 解压放到后台
        QThreadPool::globalInstance()->start([data, index, turn, alive = QPointer(this)] {
            auto frames = unpack(data);
            QMetaObject::invokeMethod(QCoreApplication::instance(), [alive, frames = std::move(frames), index, turn] {
                if (alive && turn == alive->m_turn && index < alive->m_parts.size()) alive->m_parts[index].frames = frames;
            }, Qt::QueuedConnection);
        });
    });
}

void DanmakuMask::tick() {
    if (!m_on || !m_video || m_address.isEmpty() || !m_video->ready()) return setReady(false);
    if (!m_opened) return open();
    const auto now = qint64(m_video->clock() * 1000);
    const auto it = std::find_if(m_parts.cbegin(), m_parts.cend(), [now](const Part &part) { return now >= part.from && now < part.to; });
    if (it == m_parts.cend()) return setReady(false);
    const int index = int(it - m_parts.cbegin());
    need(index);
    if (it->to - now < 4000) need(index + 1);
    // 走远了的扔掉，要用再下
    for (int i = 0; i < m_parts.size(); ++i)
        if (qAbs(i - index) > 2 && !m_parts[i].frames.isEmpty()) { m_parts[i].frames.clear(); m_parts[i].asked = false; }
    const auto &frames = m_parts[index].frames;
    if (frames.isEmpty()) return setReady(false);
    auto one = std::upper_bound(frames.cbegin(), frames.cend(), now, [](qint64 at, const Frame &frame) { return at < frame.at; });
    if (one != frames.cbegin()) --one;
    if (one->at == m_shown && m_ready) return;
    m_shown = one->at;
    QSvgRenderer svg(one->svg);
    if (!svg.isValid()) return setReady(false);
    const auto shape = svg.viewBoxF().size();
    const QSize size(480, qBound(16, qRound(480 * shape.height() / qMax(1., shape.width())), 1080));
    if (m_image.size() != size) m_image = QImage(size, QImage::Format_RGBA8888_Premultiplied);
    m_image.fill(Qt::transparent);
    QPainter painter(&m_image);
    painter.setRenderHint(QPainter::Antialiasing);
    svg.render(&painter);
    painter.end();
    update();
    setReady(true);
}

QSGTextureProvider *DanmakuMask::textureProvider() const {
    if (!m_provider) m_provider = new MaskTexture;
    return m_provider;
}

QSGNode *DanmakuMask::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    delete old;
    if (!m_image.isNull() && window()) static_cast<MaskTexture *>(textureProvider())->take(window()->createTextureFromImage(m_image));
    return nullptr;
}

// 贴图要在画图的线程里删
void DanmakuMask::releaseResources() {
    if (!m_provider) return;
    auto *old = m_provider;
    m_provider = nullptr;
    if (window()) window()->scheduleRenderJob(QRunnable::create([old] { delete old; }), QQuickWindow::BeforeSynchronizingStage);
    else delete old;
}
