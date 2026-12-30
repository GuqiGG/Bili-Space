#pragma once
#include <QDateTime>
#include <QObject>
#include <QVariantMap>

// 各页共用的文字处理：数字、时长、日期、接口给的网页代码。界面里叫 Words
class Words : public QObject {
    Q_OBJECT
public:
    using QObject::QObject;
    // 四舍五入：97551 是 9.8万。首页推荐那边是直接截掉（Feed::amount），网页就是两种
    Q_INVOKABLE static QString amount(qint64 n);
    // 03:48、01:27:48
    Q_INVOKABLE static QString clock(qint64 seconds);
    // 刚刚、3小时前、昨天、3天前、12月21日、2025年12月1日
    Q_INVOKABLE static QString date(qint64 then) { return dateAt(then, QDateTime::currentDateTime()); }
    static QString dateAt(qint64 then, const QDateTime &now);
    // 标题里命中的字夹在这两个字符中间，HitText 把它们换成颜色
    static constexpr QChar hitFrom{0xE000}, hitTo{0xE001};
    // 去掉标签、换回 &amp; 这些
    Q_INVOKABLE static QString plain(QString html, bool hits = false);
    // 各个接口给的视频长得都不一样，统一成卡片：bvid aid cid title shown cover play danmaku length date name mid part badge gone
    Q_INVOKABLE static QVariantMap film(const QVariantMap &item);
};
