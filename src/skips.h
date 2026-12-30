#pragma once
#include <QJSValue>
#include <QNetworkAccessManager>
#include <QObject>

// 跳过恰饭：问公开的共享库，这个视频哪几段是广告。
// 数据来自 BiliSkip（github.com/bakapiano/bilibili-skip-ad，MIT），只发视频编号哈希的前四位，对方不知道在看哪个。
// 「自我推广」只有原来的社区服务有，要把编号发过去，所以单独一个开关。
// 这里的请求不带 Cookie、不带来路，和 B站的那些请求完全分开
class Skips : public QObject {
    Q_OBJECT
public:
    explicit Skips(QObject *parent = nullptr);
    // done([{start, end, brand, own}])，按开头排好。查不到就是空的
    Q_INVOKABLE void find(const QString &bvid, const QString &cid, bool own, const QJSValue &done);

private:
    void read(const QString &host, const QString &path, std::function<void(const QJsonValue &)> done);
    void ask(int host, const QString &bvid, const QString &cid, std::function<void(QVariantList)> done);
    QNetworkAccessManager m_net;
};
