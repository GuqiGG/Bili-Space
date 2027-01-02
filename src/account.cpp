#include "account.h"
#include <QPainter>
#include <QBuffer>
#include <QImageReader>
#include "vault.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QQmlEngine>
#include <QSaveFile>
#include <algorithm>
#include <cmath>
#include <utility>

static constexpr int mostAccounts = 30;

// 空间页自带的头图，接口有时只给编号
static QString stockBanner(int id) {
    static const QHash<int, const char *> names{{1, "spring"}, {2, "bike"}, {5, "become_idol"}, {11, "universe"}, {10, "star_war"}, {12, "ace_agent"}, {3, "starry_sky"}, {14, "sunny"}, {6, "greenery"}, {13, "wonderland"}, {15, "extracurricular"}, {4, "star_cluster"}, {7, "lolita"}, {9, "dark_door"}};
    const auto name = names.value(id);
    return name ? QStringLiteral("https://i0.hdslb.com/bfs/static/jinkela/long/images/fresh_space_toutu_%1.png").arg(QLatin1String(name)) : QString();
}

// 话题的几个接口在另一台服务器上
// 哪些地址不在 api.bilibili.com 上
static QString hostOf(const QString &path) {
    if (path.startsWith("/x/topic/pub/")) return QStringLiteral("app");
    if (path.startsWith("/audio/music-service-c/")) return QStringLiteral("www");
    if (path.startsWith("/x/sys-msg/")) return QStringLiteral("message");
    for (const auto head : {"/x/im/", "/x/bplus/im/", "/session_svr/", "/svr_sync/", "/web_im/", "/link_setting/", "/lottery_svr/"})
        if (path.startsWith(QLatin1String(head))) return QStringLiteral("api.vc");
    for (const auto head : {"/xlive/", "/room/", "/live_user/", "/msg/send", "/av/v1/SuperChat/"})
        if (path.startsWith(QLatin1String(head))) return QStringLiteral("api.live");
    return QStringLiteral("api");
}
// 私信的编号有十九位，JS 的数字装不下，换成字
static QJsonValue exact(const QJsonValue &value) {
    if (value.isObject()) {
        auto all = value.toObject();
        for (auto it = all.begin(); it != all.end(); ++it) it.value() = exact(it.value());
        return all;
    }
    if (value.isArray()) {
        QJsonArray all;
        for (const auto &one : value.toArray()) all.append(exact(one));
        return all;
    }
    if (value.isDouble())
        if (const auto n = value.toInteger(); n > (1ll << 53) || n < -(1ll << 53)) return QString::number(n);
    return value;
}
static bool allowed(const QString &path) { return path.startsWith("/x/") || path.startsWith("/pgc/") || path.startsWith("/audio/music-service") || hostOf(path) == "api.vc" || hostOf(path) == "api.live"; }
// 界面里的数字都是浮点数，整十万直接转成字会变成 1e+05，B站认不得
static QString plain(const QVariant &value) {
    if (value.typeId() == QMetaType::Double)
        if (const double v = value.toDouble(); v == std::floor(v) && std::abs(v) < 9e15) return QString::number(qint64(v));
    return value.toString();
}
static qint64 now() { return QDateTime::currentSecsSinceEpoch(); }
static bool ours(const QString &domain) { return domain == "bilibili.com" || domain.endsWith(".bilibili.com") || !Api::mirror.isEmpty(); }
static bool looksLikeMid(const QString &mid) {
    return !mid.isEmpty() && mid.size() <= 20 && std::all_of(mid.begin(), mid.end(), [](QChar c) { return c >= '0' && c <= '9'; });
}
static QString valueOf(const QList<QNetworkCookie> &cookies, const char *name) {
    for (const auto &cookie : cookies)
        if (cookie.name() == name) return QString::fromUtf8(cookie.value());
    return {};
}
static QString idOf(const QJsonValue &value) { return value.isString() ? value.toString() : QString::number(value.toInteger()); }

Account::Account(const QString &file, const QString &old, QObject *parent) : QObject(parent), m_file(file) {
    m_poll.setSingleShot(true);
    connect(&m_poll, &QTimer::timeout, this, &Account::poll);
    // 每分钟看一次未读，窗口在后台时不看；资料十分钟对一次
    m_beat.setInterval(60 * 1000);
    connect(&m_beat, &QTimer::timeout, this, [this] {
        if (qGuiApp->applicationState() != Qt::ApplicationActive) return;
        refreshUnread(55);
        if (now() - m_navAt > 600) refresh();
    });
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState state) { if (state == Qt::ApplicationActive) refreshUnread(60); });
    if (QFile::exists(m_file)) load(); else if (!old.isEmpty()) inherit(old);
    m_api.setCookies(m_visitor);
    if (!m_active.isEmpty() && enter(m_active)) refresh();
}

