#include "memo.h"

#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLocale>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSysInfo>

Memo::Memo(const QString &folder, bool testing, QObject *parent) : QObject(parent), m_file(folder + "/my-comments.json"), m_testing(testing) {
    if (QFile file(m_file); file.open(QIODevice::ReadOnly)) m_all = QJsonDocument::fromJson(file.readAll()).object();
    m_later.setSingleShot(true);
    m_later.setInterval(600);
    connect(&m_later, &QTimer::timeout, this, &Memo::save);
    m_watchFile = folder + "/watch-days.json";
    if (QFile file(m_watchFile); file.open(QIODevice::ReadOnly)) m_watch = QJsonDocument::fromJson(file.readAll()).object();
    m_watchLater.setSingleShot(true);
    m_watchLater.setInterval(30000);
    connect(&m_watchLater, &QTimer::timeout, this, &Memo::saveWatch);
}

Memo::~Memo() {
    if (m_later.isActive()) save();
    if (m_watchLater.isActive()) saveWatch();
}

void Memo::watched(double seconds) {
    // 电脑睡了一觉再醒来，中间那段不算
    if (!(seconds > 0) || seconds > 5) return;
    const auto day = QDate::currentDate().toString(Qt::ISODate);
    m_watch[day] = qMin(86400., m_watch[day].toDouble() + seconds);
    while (m_watch.size() > 90) m_watch.erase(m_watch.begin());
    if (!m_watchLater.isActive()) m_watchLater.start();
}

QVariantList Memo::week() const {
    QVariantList out;
    for (int back = 6; back >= 0; --back) {
        const auto day = QDate::currentDate().addDays(-back).toString(Qt::ISODate);
        out << QVariantMap{{"day", day}, {"seconds", qBound(0., m_watch[day].toDouble(), 86400.)}};
    }
    return out;
}

void Memo::saveWatch() {
    QSaveFile file(m_watchFile);
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write(QJsonDocument(m_watch).toJson(QJsonDocument::Compact));
    file.commit();
}

void Memo::save() {
    QSaveFile file(m_file);
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write(QJsonDocument(m_all).toJson(QJsonDocument::Compact));
    file.commit();
}

int Memo::keep(const QString &mid, const QVariantList &list) {
    static const QRegularExpression number(QStringLiteral("^\\d{1,20}$")), site(QStringLiteral("^https://([a-z0-9-]+\\.)*bilibili\\.com/"));
    if (!number.match(mid).hasMatch()) return 0;
    auto mine = m_all[mid].toObject(), items = mine["items"].toObject();
    int fresh = 0;
    for (const auto &value : list) {
        const auto one = value.toMap();
        const auto id = one["id"].toString(), text = one["text"].toString().left(4000), url = one["url"].toString().left(500);
        if (!number.match(id).hasMatch() || text.trimmed().isEmpty()) continue;
        auto old = items[id].toObject();
        if (old.isEmpty()) ++fresh;
        old["text"] = text;
        if (const auto at = one["at"].toLongLong(); at > 0) old["at"] = at;
        if (const auto title = one["title"].toString().left(200); !title.isEmpty()) old["title"] = title;
        if (site.match(url).hasMatch()) old["url"] = url;
        if (one["sent"].toBool()) old["sent"] = true;
        items[id] = old;
    }
    mine["items"] = items;
    m_all[mid] = mine;
    m_later.start();
    if (fresh) emit changed();
    return fresh;
}

void Memo::drop(const QString &mid, const QString &id) {
    auto mine = m_all[mid].toObject(), items = mine["items"].toObject();
    if (!items.contains(id)) return;
    items.remove(id);
    mine["items"] = items;
    m_all[mid] = mine;
    m_later.start();
    emit changed();
}

QVariantList Memo::list(const QString &mid, const QString &words) const {
    const auto items = m_all[mid].toObject()["items"].toObject();
    const auto want = words.trimmed();
    QList<QPair<QString, QJsonObject>> rows;
    for (auto it = items.begin(); it != items.end(); ++it) {
        const auto one = it.value().toObject();
        if (!want.isEmpty() && !one["text"].toString().contains(want, Qt::CaseInsensitive) && !one["title"].toString().contains(want, Qt::CaseInsensitive)) continue;
        rows << qMakePair(it.key(), one);
    }
    // 评论编号按时间递增；从回复里找回的没有日期，按编号排也不会乱
    std::sort(rows.begin(), rows.end(), [](const auto &a, const auto &b) { return a.first.size() != b.first.size() ? a.first.size() > b.first.size() : a.first > b.first; });
    QVariantList out;
    for (const auto &[id, one] : rows) out << QVariantMap{{"id", id}, {"text", one["text"].toString()}, {"at", one["at"].toInteger()}, {"title", one["title"].toString()}, {"url", one["url"].toString()}, {"sent", one["sent"].toBool()}};
    return out;
}

bool Memo::whole(const QString &mid) const { return m_all[mid].toObject()["whole"].toBool(); }
void Memo::setWhole(const QString &mid) {
    auto mine = m_all[mid].toObject();
    mine["whole"] = true;
    m_all[mid] = mine;
    m_later.start();
}

// ---------- 反馈

QString Memo::system() const { return QStringLiteral("%1 (%2)").arg(QSysInfo::prettyProductName(), QSysInfo::kernelVersion()); }

void Memo::send(const QString &kind, const QString &text, const QString &email, bool diag, const QString &page) {
    static const QRegularExpression mail(QStringLiteral("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$"));
    if (text.trimmed().size() < 4) return emit sent(false, QStringLiteral("再多写几个字吧。"));
    if (!email.isEmpty() && (email.size() > 254 || !mail.match(email).hasMatch())) return emit sent(false, QStringLiteral("邮箱格式好像不对，也可以留空。"));
    const auto now = QDateTime::currentMSecsSinceEpoch();
    if (m_last && now - m_last < 30000) return emit sent(false, QStringLiteral("提交得太快了，请半分钟后再试。"));
    m_last = now;
    QJsonObject body{{"kind", kind == "bug" || kind == "idea" ? kind : QStringLiteral("other")}, {"text", text.trimmed().left(4000)}, {"email", email}, {"version", QStringLiteral(BILI_VERSION)}, {"platform", "remaster-x64"}};
    if (diag) {
        body["os"] = system();
        body["locale"] = QLocale::system().name();
        body["page"] = page.left(32);
    }
    post(QJsonDocument(body).toJson(QJsonDocument::Compact), 0);
}

// 先发到网站；连不上再试第二个地址
void Memo::post(const QByteArray &body, int route) {
    const QStringList routes = m_testing ? QStringList{qEnvironmentVariable("BILI_MEMO")} : QStringList{QStringLiteral("https://bili.gvqi.top/feedback"), QStringLiteral("https://ntfy.gvqi.top/feedback")};
    if (route >= routes.size() || routes[route].isEmpty()) {
        m_last = 0;
        return emit sent(false, QStringLiteral("offline"));
    }
    QNetworkRequest request{QUrl(routes[route])};
    request.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    request.setHeader(QNetworkRequest::UserAgentHeader, "Bili-Space");
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(route ? 12000 : 8000);
    auto *reply = m_net.post(request, body);
    connect(reply, &QNetworkReply::finished, this, [this, reply, body, route] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (status >= 200 && status < 300) return emit sent(true, {});
        if (!status) return post(body, route + 1);
        m_last = 0;
        emit sent(false, status == 429 ? QStringLiteral("提交得太快了，请半分钟后再试。内容已保留。") : QStringLiteral("发送失败（%1），请稍后再试。内容已保留。").arg(status));
    });
}
