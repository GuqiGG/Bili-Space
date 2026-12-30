#include "words.h"
#include "api.h"
#include "feed.h"

#include <QRegularExpression>
#include <cmath>

QString Words::amount(qint64 n) {
    const auto rounded = [](double v, const QString &unit) {
        auto text = QString::number(std::floor(v * 10 + .5) / 10, 'f', 1);
        if (text.endsWith(".0")) text.chop(2);
        return text + unit;
    };
    return n >= 100000000 ? rounded(double(n) / 1e8, QStringLiteral("亿")) : n >= 10000 ? rounded(double(n) / 1e4, QStringLiteral("万")) : QString::number(qMax<qint64>(0, n));
}

QString Words::clock(qint64 seconds) { return Feed::clock(seconds); }

QString Words::plain(QString html, bool hits) {
    static const QRegularExpression from(QStringLiteral("<em[^>]*>"), QRegularExpression::CaseInsensitiveOption), to(QStringLiteral("</em>"), QRegularExpression::CaseInsensitiveOption), tag(QStringLiteral("<[^>]*>")), code(QStringLiteral("&#(x?)([0-9a-fA-F]{1,6});"));
    html.remove(hitFrom).remove(hitTo);
    html.replace(from, hits ? QString(hitFrom) : QString()).replace(to, hits ? QString(hitTo) : QString()).remove(tag);
    qsizetype at = 0;
    for (auto found = code.match(html, at); found.hasMatch(); found = code.match(html, at)) {
        const auto value = found.captured(2).toUInt(nullptr, found.captured(1).isEmpty() ? 10 : 16);
        const auto put = value > 31 && value < 0x110000 && !QChar::isSurrogate(value) ? QString(QChar::fromUcs4(value)) : QString();
        html.replace(found.capturedStart(), found.capturedLength(), put);
        at = found.capturedStart() + put.size();
    }
    // &amp; 放最后，不然 &amp;lt; 会被换两次
    return html.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&apos;", "'").replace("&nbsp;", " ").replace("&amp;", "&").simplified();
}

QString Words::dateAt(qint64 then, const QDateTime &at) {
    if (then <= 0) return {};
    const auto when = QDateTime::fromSecsSinceEpoch(then);
    const auto gap = qMax<qint64>(0, at.toSecsSinceEpoch() - then);
    if (gap < 60) return QStringLiteral("刚刚");
    if (gap < 3600) return QStringLiteral("%1分钟前").arg(gap / 60);
    if (gap < 86400) return QStringLiteral("%1小时前").arg(gap / 3600);
    const auto days = when.date().daysTo(at.date());
    if (days <= 1) return QStringLiteral("昨天");
    if (days <= 3) return QStringLiteral("%1天前").arg(days);
    return when.toString(when.date().year() == at.date().year() ? QStringLiteral("M月d日") : QStringLiteral("yyyy年M月d日"));
}

QVariantMap Words::film(const QVariantMap &item) {
    static const QRegularExpression shape(QStringLiteral("^BV[A-Za-z0-9]{10}$"));
    // 几个可能的名字里第一个有的
    const auto pick = [&](std::initializer_list<const char *> names) {
        for (const auto name : names)
            if (const auto value = item.value(QLatin1String(name)); value.isValid() && !value.isNull() && value.toString() != "") return value;
        return QVariant();
    };
    const auto bvid = pick({"bvid", "bv_id"}).toString();
    if (!shape.match(bvid).hasMatch()) return {};
    const auto stat = item["stat"].toMap(), count = item["cnt_info"].toMap(), up = item.contains("owner") ? item["owner"].toMap() : item["upper"].toMap();
    const auto first = [](const QVariant &a, const QVariant &b, const QVariant &c) { return a.isValid() ? a : b.isValid() ? b : c; };
    const auto play = first(stat.value("view"), count.value("play"), item.value("play")), said = first(stat.value("danmaku"), count.value("danmaku"), item.value("video_review"));
    const auto length = pick({"duration", "length"});
    qint64 seconds = 0;
    for (const auto &part : length.toString().split(':')) seconds = seconds * 60 + part.toLongLong();
    const auto title = pick({"title"}).toString();
    // 收藏里失效的视频 attr 不是 0
    const bool gone = item.value("attr").toInt() != 0;
    return {{"kind", "video"}, {"id", bvid}, {"bvid", bvid}, {"aid", pick({"aid", "id"}).toLongLong()}, {"cid", pick({"cid"}).isValid() ? pick({"cid"}).toLongLong() : item["ugc"].toMap()["first_cid"].toLongLong()},
            {"title", plain(title)}, {"desc", plain(pick({"description", "desc", "intro"}).toString()).left(400)}, {"shown", Feed::breakable(plain(title, true))}, {"cover", Api::picture(pick({"pic", "cover"}).toString())},
            // 播放量是「--」的视频不给数字
            {"play", play.isValid() && play.toString() != "--" ? amount(play.toLongLong()) : QStringLiteral("--")}, {"danmaku", said.isValid() ? amount(said.toLongLong()) : QString()},
            {"length", clock(seconds)}, {"seconds", seconds}, {"date", date(pick({"pubdate", "created", "pubtime"}).toLongLong())}, {"name", up.isEmpty() ? item["author"].toString() : up["name"].toString()},
            {"mid", QString::number((up.isEmpty() ? item["mid"] : up["mid"]).toLongLong())}, {"part", qBound(0., item["playback_position"].toDouble() / 100, 1.)}, {"kept", item["fav_time"].toLongLong()},
            {"badge", item["is_union_video"].toInt() ? QStringLiteral("合作") : item["is_charging_arc"].toBool() ? QStringLiteral("充电专属") : item["is_live_playback"].toInt() ? QStringLiteral("直播回放") : QString()}, {"gone", gone}};
}
