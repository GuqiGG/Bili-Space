#pragma once
#include <QElapsedTimer>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <atomic>

class Account;
class Prefs;
class Grab;
class QNetworkAccessManager;

// 正在下的那一个：画面和声音各取一份，取齐了合起来。待在自己的线程里，不碰界面
class Job : public QObject {
    Q_OBJECT
public:
    struct Plan { QStringList video, audio; QString target, who; int lanes = 32; };
    explicit Job(Plan plan) : m_plan(std::move(plan)) {}
    void begin(QNetworkAccessManager *net);
    // 停下并记好进度，以后还能接着
    void rest();
    std::atomic<qint64> have{0}, total{0};
    std::atomic<bool> joining{false}, stop{false};
    std::atomic<int> joined{0};
    static QString part(const QString &target, bool sound) { return target + (sound ? ".audio.part" : ".video.part"); }
    static void clean(const QString &target);

signals:
    // why 是空的就是下好了
    void over(const QString &why);

private:
    void start(Grab *grab);
    void check();
    void count();
    Plan m_plan;
    QNetworkAccessManager *m_net = nullptr;
    Grab *m_video = nullptr, *m_audio = nullptr;
    int m_left = 0;
    bool m_ended = false;
};

// 下载任务。一个一个下，单个任务里很多条连接同时取。关了软件再打开，没下完的停着，点继续接着下
class Downloads : public QObject {
    Q_OBJECT
    // 每项：id bvid cid p title target state message percent speed eta quality
    // state：pending resolving downloading merging paused failed completed cancelled
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)
    Q_PROPERTY(QString folder READ folder NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
public:
    Downloads(Account *account, Prefs *prefs, const QString &folder, QObject *parent = nullptr);
    ~Downloads() override;

    QVariantList items() const;
    QString folder() const { return m_folder; }
    bool busy() const { return m_job || !m_resolving.isEmpty(); }

    // 每项要有 bvid cid title，可以有 p（第几 P）和 quality（清晰度编号，没有就是最高的）
    Q_INVOKABLE int add(const QVariantList &items);
    Q_INVOKABLE void setFolder(const QUrl &folder);
    // 选文件夹时从哪儿开始：选过的那个，没选过就是系统的「下载」
    Q_INVOKABLE QUrl shelf() const;
    Q_INVOKABLE void pause(const QString &id);
    Q_INVOKABLE void resume(const QString &id);
    Q_INVOKABLE void cancel(const QString &id);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void pauseAll();
    Q_INVOKABLE void resumeAll();
    Q_INVOKABLE void show(const QString &id) const;
    // 把字幕这类文字存到下载文件夹，返回存成的名字，空的就是没成
    Q_INVOKABLE QString saveText(const QString &name, const QString &text);
    // 播放地址那份数据里能下哪几档。每项：id name size（大约多大，字节）
    Q_INVOKABLE QVariantList choices(const QVariantMap &data, double seconds) const;

signals:
    void changed();
    void say(const QString &text);
    // 还没选过放哪儿
    void folderNeeded();

private:
    struct Item { QString id, bvid, title, target, state, message; qint64 cid = 0; int p = 1, quality = 0, renewed = 0; double percent = -1, speed = 0; int eta = -1; /* 番剧的那一集，不是番剧就空着 */ QString ep; };
    Item *find(const QString &id);
    void load();
    void save() const;
    void kick();
    void resolve(Item &item);
    void run(Item &item, const QJsonObject &data);
    void finish(const QString &id, const QString &why);
    void halt(const QString &state, const QString &message);
    void measure();
    void touch();
    QString freeName(const QString &title, int p, const QString &suffix) const;
    static QString tidy(const QString &title);

    Account *m_account;
    Prefs *m_prefs;
    QString m_file, m_folder, m_active, m_resolving;
    QList<Item> m_items;
    QVariantList m_held;
    Job *m_job = nullptr;
    QThread m_thread;
    QNetworkAccessManager *m_net = nullptr;
    QTimer m_beat, m_paint;
    qint64 m_last = 0;
    QElapsedTimer m_clock;
    int m_turn = 0;
};
