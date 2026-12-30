#include "nodes.h"

#include "relay.h"

#include <QDateTime>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSaveFile>
#include <QUrl>
#include <algorithm>
#include <cmath>
#include <memory>

#include "api.h"
#include "prefs.h"

struct Node { const char *host; const char *name; bool overseas; };
static constexpr Node nodes[]{
    {"upos-sz-mirrorali.bilivideo.com", "阿里云", false}, {"upos-sz-mirrorcos.bilivideo.com", "腾讯云", false}, {"upos-sz-mirrorcoso1.bilivideo.com", "腾讯云 2", false},
    {"upos-sz-mirrorhw.bilivideo.com", "华为云", false}, {"upos-sz-mirrorbd.bilivideo.com", "百度云", false}, {"upos-sz-mirrorbos.bilivideo.com", "百度智能云 BOS", false},
    {"upos-sz-mirror08c.bilivideo.com", "08c", false}, {"upos-sz-mirror14b.bilivideo.com", "14b", false}, {"upos-sz-estgoss.bilivideo.com", "estgoss", false},
    {"upos-sz-mirroraliov.bilivideo.com", "阿里云 · 海外", true}, {"upos-sz-mirrorcosov.bilivideo.com", "腾讯云 · 海外", true}, {"cn-hk-eq-01-01.bilivideo.com", "香港 01", true}, {"cn-hk-eq-01-03.bilivideo.com", "香港 03", true}};

// 记录每六小时少信一半，半天以后就不信了：线路快慢是会变的
static constexpr double halfLife = 6 * 3600;
static constexpr qint64 tooOld = 12 * 3600;
static qint64 now() { return QDateTime::currentSecsSinceEpoch(); }
static bool peer(const QString &host) { static const QRegularExpression p2p(QStringLiteral("mcdn|szbdyd")); return p2p.match(host).hasMatch(); }

Nodes::Nodes(Prefs *prefs, const QString &folder, QObject *parent) : QObject(parent), m_prefs(prefs), m_file(folder + "/nodes.json") {
    here = this;
    QFile file(m_file);
    if (file.open(QIODevice::ReadOnly)) {
        const auto all = QJsonDocument::fromJson(file.read(256 * 1024)).object();
        for (auto it = all.begin(); it != all.end(); ++it) {
            const auto one = it.value().toObject();
            if (now() - one["at"].toInteger() < tooOld) m_records[it.key()] = {one["first"].toDouble(), one["speed"].toDouble(), one["weight"].toDouble(), one["at"].toInteger(), 0};
        }
    }
    const auto read = [this] {
        const QMutexLocker hold(&m_lock);
        m_mode = m_prefs->value("cdn-mode").toString();
        m_chosen = m_prefs->value("cdn-hosts").toStringList();
    };
    read();
    connect(prefs, &QQmlPropertyMap::valueChanged, this, [this, read](const QString &key) { if (key == "cdn-mode" || key == "cdn-hosts") { read(); emit changed(); } });
}

Nodes::~Nodes() { save(); here = nullptr; }

void Nodes::save() const {
    QJsonObject all;
    const QMutexLocker hold(&m_lock);
    // 只记域名和数字，不记地址
    for (auto it = m_records.cbegin(); it != m_records.cend(); ++it)
        if (it->weight > 0) all[it.key()] = QJsonObject{{"first", std::round(it->first)}, {"speed", std::round(it->speed)}, {"weight", it->weight}, {"at", it->at}};
    if (all.isEmpty()) return;
    QSaveFile file(m_file);
    if (file.open(QIODevice::WriteOnly)) { file.write(QJsonDocument(all).toJson()); file.commit(); }
}

bool Nodes::trusted(const QUrl &url) {
    if (!Api::mirror.isEmpty() && url.host() == Api::mirror.host()) return true;
    const auto host = url.host();
    return url.scheme() == "https" && url.userInfo().isEmpty() && (host.endsWith(".bilivideo.com") || host.endsWith(".bilivideo.cn") || host.endsWith(".akamaized.net") || host.endsWith(".szbdyd.com"));
}

double Nodes::guess(const QString &host, qint64 bytes) const {
    const QMutexLocker hold(&m_lock);
    const auto it = m_records.constFind(host);
    // 没见过的节点当成一般快：不会抢在熟悉的快节点前面，也不会永远轮不到
    if (it == m_records.cend() || it->weight <= 0) return 260 + bytes / 3000. + (it == m_records.cend() ? 0 : it->fails * 900);
    return it->first + bytes / std::max(1., it->speed) * 1000 + it->fails * 900;
}

bool Nodes::known(const QString &host) const {
    const QMutexLocker hold(&m_lock);
    const auto it = m_records.constFind(host);
    return it != m_records.cend() && it->weight > 0 && now() - it->at < 3600;
}

void Nodes::good(const QString &host, qint64 firstByteMs, double bytesPerSecond) {
    if (peer(host) || bytesPerSecond <= 0) return;
    {
        const QMutexLocker hold(&m_lock);
        auto &one = m_records[host];
        const auto old = one.weight * std::exp2(-double(now() - one.at) / halfLife), sum = old + 1;
        one.first = (one.first * old + double(firstByteMs)) / sum;
        one.speed = (one.speed * old + bytesPerSecond) / sum;
        one.weight = std::min(sum, 8.);
        one.at = now();
        one.fails = 0;
        if (now() - m_saved < 10) return;
        m_saved = now();
    }
    QMetaObject::invokeMethod(this, [this] { save(); }, Qt::QueuedConnection);
}

