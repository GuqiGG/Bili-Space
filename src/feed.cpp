#include "feed.h"
#include "account.h"
#include "open/plugins.h"
#include "prefs.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <algorithm>

static constexpr int firstFloor = 7, floorGap = 3;
static constexpr int mostWatched = 4000, mostFans = 2000;
static constexpr qint64 fansAge = 7 * 86400, fansRetry = 600;

static qint64 now() { return QDateTime::currentSecsSinceEpoch(); }

// ---------- 文字

QString Feed::amount(qint64 n) {
    const auto short_ = [](double v, const QString &unit) {
        auto text = QString::number(std::floor(v * 10 + 1e-6) / 10, 'f', 1);
        if (text.endsWith(".0")) text.chop(2);
        return text + unit;
    };
    return n >= 100000000 ? short_(double(n) / 1e8, QStringLiteral("亿")) : n >= 10000 ? short_(double(n) / 1e4, QStringLiteral("万")) : QString::number(qMax<qint64>(0, n));
}

QString Feed::breakable(const QString &title) {
    static const QRegularExpression inside(QStringLiteral("(?<=[A-Za-z0-9.,:/%_+\\-])(?=[A-Za-z0-9])"));
    return QString(title).replace(inside, QStringLiteral("\u200b"));
}

QString Feed::clock(qint64 s) {
    const auto two = [](qint64 v) { return QString::number(v).rightJustified(2, '0'); };
    return (s >= 3600 ? two(s / 3600) + ':' : QString()) + two(s / 60 % 60) + ':' + two(s % 60);
}

QString Feed::ago(qint64 then, const QDateTime &now) {
    if (then <= 0) return {};
    const auto at = QDateTime::fromSecsSinceEpoch(then);
    const auto gap = then > now.toSecsSinceEpoch() ? 0 : now.toSecsSinceEpoch() - then;
    if (gap < 60) return QStringLiteral("刚刚");
    if (gap < 3600) return QStringLiteral("%1分钟前").arg(gap / 60);
    if (gap < 86400) return QStringLiteral("%1小时前").arg(gap / 3600);
    const auto days = at.date().daysTo(now.date());
    if (days <= 1) return QStringLiteral("昨天 ") + at.toString("HH:mm");
    if (days <= 3) return QStringLiteral("%1天前").arg(days);
    return at.date().year() == now.date().year() ? at.toString(QStringLiteral("M月d日")) : at.toString("yyyy-M-d");
}

// ---------- 大卡片

struct Floor { const char *type, *hide; int season; };
// 出现的顺序，轮完一圈再从头来
static constexpr Floor floors[]{{"直播", "feedHideLive", 0},   {"番剧", "feedHideBangumi", 1}, {"国创", "feedHideBangumi", 4}, {"综艺", "feedHideBangumi", 7}, {"课堂", "feedHideCourse", 0},
                                {"电影", "feedHideBangumi", 2}, {"电视剧", "feedHideBangumi", 5}, {"纪录片", "feedHideBangumi", 3}, {"漫画", "feedHideManga", 0}};

QString Feed::nextFloor() {
    for (size_t i = 0; i < std::size(floors); ++i) {
        const auto &floor = floors[size_t(m_floorAt++) % std::size(floors)];
        const auto type = QString::fromUtf8(floor.type);
        if (!m_prefs->value(floor.hide).toBool() && !m_barren.contains(type)) return type;
    }
    return {};
}

