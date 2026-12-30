#include "api.h"

#include <QCryptographicHash>
#include <QFile>
#include <QHttpMultiPart>
#include <QJsonDocument>
#include <QNetworkCookieJar>
#include <QNetworkReply>
#include <QRegularExpression>
#include <algorithm>
#include <array>

class Api::Jar : public QNetworkCookieJar {
public:
    using QNetworkCookieJar::QNetworkCookieJar;
    QList<QNetworkCookie> all() const { return allCookies(); }
    void replace(const QList<QNetworkCookie> &cookies) { setAllCookies(cookies); }
};

Api::Api(QObject *parent) : QObject(parent), m_jar(new Jar) {
    m_net.setCookieJar(m_jar);
    m_net.setRedirectPolicy(QNetworkRequest::SameOriginRedirectPolicy);
}

QNetworkRequest Api::request(const QString &host, const QString &path, const QUrlQuery &query, int ms) const {
    QUrl url;
    url.setScheme("https");
    url.setHost(host + ".bilibili.com");
    url.setPath(path);
    url.setQuery(query);
    if (!mirror.isEmpty()) {
        url.setScheme(mirror.scheme());
        url.setHost(mirror.host());
        url.setPort(mirror.port());
    }
    QNetworkRequest request(url);
    request.setTransferTimeout(ms);
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
    request.setRawHeader("Referer", "https://www.bilibili.com/");
    return request;
}

void Api::listen(QNetworkReply *reply, Done done) {
    connect(reply, &QNetworkReply::finished, this, [this, reply, turn = m_turn, done = std::move(done)] {
        reply->deleteLater();
        if (turn != m_turn) return;
        const auto status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (status == 412 || status == 429) return done({}, QStringLiteral("B站说请求太频繁，过一会儿再试"));
        if (reply->error() != QNetworkReply::NoError) return done({}, QStringLiteral("连不上 B站，检查一下网络"));
        const auto body = QJsonDocument::fromJson(reply->readAll());
        if (!body.isObject()) return done({}, QStringLiteral("B站返回的内容看不懂，过一会儿再试"));
        done(body.object(), {});
    });
}

void Api::get(const QString &host, const QString &path, const QUrlQuery &query, Done done, int ms) { listen(m_net.get(request(host, path, query, ms)), std::move(done)); }

void Api::fetch(const QString &host, const QString &path, const QUrlQuery &query, std::function<void(const QByteArray &, const QString &)> done, int ms) {
    auto *reply = m_net.get(request(host, path, query, ms));
    connect(reply, &QNetworkReply::finished, this, [this, reply, turn = m_turn, done = std::move(done)] {
        reply->deleteLater();
        if (turn != m_turn) return;
        done(reply->error() == QNetworkReply::NoError ? reply->readAll() : QByteArray(), reply->error() == QNetworkReply::NoError ? QString() : QStringLiteral("连不上 B站，检查一下网络"));
    });
}

void Api::post(const QString &host, const QString &path, QUrlQuery form, Done done, int ms, const QUrlQuery &query) {
    // 登录之前还没有校验码，就不带
    if (const auto csrf = cookie("bili_jct"); !csrf.isEmpty()) form.addQueryItem("csrf", csrf);
    auto head = request(host, path, query, ms);
    head.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded");
    head.setRawHeader("Origin", "https://www.bilibili.com");
    listen(m_net.post(head, form.toString(QUrl::FullyEncoded).replace('+', "%2B").toUtf8()), std::move(done));
}

void Api::postJson(const QString &host, const QString &path, const QUrlQuery &query, const QJsonObject &body, Done done, int ms) {
    auto head = request(host, path, query, ms);
    head.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    listen(m_net.post(head, QJsonDocument(body).toJson(QJsonDocument::Compact)), std::move(done));
}

void Api::visit(std::function<void()> done) {
    auto head = request("www", "/", {}, 8000);
    head.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    auto *reply = m_net.get(head);
    // 只要响应头里的 Cookie，正文不下载
    connect(reply, &QNetworkReply::metaDataChanged, reply, &QNetworkReply::abort, Qt::QueuedConnection);
    connect(reply, &QNetworkReply::finished, this, [this, reply, turn = m_turn, done = std::move(done)] {
        reply->deleteLater();
        if (turn == m_turn) done();
    });
}

