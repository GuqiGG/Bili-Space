#pragma once
#include <QAbstractListModel>
#include <QHash>
#include <QJsonObject>
#include <QSet>
#include <QTimer>
#include <QVariantMap>

class Account;
class Prefs;

// 首页推荐。对界面来说是一行一行的：每一行 cells 里有 columns 张卡片。
// 卡片是 QVariantMap，kind 是 video（视频）、live（推荐里的直播）、floor（番剧、直播这些大卡片）。
class Feed : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int columns READ columns WRITE setColumns NOTIFY columnsChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
    Q_PROPERTY(bool finished READ finished NOTIFY stateChanged)
    Q_PROPERTY(QString problem READ problem NOTIFY stateChanged)
    Q_PROPERTY(int count READ count NOTIFY stateChanged)
    Q_PROPERTY(QString banner READ banner NOTIFY bannerChanged)
public:
    Feed(Account *account, Prefs *prefs, const QString &folder, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override { return {{Qt::UserRole, "cells"}}; }

    int columns() const { return m_columns; }
    void setColumns(int columns);
    bool loading() const { return m_cards.isEmpty() && m_flying > 0; }
    bool busy() const { return m_flying > 0; }
    bool finished() const { return m_followDone; }
    QString problem() const { return m_problem; }
    int count() const { return int(m_cards.size()); }
    QString banner() const { return m_banner; }

    // 开始，或者换一批
    Q_INVOKABLE void roll();
    // 快滚到底了，再要一页
    Q_INVOKABLE void more();
    Q_INVOKABLE void later(const QVariantMap &card);
    // reason：1 内容不感兴趣，4 不想看此 UP 主
    Q_INVOKABLE void dislike(const QVariantMap &card, int reason);
    Q_INVOKABLE void forgive(const QVariantMap &card);
    Q_INVOKABLE void block(const QVariantMap &card);
    // 算作看过
    Q_INVOKABLE void saw(const QString &bvid);
    // 精选也按屏蔽名单和标题屏蔽词筛
    Q_INVOKABLE bool unwanted(const QVariantMap &card) const { const auto why = reject({{"bvid", card["bvid"]}, {"name", card["name"]}, {"mid", card["mid"]}, {"title", card["title"]}, {"followed", true}}); return why == "up" || why == "word" || why == "hidden"; }

    // 现在排出来的所有卡片，测试用
    Q_INVOKABLE QVariantList cards() const { return {m_cards.cbegin(), m_cards.cend()}; }

    // 标题折行：网页里英文和数字能从中间断开，标点不能跑到行首。在能断的地方塞零宽空格，交给排版去选
    static QString breakable(const QString &title);
    // 5156、1.9万、2亿
    static QString amount(qint64 n);
    // 03:48、01:27:48
    static QString clock(qint64 seconds);
    // 16小时前、昨天 09:39、3天前、12月21日、2025-12-1
    static QString ago(qint64 then, const QDateTime &now);

signals:
    void columnsChanged();
    void stateChanged();
    void bannerChanged();
    void say(const QString &text);
    // 拉黑成了。各个页面把他的东西收起来
    void blocked(const QString &mid);

private:
    void fetch();
    void take(const QJsonArray &items);
    void fetchFollowed();
    void fetchFloor(const QString &type);
    void fillFloors();
    void learnFans(const QList<qint64> &mids);
    void importWatched();
    void arrange();
    void refresh(const QList<QVariantMap> &next);
    void done(const QString &problem = {});
    void mark(const QString &bvid, const QString &key, const QVariant &value);
    QString reject(const QVariantMap &card) const;
    QVariantMap read(const QJsonObject &item) const;
    QVariantList cells(int row) const;
    QString nextFloor();
    void saveMemory();

    Account *m_account;
    Prefs *m_prefs;
    QString m_folder, m_problem, m_banner, m_followOffset;
    // 接口给的原样顺序（广告留个空位，大卡片按它数间隔）；筛过、插好大卡片的才是 m_cards
    // 插件改过的卡片，按编号记
    QHash<QString, QVariantMap> m_bent;
    QList<QVariantMap> m_raw, m_floors, m_cards;
    QSet<QString> m_known;
    QHash<QString, QList<QVariantMap>> m_pools;
    QSet<QString> m_asking, m_barren;
    QHash<QString, QVariantMap> m_notes;
    QHash<QString, qint64> m_watched;
    QHash<qint64, QPair<qint64, qint64>> m_fans;
    QHash<qint64, qint64> m_fansFailed;
    QSet<qint64> m_fansAsking;
    QList<qint64> m_fansQueue;
    QTimer m_later;
    int m_columns = 5, m_flying = 0, m_batch = 0, m_turn = 0, m_floorAt = 0;
    qint64 m_importedAt = 0;
    // waking：还没开始，或者还在等访客 Cookie，这时候不能先去要推荐
    bool m_followDone = false, m_waking = true;
};
