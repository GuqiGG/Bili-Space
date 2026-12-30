#pragma once
#include <QHash>
#include <QObject>
#include <QTcpServer>
#include <QTimer>

class Open;
class Prefs;
class QTcpSocket;

// 本机接口：别的程序在这台电脑上用 HTTP 叫软件做事、听软件里发生了什么。
// 默认关。只听 127.0.0.1，每次都要带钥匙；网页发来的（带 Origin、Host 不对）一律不理
class Door : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool open READ open NOTIFY changed)
    Q_PROPERTY(QString address READ address NOTIFY changed)
    Q_PROPERTY(QString trouble READ trouble NOTIFY changed)
public:
    Door(Open *open, Prefs *prefs, const QString &folder, QObject *parent = nullptr);
    bool open() const { return m_server.isListening(); }
    QString address() const { return open() ? QStringLiteral("http://127.0.0.1:%1/v1").arg(m_server.serverPort()) : QString(); }
    QString trouble() const { return m_trouble; }
    Q_INVOKABLE QString key();
    Q_INVOKABLE void renew();

signals:
    void changed();

private:
    struct Guest { QByteArray inbox; bool busy = false, listening = false; };
    void judge();
    void meet();
    void hear(QTcpSocket *socket);
    void serve(QTcpSocket *socket, const QByteArray &method, const QByteArray &target, const QHash<QByteArray, QByteArray> &heads, const QByteArray &body);
    void reply(QTcpSocket *socket, int status, const QJsonObject &body);
    Open *m_open;
    Prefs *m_prefs;
    QString m_file, m_trouble;
    QByteArray m_key;
    QTcpServer m_server;
    QHash<QTcpSocket *, Guest> m_guests;
    QTimer m_beat;
};