Account::~Account() = default;

// ---------- 存盘

void Account::load() {
    QFile source(m_file);
    if (!source.open(QIODevice::ReadOnly)) return;
    const auto root = QJsonDocument::fromJson(source.readAll()).object();
    if (root["schema"].toInt() != 1) return;
    for (const auto &line : QJsonDocument::fromJson(vault::unseal(root["visitor"].toString().toLatin1())).array()) m_visitor << QNetworkCookie::parseCookies(line.toString().toLatin1());
    for (const auto &value : root["accounts"].toArray()) {
        const auto item = value.toObject();
        Entry entry{item["mid"].toString(), item["name"].toString(), Api::picture(item["face"].toString()), item["sealed"].toString().toLatin1(), item["expired"].toBool()};
        if (looksLikeMid(entry.mid) && !entry.sealed.isEmpty() && !find(entry.mid) && m_entries.size() < mostAccounts) m_entries << entry;
    }
    if (const auto *entry = find(root["active"].toString()); entry && !entry->expired) m_active = entry->mid;
}

void Account::inherit(const QString &file) {
    QFile source(file);
    if (!source.open(QIODevice::ReadOnly) || source.size() > 4 * 1024 * 1024) return;
    const auto root = QJsonDocument::fromJson(source.readAll()).object();
    if (root["schema"].toInt() != 2) return;
    for (const auto &value : root["accounts"].toArray()) {
        const auto item = value.toObject();
        const auto mid = item["mid"].toString();
        if (!looksLikeMid(mid) || find(mid) || m_entries.size() >= mostAccounts) continue;
        // 两边用的是同一种加密，都只有这个 Windows 用户打得开
        QList<QNetworkCookie> cookies;
        for (const auto &one : QJsonDocument::fromJson(vault::unseal(item["protected"].toString().toLatin1())).array()) {
            const auto from = one.toObject();
            const auto domain = from["domain"].toString();
            if (from["name"].toString().isEmpty() || !ours(domain.startsWith('.') ? domain.mid(1) : domain)) continue;
            QNetworkCookie cookie(from["name"].toString().toUtf8(), from["value"].toString().toUtf8());
            cookie.setDomain(domain);
            cookie.setPath(from["path"].toString("/"));
            cookie.setSecure(from["secure"].toBool());
            cookie.setHttpOnly(from["httpOnly"].toBool());
            if (!from["session"].toBool(true) && from["expires"].toDouble() > 0) cookie.setExpirationDate(QDateTime::fromSecsSinceEpoch(qint64(from["expires"].toDouble())));
            cookies << cookie;
        }
        if (valueOf(cookies, "SESSDATA").isEmpty() || valueOf(cookies, "DedeUserID") != mid) continue;
        QJsonArray jar;
        for (const auto &cookie : std::as_const(cookies)) jar << QString::fromLatin1(cookie.toRawForm());
        const auto sealed = vault::seal(QJsonDocument(QJsonObject{{"cookies", jar}}).toJson(QJsonDocument::Compact));
        if (!sealed.isEmpty()) m_entries << Entry{mid, item["uname"].toString(), Api::picture(item["face"].toString()), sealed, false};
    }
    if (m_entries.isEmpty()) return;
    // 在网页版里退出登录的，这边也不自动登
    if (const auto *entry = find(root["active"].toString())) m_active = entry->mid;
    save();
}

void Account::save() {
    QJsonArray list;
    for (const auto &entry : m_entries) {
        QJsonObject item{{"mid", entry.mid}, {"name", entry.name}, {"face", entry.face}, {"sealed", QString::fromLatin1(entry.sealed)}};
        if (entry.expired) item["expired"] = true;
        list << item;
    }
    QJsonArray visitor;
    for (const auto &cookie : std::as_const(m_visitor)) visitor << QString::fromLatin1(cookie.toRawForm());
    QDir().mkpath(QFileInfo(m_file).path());
    QSaveFile out(m_file);
    if (!out.open(QIODevice::WriteOnly)) return;
    out.write(QJsonDocument(QJsonObject{{"schema", 1}, {"active", m_active}, {"accounts", list}, {"visitor", QString::fromLatin1(vault::seal(QJsonDocument(visitor).toJson(QJsonDocument::Compact)))}}).toJson());
    out.commit();
}

Account::Entry *Account::find(const QString &mid) {
    const auto at = std::find_if(m_entries.begin(), m_entries.end(), [&](const Entry &entry) { return entry.mid == mid; });
    return mid.isEmpty() || at == m_entries.end() ? nullptr : &*at;
}

