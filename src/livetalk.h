#pragma once
#include <QJsonObject>
#include <QPointer>
#include <QSslSocket>
#include <QTimer>
#include <QVariantMap>
#include <qqmlregistration.h>

class Account;

// 直播间的弹幕连接。走 B站的加密 WebSocket，协议就几种帧，自己写，不为它多带一个 Qt 模块
class LiveTalk : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool linked READ linked NOTIFY linkedChanged)
public:
    static inline Account *account = nullptr;
    explicit LiveTalk(QObject *parent = nullptr);
    bool linked() const { return m_linked; }
    // hosts 是 getConf 给的 host_server_list，token 是它给的钥匙
    Q_INVOKABLE void open(const QString &room, const QVariantList &hosts, const QString &token);
    Q_INVOKABLE void close();

signals:
    void linkedChanged();
    // kind：say 弹幕、gift 礼物、super 醒目留言、enter 进场、watched 多少人看过、rank 在线人数、live 开播、over 下播、title 改了标题
    void heard(const QVariantMap &what);
    // 断了，而且重连了几次都不行
    void lost();

private:
    void dial();
    void drop();
    void read();
    void frame(int op, const QByteArray &data);
    void send(int op, const QByteArray &body);
    void packets(const QByteArray &data);
    void hear(const QJsonObject &message);
    QSslSocket m_wire;
    QTimer m_beat, m_again, m_quiet;
    QString m_room, m_token;
    QVariantList m_hosts;
    QByteArray m_got, m_part;
    int m_try = 0;
    bool m_linked = false, m_open = false, m_wanted = false;
};