void Feed::fetchFloor(const QString &type) {
    if (m_asking.contains(type)) return;
    const auto *floor = std::find_if(std::begin(floors), std::end(floors), [&](const Floor &f) { return type == QString::fromUtf8(f.type); });
    if (floor == std::end(floors)) return;
    m_asking << type;
    const auto finish = [this, type, turn = m_turn](const QList<QVariantMap> &cards) {
        m_asking.remove(type);
        if (turn != m_turn) return;
        // 这一类拿不到东西：空位去掉，这一轮不再要
        if (cards.isEmpty()) {
            m_barren << type;
            m_floors.removeIf([&](const QVariantMap &card) { return card["empty"].toBool() && card["type"] == type; });
            return arrange();
        }
        m_pools[type] += cards;
        fillFloors();
    };
    const auto card = [type](const QString &title, const QString &cover, const QString &url, const QString &sub, bool up) {
        return QVariantMap{{"kind", "floor"}, {"type", type}, {"title", title.simplified()}, {"shown", breakable(title.simplified())}, {"cover", Api::picture(cover)}, {"url", url}, {"sub", sub}, {"up", up}};
    };
    auto &api = m_account->api();
    if (type == QStringLiteral("直播")) {
        api.get("api.live", "/xlive/web-interface/v1/webMain/getMoreRecList", {{"platform", "web"}}, [=](const QJsonObject &body, const QString &) {
            QList<QVariantMap> out;
            for (const auto &value : body["data"].toObject()["recommend_room_list"].toArray()) {
                const auto item = value.toObject();
                auto one = card(item["title"].toString(), item["cover"].toString(), "https://live.bilibili.com/" + QString::number(item["roomid"].toInteger()), item["uname"].toString(), true);
                const auto watched = item["watched_show"].toObject()["num"].toInteger();
                one["play"] = amount(watched ? watched : item["online"].toInteger());
                one["area"] = item["area_v2_name"].toString();
                one["living"] = true;
                out << one;
            }
            finish(out);
        });
    } else if (type == QStringLiteral("课堂")) {
        api.get("api", "/pugv/app/web/floor/switch", {{"load_type", "1"}}, [=](const QJsonObject &body, const QString &) {
            QList<QVariantMap> out;
            for (const auto &value : body["data"].toObject()["season"].toArray()) {
                const auto item = value.toObject();
                auto one = card(item["title"].toString(), item["cover"].toString(), "https://www.bilibili.com/cheese/play/ss" + QString::number(item["id"].toInteger()), item["up_name"].toString(), true);
                one["play"] = amount(item["play"].toInteger());
                out << one;
            }
            finish(out);
        });
    } else if (type == QStringLiteral("漫画")) {
        api.postJson("manga", "/twirp/comic.v1.MainStation/Feed", {{"device", "pc"}, {"platform", "web"}}, {{"page_num", 1}, {"page_size", 10}}, [=](const QJsonObject &body, const QString &) {
            QList<QVariantMap> out;
            for (const auto &value : body["data"].toObject()["list"].toArray()) {
                const auto item = value.toObject();
                auto last = item["last_short_title"].toString();
                static const QRegularExpression number(QStringLiteral("^\\d+$"));
                if (number.match(last).hasMatch()) last = QStringLiteral("第%1话").arg(last);
                const auto tail = item["is_finish"].toInt() ? QStringLiteral("已完结") : last.isEmpty() ? QString() : QStringLiteral("更新至") + last;
                const auto style = item["style"].toArray().first().toString();
                out << card(item["title"].toString(), item["horizontal_cover"].toString(), "https://manga.bilibili.com/detail/mc" + QString::number(item["comic_id"].toInteger()), QStringList{style, tail}.filter(QRegularExpression(".")).join(QStringLiteral(" · ")), false);
            }
            finish(out);
        });
    } else {
        api.get("api", "/x/web-interface/index/ogv/rcmd", {{"request_cnt", "5"}, {"brush", "0"}, {"fresh_type", "0"}, {"season_type", QString::number(floor->season)}, {"web_location", "333.1007"}}, [=](const QJsonObject &body, const QString &) {
            QList<QVariantMap> out;
            for (const auto &value : body["data"].toObject()["items"].toArray()) {
                const auto item = value.toObject();
                const auto series = item["rcmd_reason"].toObject()["content"].toString();
                auto one = card(item["title"].toString(), item["cover"].toString(), "https://www.bilibili.com/bangumi/play/ss" + QString::number(item["season_id"].toInteger()), series.isEmpty() ? item["owner"].toObject()["name"].toString() : series, series.isEmpty());
                one["play"] = amount(item["stat"].toObject()["view"].toInteger());
                out << one;
            }
            finish(out);
        });
    }
}