// 把一套 Cookie 加密存进它自己的那一格
void Account::remember(const QList<QNetworkCookie> &cookies, const QJsonObject &nav) {
    const auto mid = idOf(nav["mid"]);
    if (!looksLikeMid(mid)) return;
    QJsonArray jar;
    for (const auto &cookie : cookies)
        if (ours(cookie.domain().startsWith('.') ? cookie.domain().mid(1) : cookie.domain())) jar << QString::fromLatin1(cookie.toRawForm());
    const auto sealed = vault::seal(QJsonDocument(QJsonObject{{"cookies", jar}}).toJson(QJsonDocument::Compact));
    auto *entry = find(mid);
    if (!entry) {
        if (m_entries.size() >= mostAccounts) return emit say(QStringLiteral("最多保存 30 个账号"));
        m_entries << Entry{mid, {}, {}, {}, false};
        entry = &m_entries.last();
    }
    entry->name = nav["uname"].toString();
    entry->face = Api::picture(nav["face"].toString());
    entry->sealed = sealed;
    entry->expired = false;
    save();
    emit savedChanged();
    if (sealed.isEmpty()) emit say(QStringLiteral("登录没能保存，下次打开要重新登录"));
}

QVariantList Account::saved() const {
    QVariantList list;
    for (const auto &entry : m_entries) list << QVariantMap{{"mid", entry.mid}, {"name", entry.name}, {"face", entry.face}, {"current", entry.mid == m_active}, {"expired", entry.expired}};
    return list;
}

// ---------- 进出账号

// 只清内存里的，存盘的还在
void Account::leave() {
    clear();
    emit switched();
}

void Account::clear() {
    m_api.stop();
    m_waiting.clear();
    m_api.setCookies(m_visitor);
    m_active.clear();
    m_me.clear();
    m_sources.clear();
    m_feed = m_direct = {};
    m_statsAt = m_unreadAt = m_navAt = 0;
    m_beat.stop();
    emit meChanged();
    emit unreadChanged();
    emit savedChanged();
}

bool Account::enter(QString mid) {
    const auto *entry = find(mid);
    if (!entry) return false;
    const auto root = QJsonDocument::fromJson(vault::unseal(entry->sealed)).object();
    QList<QNetworkCookie> cookies;
    for (const auto &line : root["cookies"].toArray()) cookies << QNetworkCookie::parseCookies(line.toString().toLatin1());
    if (valueOf(cookies, "SESSDATA").isEmpty() || valueOf(cookies, "DedeUserID") != mid) return false;
    wear(mid, cookies);
    return true;
}

void Account::wear(QString mid, const QList<QNetworkCookie> &cookies) {
    const auto *entry = find(mid);
    const auto name = entry ? entry->name : QString(), face = entry ? entry->face : QString();
    clear();
    auto all = cookies;
    if (valueOf(all, "buvid3").isEmpty()) all << m_visitor;
    m_api.setCookies(all);
    m_active = mid;
    // 先用上次的名字和头像，网络回来再换成新的
    m_me = {{"mid", mid}, {"name", name}, {"face", face}};
    m_beat.start();
    emit meChanged();
    emit savedChanged();
    // 新的 Cookie 就位以后再通知，不然首页会用旧身份去读
    emit switched();
}

void Account::switchTo(const QString &mid) {
    if (mid == m_active) return;
    const auto *entry = find(mid);
    if (!entry) return;
    if (entry->expired) { startLogin(); emit say(QStringLiteral("这个账号的登录过期了，重新登录一次")); return; }
    const auto name = entry->name;
    if (!enter(mid)) return emit say(QStringLiteral("这个账号打不开了，重新登录一次"));
    save();
    refresh();
    emit say(QStringLiteral("已切换到 ") + name);
}

void Account::signOut() {
    const auto mid = m_active;
    if (mid.isEmpty()) return;
    m_entries.removeIf([&](const Entry &entry) { return entry.mid == mid; });
    leave();
    save();
    emit savedChanged();
    emit say(QStringLiteral("已退出登录"));
}

// ---------- 资料

void Account::refresh() {
    if (m_active.isEmpty()) return;
    m_navAt = now();
    m_api.get("api", "/x/web-interface/nav", {}, [this](const QJsonObject &body, const QString &error) {
        // 网络不好时留着上次的资料，不当成退出
        if (!error.isEmpty()) return;
        const auto data = body["data"].toObject();
        if (body["code"].toInt() == -101 || (body["code"].toInt() == 0 && !data["isLogin"].toBool())) {
            if (auto *entry = find(m_active)) entry->expired = true;
            leave();
            save();
            return emit say(QStringLiteral("登录过期了，重新登录一次"));
        }
        if (body["code"].toInt() != 0 || idOf(data["mid"]) != m_active) return;
        takeNav(data);
        // B站会换新的登录凭证，跟着存一份
        remember(m_api.cookies(), data);
        refreshUnread(0);
    });
}

