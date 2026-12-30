#include "market.h"

#include <QCryptographicHash>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QSaveFile>
#include <QUrlQuery>

#include "../vault.h"
#include "plugins.h"

static constexpr int mostCode = 512 * 1024;
static bool named(const QString &id) {
    static const QRegularExpression good(QStringLiteral("^[a-z0-9][a-z0-9._-]{0,39}$"));
    return good.match(id).hasMatch() && !id.contains("..");
}
// 陌生人写的字：去掉换行、看不见的和会改变方向的字符，太长的截断
static QString tame(const QJsonValue &value, int most) {
    static const QRegularExpression odd(QStringLiteral("[\\x{0000}-\\x{001f}\\x{007f}\\x{200b}-\\x{200f}\\x{202a}-\\x{202e}\\x{2066}-\\x{2069}]+"));
    return value.toString().replace(odd, " ").trimmed().left(most);
}

Market::Market(Plugins *plugins, const QString &folder, bool testing, QObject *parent) : QObject(parent), m_plugins(plugins), m_file(folder + "/market-key.bin"), m_base("https://bili.gvqi.top/plugins") {
    m_net.setTransferTimeout(20000);
    m_net.setRedirectPolicy(QNetworkRequest::SameOriginRedirectPolicy);
    // 测试时只连本机的服务端
    if (testing) {
        const QUrl mine(qEnvironmentVariable("BILI_MARKET"));
        m_base = mine.host() == "127.0.0.1" ? mine.toString() : QStringLiteral("http://127.0.0.1:9/plugins");
    }
}

QString Market::key(bool create) {
    static const QRegularExpression good(QStringLiteral("^[a-f0-9]{64}$"));
    if (!m_key.isEmpty()) return m_key;
    if (QFile file(m_file); file.open(QIODevice::ReadOnly)) {
        const auto text = QString::fromLatin1(vault::unseal(file.readAll()));
        if (good.match(text).hasMatch()) return m_key = text;
    }
    if (!create) return {};
    quint32 raw[8];
    QRandomGenerator::system()->fillRange(raw);
    const auto fresh = QByteArray(reinterpret_cast<const char *>(raw), sizeof raw).toHex();
    const auto sealed = vault::seal(fresh);
    QSaveFile file(m_file);
    // 存不下来就别用：上传了以后再也改不了、删不掉
    if (sealed.isEmpty() || !file.open(QIODevice::WriteOnly) || file.write(sealed) != sealed.size() || !file.commit()) return {};
    return m_key = QString::fromLatin1(fresh);
}

void Market::call(const QByteArray &method, const QString &path, const QJsonObject &body, const QString &key, Done done) {
    QNetworkRequest request{QUrl(m_base + path)};
    request.setHeader(QNetworkRequest::UserAgentHeader, "Bili-Space");
    if (!key.isEmpty()) request.setRawHeader("Authorization", "Bearer " + key.toLatin1());
    QByteArray data;
    if (!body.isEmpty()) {
        request.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
        data = QJsonDocument(body).toJson(QJsonDocument::Compact);
    }
    auto *reply = m_net.sendCustomRequest(request, method, data);
    connect(reply, &QNetworkReply::finished, this, [reply, done = std::move(done)] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (!status) return done({}, QStringLiteral("连不上插件市场，请检查网络后重试"));
        const auto answer = QJsonDocument::fromJson(reply->read(2 * 1024 * 1024)).object();
        if (status >= 200 && status < 300 && !answer.isEmpty()) return done(answer, {});
        const auto why = tame(answer["error"], 200);
        done({}, !why.isEmpty() ? why : status == 404 ? QStringLiteral("插件市场还没开放") : QStringLiteral("插件市场出错了，请稍后再试"));
    });
}