// 空着的大卡片从对应的池子里拿一张；池子空了再去要
void Feed::fillFloors() {
    for (qsizetype i = 0; i < m_floors.size(); ++i) {
        if (!m_floors[i]["empty"].toBool()) continue;
        const auto type = m_floors[i]["type"].toString();
        auto &pool = m_pools[type];
        if (pool.isEmpty()) fetchFloor(type);
        else {
            auto card = pool.takeFirst();
            card["id"] = m_floors[i]["id"];
            m_floors[i] = card;
        }
    }
    arrange();
}

// ---------- 开始、换一批、翻页

Feed::Feed(Account *account, Prefs *prefs, const QString &folder, QObject *parent) : QAbstractListModel(parent), m_account(account), m_prefs(prefs), m_folder(folder) {
    // 插件开了、关了，首页跟着变
    if (Plugins::here) connect(Plugins::here, &Plugins::wrapsChanged, this, [this] { m_bent.clear(); if (!m_raw.isEmpty()) arrange(); }, Qt::QueuedConnection);
    QFile source(folder + "/feed.json");
    if (source.open(QIODevice::ReadOnly)) {
        const auto root = QJsonDocument::fromJson(source.readAll()).object();
        const auto watched = root["watched"].toObject(), fans = root["fans"].toObject();
        for (auto it = watched.begin(); it != watched.end(); ++it) m_watched[it.key()] = it.value().toInteger();
        for (auto it = fans.begin(); it != fans.end(); ++it) m_fans[it.key().toLongLong()] = {it.value()[0].toInteger(), it.value()[1].toInteger()};
        m_banner = Api::picture(root["banner"].toString());
    }
    m_later.setSingleShot(true);
    m_later.setInterval(1500);
    connect(&m_later, &QTimer::timeout, this, &Feed::saveMemory);
    connect(account, &Account::switched, this, [this] {
        m_fansAsking.clear();
        m_importedAt = 0;
        m_notes.clear();
        roll();
    });
    connect(prefs, &QQmlPropertyMap::valueChanged, this, [this](const QString &key) {
        if (key == "feedOnlyFollow") return roll();
        if (!key.startsWith("feed") && key != "watchedBadge") return;
        if (key.startsWith("feedHide") && key != "feedHideWatched") {
            // 大卡片换了种类，重新排一遍
            m_floors.clear();
            m_floorAt = 0;
        }
        arrange();
        if (key == "feedMinFans") {
            QList<qint64> mids;
            for (const auto &card : std::as_const(m_raw)) mids << card["mid"].toLongLong();
            learnFans(mids);
        }
    });
}

void Feed::saveMemory() {
    if (m_watched.size() > mostWatched) {
        QList<qint64> times = m_watched.values();
        std::sort(times.begin(), times.end());
        const auto from = times[times.size() - mostWatched * 9 / 10];
        m_watched.removeIf([&](auto it) { return it.value() < from; });
    }
    if (m_fans.size() > mostFans) m_fans.removeIf([](auto it) { return now() - it.value().second > fansAge / 2; });
    QJsonObject watched, fans;
    for (auto it = m_watched.cbegin(); it != m_watched.cend(); ++it) watched[it.key()] = it.value();
    for (auto it = m_fans.cbegin(); it != m_fans.cend(); ++it) fans[QString::number(it.key())] = QJsonArray{it->first, it->second};
    QDir().mkpath(m_folder);
    QSaveFile out(m_folder + "/feed.json");
    if (!out.open(QIODevice::WriteOnly)) return;
    out.write(QJsonDocument(QJsonObject{{"watched", watched}, {"fans", fans}, {"banner", m_banner}}).toJson(QJsonDocument::Compact));
    out.commit();
}