void Account::takeNav(const QJsonObject &data) {
    m_me["name"] = data["uname"].toString();
    m_me["face"] = Api::picture(data["face"].toString());
    m_me["level"] = data["level_info"].toObject()["current_level"].toInt(-1);
    const auto wbi = data["wbi_img"].toObject();
    m_mixKey = Api::mixKey(wbi["img_url"].toString(), wbi["sub_url"].toString());
    takeStats("nav", data);
}

void Account::refreshStats() {
    // 头图还没拿到时多试几次
    if (m_active.isEmpty() || now() - m_statsAt < (m_me.contains("banner") ? 60 : 5)) return;
    m_statsAt = now();
    const auto ask = [this](const QString &source, const QString &path, const QUrlQuery &query) {
        m_api.get("api", path, query, [this, source](const QJsonObject &body, const QString &error) {
            if (error.isEmpty() && body["code"].toInt() == 0) takeStats(source, body["data"].toObject());
        }, 6000);
    };
    const QUrlQuery mine{{"mid", m_active}};
    ask("stat", "/x/web-interface/nav/stat", {});
    ask("up", "/x/space/upstat", mine);
    ask("info", "/x/space/myinfo", {});
    ask("space", "/x/space/v2/myinfo", {});
    ask("card", "/x/web-interface/card", mine);
    if (!m_mixKey.isEmpty()) ask("official", "/x/space/wbi/acc/info", Api::sign({{"mid", m_active}, {"platform", "web"}, {"web_location", "1550101"}}, m_mixKey, now()));
}

static QString firstText(std::initializer_list<QJsonValue> values) {
    for (const auto &value : values)
        if (const auto text = value.toString(); !text.isEmpty()) return text;
    return {};
}
static QJsonObject firstObject(std::initializer_list<QJsonValue> values) {
    for (const auto &value : values)
        if (const auto object = value.toObject(); !object.isEmpty()) return object;
    return {};
}

// 头图、挂件、会员标志散在好几个接口里，谁先回来先用谁，后面的再补
void Account::takeStats(const QString &source, const QJsonObject &data) {
    m_sources[source] = data;
    const auto nav = m_sources.value("nav"), info = m_sources.value("info"), space = m_sources.value("space"), official = m_sources.value("official");
    const auto card = m_sources.value("card")["card"].toObject(), stat = m_sources.value("stat");
    for (const auto &key : {QStringLiteral("follower"), QStringLiteral("following")})
        if (stat.contains(key)) m_me[key] = stat[key].toInteger();
    if (const auto up = m_sources.value("up"); up.contains("likes")) m_me["likes"] = up["likes"].toInteger();

    const auto photo = firstObject({official["top_photo_v2"], info["top_photo_v2"], space["toutu"]});
    const auto theme = firstObject({official["theme"], info["theme"], space["theme"]});
    const auto flat = firstText({official["top_photo"], info["top_photo"], space["top_photo"]});
    auto banner = firstText({photo["l_200h_img"], photo["l_img"], stockBanner(photo["sid"].toInt()), theme["toutu"], flat, m_sources.value("card")["space"].toObject()["l_img"]});
    // 会动的头图是视频，等播放器做好再说，先用静止的那张
    if (banner.section('?', 0, 0).endsWith(".mp4") || banner.section('?', 0, 0).endsWith(".webm")) banner = flat;
    if (const auto url = Api::picture(banner); !url.isEmpty()) m_me["banner"] = url;

    const auto pendant = firstObject({official["pendant"], info["pendant"], space["pendant"], card["pendant"], nav["pendant"]});
    m_me["pendant"] = Api::picture(firstText({pendant["image_enhance"], pendant["image"]}));
    const auto vip = firstObject({official["vip"], info["vip"], space["vip"], card["vip"], nav["vip"]});
    const auto type = vip["type"].toInt(vip["vipType"].toInt()), status = vip["status"].toInt(vip["vipStatus"].toInt());
    m_me["vip"] = type > 0 && status == 1;
    m_me["vipLabel"] = firstText({vip["label"].toObject()["text"], QStringLiteral("大会员")});
    m_me["smallVip"] = vip["avatar_subscript"].toInt() == 2;
    emit meChanged();
}

// ---------- 未读

static int count(const QJsonValue &value) { return int(std::clamp<qint64>(value.toInteger(), 0, 999999)); }

