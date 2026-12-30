#include "news.h"
#include "prefs.h"
#include "update/update.h"

#include <QDate>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QRegularExpression>

static constexpr qint64 most = 256 * 1024;

News::News(Prefs *prefs, bool testing, QObject *parent) : QObject(parent), m_prefs(prefs), m_testing(testing) {
    m_net.setTransferTimeout(10000);
    m_beat.setInterval(3 * 3600 * 1000);
    connect(&m_beat, &QTimer::timeout, this, &News::fetch);
}

void News::start() {
    // 自动测试时只连本机的，没给地址就不要
    if (m_testing && qEnvironmentVariableIsEmpty("BILI_NEWS")) return;
    fetch();
    m_beat.start();
}

QVariantMap News::next() const {
    const auto seen = m_prefs->value("newsSeen").toStringList();
    for (const auto &item : m_items) if (const auto one = item.toMap(); !seen.contains(one["id"].toString())) return one;
    return {};
}

void News::saw(const QString &id) {
    auto seen = m_prefs->value("newsSeen").toStringList();
    if (id.isEmpty() || seen.contains(id)) return;
    seen << id;
    m_prefs->set("newsSeen", seen.mid(qMax(0, seen.size() - 100)));
    emit changed();
}

void News::fetch() {
    if (m_busy) return;
    const QUrl from(m_testing ? qEnvironmentVariable("BILI_NEWS") : QStringLiteral("https://bili.gvqi.top/news"));
    if (from.isEmpty()) return emit fetched(false);
    m_busy = true;
    QNetworkRequest request(from);
    request.setRawHeader("Accept", "application/json");
    request.setHeader(QNetworkRequest::UserAgentHeader, "Bili-Space");
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::SameOriginRedirectPolicy);
    auto *reply = m_net.get(request);
    // 太大的不等它下完
    connect(reply, &QNetworkReply::downloadProgress, reply, [reply](qint64 got) { if (got > most) reply->abort(); });
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        m_busy = false;
        const bool good = reply->error() == QNetworkReply::NoError && reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200;
        if (good) {
            m_items = clean(reply->readAll(), QStringLiteral(BILI_VERSION), QDate::currentDate());
            emit changed();
        }
        emit fetched(good);
    });
}

QVariantList News::clean(const QByteArray &body, const QString &version, const QDate &today) {
    static const QRegularExpression id(QStringLiteral("^[A-Za-z0-9._-]{1,64}$")), number(QStringLiteral("^\\d{1,4}(\\.\\d{1,4}){0,3}$"));
    QVariantList out;
    if (body.size() > most) return out;
    // 和文档一样按字节数限制，太长的整项不要
    const auto text = [](const QJsonValue &value, qsizetype limit) { const auto s = value.toString(); return s.toUtf8().size() <= limit ? s : QString(); };
    // 1.0 和 1.0.0 一样
    const auto parts = [](const QString &v) { QList<int> all; for (const auto &one : v.split('.')) all << one.toInt(); while (all.size() < 4) all << 0; return all; };
    for (const auto &value : QJsonDocument::fromJson(body).object()["items"].toArray()) {
        if (out.size() >= 10) break;
        const auto item = value.toObject();
        const auto key = text(item["id"], 64), title = text(item["title"], 80);
        if (!id.match(key).hasMatch() || title.trimmed().isEmpty()) continue;
        const auto least = item["minVersion"].toString(), last = item["maxVersion"].toString();
        if (number.match(least).hasMatch() && parts(version) < parts(least)) continue;
        if (number.match(last).hasMatch() && parts(last) < parts(version)) continue;
        // 后台会写成 2027-01-29T23:59:00，只看日期
        if (const auto until = QDate::fromString(item["until"].toString().left(10), Qt::ISODate); until.isValid() && today > until) continue;
        if (const auto kinds = item["platforms"].toArray(); !kinds.isEmpty() && !kinds.contains("windows") && !kinds.contains("remaster")) continue;
        // 链接有两种写法：{ url, label }，或者直接一个地址
        const auto link = item["link"];
        const auto to = text(link.isObject() ? link["url"] : link, 512);
        const auto label = link.isObject() ? text(link["label"], 48) : QString();
        const QUrl url(to, QUrl::StrictMode);
        const bool fine = url.isValid() && url.scheme() == "https" && !url.host().isEmpty() && url.userInfo().isEmpty();
        out << QVariantMap{{"id", key}, {"title", title}, {"text", text(item["text"], 1200)}, {"link", fine ? to : QString()}, {"label", label.isEmpty() ? QStringLiteral("查看详情") : label}};
    }
    return out;
}
