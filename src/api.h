#pragma once
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkCookie>
#include <QUrl>
#include <QUrlQuery>
#include <functional>

// 和 B站服务器说话的唯一出口：只走 https，只去 bilibili.com。
// 每个 Api 有自己的 Cookie，扫码登录新账号时不会影响正在用的账号。
class Api : public QObject {
public:
    // error 为空表示拿到了 JSON；code 不是 0 时也算拿到，由调用的人决定怎么办
    using Done = std::function<void(const QJsonObject &body, const QString &error)>;

    explicit Api(QObject *parent = nullptr);
    void get(const QString &host, const QString &path, const QUrlQuery &query, Done done, int ms = 8000);
    // 不是 JSON 的内容（弹幕是 protobuf），原样交回
    void fetch(const QString &host, const QString &path, const QUrlQuery &query, std::function<void(const QByteArray &data, const QString &error)> done, int ms = 10000);
    // 表单；会带上登录时 B站给的校验码（csrf）
    void post(const QString &host, const QString &path, QUrlQuery form, Done done, int ms = 8000, const QUrlQuery &query = {});
    // 传一个文件，form 是一起带上的其他几项
    void upload(const QString &host, const QString &path, const QString &field, const QString &file, const QByteArray &type, const QUrlQuery &form, Done done, int ms = 60000);
    void postJson(const QString &host, const QString &path, const QUrlQuery &query, const QJsonObject &body, Done done, int ms = 8000);
    // 和浏览器一样先打开一次首页，拿到给每个访客的 Cookie（buvid3）。有几个推荐接口没有它就不给内容
    void visit(std::function<void()> done);
    void stop();

    QList<QNetworkCookie> cookies() const;
    QString cookie(const char *name) const;
    void setCookies(const QList<QNetworkCookie> &cookies);

    // 部分接口要带签名：两把公开的钥匙从 nav 接口里拿，拼好以后算 MD5
    static QString mixKey(const QString &imageUrl, const QString &subUrl);
    static QUrlQuery sign(QUrlQuery query, const QString &key, qint64 now);

    // 图片地址：补成 https，不是 B站图床的一律不要
    static QString picture(const QString &address);
    static QString thumb(const QString &address, int w, int h);

    // 自动测试时换成本机的假服务器，正常启动永远是空的
    static inline QUrl mirror;

private:
    QNetworkRequest request(const QString &host, const QString &path, const QUrlQuery &query, int ms) const;
    void listen(QNetworkReply *reply, Done done);
    class Jar;
    QNetworkAccessManager m_net;
    Jar *m_jar;
    int m_turn = 0;
};