void Account::refreshUnread(int olderThanSeconds) {
    if (m_active.isEmpty() || now() - m_unreadAt < olderThanSeconds) return;
    m_unreadAt = now();
    const auto read = [this](const QString &path, const QUrlQuery &query, QJsonObject Account::*into) {
        m_api.get("api.vc", path, query, [this, into](const QJsonObject &body, const QString &error) {
            // 临时失败就留着上次的数
            if (!error.isEmpty() || body["code"].toInt() != 0 || !body["data"].isObject()) return;
            this->*into = body["data"].toObject();
            emit unreadChanged();
        }, 6000);
    };
    read("/x/im/web/msgfeed/unread", {{"build", "0"}, {"mobi_app", "web"}}, &Account::m_feed);
    read("/session_svr/v1/session_svr/single_unread", {{"unread_type", "0"}, {"build", "0"}, {"mobi_app", "web"}}, &Account::m_direct);
}

QVariantList Account::inbox() const {
    const int reply = count(m_feed["reply"]);
    return {reply ? reply : count(m_feed["recv_reply"]), count(m_feed["at"]), qMax(count(m_feed["recv_like"]), count(m_feed["like"])),
            count(m_feed["sys_msg"]) + count(m_direct["biz_msg_follow_unread"]) + count(m_direct["biz_msg_unfollow_unread"]) > 0,
            count(m_direct["follow_unread"]) + count(m_direct["unfollow_unread"]) > 0};
}

int Account::unread() const {
    int sum = qMax(count(m_feed["recv_like"]), count(m_feed["like"])) + qMax(count(m_feed["recv_reply"]), count(m_feed["reply"]) + count(m_feed["at"]));
    sum += count(m_feed[m_feed.contains("follow") ? "follow" : "follower"]);
    for (const auto key : {"up", "coin", "favorite", "danmu"}) sum += count(m_feed[QLatin1String(key)]);
    return sum + count(m_direct["follow_unread"]) + count(m_direct["unfollow_unread"]);
}

QVariantMap Account::letters() const { return {{"follow", count(m_direct["follow_unread"])}, {"stranger", count(m_direct["unfollow_unread"])}, {"dustbin", count(m_direct["dustbin_unread"])}}; }

void Account::markRead(const QString &kind) {
    QStringList keys;
    if (kind == "reply") keys = {"reply", "recv_reply"};
    else if (kind == "at") keys = {"at"};
    else if (kind == "love") keys = {"like", "recv_like"};
    else if (kind == "system") keys = {"sys_msg"};
    bool changed = false;
    for (const auto &key : keys)
        if (count(m_feed[key])) { m_feed[key] = 0; changed = true; }
    if (changed) emit unreadChanged();
}

bool Account::unreadDot() const { return inbox()[3].toBool(); }

// ---------- 扫码登录

void Account::setStage(const QString &stage, const QString &trouble) {
    m_stage = stage;
    m_trouble = trouble;
    emit stageChanged();
}

void Account::startLogin(bool adding, const QString &way) {
    m_adding = adding && signedIn();
    m_login = std::make_unique<Api>();
    m_poll.stop();
    m_code.clear();
    m_smsKey.clear();
    if (way.isEmpty()) return ask();
    setStage("form");
    // 和网页一样，登录之前先是一个普通访客
    ready([this, turn = m_login.get()] { if (m_login && m_login.get() == turn) m_login->setCookies(m_visitor); });
}

void Account::stopLogin() {
    if (m_stage.isEmpty()) return;
    m_poll.stop();
    if (m_login) m_login->stop();
    m_code.clear();
    m_ticket.clear();
    m_smsKey.clear();
    m_adding = false;
    setStage({});
}

void Account::ask() {
    m_code.clear();
    m_misses = 0;
    setStage("loading");
    m_login->get("passport", "/x/passport-login/web/qrcode/generate", {}, [this](const QJsonObject &body, const QString &error) {
        const auto data = body["data"].toObject();
        m_ticket = data["qrcode_key"].toString();
        m_code = data["url"].toString();
        if (!error.isEmpty() || body["code"].toInt() != 0 || m_ticket.isEmpty() || m_code.isEmpty()) {
            m_code.clear();
            return setStage("error", error.isEmpty() ? QStringLiteral("B站没给二维码，过一会儿再试") : error);
        }
        setStage("waiting");
        m_poll.start(1500);
    });
}

void Account::poll() {
    m_login->get("passport", "/x/passport-login/web/qrcode/poll", {{"qrcode_key", m_ticket}}, [this](const QJsonObject &body, const QString &error) {
        const auto answer = error.isEmpty() && body["code"].toInt() == 0 ? body["data"].toObject()["code"].toInt(-1) : -1;
        switch (answer) {
        case 0: return welcome();
        case 86038: m_code.clear(); return setStage("expired");
        case 86090: m_misses = 0; if (m_stage != "scanned") setStage("scanned"); break;
        case 86101: m_misses = 0; break;
        default:
            if (++m_misses >= 5) { m_code.clear(); return setStage("error", error.isEmpty() ? QStringLiteral("登录没有成功，再试一次") : error); }
        }
        m_poll.start(1500);
    });
}

