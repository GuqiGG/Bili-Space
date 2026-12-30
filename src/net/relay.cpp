#include "relay.h"

#include <QCoreApplication>
#include <QUrl>
#include <cstring>

#include "mpvlib.h"
#include "mpv/stream_cb.h"
#include "nodes.h"

static constexpr int pieceSize = 512 * 1024;
static QMutex seenLock;
static QStringList seenHosts;

// libmpv 正在读的一个文件。read、seek 在 libmpv 的线程里叫，其余都在取数据的线程里
class Tap_ : public Fleet {
public:
    Tap_(QNetworkAccessManager *net, const QStringList &urls, bool sound) : Fleet(net, urls, pieceSize, sound ? 3 : 8, false), m_ahead(sound ? 3 : 16) {
        m_watch.setInterval(100);
        connect(&m_watch, &QTimer::timeout, this, [this] { int n; { const QMutexLocker hold(&m_lock); n = m_hungry; } if (n >= 0) hurry(n); });
    }
    void go() { m_watch.start(); begin(); }
    // 还没人来读：只要头两块，别多花流量
    void hold() { m_full = std::exchange(m_ahead, 1); }
    void loosen() { { const QMutexLocker lock(&m_lock); if (m_full) m_ahead = std::exchange(m_full, 0); } nudge(); }
    void quit() { { const QMutexLocker hold(&m_lock); m_gone = true; m_wake.wakeAll(); } }
    qint64 length() {
        const QMutexLocker hold(&m_lock);
        while (m_size < 0 && !m_gone && m_dead.isEmpty()) m_wake.wait(&m_lock, 500);
        return m_size;
    }
    qint64 seek(qint64 to) {
        const QMutexLocker hold(&m_lock);
        if (to < 0 || (m_size >= 0 && to > m_size)) return -1;
        m_at = to;
        nudge();
        return to;
    }
    qint64 read(char *out, quint64 most) {
        QMutexLocker hold(&m_lock);
        for (;;) {
            if (m_gone) return -1;
            if (m_size >= 0 && m_at >= m_size) return 0;
            const int n = int(m_at / pieceSize);
            const auto from = m_at % pieceSize;
            if (const auto it = m_store.find(n); it != m_store.end() && it->second.size() > from) {
                const auto size = std::min<qint64>(qint64(most), it->second.size() - from);
                std::memcpy(out, it->second.constData() + from, size_t(size));
                m_at += size;
                m_hungry = -1;
                if (m_at / pieceSize != n) nudge();
                return size;
            }
            if (!m_dead.isEmpty()) return -1;
            if (m_hungry != n) { m_hungry = n; nudge(); }
            m_wake.wait(&m_lock, 1000);
        }
    }

protected:
    QString sized(qint64 total) override { const QMutexLocker hold(&m_lock); m_size = total; m_wake.wakeAll(); return {}; }
    int next() override {
        const QMutexLocker hold(&m_lock);
        const int now = int(m_at / pieceSize), last = std::min(now + m_ahead, count() - 1);
        for (int n = now; n <= last; ++n) {
            const auto it = m_store.find(n);
            if ((it == m_store.end() || it->second.size() < lengthOf(n)) && !flying(n)) return n;
        }
        return -1;
    }
    void got(int n, qint64 at, const char *data, qint64 size) override {
        const QMutexLocker hold(&m_lock);
        auto &one = m_store[n];
        if (at == 0) { one.clear(); one.reserve(lengthOf(n)); }
        one.append(data, size);
        m_wake.wakeAll();
    }
    void full(int) override { tidy(); }
    void lost(const QString &why) override { const QMutexLocker hold(&m_lock); m_dead = why; m_wake.wakeAll(); }

private:
    // 走远了的扔掉，跳走以后还没取完的也不取了
    void tidy() {
        QList<int> stop;
        {
            const QMutexLocker hold(&m_lock);
            const int now = int(m_at / pieceSize);
            for (auto it = m_store.begin(); it != m_store.end();) {
                // 开头那块有目录，跳来跳去都要用
                if (it->first != 0 && (it->first < now - 4 || it->first > now + m_ahead + 2)) { stop << it->first; it = m_store.erase(it); } else ++it;
            }
        }
        for (const int n : stop) forget(n);
    }
    void nudge() { if (!m_asked) { m_asked = true; QMetaObject::invokeMethod(this, [this] { { const QMutexLocker hold(&m_lock); m_asked = false; if (m_gone) return; } tidy(); pump(); }, Qt::QueuedConnection); } }
    QMutex m_lock;
    QWaitCondition m_wake;
    std::map<int, QByteArray> m_store;
    qint64 m_at = 0, m_size = -1;
    int m_ahead, m_full = 0, m_hungry = -1;
    bool m_gone = false, m_asked = false;
    QString m_dead;
    QTimer m_watch{this};
};

