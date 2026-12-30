#pragma once
#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>
#include <QVariantList>

class Prefs;

// 公告：bili.gvqi.top/news。打开软件时要一次，之后每 3 小时一次；每条只自动弹一次，设置里能再看。
// 格式和旧版共用，见 Web_ver/docs/NEWS.md。platforms 写 remaster 就只发给重制版
class News : public QObject {
    Q_OBJECT
    // 现在有效的公告：id title text link label
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)
    // 还没看过的第一条，没有是空的
    Q_PROPERTY(QVariantMap next READ next NOTIFY changed)
public:
    News(Prefs *prefs, bool testing, QObject *parent = nullptr);
    void start();
    QVariantList items() const { return m_items; }
    QVariantMap next() const;
    Q_INVOKABLE void fetch();
    // 看过了，以后不再自动弹
    Q_INVOKABLE void saw(const QString &id);
    // 洗干净：只留认得的几项，太长的、格式不对的不要，不是发给这个版本的、过期的去掉
    static QVariantList clean(const QByteArray &body, const QString &version, const QDate &today);

signals:
    void changed();
    // 要过了，不管有没有要到
    void fetched(bool good);

private:
    Prefs *m_prefs;
    bool m_testing, m_busy = false;
    QNetworkAccessManager m_net;
    QTimer m_beat;
    QVariantList m_items;
};
