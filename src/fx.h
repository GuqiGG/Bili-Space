#pragma once
#include <QHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QVariantMap>

class Account;

// 直播礼物的全屏特效：哪个礼物配哪段视频。清单有两千多条，一天问一次，精简以后存在本机
class Fx : public QObject {
    Q_OBJECT
public:
    Fx(Account *account, const QString &folder, bool testing, QObject *parent = nullptr);
    Q_INVOKABLE void load(const QString &room, const QString &parent, const QString &area);
    // 按礼物编号或者特效编号找：{ video, plan }，没有是空的
    Q_INVOKABLE QVariantMap find(const QString &gift, const QString &effect = {}) const;
    // 那段视频里颜色和透明度各在哪。问到了发 planned，问不到 plan 是空的
    Q_INVOKABLE void plan(const QString &address);
    Q_INVOKABLE int count() const { return int(m_gifts.size()); }

signals:
    void loaded();
    void planned(const QString &address, const QVariantMap &plan);

private:
    bool fine(const QString &address) const;
    void take(const QJsonObject &all);
    Account *m_account;
    QString m_file;
    bool m_testing, m_busy = false;
    QNetworkAccessManager m_net;
    QHash<QString, QStringList> m_gifts, m_effects;
    QHash<QString, QVariantMap> m_plans;
};