Relay *Relay::get() {
    static QPointer<Relay> one;
    if (!one) { one = new Relay; one->setParent(qApp); }
    return one;
}

Relay::Relay() {
    m_thread.setObjectName("relay");
    m_thread.start(QThread::HighPriority);
    m_net = new QNetworkAccessManager;
    m_net->moveToThread(&m_thread);
}

Relay::~Relay() {
    m_net->deleteLater();
    m_thread.quit();
    m_thread.wait();
}

QString Relay::add(const QStringList &urls, bool sound) {
    const auto list = Nodes::here ? Nodes::here->spread(urls) : urls;
    if (list.isEmpty()) return {};
    const QMutexLocker hold(&m_lock);
    if (const auto it = m_warm.constFind(urls.join(' ')); it != m_warm.cend()) return "bili://" + *it;
    const auto id = QString::number(++m_next);
    m_plans[id] = {list, sound};
    m_order << id;
    // libmpv 可能过一会儿才来取，也可能不来。留最近的一些
    while (m_order.size() > 24) m_plans.remove(m_order.takeFirst());
    return "bili://" + id;
}

void Relay::cool(const QStringList &keep) {
    for (auto it = m_warm.begin(); it != m_warm.end();) {
        if (keep.contains(it.key())) { ++it; continue; }
        if (auto *tap = m_taps.take(*it)) { tap->quit(); QMetaObject::invokeMethod(tap, [tap] { tap->halt(); tap->deleteLater(); }, Qt::QueuedConnection); }
        it = m_warm.erase(it);
    }
}

void Relay::warm(const QStringList &urls, bool sound) {
    if (urls.isEmpty()) return;
    const auto key = urls.join(' ');
    // 只留最近的一个视频：先来画面，再来声音
    if (!sound) { const QMutexLocker hold(&m_lock); cool({key}); }
    const auto address = add(urls, sound);
    if (address.isEmpty()) return;
    const QMutexLocker hold(&m_lock);
    if (m_warm.contains(key)) return;
    const auto id = address.mid(7);
    auto *tap = new Tap_(m_net, m_plans[id].urls, sound);
    tap->hold();
    tap->moveToThread(&m_thread);
    QMetaObject::invokeMethod(tap, [tap] { tap->go(); }, Qt::QueuedConnection);
    m_warm[key] = id;
    m_taps[id] = tap;
}

QStringList Relay::hosts() { const QMutexLocker hold(&seenLock); return seenHosts; }

int Relay::opened(void *me, char *address, void *info_) {
    auto *relay = static_cast<Relay *>(me);
    auto *info = static_cast<mpv_stream_cb_info *>(info_);
    Plan plan;
    Tap_ *ready = nullptr;
    {
        const QMutexLocker hold(&relay->m_lock);
        const auto id = QString::fromUtf8(address).mid(7);
        const auto it = relay->m_plans.constFind(id);
        if (it == relay->m_plans.cend()) return MPV_ERROR_LOADING_FAILED;
        plan = *it;
        ready = relay->m_taps.take(id);
        if (ready) relay->m_warm.removeIf([&id](const auto &one) { return one.value() == id; });
    }
    if (!plan.sound) { const QMutexLocker hold(&seenLock); seenHosts.clear(); for (const auto &url : plan.urls) seenHosts << QUrl(url).host(); }
    auto *tap = ready ? ready : new Tap_(relay->m_net, plan.urls, plan.sound);
    if (ready) tap->loosen();
    else {
        tap->moveToThread(&relay->m_thread);
        QMetaObject::invokeMethod(tap, [tap] { tap->go(); }, Qt::QueuedConnection);
    }
    info->cookie = tap;
    info->read_fn = [](void *t, char *out, uint64_t most) -> int64_t { return static_cast<Tap_ *>(t)->read(out, most); };
    info->seek_fn = [](void *t, int64_t to) -> int64_t { const auto at = static_cast<Tap_ *>(t)->seek(to); return at < 0 ? int64_t(MPV_ERROR_GENERIC) : at; };
    info->size_fn = [](void *t) -> int64_t { const auto size = static_cast<Tap_ *>(t)->length(); return size < 0 ? int64_t(MPV_ERROR_UNSUPPORTED) : size; };
    info->cancel_fn = [](void *t) { static_cast<Tap_ *>(t)->quit(); };
    info->close_fn = [](void *t) { auto *tap = static_cast<Tap_ *>(t); tap->quit(); QMetaObject::invokeMethod(tap, [tap] { tap->halt(); tap->deleteLater(); }, Qt::QueuedConnection); };
    return 0;
}

void Relay::attach(const Mpv *api, mpv_handle *handle) {
    api->stream_cb_add_ro(handle, "bili", this, [](void *me, char *address, mpv_stream_cb_info *info) { return opened(me, address, info); });
}
