#pragma once
#include "api.h"

#include <QJSValue>
#include <QJsonArray>
#include <QObject>
#include <QUrl>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <memory>

// 登录、多账号、个人资料和未读数。
// Cookie 只在这一层，界面拿不到；写盘前用 vault 加密。
class Account : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool signedIn READ signedIn NOTIFY meChanged)
    // 当前账号：mid name face level vip vipLabel badge banner pendant follower following likes
    Q_PROPERTY(QVariantMap me READ me NOTIFY meChanged)
    // 存在这台电脑上的账号：mid name face current expired
    Q_PROPERTY(QVariantList saved READ saved NOTIFY savedChanged)

    // 未读：inbox 依次是 回复、@、赞、系统消息、私信；后两个只有「有没有」
    Q_PROPERTY(int unread READ unread NOTIFY unreadChanged)
    Q_PROPERTY(bool unreadDot READ unreadDot NOTIFY unreadChanged)
    Q_PROPERTY(QVariantList inbox READ inbox NOTIFY unreadChanged)
    // 私信未读：follow 关注的人，stranger 没关注的人，dustbin 被拦下的
    Q_PROPERTY(QVariantMap letters READ letters NOTIFY unreadChanged)

    // 扫码：stage 是 空 loading waiting scanned expired error
    Q_PROPERTY(QString stage READ stage NOTIFY stageChanged)
    Q_PROPERTY(QString code READ code NOTIFY stageChanged)
    Q_PROPERTY(QString trouble READ trouble NOTIFY stageChanged)
    Q_PROPERTY(bool adding READ adding NOTIFY stageChanged)
public:
    // old 是网页版的账号文件
    explicit Account(const QString &file, const QString &old = {}, QObject *parent = nullptr);
    ~Account() override;

    bool signedIn() const { return !m_me.isEmpty(); }
    QVariantMap me() const { return m_me; }
    QVariantList saved() const;
    int unread() const;
    bool unreadDot() const;
    QVariantMap letters() const;
    QVariantList inbox() const;
    QString stage() const { return m_stage; }
    QString code() const { return m_code; }
    QString trouble() const { return m_trouble; }
    bool adding() const { return m_adding; }

    // way：空是扫码，form 是密码或短信
    Q_INVOKABLE void startLogin(bool adding = false, const QString &way = {});
    // 密码、短信登录。每一步之前先过安全验证，proof 是验证的结果。回来的 data 里有 url 说明 B站还要再验证手机
    Q_INVOKABLE void captcha(const QJSValue &done);
    Q_INVOKABLE void countries(const QJSValue &done);
    Q_INVOKABLE void signIn(const QString &name, const QString &password, const QVariantMap &proof, const QJSValue &done);
    Q_INVOKABLE void sendCode(const QString &region, const QString &phone, const QVariantMap &proof, const QJSValue &done);
    Q_INVOKABLE void signInByCode(const QString &region, const QString &phone, const QString &code, const QJSValue &done);
    // 登录用的那个访客的 Cookie，和手机验证完以后网页里带回来的
    QList<QNetworkCookie> visiting() const { return m_login ? m_login->cookies() : QList<QNetworkCookie>(); }
    void arrive(const QList<QNetworkCookie> &cookies);
    Q_INVOKABLE void stopLogin();
    Q_INVOKABLE void signOut();
    Q_INVOKABLE void switchTo(const QString &mid);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void refreshStats();
    Q_INVOKABLE void refreshUnread(int olderThanSeconds = 60);
    // 打开过这一类消息，未读数先清掉。kind：reply at love system
    Q_INVOKABLE void markRead(const QString &kind);

    // 界面读 api.bilibili.com 用：done(data, error)。换了账号，旧请求就不再回来
    Q_INVOKABLE void get(const QString &path, const QVariantMap &query, const QJSValue &done);
    // 表单请求，自动带校验码。没登录时直接回错误
    Q_INVOKABLE void post(const QString &path, const QVariantMap &form, const QJSValue &done = {});
    // 同上，地址里还要带签过名的参数（发私信）
    Q_INVOKABLE void postSigned(const QString &path, const QVariantMap &query, const QVariantMap &form, const QJSValue &done = {});
    // 有的接口要 JSON，不要表单。校验码放在地址里
    Q_INVOKABLE void postJson(const QString &path, const QVariantMap &body, const QJSValue &done = {});
    // 首页等 C++ 里的模块用。ready 会先确保有访客 Cookie
    Api &api() { return m_api; }
    void ready(std::function<void()> go);
    // 读 api.bilibili.com，地址里有 wbi 的会签好名
    void ask(const QString &path, const QUrlQuery &items, Api::Done done);
    // 传一张图。大小和格式先在这里查，说法和网页一样。use 填 im 是发私信用
    Q_INVOKABLE void banner(const QUrl &file, double at, const QJSValue &done);
    Q_INVOKABLE void upload(const QUrl &file, const QJSValue &done, const QString &use = {});
    Q_INVOKABLE QString picture(const QString &address) const { return Api::picture(address); }
    Q_INVOKABLE QString thumb(const QString &address, int w, int h) const { return Api::thumb(address, w, h); }

signals:
    void meChanged();
    void savedChanged();
    void unreadChanged();
    void stageChanged();
    // 换了人：各个面板把旧账号的内容清掉
    void switched();
    void say(const QString &text);

private:
    struct Entry { QString mid, name, face; QByteArray sealed; bool expired = false; };
    Entry *find(const QString &mid);
    void load();
    // 从网页版更新过来的：把它存的账号接过来，不用重新登录。只在自己还没有账号文件时做一次，原来那份不动
    void inherit(const QString &file);
    void save();
    void remember(const QList<QNetworkCookie> &cookies, const QJsonObject &nav);
    // 按值传：传进来的常常就是 m_active 自己，中途会被清空
    bool enter(QString mid);
    void wear(QString mid, const QList<QNetworkCookie> &cookies);
    void leave();
    void clear();
    void takeNav(const QJsonObject &data);
    void takeStats(const QString &source, const QJsonObject &data);
    void answer(const QJSValue &done, const QJsonObject &body, const QString &error);
    void setStage(const QString &stage, const QString &trouble = {});
    void ask();
    void poll();
    void welcome();
    void submit(const QString &path, const QUrlQuery &form, const QJSValue &done);

    QList<QNetworkCookie> m_visitor;
    QList<std::function<void()>> m_waiting;
    QString m_file, m_active;
    QList<Entry> m_entries;
    Api m_api;
    QVariantMap m_me;
    QString m_mixKey;
    bool m_asked = false;
    QHash<QString, QJsonObject> m_sources;
    QJsonObject m_feed, m_direct;
    qint64 m_statsAt = 0, m_unreadAt = 0, m_navAt = 0;
    QTimer m_beat;

    std::unique_ptr<Api> m_login;
    QTimer m_poll;
    QString m_stage, m_code, m_ticket, m_trouble, m_smsKey;
    int m_misses = 0;
    bool m_adding = false;
};
