#pragma once
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QSet>
#include <QVariantMap>
#include <functional>

class Plugins;

// 插件市场。服务端在 Web_ver/plugin-server，和旧版共用一台，靠 for=remaster 分开。
// 上传者是谁，靠第一次上传时随机生成的一把钥匙，加密存在本机，服务端只存它的哈希，和 B站账号没关系。
// 市场里的文字都是陌生人写的，界面上只当普通文字显示
class Market : public QObject {
    Q_OBJECT
    // 每项：id name description author version downloads updated mine hidden grants
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
    Q_PROPERTY(bool more READ more NOTIFY changed)
    Q_PROPERTY(bool loaded READ loaded NOTIFY changed)
    // 服务端认不认得重制版的插件。不认得时不能上传，会被当成旧版的
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    // 正在装、删的
    Q_PROPERTY(QStringList busy READ busy NOTIFY changed)
    Q_PROPERTY(bool sending READ sending NOTIFY changed)
    // 从这台电脑上传过的，编号 → 那一项；装着的市场插件有新版本的，编号 → 新版本号
    Q_PROPERTY(QVariantMap mine READ mine NOTIFY changed)
    Q_PROPERTY(QVariantMap updates READ updates NOTIFY changed)
public:
    Market(Plugins *plugins, const QString &folder, bool testing, QObject *parent = nullptr);
    QVariantList items() const { return m_items; }
    QString error() const { return m_error; }
    bool loading() const { return m_loading; }
    bool loaded() const { return m_page > 0; }
    bool more() const { return m_page > 0 && m_page < m_pages; }
    bool ready() const { return m_ready; }
    QStringList busy() const { return QStringList(m_busy.begin(), m_busy.end()); }
    bool sending() const { return m_sending; }
    QVariantMap mine() const { return m_mine; }
    QVariantMap updates() const { return m_updates; }

    // sort：new hot mine
    Q_INVOKABLE void find(const QString &words, const QString &sort);
    Q_INVOKABLE void next();
    Q_INVOKABLE void install(const QString &id);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void report(const QString &id, const QString &reason);
    // what：name description version author
    Q_INVOKABLE void upload(const QString &id, const QVariantMap &what);
    // 看看上传过哪些、装着的有没有新的
    Q_INVOKABLE void look();
    Q_INVOKABLE static bool newer(const QString &a, const QString &b);

signals:
    void changed();
    void say(const QString &text);
    // 装好了，要权限的话先问用户
    void installed(const QString &id, const QString &name, const QStringList &grants);
    void uploaded(const QString &id, const QString &trouble);

private:
    using Done = std::function<void(const QJsonObject &, const QString &)>;
    void call(const QByteArray &method, const QString &path, const QJsonObject &body, const QString &key, Done done);
    QString key(bool create);
    static QVariantMap plain(const QJsonObject &item);
    void fetch(int page);
    Plugins *m_plugins;
    QString m_file, m_base, m_words, m_sort = "new", m_error, m_key;
    QNetworkAccessManager m_net;
    QVariantList m_items;
    QVariantMap m_mine, m_updates;
    QSet<QString> m_busy;
    int m_page = 0, m_pages = 1, m_turn = 0;
    bool m_loading = false, m_ready = false, m_sending = false;
};