// 之前发出去的请求，回来了也不再理
void Api::stop() {
    ++m_turn;
    for (auto *reply : m_net.findChildren<QNetworkReply *>()) reply->abort();
}

QList<QNetworkCookie> Api::cookies() const { return m_jar->all(); }
QString Api::cookie(const char *name) const {
    for (const auto &cookie : m_jar->all())
        if (cookie.name() == name) return QString::fromUtf8(cookie.value());
    return {};
}
void Api::setCookies(const QList<QNetworkCookie> &cookies) { m_jar->replace(cookies); }

QString Api::mixKey(const QString &imageUrl, const QString &subUrl) {
    static constexpr std::array order{46, 47, 18, 2,  53, 8,  23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5,  49, 33, 9,
                                      42, 19, 29, 28, 14, 39, 12, 38, 41, 13};
    const auto raw = QUrl(imageUrl).fileName().section('.', 0, 0) + QUrl(subUrl).fileName().section('.', 0, 0);
    if (raw.size() != 64) return {};
    QString key;
    for (int i : order) key += raw[i];
    return key;
}

QUrlQuery Api::sign(QUrlQuery query, const QString &key, qint64 now) {
    query.addQueryItem("wts", QString::number(now));
    auto items = query.queryItems(QUrl::FullyDecoded);
    std::sort(items.begin(), items.end());
    QStringList parts;
    for (auto &[name, value] : items) {
        value.removeIf([](QChar c) { return QStringLiteral("!'()*").contains(c); });
        parts << QString::fromLatin1(QUrl::toPercentEncoding(name) + '=' + QUrl::toPercentEncoding(value));
    }
    const auto text = parts.join('&');
    QUrlQuery out(text);
    out.addQueryItem("w_rid", QString::fromLatin1(QCryptographicHash::hash((text + key).toUtf8(), QCryptographicHash::Md5).toHex()));
    return out;
}

void Api::upload(const QString &host, const QString &path, const QString &field, const QString &file, const QByteArray &type, const QUrlQuery &form, Done done, int ms) {
    auto *data = new QFile(file);
    if (!data->open(QIODevice::ReadOnly)) {
        delete data;
        return done({}, QStringLiteral("上传失败"));
    }
    auto *parts = new QHttpMultiPart(QHttpMultiPart::FormDataType);
    QHttpPart one;
    // 不把电脑上的文件名告诉服务器
    one.setHeader(QNetworkRequest::ContentTypeHeader, type);
    one.setHeader(QNetworkRequest::ContentDispositionHeader, "form-data; name=\"" + field + "\"; filename=\"image." + (type == "image/png" ? "png" : type == "image/gif" ? "gif" : "jpg") + "\"");
    one.setBodyDevice(data);
    data->setParent(parts);
    parts->append(one);
    auto rest = form.queryItems(QUrl::FullyDecoded);
    rest.append({"csrf", cookie("bili_jct")});
    for (const auto &[name, value] : std::as_const(rest)) {
        QHttpPart text;
        text.setHeader(QNetworkRequest::ContentDispositionHeader, "form-data; name=\"" + name + "\"");
        text.setBody(value.toUtf8());
        parts->append(text);
    }
    auto *reply = m_net.post(request(host, path, {}, ms), parts);
    parts->setParent(reply);
    listen(reply, std::move(done));
}

QString Api::picture(const QString &address) {
    QUrl url(address.startsWith("//") ? "https:" + address : address.startsWith("bfs/") ? "https://i0.hdslb.com/" + address : address);
    if (!mirror.isEmpty() && url.host() == mirror.host()) return url.toString();
    const auto host = url.host().toLower();
    const bool known = host.endsWith(".hdslb.com") || host.endsWith(".biliimg.com") || host.endsWith(".bilibili.com");
    if (!known || !url.userInfo().isEmpty() || (url.scheme() != "https" && url.scheme() != "http")) return {};
    url.setScheme("https");
    return url.toString();
}

// 按显示大小要小图，省流量也省内存。w、h 是物理像素
QString Api::thumb(const QString &address, int w, int h) {
    const auto url = picture(address);
    static const QRegularExpression plain(QStringLiteral("\\.hdslb\\.com/bfs/[^@?]+\\.(jpe?g|png|webp|avif)$"), QRegularExpression::CaseInsensitiveOption);
    return plain.match(url).hasMatch() ? url + QStringLiteral("@%1w_%2h_1c.webp").arg(w).arg(h) : url;
}
