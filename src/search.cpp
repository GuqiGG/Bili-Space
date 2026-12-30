#include "search.h"
#include "account.h"
#include "feed.h"
#include "words.h"

#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>

static constexpr int mostHistory = 20, mostHints = 8, longest = 100;
static constexpr qint64 hintAge = 60, pageAge = 300;
static qint64 now() { return QDateTime::currentSecsSinceEpoch(); }

Search::Search(Account *account, const QString &folder, QObject *parent) : QObject(parent), m_account(account), m_file(folder + "/searches.json") {
    if (QFile in(m_file); in.open(QIODevice::ReadOnly))
        for (const auto &value : QJsonDocument::fromJson(in.readAll()).array())
            if (const auto term = value.toString().simplified().left(longest); !term.isEmpty() && !m_history.contains(term) && m_history.size() < mostHistory) m_history << term;
    m_pause.setSingleShot(true);
    m_pause.setInterval(180);
    connect(&m_pause, &QTimer::timeout, this, &Search::ask);
    // 换了账号，结果里的关注、播放权限会不一样
    connect(account, &Account::switched, this, [this] { m_pages.clear(); });
}

// ---------- 历史

void Search::keep(const QStringList &history) {
    if (history == m_history) return;
    m_history = history;
    if (QSaveFile out(m_file); out.open(QIODevice::WriteOnly)) {
        out.write(QJsonDocument(QJsonArray::fromStringList(m_history)).toJson(QJsonDocument::Compact));
        out.commit();
    }
    emit historyChanged();
}
void Search::add(const QString &term) {
    const auto word = term.simplified().left(longest);
    if (word.isEmpty()) return;
    auto next = m_history;
    next.removeAll(word);
    next.prepend(word);
    keep(next.mid(0, mostHistory));
}
void Search::remove(const QString &term) {
    auto next = m_history;
    next.removeAll(term);
    keep(next);
}
void Search::clear() { keep({}); }

// ---------- 联想

void Search::setHints(const QStringList &hints, const QString &note) {
    if (hints == m_hints && note == m_hintNote) return;
    m_hints = hints;
    m_hintNote = note;
    emit hintsChanged();
}

void Search::suggest(const QString &text) {
    if (text == m_typed && (m_pause.isActive() || !m_hints.isEmpty())) return;
    m_typed = text;
    ++m_asked;
    m_pause.stop();
    const auto known = m_known.constFind(text);
    if (known != m_known.cend() && now() - known->first < hintAge) return setHints(known->second, known->second.isEmpty() ? QStringLiteral("暂无建议") : QString());
    setHints({}, {});
    if (!text.trimmed().isEmpty()) m_pause.start();
}

void Search::ask() {
    const auto text = m_typed;
    QUrlQuery query;
    for (const auto &[name, value] : {std::pair<const char *, QString>{"term", text}, {"main_ver", "v1"}, {"highlight", "0"}}) query.addQueryItem(name, QString::fromLatin1(QUrl::toPercentEncoding(value)));
    m_account->api().get("s.search", "/main/suggest", query, [this, text, turn = m_asked](const QJsonObject &body, const QString &error) {
        if (turn != m_asked) return;
        if (!error.isEmpty() || body["code"].toInt() != 0) return setHints({}, QStringLiteral("暂时无法获取建议"));
        QStringList words;
        for (const auto &item : body["result"].toObject()["tag"].toArray())
            if (const auto word = item.toObject()["value"].toString().simplified(); !word.isEmpty() && word.size() <= longest && !words.contains(word) && words.size() < mostHints) words << word;
        if (m_known.size() >= 32) m_known.clear();
        m_known[text] = {now(), words};
        setHints(words, words.isEmpty() ? QStringLiteral("暂无建议") : QString());
    }, 5000);
}

// ---------- 结果

static QString words(const QJsonValue &value, bool hits = false) { return Words::plain(value.toString(), hits); }
// 有的数字接口给成字符串
static qint64 number(const QJsonValue &value) { return value.isString() ? value.toString().toLongLong() : value.toInteger(); }
static QString site(const QString &address) {
    const QUrl url(address.startsWith("//") ? "https:" + address : address);
    const auto host = url.host();
    const bool ours = host == "bilibili.com" || host.endsWith(".bilibili.com") || host == "biligame.com" || host.endsWith(".biligame.com") || host == "b23.tv";
    if (!ours || (url.scheme() != "https" && url.scheme() != "http")) return {};
    auto safe = url;
    safe.setScheme("https");
    return safe.toString();
}
// 4:33、982:32 这样的时长
static qint64 seconds(const QString &text) {
    qint64 sum = 0;
    for (const auto &part : text.split(':')) sum = sum * 60 + part.toLongLong();
    return sum;
}