void Feed::roll() {
    ++m_turn;
    m_flying = 0;
    m_floorAt = 0;
    m_followOffset.clear();
    m_followDone = false;
    m_problem.clear();
    m_raw.clear();
    m_floors.clear();
    m_known.clear();
    m_barren.clear();
    m_asking.clear();
    refresh({});
    // 第一屏一次要两页，不用等滚动
    ++m_flying;
    m_waking = true;
    emit stateChanged();
    m_account->ready([this, turn = m_turn] {
        if (turn != m_turn) return;
        --m_flying;
        m_waking = false;
        more();
        if (!m_prefs->value("feedOnlyFollow").toBool()) more();
        importWatched();
        m_account->api().get("api", "/x/web-show/page/header/v2", {{"resource_id", "142"}}, [this](const QJsonObject &body, const QString &error) {
            const auto pic = Api::picture(body["data"].toObject()["pic"].toString());
            if (!error.isEmpty() || pic.isEmpty() || pic == m_banner) return;
            m_banner = pic;
            m_later.start();
            emit bannerChanged();
        });
    });
}

void Feed::more() {
    const bool follow = m_prefs->value("feedOnlyFollow").toBool();
    if (m_waking || m_flying >= (follow ? 1 : 2) || (follow && m_followDone)) return;
    ++m_flying;
    m_problem.clear();
    emit stateChanged();
    if (follow) fetchFollowed(); else fetch();
}

void Feed::done(const QString &problem) {
    m_flying = qMax(0, m_flying - 1);
    m_problem = problem;
    emit stateChanged();
}

void Feed::fetch() {
    const auto n = QString::number(++m_batch);
    m_account->api().get("api", "/x/web-interface/index/top/feed/rcmd", {{"ps", "12"}, {"fresh_type", "4"}, {"fresh_idx", n}, {"fresh_idx_1h", n}, {"brush", n}}, [this, turn = m_turn](const QJsonObject &body, const QString &error) {
        if (turn != m_turn) return;
        const auto items = body["data"].toObject()["item"].toArray();
        if (!error.isEmpty() || items.isEmpty()) return done(error.isEmpty() ? QStringLiteral("B站暂时没给推荐，过一会儿再试") : error);
        take(items);
        done();
    }, 12000);
}

// 只看关注：推荐里关注的人很少，直接换成关注动态里的投稿，按时间往下翻
void Feed::fetchFollowed() {
    if (!m_account->signedIn()) {
        m_followDone = true;
        return done(QStringLiteral("登录后才能只看关注"));
    }
    QUrlQuery query{{"timezone_offset", "-480"}, {"type", "video"}, {"platform", "web"}, {"page", "1"}};
    if (!m_followOffset.isEmpty()) query.addQueryItem("offset", m_followOffset);
    m_account->api().get("api", "/x/polymer/web-dynamic/v1/feed/all", query, [this, turn = m_turn](const QJsonObject &body, const QString &error) {
        if (turn != m_turn) return;
        if (!error.isEmpty() || body["code"].toInt() != 0) return done(error.isEmpty() ? QStringLiteral("B站暂时没给内容，过一会儿再试") : error);
        const auto data = body["data"].toObject();
        m_followOffset = data["offset"].toString();
        m_followDone = !data["has_more"].toBool() || m_followOffset.isEmpty();
        QJsonArray items;
        for (const auto &value : data["items"].toArray()) {
            const auto modules = value.toObject()["modules"].toObject();
            const auto video = modules["module_dynamic"].toObject()["major"].toObject()["archive"].toObject(), up = modules["module_author"].toObject();
            if (video["bvid"].toString().isEmpty()) continue;
            const auto number = [](const QString &text) {
                const double base = QString(text).remove(QRegularExpression(QStringLiteral("[^\\d.]"))).toDouble();
                return qint64(base * (text.contains(QStringLiteral("亿")) ? 1e8 : text.contains(QStringLiteral("万")) ? 1e4 : 1));
            };
            qint64 seconds = 0;
            for (const auto &part : video["duration_text"].toString().split(':')) seconds = seconds * 60 + part.toInt();
            const auto stat = video["stat"].toObject();
            items << QJsonObject{{"goto", "av"}, {"id", video["aid"].toString().toLongLong()}, {"bvid", video["bvid"]}, {"title", video["title"]}, {"pic", video["cover"]}, {"duration", seconds}, {"pubdate", up["pub_ts"].isString() ? up["pub_ts"].toString().toLongLong() : up["pub_ts"].toInteger()}, {"is_followed", 1},
                                 {"owner", QJsonObject{{"mid", up["mid"]}, {"name", up["name"]}}}, {"stat", QJsonObject{{"view", number(stat["play"].toString())}, {"danmaku", number(stat["danmaku"].toString())}}}};
        }
        take(items);
        done(items.isEmpty() && m_cards.isEmpty() ? QStringLiteral("关注的 UP 主最近没有投稿") : QString());
    }, 12000);
}

