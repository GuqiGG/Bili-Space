#pragma once
#include <QByteArray>
#include <QHash>
#include <QMutex>
#include <QStringList>
#include <QThread>
#include <QWaitCondition>
#include <atomic>
#include <map>

#include "fleet.h"

struct mpv_handle;
struct Mpv;

// 「线程撕裂者」：播放时同时从几个节点取，拼好了喂给 libmpv。
// libmpv 把它当成一种新的地址（bili://编号）来读，读到哪就提前准备后面几兆
class Relay : public QObject {
    Q_OBJECT
public:
    static Relay *get();
    // 登记一个文件，给出能交给 libmpv 的地址
    QString add(const QStringList &urls, bool sound);
    // 提前开始取开头几块。之后 add 同样的地址，就接着用它
    void warm(const QStringList &urls, bool sound);
    void attach(const Mpv *api, mpv_handle *handle);
    // 给测试和播放信息看：最近一个视频用了哪几个节点、取了多少
    static QStringList hosts();
    ~Relay() override;

private:
    Relay();
    friend class Tap_;
    struct Plan { QStringList urls; bool sound = false; };
    static int opened(void *me, char *address, void *info);
    QMutex m_lock;
    QHash<QString, Plan> m_plans;
    QStringList m_order;
    // 提前取的：原来的地址拼起来 → 编号，编号 → 正在取的那个
    QHash<QString, QString> m_warm;
    QHash<QString, class Tap_ *> m_taps;
    void cool(const QStringList &keep = {});
    int m_next = 0;
    QThread m_thread;
    QNetworkAccessManager *m_net = nullptr;
};
