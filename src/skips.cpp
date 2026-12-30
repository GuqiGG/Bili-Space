#include "skips.h"
#include "api.h"

#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkCookieJar>
#include <QNetworkReply>
#include <QQmlEngine>
#include <QRegularExpression>
#include <cmath>
#include <memory>

// 先走国内的 CDN，不通再走源站
static constexpr const char *hosts[]{"cdn.biliskipad.bakapiano.com", "biliskipad.bakapiano.com"};
static constexpr const char *community = "bsb.prts.cc";

static QString text(const QJsonValue &value) { return value.isString() ? value.toString() : value.isDouble() ? QString::number(value.toInteger()) : QString(); }
// 一段至少一秒，数字不对的不要
static bool sound(double start, double end) { return std::isfinite(start) && std::isfinite(end) && start >= 0 && end - start >= 1; }

Skips::Skips(QObject *parent) : QObject(parent) {
    m_net.setCookieJar(new QNetworkCookieJar(&m_net));
    m_net.setRedirectPolicy(QNetworkRequest::SameOriginRedirectPolicy);
}

void Skips::read(const QString &host, const QString &path, std::function<void(const QJsonValue &)> done) {
    QUrl url("https://" + host + path);
    if (!Api::mirror.isEmpty()) {
        url.setScheme(Api::mirror.scheme());
        url.setHost(Api::mirror.host());
        url.setPort(Api::mirror.port());
    }
    QNetworkRequest request(url);
    request.setTransferTimeout(8000);
    request.setAttribute(QNetworkRequest::CookieLoadControlAttribute, QNetworkRequest::Manual);
    request.setAttribute(QNetworkRequest::CookieSaveControlAttribute, QNetworkRequest::Manual);
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
    auto *reply = m_net.get(request);
    connect(reply, &QNetworkReply::finished, this, [reply, done = std::move(done)] {
        reply->deleteLater();
        // 正常一份几十 KB，大得离谱的不看
        const auto raw = reply->error() == QNetworkReply::NoError ? reply->read(4 * 1024 * 1024) : QByteArray();
        const auto body = QJsonDocument::fromJson(raw);
        done(body.isObject() ? QJsonValue(body.object()) : body.isArray() ? QJsonValue(body.array()) : QJsonValue());
    });
}

void Skips::ask(int host, const QString &bvid, const QString &cid, std::function<void(QVariantList)> done) {
    if (host >= int(std::size(hosts))) return done({});
    const auto prefix = QString::fromLatin1(QCryptographicHash::hash(bvid.toLatin1(), QCryptographicHash::Sha256).toHex().left(4));
    read(hosts[host], "/v2/skip/" + prefix, [=, this, done = std::move(done)](const QJsonValue &body) {
        if (!body["videos"].isObject()) return ask(host + 1, bvid, cid, done);
        // 同一个视频可能有好几条记录：分 P 对得上的里面取优先级最高、最新的一条，不混着用
        QJsonObject best;
        for (const auto &one : body["videos"][bvid].toArray()) {
            const auto row = one.toObject();
            const auto part = text(row["cid"]);
            if (!row["s"].isArray() || (!part.isEmpty() && part != "0" && !cid.isEmpty() && part != cid)) continue;
            const auto rank = [](const QJsonObject &r) { return std::pair(r["priority"].toDouble(), text(r["id"]).toDouble()); };
            if (best.isEmpty() || rank(row) > rank(best)) best = row;
        }
        QVariantList found;
        for (const auto &one : best["s"].toArray()) {
            const double start = one[0].toDouble(-1), end = one[1].toDouble(-1);
            if (sound(start, end)) found << QVariantMap{{"start", start}, {"end", end}, {"brand", one[2].toString().left(20)}, {"own", false}};
        }
        done(found);
    });
}

void Skips::find(const QString &bvid, const QString &cid, bool own, const QJSValue &done) {
    static const QRegularExpression shape("^BV[0-9A-Za-z]{10}$");
    if (!done.isCallable() || !shape.match(bvid).hasMatch()) return;
    auto found = std::make_shared<QVariantList>();
    auto left = std::make_shared<int>(own ? 2 : 1);
    const auto land = [=, this](const QVariantList &some) {
        *found += some;
        if (--*left) return;
        std::sort(found->begin(), found->end(), [](const QVariant &a, const QVariant &b) { return a.toMap()["start"].toDouble() < b.toMap()["start"].toDouble(); });
        if (auto *engine = qjsEngine(this)) {
            auto call = done;
            if (const auto result = call.call({engine->toScriptValue(*found)}); result.isError()) qWarning().noquote() << "qrc: 回调出错" << result.toString();
        }
    };
    ask(0, bvid, cid, land);
    if (own) read(community, "/api/skipSegments?videoID=" + bvid, [=](const QJsonValue &body) {
        QVariantList some;
        for (const auto &value : body.toArray()) {
            const auto one = value.toObject();
            const auto part = text(one["cid"]);
            if (one["actionType"] != "skip" || one["category"] != "selfpromo" || (!part.isEmpty() && !cid.isEmpty() && part != cid)) continue;
            const double start = one["segment"][0].toDouble(-1), end = one["segment"][1].toDouble(-1);
            if (sound(start, end)) some << QVariantMap{{"start", start}, {"end", end}, {"brand", QString()}, {"own", true}};
        }
        land(some);
    });
}