QVariantMap Feed::read(const QJsonObject &item) const {
    const auto kind = item["goto"].toString("av");
    const auto owner = item["owner"].toObject(), stat = item["stat"].toObject();
    QVariantMap card{{"title", item["title"].toString().simplified()}, {"shown", breakable(item["title"].toString().simplified())}, {"cover", Api::picture(item["pic"].toString())}, {"mid", owner["mid"].toInteger()}, {"name", owner["name"].toString()}, {"followed", item["is_followed"].toInt() == 1}, {"track", item["track_id"].toString()}};
    if (kind == "live") {
        const auto room = item["room_info"].toObject(), watched = room["watched_show"].toObject();
        card.insert({{"kind", "live"}, {"id", "live" + QString::number(room["room_id"].toInteger())}, {"aid", item["id"].toInteger()}, {"url", "https://live.bilibili.com/" + QString::number(room["room_id"].toInteger())}, {"play", watched["text_small"].toString()}, {"area", room["area"].toObject()["area_name"].toString()}});
        return card;
    }
    const auto bvid = item["bvid"].toString();
    static const QRegularExpression shape(QStringLiteral("^BV[A-Za-z0-9]{10}$"));
    if (kind != "av" || !shape.match(bvid).hasMatch()) return {};
    const auto reason = item["rcmd_reason"].toObject()["content"].toString();
    card.insert({{"kind", "video"}, {"id", bvid}, {"bvid", bvid}, {"aid", item["id"].toInteger()}, {"cid", item["cid"].toInteger()}, {"url", "https://www.bilibili.com/video/" + bvid}, {"view", stat["view"].toInteger()}, {"play", amount(stat["view"].toInteger())}, {"danmaku", amount(stat["danmaku"].toInteger())},
                 {"seconds", item["duration"].toInteger()}, {"length", clock(item["duration"].toInteger())}, {"date", ago(item["pubdate"].toInteger(), QDateTime::currentDateTime())}, {"reason", !reason.isEmpty() ? reason : card["followed"].toBool() ? QStringLiteral("已关注") : QString()}});
    return card;
}

void Feed::take(const QJsonArray &items) {
    QList<qint64> mids;
    for (const auto &value : items) {
        auto card = read(value.toObject());
        const auto id = card["id"].toString();
        // 广告、认不出来的留个空位，只用来数大卡片的间隔
        if (id.isEmpty() || m_known.contains(id)) { m_raw << QVariantMap(); continue; }
        m_known << id;
        m_raw << card;
        if (card["kind"] == "video" && !card["followed"].toBool()) mids << card["mid"].toLongLong();
    }
    arrange();
    learnFans(mids);
}

// ---------- 过滤：规则和旧版一样

QString Feed::reject(const QVariantMap &card) const {
    const auto name = card["name"].toString(), mid = card["mid"].toString(), title = card["title"].toString().toLower();
    for (const auto &up : m_prefs->value("feedBlockUps").toList())
        if (const auto text = up.toString().trimmed(); !text.isEmpty() && (text == name || text == mid)) return "up";
    if (const auto bvid = card["bvid"].toString(); !bvid.isEmpty() && m_prefs->value("feedHideVideos").toList().contains(bvid)) return "hidden";
    for (const auto &word : m_prefs->value("feedBlockWords").toList())
        if (const auto text = word.toString().trimmed().toLower(); !text.isEmpty() && title.contains(text)) return "word";
    if (card["kind"] == "live") return m_prefs->value("feedHideLive").toBool() ? "live" : m_prefs->value("feedOnlyFollow").toBool() && !card["followed"].toBool() ? "follow" : QString();
    if (m_prefs->value("feedOnlyFollow").toBool() && !card["followed"].toBool()) return "follow";
    if (m_prefs->value("feedHideWatched").toBool() && m_watched.contains(card["bvid"].toString())) return "watched";
    const auto shortest = m_prefs->value("feedMinDuration").toLongLong(), length = card["seconds"].toLongLong();
    if (shortest && length && length < shortest) return "duration";
    // 自己关注的，不用再替他筛
    if (card["followed"].toBool()) return {};
    if (const auto least = m_prefs->value("feedMinPlay").toLongLong(); least && card["view"].toLongLong() < least) return "play";
    if (const auto least = m_prefs->value("feedMinFans").toLongLong()) {
        // 还没问到粉丝数的先放着，问到再决定
        const auto known = m_fans.constFind(card["mid"].toLongLong());
        if (known != m_fans.constEnd() && known->first < least) return "fans";
    }
    return {};
}