static QVariantMap video(const QJsonObject &item) {
    static const QRegularExpression shape(QStringLiteral("^BV[A-Za-z0-9]{10}$"));
    const auto bvid = item["bvid"].toString();
    if (!shape.match(bvid).hasMatch()) return {};
    const auto length = Feed::clock(seconds(item["duration"].toString()));
    return {{"kind", "video"}, {"id", bvid}, {"bvid", bvid}, {"aid", number(item["aid"])}, {"title", words(item["title"])}, {"shown", Feed::breakable(words(item["title"], true))},
            {"cover", Api::picture(item["pic"].toString())}, {"name", words(item["author"])}, {"mid", QString::number(number(item["mid"]))}, {"play", Words::amount(number(item["play"]))},
            {"danmaku", item.contains("video_review") || item.contains("danmaku") ? Words::amount(number(item["video_review"])) : QString()}, {"length", length},
            {"date", Words::date(number(item["pubdate"]))}};
}
static QVariantMap person(const QJsonObject &item) {
    QVariantList films;
    for (const auto &one : item["res"].toArray())
        if (auto film = video(one.toObject()); !film.isEmpty()) { film.remove("danmaku"); film["name"] = QString(); films << film; }
    const auto proof = item["official_verify"].toObject();
    const int type = proof.contains("type") ? proof["type"].toInt() : 127;
    const auto said = words(proof["desc"]);
    return {{"kind", "user"}, {"mid", QString::number(number(item["mid"]))}, {"name", words(item["uname"])}, {"face", Api::picture(item["upic"].toString())}, {"level", item["level"].toInt()}, {"senior", item["is_senior_member"].toInt() == 1},
            {"proof", type == 0 || type == 1 ? type : -1}, {"line", QStringLiteral("%1粉丝 · %2个视频").arg(Words::amount(number(item["fans"]))).arg(number(item["videos"]))}, {"sign", type == 0 || type == 1 ? said : words(item["usign"])},
            {"room", number(item["room_id"])}, {"live", item["is_live"].toInt() == 1}, {"films", films}};
}
static QVariantMap media(const QJsonObject &item) {
    QVariantList parts;
    for (const auto &one : item["eps"].toArray()) {
        const auto part = one.toObject();
        parts << QVariantMap{{"title", words(part["title"])}, {"mark", words(part["index_title"])}, {"url", site(part["url"].toString())}};
    }
    const auto score = item["media_score"].toObject();
    return {{"kind", "media"}, {"title", words(item["title"])}, {"shown", words(item["title"], true)}, {"cover", Api::picture(item["cover"].toString())}, {"type", words(item["season_type_name"])}, {"style", words(item["styles"])},
            {"cast", words(item["cv"])}, {"about", words(item["desc"])}, {"score", score["score"].toDouble() > 0 ? QString::number(score["score"].toDouble(), 'f', 1) + QStringLiteral("分") : QString()},
            {"voters", number(score["user_count"]) > 0 ? QStringLiteral("%1人评分").arg(Words::amount(number(score["user_count"]))) : QString()}, {"url", site(item["goto_url"].toString().isEmpty() ? item["url"].toString() : item["goto_url"].toString())},
            {"parts", item["is_selection"].toInt() == 1 && item["ep_size"].toInt() > 0 ? parts : QVariantList()}, {"grid", item["selection_style"].toString() == "grid"}};
}
static QVariantMap host(const QJsonObject &item) {
    QStringList tags;
    for (const auto &tag : words(item["tags"]).split(',', Qt::SkipEmptyParts)) tags << tag.trimmed();
    return {{"kind", "host"}, {"mid", QString::number(number(item["uid"]))}, {"name", words(item["uname"])}, {"shown", words(item["uname"], true)}, {"face", Api::picture(item["uface"].toString())}, {"live", item["is_live"].toBool() || item["live_status"].toInt() == 1},
            {"line", QStringList{words(item["cate_name"]), QStringLiteral("%1人关注直播间").arg(Words::amount(number(item["attentions"])))}.filter(QRegularExpression(".")).join(QStringLiteral(" · "))}, {"tags", tags},
            {"url", "https://live.bilibili.com/" + QString::number(number(item["roomid"]))}};
}
static QVariantMap room(const QJsonObject &item) {
    const auto cover = item["user_cover"].toString(), watched = QString::number(number(item["watched_show"].toObject()["num"]));
    return {{"kind", "live"}, {"id", "live" + QString::number(number(item["roomid"]))}, {"title", words(item["title"])}, {"shown", Feed::breakable(words(item["title"], true))}, {"cover", Api::picture(cover.isEmpty() ? item["cover"].toString() : cover)},
            {"name", words(item["uname"])}, {"play", Words::amount(watched == "0" ? number(item["online"]) : watched.toLongLong())}, {"area", QString()}, {"url", "https://live.bilibili.com/" + QString::number(number(item["roomid"]))}};
}
static QVariantMap article(const QJsonObject &item) {
    return {{"kind", "article"}, {"title", words(item["title"])}, {"shown", words(item["title"], true)}, {"cover", Api::picture(item["image_urls"].toArray().first().toString())}, {"zone", words(item["category_name"])},
            {"line", QStringLiteral("%1点赞 · 评论 (%2条)").arg(Words::amount(number(item["like"]))).arg(Words::amount(number(item["reply"])))}, {"about", words(item["desc"])}, {"name", words(item["author"])}, {"mid", QString::number(number(item["mid"]))},
            {"date", QDateTime::fromSecsSinceEpoch(number(item["pub_time"])).toString("yyyy-MM-dd")}, {"url", "https://www.bilibili.com/read/cv" + QString::number(number(item["id"]))}};
}

