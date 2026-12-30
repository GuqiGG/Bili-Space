#pragma once
#include <QElapsedTimer>
#include <QFile>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QVariantMap>
#include <functional>

class Prefs;

// 软件自己更新自己。清单地址、格式和规则跟旧版一样：两个来源都查，取新的那个；
// 下载好、校验过才算数；小更新在退出时悄悄装，大更新问一声。
// 真正动手装的是旁边那个小程序 Bili-Space-Update.exe，软件开着的时候换不了自己的文件
class Update : public QObject {
    Q_OBJECT
    // idle checking latest found skipped ignored downloading ready installing error
    Q_PROPERTY(QString stage READ stage NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QString version READ version NOTIFY changed)
    Q_PROPERTY(QStringList notes READ notes NOTIFY changed)
    // 0 到 1，没在下载是 -1
    Q_PROPERTY(qreal progress READ progress NOTIFY changed)
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    // 要不要弹「新版本已下载好」
    Q_PROPERTY(bool asking READ asking NOTIFY changed)
    // 这个版本停用了，不更新不能用
    Q_PROPERTY(bool required READ required NOTIFY changed)
public:
    Update(Prefs *prefs, const QString &folder, bool testing, QObject *parent = nullptr);

    QString stage() const { return m_stage; }
    QString message() const { return m_message; }
    QString version() const { return m_found["version"].toString(); }
    QStringList notes() const;
    qreal progress() const { return m_progress; }
    bool ready() const { return m_ready; }
    bool asking() const { return m_ready && !m_required && !m_quiet && !m_onExit && m_asked != version(); }
    bool required() const { return m_required; }

    // 开机以后过一会儿自己查，之后每六小时一次
    void start();
    Q_INVOKABLE void check();
    Q_INVOKABLE void install();
    Q_INVOKABLE void later();
    Q_INVOKABLE void ignore();
    Q_INVOKABLE void download();
    Q_INVOKABLE QString log() const;
    // 这个版本改了什么。更新时顺手存下来的，没有就用装在软件里的
    Q_INVOKABLE QVariantMap news() const;
    // 软件要退了：下好的就交给更新程序去装
    void leave();

    // 清单对不对。不对就给出原因；对的话补上 available 和 required
    static QJsonObject judged(const QJsonObject &manifest, const QString &current, QString *why);
    static QJsonObject merged(const QList<QJsonObject> &all);
    static int compare(const QString &a, const QString &b);

signals:
    void changed();
    void say(const QString &text);

private:
    void set(const QString &stage, const QString &message);
    void write(const QString &line);
    void fetch(const QUrl &url, const QByteArray &range, std::function<void(QNetworkReply *)> begun, std::function<void(QNetworkReply *)> done);
    void decide(const QJsonObject &found);
    void pull();
    void verify();
    bool launch(bool reopen);
    QString package() const;
    void saveJson(const QString &name, const QJsonObject &body) const;
    bool honour();
    QJsonObject readJson(const QString &name) const;

    Prefs *m_prefs;
    QString m_folder, m_stage = "idle", m_message = QStringLiteral("尚未检查更新"), m_asked;
    bool m_testing, m_ready = false, m_required = false, m_quiet = false, m_onExit = false, m_ending = false, m_launched = false;
    qreal m_progress = -1;
    int m_tries = 0;
    QJsonObject m_found;
    QList<QJsonObject> m_answers;
    QString m_trouble;
    int m_left = 0;
    QNetworkAccessManager m_net;
    QTimer m_beat;
    QElapsedTimer m_told;
};
