#pragma once
#include <QHash>
#include <QMutex>
#include <QNetworkAccessManager>
#include <QObject>
#include <QStringList>
#include <QVariantList>

class Prefs;

// B站放视频的服务器（节点）。同一个文件在每个节点上都有，换个域名就能取。
// 这里记着哪个节点在这台电脑上快，给一个文件排出该去哪几个节点拿
class Nodes : public QObject {
    Q_OBJECT
    // 设置里「指定节点」那张表。每项：host name ms（没测过是 -2，超时是 -1）on
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    Q_PROPERTY(bool testing READ testing NOTIFY changed)
    Q_PROPERTY(QString verdict READ verdict NOTIFY changed)
public:
    Nodes(Prefs *prefs, const QString &folder, QObject *parent = nullptr);
    ~Nodes() override;
    static inline Nodes *here = nullptr;

    QVariantList list() const;
    bool testing() const { return m_left > 0; }
    QString verdict() const { return m_verdict; }
    Q_INVOKABLE void test();
    Q_INVOKABLE void toggle(const QString &host);
    // 选最快的三个。还没测过就返回 false
    Q_INVOKABLE bool pickFastest();

    // 下面几个在下载线程里也会用到，自己带锁
    // urls 是 B站给的几个地址；回来的是按设置和实测排好的，前面的先用。P2P 的一律放最后
    // 首页预加载：先把开头几块取来
    Q_INVOKABLE void warm(const QStringList &videos, const QStringList &audios) const;
    Q_INVOKABLE QStringList spread(const QStringList &urls) const;
    // 只许去 B站放视频的域名
    static bool trusted(const QUrl &url);
    void good(const QString &host, qint64 firstByteMs, double bytesPerSecond);
    void bad(const QString &host);
    // 估计从这个节点拿 bytes 要多少毫秒
    double guess(const QString &host, qint64 bytes) const;
    bool known(const QString &host) const;

signals:
    void changed();
    void say(const QString &text);

private:
    struct Record { double first = 0, speed = 0, weight = 0; qint64 at = 0; int fails = 0; };
    void save() const;
    Prefs *m_prefs;
    QString m_file, m_verdict;
    mutable QMutex m_lock;
    QHash<QString, Record> m_records;
    QString m_mode;
    QStringList m_chosen;
    QHash<QString, int> m_latency;
    int m_left = 0;
    qint64 m_saved = 0;
    QNetworkAccessManager m_net;
};