// 手机上点了确认：先看清是谁，再存起来
void Account::welcome() {
    m_login->get("api", "/x/web-interface/nav", {}, [this](const QJsonObject &body, const QString &error) {
        const auto data = body["data"].toObject();
        const auto cookies = m_login->cookies();
        const auto mid = idOf(data["mid"]);
        if (!error.isEmpty() || !data["isLogin"].toBool() || valueOf(cookies, "SESSDATA").isEmpty() || valueOf(cookies, "DedeUserID") != mid) {
            m_code.clear();
            return setStage("error", error.isEmpty() ? QStringLiteral("登录没有成功，再试一次") : error);
        }
        const bool keep = m_adding && mid != m_active;
        remember(cookies, data);
        stopLogin();
        if (keep) return emit say(QStringLiteral("账号已添加，当前账号保持不变"));
        wear(mid, cookies);
        save();
        takeNav(data);
        m_navAt = now();
        refreshUnread(0);
        emit say(QStringLiteral("登录成功"));
    });
}

// ---------- 密码和短信登录

static QUrlQuery escaped(const QVariantMap &items) {
    QUrlQuery form;
    for (auto it = items.cbegin(); it != items.cend(); ++it) form.addQueryItem(it.key(), QString::fromUtf8(QUrl::toPercentEncoding(plain(it.value()))));
    return form;
}

void Account::captcha(const QJSValue &done) {
    if (!m_login) return;
    m_login->get("passport", "/x/passport-login/captcha", {{"source", "main_web"}}, [this, done](const QJsonObject &body, const QString &error) { answer(done, body, error); });
}

void Account::countries(const QJSValue &done) {
    if (!m_login) return;
    m_login->get("passport", "/x/passport-login/web/country", {}, [this, done](const QJsonObject &body, const QString &error) { answer(done, body, error); });
}

void Account::signIn(const QString &name, const QString &password, const QVariantMap &proof, const QJSValue &done) {
    if (!m_login) return;
    m_login->get("passport", "/x/passport-login/web/key", {{"_", QString::number(QDateTime::currentMSecsSinceEpoch())}}, [this, name, password, proof, done](const QJsonObject &body, const QString &error) {
        const auto data = body["data"].toObject();
        const auto sealed = error.isEmpty() ? vault::envelope(data["key"].toString().toLatin1(), (data["hash"].toString() + password).toUtf8()) : QByteArray();
        if (sealed.isEmpty()) return answer(done, {}, error.isEmpty() ? QStringLiteral("加密失败，请稍后再试") : error);
        auto items = proof;
        items.insert({{"source", "main_web"}, {"username", name}, {"password", QString::fromLatin1(sealed)}, {"go_url", "https://www.bilibili.com/"}});
        submit("/x/passport-login/web/login", escaped(items), done);
    });
}

void Account::sendCode(const QString &region, const QString &phone, const QVariantMap &proof, const QJSValue &done) {
    if (!m_login) return;
    auto items = proof;
    items.insert({{"source", "main_web"}, {"cid", region}, {"tel", phone}, {"go_url", "https://www.bilibili.com/"}});
    m_login->post("passport", "/x/passport-login/web/sms/send", escaped(items), [this, done](const QJsonObject &body, const QString &error) {
        if (error.isEmpty() && body["code"].toInt() == 0) m_smsKey = body["data"].toObject()["captcha_key"].toString();
        answer(done, body, error);
    });
}

void Account::signInByCode(const QString &region, const QString &phone, const QString &code, const QJSValue &done) {
    if (!m_login) return;
    if (m_smsKey.isEmpty()) return answer(done, {}, QStringLiteral("请先获取短信验证码"));
    submit("/x/passport-login/web/login/sms", escaped({{"source", "main_web"}, {"captcha_key", m_smsKey}, {"cid", region}, {"tel", phone}, {"code", code}, {"go_url", "https://www.bilibili.com/"}}), done);
}

void Account::submit(const QString &path, const QUrlQuery &form, const QJSValue &done) {
    m_login->post("passport", path, form, [this, done](const QJsonObject &body, const QString &error) {
        if (!error.isEmpty()) return answer(done, {}, error);
        if (body["code"].toInt() == 48007) return answer(done, {}, QStringLiteral("当前账号暂不支持在本版本登录"));
        if (body["code"].toInt() != 0) return answer(done, body, {});
        const auto data = body["data"].toObject();
        if (data.isEmpty()) return answer(done, {}, QStringLiteral("登录异常，请稍后再试"));
        // status 不是 0：密码或验证码没错，但还要去 B站的页面验证一次
        if (data["status"].toInt() != 0) return answer(done, {{"code", 0}, {"data", QJsonObject{{"url", data["url"]}, {"said", data["message"]}}}}, {});
        answer(done, {{"code", 0}, {"data", QJsonObject{}}}, {});
        welcome();
    }, 12000);
}