template <typename Read> static QVariantList each(const QJsonValue &list, Read read) {
    QVariantList out;
    for (const auto &item : list.toArray())
        if (const auto one = read(item.toObject()); !one.isEmpty()) out << one;
    return out;
}

QVariantMap Search::read(const QString &tab, const QJsonObject &data) {
    QVariantMap out{{"page", data["page"].toInt(1)}, {"pages", data["numPages"].toInt()}, {"total", data["numResults"].toInt()}};
    const auto result = data["result"];
    if (tab == "all") {
        const auto info = data["pageinfo"].toObject();
        const auto count = [&](const char *name) { return info[QLatin1String(name)].toObject()["numResults"].toInt(); };
        out["counts"] = QVariantMap{{"video", count("video")}, {"bangumi", count("media_bangumi")}, {"pgc", count("media_ft")}, {"live", count("live_all") ? count("live_all") : count("live")}, {"article", count("article")}, {"user", count("bili_user")}};
        for (const auto &value : result.toArray()) {
            const auto type = value.toObject()["result_type"].toString();
            const auto list = value.toObject()["data"];
            if (type == "video") out["list"] = each(list, video);
            else if (type == "bili_user") out["user"] = each(list, person).value(0);
            else if (type == "media_bangumi" || type == "media_ft") out["media"] = out["media"].toList() + each(list, media);
            else if (type == "activity") out["cards"] = out["cards"].toList() + each(list, [](const QJsonObject &item) { if (words(item["title"]).isEmpty()) return QVariantMap(); return QVariantMap{{"kind", "event"}, {"title", words(item["title"])}, {"about", words(item["desc"])}, {"cover", Api::picture(item["cover"].toString())}, {"url", site(item["url"].toString())}}; });
            else if (type == "web_game") out["cards"] = out["cards"].toList() + each(list, [](const QJsonObject &item) {
                const QStringList go{QStringLiteral("预约"), QStringLiteral("下载"), QStringLiteral("购买"), QStringLiteral("进入")};
                QStringList line{words(item["game_tags"]), item["platform"].toString().isEmpty() ? QString() : QStringLiteral("支持") + words(item["platform"]).replace(QStringLiteral("、"), "/")};
                line.removeAll(QString());
                const auto grade = item["grade"].toDouble();
                return QVariantMap{{"kind", "game"}, {"title", words(item["game_name"])}, {"line", line.join(QStringLiteral("，"))}, {"about", QStringLiteral("简介：") + words(item["summary"])}, {"cover", Api::picture(item["game_icon"].toString())}, {"score", grade > 0 ? QString::number(grade, 'f', 1) + QStringLiteral("分") : QString()},
                                   {"go", go.value(item["game_status"].toInt(), go[1])}, {"url", site(item["game_link"].toString())}, {"mid", QString::number(number(item["official_account"]))}, {"talk", QStringLiteral("评论 (%1条)").arg(Words::amount(number(item["comment_num"])))}};
            });
        }
    } else if (tab == "live") {
        // 全部：主播和直播间分开给；只看主播时是一个列表
        if (result.isArray()) out["people"] = each(result, host);
        else {
            const auto info = data["pageinfo"].toObject();
            out["people"] = each(result.toObject()["live_user"], host);
            out["list"] = each(result.toObject()["live_room"], room);
            out["peopleTotal"] = info["live_user"].toObject()["numResults"].toInt();
            out["total"] = info["live_room"].toObject()["numResults"].toInt(out["total"].toInt());
        }
    } else out["list"] = each(result, tab == "video" ? video : tab == "article" ? article : tab == "user" ? person : media);
    return out;
}