// 粉丝数接口不用登录。同时最多问 6 个，问到的记一周；没问到的先放行，十分钟内不再问
void Feed::learnFans(const QList<qint64> &mids) {
    if (!m_prefs->value("feedMinFans").toLongLong()) return;
    for (const auto mid : mids) {
        const auto known = m_fans.constFind(mid);
        if (mid <= 0 || m_fansQueue.contains(mid) || m_fansAsking.contains(mid) || (known != m_fans.constEnd() && now() - known->second < fansAge) || now() - m_fansFailed.value(mid) < fansRetry) continue;
        m_fansQueue << mid;
    }
    while (m_fansAsking.size() < 6 && !m_fansQueue.isEmpty()) {
        const auto mid = m_fansQueue.takeFirst();
        m_fansAsking << mid;
        m_account->api().get("api", "/x/relation/stat", {{"vmid", QString::number(mid)}}, [this, mid](const QJsonObject &body, const QString &error) {
            m_fansAsking.remove(mid);
            const auto fans = body["data"].toObject()["follower"];
            if (error.isEmpty() && fans.isDouble()) { m_fans[mid] = {fans.toInteger(), now()}; m_later.start(); }
            else m_fansFailed[mid] = now();
            if (m_fansAsking.isEmpty()) arrange();
            learnFans({});
        });
    }
}

void Feed::saw(const QString &bvid) {
    if (bvid.isEmpty()) return;
    m_watched[bvid] = now();
    m_later.start();
    arrange();
}

// 手机上看过的也算：登录后把历史记录里最近的几页记下来。看了一分钟或一半就算看过
void Feed::importWatched() {
    if (!m_account->signedIn() || now() - m_importedAt < 1800 || (!m_prefs->value("feedHideWatched").toBool() && !m_prefs->value("watchedBadge").toBool())) return;
    m_importedAt = now();
    const auto step = [this](auto self, QUrlQuery query, int left) -> void {
        m_account->api().get("api", "/x/web-interface/history/cursor", query, [=, this](const QJsonObject &body, const QString &error) {
            const auto data = body["data"].toObject(), cursor = data["cursor"].toObject();
            const auto list = data["list"].toArray();
            if (!error.isEmpty() || list.isEmpty()) return;
            for (const auto &value : list) {
                const auto item = value.toObject();
                const auto at = item["progress"].toInteger(), length = item["duration"].toInteger();
                const auto bvid = item["history"].toObject()["bvid"].toString();
                if (!bvid.isEmpty() && (at == -1 || at >= 60 || (length && at * 2 >= length))) m_watched[bvid] = item["view_at"].toInteger(now());
            }
            m_later.start();
            arrange();
            if (left <= 1 || !cursor["view_at"].toInteger()) return;
            self(self, QUrlQuery{{"ps", "30"}, {"type", "archive"}, {"max", QString::number(cursor["max"].toInteger())}, {"view_at", QString::number(cursor["view_at"].toInteger())}, {"business", cursor["business"].toString("archive")}}, left - 1);
        });
    };
    step(step, QUrlQuery{{"ps", "30"}, {"type", "archive"}}, 4);
}

// ---------- 排成一行一行

int Feed::rowCount(const QModelIndex &parent) const { return parent.isValid() ? 0 : int((m_cards.size() + m_columns - 1) / m_columns); }