void Account::arrive(const QList<QNetworkCookie> &cookies) {
    if (!m_login) return;
    m_login->setCookies(cookies);
    welcome();
}

// ---------- 给界面用

void Account::ready(std::function<void()> go) {
    if (!m_api.cookie("buvid3").isEmpty()) return go();
    m_waiting << std::move(go);
    if (m_waiting.size() > 1) return;
    m_api.visit([this] {
        m_visitor.clear();
        for (const auto &cookie : m_api.cookies())
            if (cookie.name() == "buvid3" || cookie.name() == "b_nut") m_visitor << cookie;
        if (!m_visitor.isEmpty()) save();
        // 没拿到也继续：推荐接口本身不强制要求
        for (const auto &next : std::exchange(m_waiting, {})) next();
    });
}

void Account::get(const QString &path, const QVariantMap &query, const QJSValue &done) {
    if (!allowed(path) || !done.isCallable()) return;
    QUrlQuery items;
    for (auto it = query.cbegin(); it != query.cend(); ++it) items.addQueryItem(it.key(), plain(it.value()));
    const bool letters = hostOf(path) != "api" || path.startsWith("/x/msgfeed/");
    // 系统通知的接口，读也要带校验码
    if (hostOf(path) == "message") items.addQueryItem("csrf", m_api.cookie("bili_jct"));
    ask(path, items, [this, done, letters](const QJsonObject &body, const QString &error) { answer(done, letters ? exact(body).toObject() : body, error); });
}

void Account::ask(const QString &path, const QUrlQuery &items, Api::Done done) {
    if (!path.contains("/wbi/")) return m_api.get(hostOf(path), path, items, std::move(done));
    // 地址里有 wbi 的要签名。没登录时密钥还没有，先问一次
    if (!m_mixKey.isEmpty()) return m_api.get("api", path, Api::sign(items, m_mixKey, now()), std::move(done));
    m_api.get("api", "/x/web-interface/nav", {}, [this, path, items, done = std::move(done)](const QJsonObject &body, const QString &) {
        const auto wbi = body["data"].toObject()["wbi_img"].toObject();
        if (m_mixKey.isEmpty()) m_mixKey = Api::mixKey(wbi["img_url"].toString(), wbi["sub_url"].toString());
        m_api.get("api", path, m_mixKey.isEmpty() ? items : Api::sign(items, m_mixKey, now()), done);
    });
}

void Account::post(const QString &path, const QVariantMap &form, const QJSValue &done) { postSigned(path, {}, form, done); }

void Account::postSigned(const QString &path, const QVariantMap &query, const QVariantMap &form, const QJSValue &done) {
    if (!allowed(path)) return;
    if (!signedIn()) return answer(done, {}, QStringLiteral("登录后才能用"));
    // 要签名但密钥还没有，先问一次
    if (!query.isEmpty() && m_mixKey.isEmpty() && !m_asked) {
        return m_api.get("api", "/x/web-interface/nav", {}, [this, path, query, form, done](const QJsonObject &body, const QString &) {
            const auto wbi = body["data"].toObject()["wbi_img"].toObject();
            if (m_mixKey.isEmpty()) m_mixKey = Api::mixKey(wbi["img_url"].toString(), wbi["sub_url"].toString());
            m_asked = true;
            postSigned(path, query, form, done);
            m_asked = false;
        });
    }
    QUrlQuery items, head;
    for (auto it = form.cbegin(); it != form.cend(); ++it) items.addQueryItem(it.key(), QString::fromUtf8(QUrl::toPercentEncoding(plain(it.value()))));
    for (auto it = query.cbegin(); it != query.cend(); ++it) head.addQueryItem(it.key(), plain(it.value()));
    if (!query.isEmpty() && !m_mixKey.isEmpty()) head = Api::sign(head, m_mixKey, now());
    const bool letters = hostOf(path) == "api.vc" || hostOf(path) == "api.live";
    if (letters) items.addQueryItem("csrf_token", m_api.cookie("bili_jct"));
    m_api.post(hostOf(path), path, items, [this, done, letters](const QJsonObject &body, const QString &error) { answer(done, letters ? exact(body).toObject() : body, error); }, 8000, head);
}