QVariantMap Market::plain(const QJsonObject &item) {
    QStringList grants;
    for (const auto &grant : item["grants"].toArray()) grants << grant.toString();
    return {{"id", item["id"].toString()}, {"name", tame(item["name"], 80)}, {"description", tame(item["description"], 300)}, {"author", tame(item["author"], 60)}, {"version", tame(item["version"], 32)},
        {"downloads", item["downloads"].toInt()}, {"updated", item["updatedAt"].toString().left(10)}, {"mine", item["mine"].toBool()}, {"hidden", item["hidden"].toBool()}, {"grants", grants}};
}

void Market::find(const QString &words, const QString &sort) {
    m_words = words.trimmed().left(60);
    m_sort = sort;
    m_items.clear();
    m_page = 0;
    m_pages = 1;
    fetch(1);
}

void Market::next() {
    if (!m_loading) fetch(m_page + 1);
}

void Market::fetch(int page) {
    const int turn = ++m_turn;
    m_loading = true;
    m_error.clear();
    emit changed();
    QUrlQuery query{{"for", "remaster"}, {"q", QString::fromLatin1(QUrl::toPercentEncoding(m_words))}, {"sort", m_sort == "hot" ? "hot" : "new"}, {"page", QString::number(page)}};
    if (m_sort == "mine") query.addQueryItem("mine", "1");
    call("GET", "?" + query.toString(QUrl::FullyEncoded), {}, key(false), [this, turn, page](const QJsonObject &data, const QString &error) {
        if (turn != m_turn) return;
        m_loading = false;
        m_error = error;
        if (error.isEmpty()) {
            m_page = page;
            m_pages = data["pages"].toInt(1);
            m_ready = data["supports"].toArray().contains("remaster");
            QSet<QString> have;
            for (const auto &item : std::as_const(m_items)) have << item.toMap()["id"].toString();
            for (const auto &one : data["items"].toArray()) {
                const auto item = one.toObject();
                // 老的服务端不认得 for，会把旧版的也给过来，那些装不了
                if (item["for"].toString() == "remaster" && named(item["id"].toString()) && !have.contains(item["id"].toString())) m_items << plain(item);
            }
        }
        emit changed();
    });
}

void Market::look() {
    if (const auto who = key(false); !who.isEmpty())
        call("GET", "?for=remaster&mine=1", {}, who, [this](const QJsonObject &data, const QString &error) {
            if (!error.isEmpty()) return;
            m_ready = data["supports"].toArray().contains("remaster");
            m_mine.clear();
            for (const auto &one : data["items"].toArray())
                if (one.toObject()["for"].toString() == "remaster") m_mine[one.toObject()["id"].toString()] = plain(one.toObject());
            emit changed();
        });
    for (const auto &one : m_plugins->list()) {
        const auto plugin = one.toMap();
        const auto id = plugin["id"].toString(), version = plugin["version"].toString();
        if (!plugin["market"].toBool()) continue;
        call("GET", '/' + id, {}, {}, [this, id, version](const QJsonObject &data, const QString &error) {
            const auto fresh = tame(data["version"], 32);
            if (!error.isEmpty() || data["for"].toString() != "remaster" || !newer(fresh, version)) { if (m_updates.remove(id)) emit changed(); return; }
            m_updates[id] = fresh;
            emit changed();
        });
    }
}

