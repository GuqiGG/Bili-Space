#pragma once
#include <QElapsedTimer>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <map>
#include <memory>
#include <vector>

class QNetworkReply;

// 同时从好几个节点取一个文件：切成一块块，哪个节点快就多派给它，断了、被拒了换一个接着取。
// 播放（Relay）和下载（Grab）都用它，差别只在「下一块要哪块」和「拿到的放哪」。
// 只在自己那条线程里跑
class Fleet : public QObject {
    Q_OBJECT
public:
    // patient：下载等得起，多试几轮；播放等不起，早点认输换别的办法
    Fleet(QNetworkAccessManager *net, const QStringList &urls, int piece, int most, bool patient);
    ~Fleet() override;
    void begin();
    void halt();
    qint64 total() const { return m_total; }
    int piece() const { return m_piece; }
    int count() const { return m_total < 0 ? 1 : int((m_total + m_piece - 1) / m_piece); }
    qint64 lengthOf(int n) const { return m_total < 0 ? m_piece : qMin(qint64(m_piece), m_total - qint64(n) * m_piece); }

protected:
    // 知道文件多大了。回来的不是空的，就是出了什么事、不取了
    virtual QString sized(qint64 total) = 0;
    // 下一块要取的，没有就 -1。正在取的不要再给
    virtual int next() = 0;
    // 第 n 块从 at 开始的一段，按顺序来，不会重复
    virtual void got(int n, qint64 at, const char *data, qint64 size) = 0;
    virtual void full(int n) = 0;
    virtual void lost(const QString &why) = 0;
    void setTotal(qint64 total) { m_total = total; }
    bool flying(int n) const { const auto it = m_parts.find(n); return it != m_parts.end() && !it->second.shots.empty(); }
    void pump();
    // 有人在等第 n 块，它却慢吞吞的：再派一个节点去取，谁快用谁
    void hurry(int n);
    // 不要这一块了
    void forget(int n);

private:
    struct Shot { QPointer<QNetworkReply> reply; int node = 0; qint64 from = 0, taken = 0, first = -1; QElapsedTimer age, still; };
    struct Part { qint64 have = 0; int fails = 0; std::vector<std::shared_ptr<Shot>> shots; };
    // dry：连着几轮一个字节都没给。同时发出去的几条一起被拒只算一轮
    struct Node { QString url, host; int busy = 0, fails = 0, dry = 0; qint64 rest = 0; };
    int choose(int n) const;
    void launch(int n);
    // 没有新的块可派了，还有块落在慢节点手里：交给快的再取一份
    void rescue();
    void read(int n, const std::shared_ptr<Shot> &shot);
    void over(int n, const std::shared_ptr<Shot> &shot);
    QNetworkAccessManager *m_net;
    std::vector<Node> m_nodes;
    std::map<int, Part> m_parts;
    QElapsedTimer m_clock;
    // 要认自己当父亲：播放那一头是在 libmpv 的线程里建好再搬走的，不认就不会跟着搬
    QTimer m_again{this}, m_patrol{this};
    qint64 m_total = -1;
    int m_piece, m_most, m_flying = 0;
    bool m_halted = false, m_patient;
};