int Search::look(const QVariantMap &what) {
    const int ticket = ++m_ticket;
    const auto tab = what["tab"].toString().isEmpty() ? QStringLiteral("all") : what["tab"].toString(), term = what["term"].toString().simplified().left(longest);
    const auto text = [&](const char *name) { return what[QLatin1String(name)].toString(); };
    const int page = qBound(1, what["page"].toInt() ? what["page"].toInt() : 1, 100);
    // 综合里不选排序时用综合接口，其余都是按类型搜，和网页一样
    const bool sorted = !text("order").isEmpty() || what["duration"].toInt() || what["from"].toLongLong();
    const bool whole = tab == "all" && !sorted;
    QMap<QString, QString> items{{"keyword", term}, {"page", QString::number(page)}, {"page_size", "42"}, {"platform", "pc"}, {"highlight", "1"}, {"single_column", "0"}, {"web_location", "1430654"}};
    // 上一页藏起来没显示的，从那里接着要
    if (what["offset"].toInt() > 0) items["dynamic_offset"] = text("offset");
    const auto shape = tab == "all" ? QStringLiteral("video") : tab;
    if (!whole) {
        const QHash<QString, QString> types{{"video", "video"}, {"bangumi", "media_bangumi"}, {"pgc", "media_ft"}, {"live", "live"}, {"article", "article"}, {"user", "bili_user"}};
        items["search_type"] = tab == "live" && text("kind") == "host" ? "live_user" : types.value(shape, "video");
        if (!text("order").isEmpty()) items["order"] = text("order");
        if (shape == "video") {
            if (what["duration"].toInt()) items["duration"] = text("duration");
            items["pubtime_begin_s"] = QString::number(what["from"].toLongLong());
            items["pubtime_end_s"] = QString::number(what["to"].toLongLong());
        } else if (shape == "article") {
            items["page_size"] = "20";
            items["category_id"] = QString::number(what["zone"].toInt());
        } else if (shape == "user") {
            items["page_size"] = "36";
            // 界面用 fans-up、level-up 表示从低到高
            items["order"] = text("order").section('-', 0, 0);
            items["order_sort"] = text("order").endsWith("-up") ? "1" : "0";
            items["user_type"] = QString::number(what["zone"].toInt());
        } else if (shape == "bangumi" || shape == "pgc") items["page_size"] = "12";
        else if (shape == "live" && text("order").isEmpty()) items["order"] = "online";
    }
    QUrlQuery query;
    for (auto it = items.cbegin(); it != items.cend(); ++it) query.addQueryItem(it.key(), QString::fromLatin1(QUrl::toPercentEncoding(it.value())));
    const auto key = query.toString(QUrl::FullyEncoded);
    if (const auto had = m_pages.constFind(key); had != m_pages.cend() && now() - had->first < pageAge) {
        QTimer::singleShot(0, this, [this, ticket, data = had->second] { emit found(ticket, data, {}); });
        return ticket;
    }
    m_account->ready([this, ticket, whole, query, key, read_ = whole ? QStringLiteral("all") : shape] {
        m_account->ask(whole ? "/x/web-interface/wbi/search/all/v2" : "/x/web-interface/wbi/search/type", query, [this, ticket, key, read_](const QJsonObject &body, const QString &error) {
            const auto data = body["data"].toObject();
            const int code = body["code"].toInt();
            // 有的时候不报错，只给一张要去验证的条子
            if (error.isEmpty() && (code == -352 || (!data.contains("result") && data.contains("v_voucher")))) return emit found(ticket, {{"gate", true}}, {});
            if (!error.isEmpty() || code != 0) return emit found(ticket, {}, error.isEmpty() ? QStringLiteral("哎呀！好像加载失败了>.<") : error);
            const auto out = read(read_, data);
            if (m_pages.size() >= 16) {
                auto oldest = m_pages.begin();
                for (auto it = m_pages.begin(); it != m_pages.end(); ++it) if (it->first < oldest->first) oldest = it;
                m_pages.erase(oldest);
            }
            m_pages[key] = {now(), out};
            emit found(ticket, out, {});
        });
    });
    return ticket;
}