void Nodes::bad(const QString &host) {
    const QMutexLocker hold(&m_lock);
    auto &one = m_records[host];
    one.fails = std::min(one.fails + 1, 6);
}

void Nodes::warm(const QStringList &videos, const QStringList &audios) const {
    Relay::get()->warm(videos, false);
    Relay::get()->warm(audios, true);
}

QStringList Nodes::spread(const QStringList &urls) const {
    QStringList first, last;
    for (const auto &url : urls) {
        const QUrl one(url);
        if (!trusted(one)) continue;
        auto &where = peer(one.host()) || (one.port(443) != 443 && Api::mirror.isEmpty()) ? last : first;
        if (!where.contains(url)) where << url;
    }
    QString mode;
    QStringList chosen;
    { const QMutexLocker hold(&m_lock); mode = m_mode; chosen = m_chosen; }
    // 换域名只对正式的视频路径有用
    QUrl sample;
    for (const auto &url : first) if (QUrl(url).path().startsWith("/upgcxcode/")) { sample = QUrl(url); break; }
    QStringList pool;
    if (sample.isValid())
        for (const auto &node : nodes) {
            const auto host = QString::fromLatin1(node.host);
            if (mode == "mainland" ? node.overseas : mode == "overseas" ? !node.overseas : mode == "custom" ? !chosen.contains(host) : false) continue;
            auto url = sample;
            url.setHost(host);
            if (const auto text = url.toString(QUrl::FullyEncoded); !first.contains(text)) pool << text;
        }
    const auto fast = [this](QStringList &list) {
        std::stable_sort(list.begin(), list.end(), [this](const QString &a, const QString &b) { return guess(QUrl(a).host(), 1 << 20) < guess(QUrl(b).host(), 1 << 20); });
    };
    // 自动：B站给的和名单里的一起按实测排，没测过的排在 B站给的后面。选了大陆、海外、指定节点：先用选的，B站给的留着兜底
    if (mode.isEmpty() || mode == "auto") {
        QStringList proven, rest;
        for (const auto &url : pool) (known(QUrl(url).host()) ? proven : rest) << url;
        proven = first + proven;
        fast(proven);
        return proven + rest + last;
    }
    fast(pool);
    return pool + first + last;
}

QVariantList Nodes::list() const {
    QVariantList out;
    for (const auto &node : nodes) {
        const auto host = QString::fromLatin1(node.host);
        out << QVariantMap{{"host", host}, {"name", QString::fromUtf8(node.name)}, {"ms", m_latency.value(host, -2)}, {"on", m_chosen.contains(host)}};
    }
    // 测过的按快慢排
    std::stable_sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        const auto rank = [](const QVariant &v) { const int ms = v.toMap()["ms"].toInt(); return ms >= 0 ? ms : ms == -2 ? 100000 : 200000; };
        return rank(a) < rank(b);
    });
    return out;
}

void Nodes::toggle(const QString &host) {
    auto next = m_chosen;
    if (!next.removeOne(host)) next << host;
    m_prefs->set("cdn-hosts", next);
}

bool Nodes::pickFastest() {
    QStringList best;
    for (const auto &one : list()) if (one.toMap()["ms"].toInt() >= 0 && best.size() < 3) best << one.toMap()["host"].toString();
    if (best.isEmpty()) return false;
    m_prefs->set("cdn-hosts", best);
    m_prefs->set("cdn-mode", "custom");
    return true;
}

// 每个节点问三次根地址，取最快的一次。它们不用真的给视频就会马上回应
void Nodes::test() {
    if (m_left) return;
    m_latency.clear();
    m_left = int(std::size(nodes));
    m_verdict = QStringLiteral("正在测速…");
    emit changed();
    for (const auto &node : nodes) {
        const auto host = QString::fromLatin1(node.host);
        const auto best = std::make_shared<int>(-1);
        const auto ask = std::make_shared<std::function<void(int)>>();
        *ask = [this, host, best, ask](int turn) {
            if (turn == 3) {
                m_latency[host] = *best;
                if (!--m_left) {
                    const auto top = list().first().toMap();
                    m_verdict = top["ms"].toInt() >= 0 ? QStringLiteral("测速完成，最快的是 %1（%2 ms）").arg(top["name"].toString()).arg(top["ms"].toInt()) : QStringLiteral("所有节点都没有响应");
                    emit say(m_verdict);
                }
                emit changed();
                // 自己指着自己，用完要松开
                QMetaObject::invokeMethod(this, [ask] { *ask = {}; }, Qt::QueuedConnection);
                return;
            }
            QUrl url("https://" + host + "/?bs-probe=" + QString::number(QDateTime::currentMSecsSinceEpoch()));
            if (!Api::mirror.isEmpty()) { url = Api::mirror; url.setPath("/probe/" + host); }
            QNetworkRequest request(url);
            request.setTransferTimeout(3000);
            request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
            request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::AlwaysNetwork);
            const auto clock = std::make_shared<QElapsedTimer>();
            clock->start();
            auto *reply = m_net.get(request);
            connect(reply, &QNetworkReply::finished, this, [reply, best, ask, turn, clock] {
                reply->deleteLater();
                // 回 403 也算，说明它在
                if (reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt()) { const int ms = int(clock->elapsed()); *best = *best < 0 ? ms : std::min(*best, ms); }
                (*ask)(turn + 1);
            });
        };
        (*ask)(0);
    }
}
