#pragma once
#include <QBitArray>
#include <QElapsedTimer>
#include <QFile>

#include "net/fleet.h"

// 把一个文件取到硬盘上。取过的块记在旁边的小文件里，断了、关了软件，下次接着取
class Grab : public Fleet {
    Q_OBJECT
public:
    // who 认的是同一个视频、同一档清晰度；换了签名的地址也还是它
    Grab(QNetworkAccessManager *net, const QStringList &urls, const QString &path, const QString &who, int most);
    void go();
    // 停下，把进度记好
    void rest();
    qint64 have() const { return m_have; }
    bool done() const { return m_done; }
    static void clean(const QString &path);

signals:
    void moved();
    void finished();
    void failed(const QString &why);

protected:
    QString sized(qint64 total) override;
    int next() override;
    void got(int n, qint64 at, const char *data, qint64 size) override;
    void full(int n) override;
    void lost(const QString &why) override;

private:
    void note();
    QFile m_file;
    QString m_who;
    QBitArray m_parts;
    qint64 m_have = 0;
    int m_from = 0;
    bool m_done = false;
    QElapsedTimer m_noted;
};