QVariantList Feed::cells(int row) const {
    QVariantList out;
    for (qsizetype i = qsizetype(row) * m_columns; i < qMin<qsizetype>(m_cards.size(), qsizetype(row + 1) * m_columns); ++i) out << m_cards[i];
    return out;
}

QVariant Feed::data(const QModelIndex &index, int role) const { return role == Qt::UserRole && index.row() < rowCount() ? QVariant(cells(index.row())) : QVariant(); }

void Feed::setColumns(int columns) {
    columns = qBound(1, columns, 12);
    if (columns == m_columns) return;
    beginResetModel();
    m_columns = columns;
    endResetModel();
    emit columnsChanged();
}

void Feed::arrange() {
    const bool badge = m_prefs->value("watchedBadge").toBool(), follow = m_prefs->value("feedOnlyFollow").toBool();
    // 插件要改首页：没过过的卡片一起给它看一遍，记住结果，不用每次都问
    const bool bend = Plugins::here && Plugins::here->wrapped("home");
    if (bend) {
        QVariantList fresh;
        for (const auto &card : m_raw + m_floors) if (!card.isEmpty() && !card["empty"].toBool() && !m_bent.contains(card["id"].toString())) { fresh << card; m_bent[card["id"].toString()] = {{"gone", true}}; }
        if (!fresh.isEmpty()) for (const auto &card : Plugins::here->through("home", fresh).toList()) if (const auto one = card.toMap(); m_bent.contains(one["id"].toString())) m_bent[one["id"].toString()] = one;
    }
    QList<QVariantMap> next;
    qsizetype floor = 0;
    bool wanted = false;
    for (qsizetype i = 0; i < m_raw.size(); ++i) {
        if (auto card = m_raw[i]; !card.isEmpty()) {
            const auto id = card["id"].toString();
            if (bend) card = m_bent.value(id, card);
            if (m_notes.contains(id)) card.insert(m_notes[id]);
            if (badge && m_watched.contains(card["bvid"].toString())) card["seen"] = true;
            if (!card["gone"].toBool() && reject(card).isEmpty()) next << card;
        }
        if (follow || i + 1 < firstFloor || (i + 1 - firstFloor) % floorGap) continue;
        if (floor >= m_floors.size()) {
            const auto type = nextFloor();
            if (type.isEmpty()) continue;
            m_floors << QVariantMap{{"kind", "floor"}, {"type", type}, {"empty", true}, {"id", QStringLiteral("floor%1").arg(m_floors.size())}};
            wanted = true;
        }
        auto between = m_floors[floor++];
        if (bend) between = m_bent.value(between["id"].toString(), between);
        if (!between["gone"].toBool()) next << between;
    }
    refresh(next);
    if (wanted) QMetaObject::invokeMethod(this, &Feed::fillFloors, Qt::QueuedConnection);
}

// 只动变了的行，滚动位置和已经显示的图片都不受影响
void Feed::refresh(const QList<QVariantMap> &next) {
    const auto rowsFor = [this](qsizetype n) { return int((n + m_columns - 1) / m_columns); };
    const int before = rowsFor(m_cards.size()), after = rowsFor(next.size());
    QList<int> touched;
    for (int row = 0; row < qMin(before, after); ++row) {
        const auto from = qsizetype(row) * m_columns;
        if (m_cards.mid(from, m_columns) != next.mid(from, m_columns)) touched << row;
    }
    if (after < before) {
        beginRemoveRows({}, after, before - 1);
        m_cards = next;
        endRemoveRows();
    } else if (after > before) {
        beginInsertRows({}, before, after - 1);
        m_cards = next;
        endInsertRows();
    } else m_cards = next;
    for (const int row : touched) emit dataChanged(index(row), index(row), {Qt::UserRole});
    emit stateChanged();
}

// ---------- 卡片上的操作

void Feed::mark(const QString &id, const QString &key, const QVariant &value) {
    if (value.isValid()) m_notes[id][key] = value; else m_notes[id].remove(key);
    arrange();
}