void Market::install(const QString &id) {
    if (!named(id) || m_busy.contains(id)) return;
    m_busy << id;
    emit changed();
    call("GET", '/' + id + "/download", {}, {}, [this, id](const QJsonObject &data, const QString &error) {
        m_busy.remove(id);
        const auto finish = [this](const QString &why) { emit changed(); emit say(why); };
        if (!error.isEmpty()) return finish(error);
        const auto code = data["code"].toString().toUtf8();
        const auto name = tame(data["name"], 80);
        if (data["id"].toString() != id || data["for"].toString() != "remaster" || name.isEmpty() || code.isEmpty() || code.size() > mostCode
            || QCryptographicHash::hash(code, QCryptographicHash::Sha256).toHex() != data["sha256"].toString().toLatin1()) return finish(QStringLiteral("插件市场返回的内容不对"));
        const bool had = m_plugins->has(id);
        const auto got = m_plugins->adopt(id, {{"id", id}, {"name", name}, {"version", tame(data["version"], 32)}, {"description", tame(data["description"], 300)}, {"author", tame(data["author"], 60)}, {"main", "main.js"}, {"grant", data["grants"].toArray()}, {"market", true}}, code);
        if (const auto why = got["error"].toString(); !why.isEmpty()) return finish(why);
        m_updates.remove(id);
        if (!had)
            for (auto &one : m_items)
                if (auto item = one.toMap(); item["id"] == id) { item["downloads"] = item["downloads"].toInt() + 1; one = item; }
        const auto grants = got["grants"].toStringList();
        if (grants.isEmpty()) finish((had ? QStringLiteral("已更新：") : QStringLiteral("已安装并启用：")) + name); else emit changed();
        if (!grants.isEmpty()) emit installed(id, name, grants);
    });
}

void Market::remove(const QString &id) {
    const auto who = key(false);
    if (!named(id) || who.isEmpty() || m_busy.contains(id)) return;
    m_busy << id;
    emit changed();
    call("DELETE", '/' + id, {}, who, [this, id](const QJsonObject &, const QString &error) {
        m_busy.remove(id);
        if (error.isEmpty()) {
            m_mine.remove(id);
            m_items.removeIf([&id](const QVariant &one) { return one.toMap()["id"] == id; });
        }
        emit changed();
        emit say(error.isEmpty() ? QStringLiteral("已从市场删除") : error);
    });
}

void Market::report(const QString &id, const QString &reason) {
    if (!named(id) || reason.trimmed().size() < 2) return;
    call("POST", '/' + id + "/report", {{"reason", reason.trimmed().left(200)}}, {}, [this](const QJsonObject &, const QString &error) { emit say(error.isEmpty() ? QStringLiteral("已收到举报") : error); });
}

void Market::upload(const QString &id, const QVariantMap &what) {
    if (m_sending) return;
    const auto stop = [&](const QString &why) { emit uploaded(id, why); };
    if (!m_ready) return stop(QStringLiteral("市场的服务器还没更新，暂时传不了重制版的插件"));
    if (!m_plugins->has(id)) return stop(QStringLiteral("找不到这个插件"));
    const auto head = m_plugins->headOf(id);
    if (head["market"].toBool()) return stop(QStringLiteral("这是从市场安装的插件，不能再上传"));
    if (!m_plugins->single(id)) return stop(QStringLiteral("市场只收单个 .js 文件的插件，这个插件还带了别的文件"));
    const auto who = key(true);
    if (who.isEmpty()) return stop(QStringLiteral("没能在这台电脑上存下上传者的钥匙，先不传了"));
    m_sending = true;
    emit changed();
    const auto text = [&what](const char *name) { return what[QLatin1String(name)].toString().trimmed(); };
    call("POST", {}, {{"id", id}, {"for", "remaster"}, {"grants", head["grant"].toArray()}, {"name", text("name")}, {"description", text("description")}, {"version", text("version")}, {"author", text("author")}, {"code", QString::fromUtf8(m_plugins->code(id))}}, who,
        [this, id](const QJsonObject &data, const QString &error) {
            m_sending = false;
            if (error.isEmpty()) m_mine[id] = plain(data);
            emit changed();
            emit uploaded(id, error);
        });
}

// 1.10.0 比 1.9.0 新；- 和 + 后面的不看
bool Market::newer(const QString &a, const QString &b) {
    static const QRegularExpression tail(QStringLiteral("[-+].*$"));
    const auto x = QString(a).remove(tail).split('.'), y = QString(b).remove(tail).split('.');
    for (int i = 0; i < 4; ++i)
        if (const int one = x.value(i).toInt(), two = y.value(i).toInt(); one != two) return one > two;
    return false;
}