void Account::postJson(const QString &path, const QVariantMap &body, const QJSValue &done) {
    if (!path.startsWith("/x/")) return;
    if (!signedIn()) return answer(done, {}, QStringLiteral("登录后才能用"));
    m_api.postJson("api", path, {{"csrf", m_api.cookie("bili_jct")}}, QJsonObject::fromVariantMap(body), [this, done](const QJsonObject &body, const QString &error) { answer(done, body, error); });
}

// 自己的头图：裁成 1920 比 200 的一条，at 是从上往下露出哪里（0 到 1）。传的是 base64
void Account::banner(const QUrl &file, double at, const QJSValue &done) {
    if (!signedIn()) return answer(done, {}, QStringLiteral("请先登录"));
    QImageReader reader(file.toLocalFile());
    reader.setDecideFormatFromContent(true);
    reader.setAutoTransform(true);
    auto image = reader.read();
    if (image.isNull()) return answer(done, {}, QStringLiteral("这张图读不出来"));
    if (image.width() < 1920 || image.height() < 200) return answer(done, {}, QStringLiteral("图片至少要 1920 × 200"));
    if (image.width() > 2560) image = image.scaledToWidth(2560, Qt::SmoothTransformation);
    const int high = qMin(image.height(), qRound(image.width() * 200. / 1920));
    image = image.copy(0, qRound((image.height() - high) * qBound(0., at, 1.)), image.width(), high);
    // 透明的地方垫白
    QImage flat(image.size(), QImage::Format_RGB32);
    flat.fill(Qt::white);
    { QPainter painter(&flat); painter.drawImage(0, 0, image); }
    QByteArray bytes;
    QBuffer buffer(&bytes);
    buffer.open(QIODevice::WriteOnly);
    flat.save(&buffer, "JPEG", 92);
    QUrlQuery form;
    form.addQueryItem("topphoto", QString::fromLatin1(QUrl::toPercentEncoding(QString::fromLatin1(bytes.toBase64()))));
    m_api.post("api", "/x/space/topphoto/upload", form, [this, done](const QJsonObject &body, const QString &error) { answer(done, body, error); }, 30000);
}

void Account::upload(const QUrl &file, const QJSValue &done, const QString &use) {
    const bool letter = use == "im";
    const auto refuse = [&](const QString &why) { answer(done, {}, why); };
    if (!signedIn()) return refuse(QStringLiteral("请先登录"));
    const auto path = file.toLocalFile();
    QImageReader reader(path);
    reader.setDecideFormatFromContent(true);
    const auto kind = reader.format();
    if (kind != "png" && kind != "jpeg" && kind != "jpg" && kind != "gif") return refuse(QStringLiteral("仅支持png、jpeg、jpg、gif"));
    const auto size = QFileInfo(path).size();
    if (letter && kind == "gif" && size > 1024 * 1024) return refuse(QStringLiteral("暂不支持超过1M的GIF图片发送"));
    if (letter && size > 20 * 1024 * 1024) return refuse(QStringLiteral("您选择的图片超过20M，无法发送，请重选"));
    if (kind == "gif" && size >= 8 * 1024 * 1024) return refuse(QStringLiteral("请上传小于8MB的Gif图片"));
    if (size >= 20 * 1024 * 1024) return refuse(QStringLiteral("请上传小于20MB的图片"));
    if (reader.size().width() < 10) return refuse(QStringLiteral("图片宽度不得小于10像素"));
    if (reader.size().height() < 10) return refuse(QStringLiteral("图片高度不得小于10像素"));
    m_api.upload("api", "/x/dynamic/feed/draw/upload_bfs", "file_up", path, kind == "png" ? "image/png" : kind == "gif" ? "image/gif" : "image/jpeg", letter ? QUrlQuery{{"biz", "im"}} : QUrlQuery{{"biz", "new_dyn"}, {"category", "daily"}}, [this, done, path](const QJsonObject &body, const QString &error) {
        // 粘贴进来的图是临时存的，传完就删
        if (QFileInfo(path).fileName().startsWith("bili-space-paste-")) QFile::remove(path);
        answer(done, body, error);
    });
}
void Account::answer(const QJSValue &done, const QJsonObject &body, const QString &error) {
    auto *engine = qjsEngine(this);
    if (!engine || !done.isCallable()) return;
    const int code = body["code"].toInt();
    const auto said = body["message"].toString();
    const auto trouble = !error.isEmpty() ? error : code == -101 ? QStringLiteral("登录过期了，重新登录一次") : !code ? QString() : !said.isEmpty() && said != "0" ? said : QStringLiteral("B站暂时没给内容，过一会儿再试");
    if (code == -101) refresh();
    auto call = done;
    if (const auto result = call.call({engine->toScriptValue(body[body.contains("data") || !body.contains("result") ? "data" : "result"].toVariant()), trouble, code}); result.isError()) qWarning().noquote() << "qrc: 回调出错" << result.toString();
}