void Feed::later(const QVariantMap &card) {
    if (!m_account->signedIn()) return emit say(QStringLiteral("登录后才能加稍后再看"));
    const auto id = card["id"].toString();
    const bool on = !card["later"].toBool();
    m_account->api().post("api", on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", {{"aid", card["aid"].toString()}}, [this, id, on](const QJsonObject &body, const QString &error) {
        if (!error.isEmpty() || body["code"].toInt() != 0) return emit say(!error.isEmpty() ? error : body["code"].toInt() == 90001 ? QStringLiteral("稍后再看满了，先清理一些") : QStringLiteral("没有成功，过一会儿再试"));
        mark(id, "later", on ? QVariant(true) : QVariant());
    });
}

void Feed::dislike(const QVariantMap &card, int reason) {
    if (!m_account->signedIn()) return emit say(QStringLiteral("登录后才能告诉 B站不感兴趣"));
    const auto id = card["id"].toString();
    // 先变样子，失败了再变回来
    mark(id, "disliked", reason);
    m_account->api().post("api", "/x/web-interface/feedback/dislike", {{"app_id", "100"}, {"platform", "5"}, {"from_spmid", ""}, {"spmid", "333.1007.0.0"}, {"goto", card["kind"] == "live" ? "live" : "av"}, {"id", card["aid"].toString()}, {"mid", card["mid"].toString()}, {"track_id", card["track"].toString()}, {"feedback_page", "1"}, {"reason_id", QString::number(reason)}}, [this, id](const QJsonObject &body, const QString &error) {
        if (error.isEmpty() && body["code"].toInt() == 0) return;
        mark(id, "disliked", {});
        emit say(error.isEmpty() ? QStringLiteral("没有成功，过一会儿再试") : error);
    });
}

void Feed::forgive(const QVariantMap &card) {
    const auto id = card["id"].toString();
    const auto reason = card["disliked"];
    mark(id, "disliked", {});
    m_account->api().post("api", "/x/web-interface/feedback/dislike/cancel", {{"app_id", "100"}, {"platform", "5"}, {"from_spmid", ""}, {"spmid", "333.1007.0.0"}, {"goto", card["kind"] == "live" ? "live" : "av"}, {"id", card["aid"].toString()}, {"mid", card["mid"].toString()}, {"track_id", card["track"].toString()}, {"feedback_page", "1"}, {"reason_id", reason.toString()}}, [this, id, reason](const QJsonObject &body, const QString &error) {
        if (error.isEmpty() && body["code"].toInt() == 0) return;
        mark(id, "disliked", reason);
        emit say(error.isEmpty() ? QStringLiteral("没有撤销成功，过一会儿再试") : error);
    });
}

void Feed::block(const QVariantMap &card) {
    if (!m_account->signedIn()) return emit say(QStringLiteral("请先登录 B 站账号"));
    const auto id = card["id"].toString(), mid = card["mid"].toString(), name = card["name"].toString();
    if (card["blocking"].toBool()) return;
    mark(id, "blocking", true);
    m_account->api().post("api", "/x/relation/modify", {{"fid", mid}, {"act", "5"}, {"re_src", "11"}, {"gaia_source", "web_main"}}, [this, id, mid, name](const QJsonObject &body, const QString &error) {
        const auto code = body["code"].toInt();
        // 22120：早就拉黑过了
        if (!error.isEmpty() || (code != 0 && code != 22120)) {
            mark(id, "blocking", {});
            return emit say(QStringLiteral("拉黑失败：") + (!error.isEmpty() ? error : body["message"].toString()));
        }
        emit say(code ? QStringLiteral("该用户已被拉黑") : QStringLiteral("已将 \"%1\" 加入黑名单").arg(name));
        emit blocked(mid);
        for (const auto &one : std::as_const(m_raw))
            if (one["mid"].toString() == mid) m_notes[one["id"].toString()]["leaving"] = true;
        arrange();
        // 淡出以后再收走
        QTimer::singleShot(320, this, [this, mid] {
            for (const auto &one : std::as_const(m_raw))
                if (one["mid"].toString() == mid) m_notes[one["id"].toString()]["gone"] = true;
            arrange();
        });
    });
}
