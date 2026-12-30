#pragma once
#include <QElapsedTimer>
#include <QJSEngine>
#include <QJsonObject>
#include <QMutex>
#include <QNetworkAccessManager>
#include <QObject>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <QWaitCondition>
#include <map>
#include <memory>

class Open;

// 盯着插件别跑太久。插件和界面在同一条线程上，写了死循环就会把软件卡住，所以另开一条线程掐表
class Guard : public QThread {
public:
    ~Guard() override;
    void enter(QJSEngine *engine, int ms);
    // 是不是被掐断的
    bool leave();

protected:
    void run() override;

private:
    struct Turn { QJSEngine *engine; qint64 until; bool cut = false; };
    QMutex m_lock;
    QWaitCondition m_wake;
    QList<Turn> m_turns;
    QElapsedTimer m_clock;
};

// JS 插件。每个插件有自己的脚本引擎，碰不到别的插件，也碰不到文件、网络和界面的内部，
// 能做什么全看 assets/open/api.js 给它的那个 api
class Plugins : public QObject {
    Q_OBJECT
    // 每项：id name version description on problem grants settings
    Q_PROPERTY(QVariantList list READ list NOTIFY listChanged)
    // 插件改的颜色，盖在主题上面
    Q_PROPERTY(QVariantMap skin READ skin NOTIFY skinChanged)
    // 插件放在顶栏的按钮和绑的快捷键。每项：plugin id text title / keys
    Q_PROPERTY(QVariantList buttons READ buttons NOTIFY buttonsChanged)
    Q_PROPERTY(QVariantList hotkeys READ hotkeys NOTIFY hotkeysChanged)
public:
    static inline Plugins *here = nullptr;
    Plugins(Open *open, const QString &folder, QObject *parent = nullptr);
    ~Plugins() override;

    QVariantList list() const;
    QVariantMap skin() const;
    QVariantList buttons() const { return gather("button"); }
    QVariantList hotkeys() const { return gather("hotkey"); }

    Q_INVOKABLE void load();
    // 导入一个 .js 或者 plugin.json。返回 { id, name, grants, error }；要权限的先不开，等 allow
    Q_INVOKABLE QVariantMap take(const QUrl &file);
    // 装市场里的：清单和代码都由市场给。不会换掉用户自己导入的同名插件
    QVariantMap adopt(const QString &id, const QJsonObject &head, const QByteArray &code);
    bool has(const QString &id) const { return find(id); }
    QJsonObject headOf(const QString &id) const;
    QByteArray code(const QString &id) const;
    // 只有一个 .js（和清单），没带别的文件
    bool single(const QString &id) const;
    Q_INVOKABLE void allow(const QString &id);
    Q_INVOKABLE void setOn(const QString &id, bool on);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void setSetting(const QString &id, const QString &key, const QVariant &value);
    // 用户按了插件的按钮、快捷键、弹窗里的按钮、面板里的东西
    Q_INVOKABLE void press(const QString &id, int callback, const QVariant &value = {});
    Q_INVOKABLE QString log(const QString &id) const;
    Q_INVOKABLE QString folder() const { return m_folder; }
    // 软件做某一步之前先过一遍插件：插件可以改掉、去掉，或者拦下（回来是空的）。没有插件管这一步时原样回来
    Q_INVOKABLE bool wrapped(const QString &step) const;
    Q_INVOKABLE QVariant through(const QString &step, const QVariant &value);
    // 插件自己写的界面组件出错了、有话要说
    Q_INVOKABLE void broke(const QString &id, const QString &what);
    Q_INVOKABLE void send(const QString &id, const QString &name, const QVariant &data = {});
    // 插件要连网、要用你的账号读 B站，都得先问用户
    static QString grantText(const QString &grant);

signals:
    void listChanged();
    void skinChanged();
    void buttonsChanged();
    void hotkeysChanged();
    void say(const QString &text);
    // 插件要弹窗、开右边的面板、关面板
    void dialog(const QString &plugin, const QVariantMap &what);
    void panel(const QString &plugin, const QVariantMap &what);
    void panelClosed(const QString &plugin);
    // 往界面里加一个组件；插件停了，它加的都要拿掉
    void component(const QString &plugin, const QString &source);
    void stopped(const QString &plugin);
    void wrapsChanged();

private:
    friend class PluginHost;
    struct One;
    One *find(const QString &id) const;
    static QJsonObject written(const QByteArray &code);
    // .incoming 里放好的换上去。keep：原来关着的就还关着
    QVariantMap settle(const QString &id, bool keep);
    bool read(One &one, QString *why) const;
    void start(One &one);
    void stop(One &one);
    void fault(One &one, const QString &what);
    void guarded(One &one, const std::function<QJSValue()> &work, int ms = 0);
    void fire(One &one, const QString &event, const QJsonValue &data);
    void forward(const QString &event, const QJsonValue &data);
    QVariantList gather(const QString &kind) const;
    void save() const;

    Open *m_open;
    QString m_folder, m_file;
    std::map<QString, std::unique_ptr<One>> m_all;
    // 开没开、允许过什么、设置项的值
    QJsonObject m_book;
    QNetworkAccessManager m_net;
    Guard m_guard;
    QTimer m_beat;
};

// 插件引擎里能摸到的唯一一个对象，外面再由 api.js 包成好用的样子
class PluginHost : public QObject {
    Q_OBJECT
public:
    PluginHost(Plugins *owner, QString id) : m_owner(owner), m_id(std::move(id)) {}
    Q_INVOKABLE QString run(const QString &name, const QString &args);
    Q_INVOKABLE void ask(const QString &name, const QString &args, int ticket);
    Q_INVOKABLE void http(const QString &url, const QString &options, int ticket);
    Q_INVOKABLE int timer(int ms, bool again, int callback);
    Q_INVOKABLE void stopTimer(int id);
    Q_INVOKABLE void log(const QString &text);
    Q_INVOKABLE void define(const QString &settings);
    Q_INVOKABLE QString settings();
    Q_INVOKABLE void setSetting(const QString &key, const QString &value);
    Q_INVOKABLE void theme(const QString &colors);
    // kind：button hotkey。返回编号，用 drop 收回
    Q_INVOKABLE int put(const QString &kind, const QString &what);
    Q_INVOKABLE void drop(int id);
    Q_INVOKABLE void dialog(const QString &what);
    Q_INVOKABLE void panel(const QString &what);
    Q_INVOKABLE void closePanel();
    Q_INVOKABLE void wrap(const QString &step, bool on);
    Q_INVOKABLE bool component(const QString &source);
    // 只在插件自己的文件夹里
    Q_INVOKABLE QString readFile(const QString &name);
    Q_INVOKABLE bool writeFile(const QString &name, const QString &text);
    Q_INVOKABLE bool removeFile(const QString &name);
    Q_INVOKABLE QString files();

private:
    Plugins::One *me() const { return m_owner->find(m_id); }
    QString place(const QString &name) const;
    Plugins *m_owner;
    QString m_id;
};
