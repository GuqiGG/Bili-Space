#pragma once
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>
#include <QVariantList>

// 两件小事：记下自己发过的评论（B站没有这种列表），把反馈发给开发者
class Memo : public QObject {
    Q_OBJECT
public:
    Memo(const QString &folder, bool testing, QObject *parent = nullptr);
    ~Memo() override;

    // ---- 我的评论。按账号分开，只存在这台电脑上
    // 每条：id text at title url sent。信息全的留下，不互相覆盖成空的。返回新加了几条
    Q_INVOKABLE int keep(const QString &mid, const QVariantList &list);
    Q_INVOKABLE void drop(const QString &mid, const QString &id);
    // 新的在前面。words 是搜的词
    Q_INVOKABLE QVariantList list(const QString &mid, const QString &words = {}) const;
    // 以前的通知是不是都翻完了
    Q_INVOKABLE bool whole(const QString &mid) const;
    Q_INVOKABLE void setWhole(const QString &mid);

    // ---- 观看周报。只记每天看了几秒，留最近 90 天，不发给任何人
    Q_INVOKABLE void watched(double seconds);
    // 最近七天，最早的在前：[{ day: "2026-12-30", seconds }]
    Q_INVOKABLE QVariantList week() const;

    // ---- 反馈。kind：bug idea other；page 是在哪一页，diag 开着才带
    Q_INVOKABLE void send(const QString &kind, const QString &text, const QString &email, bool diag, const QString &page);
    Q_INVOKABLE QString system() const;

signals:
    void changed();
    // why 是 offline：两个地址都连不上
    void sent(bool good, const QString &why);

private:
    void save();
    void post(const QByteArray &body, int route);
    QString m_file;
    bool m_testing;
    QJsonObject m_all;
    QTimer m_later;
    QNetworkAccessManager m_net;
    qint64 m_last = 0;
    void saveWatch();
    QString m_watchFile;
    QJsonObject m_watch;
    QTimer m_watchLater;
};
