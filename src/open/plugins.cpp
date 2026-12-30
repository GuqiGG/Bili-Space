#include "plugins.h"

#include <QColor>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSaveFile>
#include <algorithm>

#include "open.h"

static constexpr int mostPlugins = 32, mostCode = 512 * 1024, mostFaults = 20, longest = 2000;

struct Plugins::One {
    QString id, problem;
    QJsonObject head;
    QByteArray code;
    std::unique_ptr<PluginHost> host;
    std::unique_ptr<QJSEngine> engine;
    QJSValue fire, through;
    QSet<QString> wraps;
    QHash<int, QTimer *> timers;
    QMap<int, QVariantMap> things;
    QVariantMap skin;
    QJsonArray settings;
    QStringList log;
    int next = 0, faults = 0;
    // 正在它的代码里面，这时不能把引擎拆掉
    int depth = 0;
    bool doomed = false, ending = false;
};

static QString compact(const QJsonValue &value) {
    // QJsonDocument 只收对象和数组，单个值包一层再剥掉
    auto text = QString::fromUtf8(QJsonDocument(QJsonArray{value}).toJson(QJsonDocument::Compact));
    return text.mid(1, text.size() - 2);
}
static QJsonValue parsed(const QString &text) { return QJsonDocument::fromJson(('[' + text + ']').toUtf8()).array().at(0); }
static QByteArray digest(const QByteArray &code) { return QCryptographicHash::hash(code, QCryptographicHash::Sha256).toHex(); }

// ---------- 掐表

Guard::~Guard() {
    requestInterruption();
    m_wake.wakeAll();
    wait();
}

void Guard::enter(QJSEngine *engine, int ms) {
    QMutexLocker hold(&m_lock);
    if (!m_clock.isValid()) m_clock.start();
    m_turns << Turn{engine, m_clock.elapsed() + ms};
    if (!isRunning()) start(QThread::HighPriority);
    m_wake.wakeOne();
}

bool Guard::leave() {
    QMutexLocker hold(&m_lock);
    const auto last = m_turns.takeLast();
    if (last.cut) last.engine->setInterrupted(false);
    return last.cut;
}

void Guard::run() {
    QMutexLocker hold(&m_lock);
    while (!isInterruptionRequested()) {
        // 没人在跑就一直睡；有人在跑就睡到它的时限
        if (m_turns.isEmpty()) { m_wake.wait(&m_lock); continue; }
        auto &top = m_turns.last();
        const auto left = top.until - m_clock.elapsed();
        if (left <= 0 && !top.cut) { top.cut = true; top.engine->setInterrupted(true); }
        m_wake.wait(&m_lock, left > 0 ? left + 1 : 200);
    }
}

// ---------- 管理

QString Plugins::grantText(const QString &grant) {
    return grant == "network" ? QStringLiteral("连接任何网站，也就能把它读到的内容发出去") : grant == "account" ? QStringLiteral("用你登录的账号读 B站的内容（只能读，不能点赞、发评论）")
        : grant == "interface" ? QStringLiteral("改软件的任何地方。也就能用你的账号做任何事：点赞、发评论、看私信") : QString();
}

Plugins::Plugins(Open *open, const QString &folder, QObject *parent) : QObject(parent), m_open(open), m_folder(folder + "/plugins"), m_file(folder + "/plugins.json") {
    here = this;
    m_net.setTransferTimeout(30000);
    connect(open, &Open::told, this, &Plugins::forward);
    m_beat.setInterval(1000);
    connect(&m_beat, &QTimer::timeout, this, [this] { forward("tick", {}); });
}

Plugins::~Plugins() {
    here = nullptr;
    for (auto &[id, one] : m_all) stop(*one);
}

Plugins::One *Plugins::find(const QString &id) const {
    const auto at = m_all.find(id);
    return at == m_all.end() ? nullptr : at->second.get();
}

void Plugins::save() const {
    QSaveFile file(m_file);
    if (file.open(QIODevice::WriteOnly)) { file.write(QJsonDocument(m_book).toJson()); file.commit(); }
}

// 单个 .js 的清单写在开头的注释里：// @name 名字
QJsonObject Plugins::written(const QByteArray &code) {
    static const QRegularExpression line(QStringLiteral("^\\s*//\\s*@(\\w+)\\s+(.+?)\\s*$"));
    QJsonObject head;
    for (const auto &raw : QString::fromUtf8(code.left(8192)).split('\n')) {
        const auto text = raw.trimmed();
        if (!text.isEmpty() && !text.startsWith("//")) break;
        if (const auto match = line.match(text); match.hasMatch()) {
            const auto key = match.captured(1);
            // @grant 可以写几行，也可以一行写几个
            head[key] = key == "grant" && head.contains(key) ? head[key].toString() + ' ' + match.captured(2) : match.captured(2);
        }
    }
    return head;
}

bool Plugins::read(One &one, QString *why) const {
    const QDir home(m_folder + '/' + one.id);
    QFile sheet(home.filePath("plugin.json"));
    if (sheet.open(QIODevice::ReadOnly)) one.head = QJsonDocument::fromJson(sheet.read(65536)).object();
    static const QRegularExpression plain(QStringLiteral("^[\\w.\\-]+\\.js$"));
    const auto main = one.head["main"].toString("main.js");
    QFile code(home.filePath(main));
    if (!plain.match(main).hasMatch() || !code.open(QIODevice::ReadOnly)) { *why = QStringLiteral("没有找到插件的代码"); return false; }
    if (code.size() > mostCode) { *why = QStringLiteral("插件太大了，最多 512 KB"); return false; }
    one.code = code.readAll();
    if (!sheet.isOpen()) one.head = written(one.code);
    // 存成数组，好用
    QJsonArray grants;
    static const QRegularExpression gap(QStringLiteral("[\\s,]+"));
    const auto written = one.head["grant"].isArray() ? one.head["grant"].toVariant().toStringList() : one.head["grant"].toString().split(gap, Qt::SkipEmptyParts);
    for (const auto &grant : written) {
        if (grant == "native") { *why = QStringLiteral("这个插件要读写整台电脑的文件、运行程序，重制版不给插件这种权限"); return false; }
        if (grantText(grant).isEmpty()) { if (grant != "none") { *why = QStringLiteral("不认识的权限：") + grant; return false; } continue; }
        if (!grants.contains(grant)) grants << grant;
    }
    one.head["grant"] = grants;
    return true;
}

void Plugins::load() {
    for (auto &[id, one] : m_all) stop(*one);
    m_all.clear();
    QFile book(m_file);
    m_book = book.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(book.readAll()).object() : QJsonObject();
    static const QRegularExpression name(QStringLiteral("^[a-z0-9][a-z0-9._-]{0,39}$"));
    for (const auto &id : QDir(m_folder).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        if (!name.match(id).hasMatch() || int(m_all.size()) >= mostPlugins) continue;
        auto one = std::make_unique<One>();
        one->id = id;
        read(*one, &one->problem);
        auto *kept = one.get();
        m_all[id] = std::move(one);
        if (kept->problem.isEmpty() && m_book["on"].toObject()[id].toBool()) start(*kept);
    }
    emit listChanged();
}

QVariantMap Plugins::take(const QUrl &file) {
    const auto fail = [](const QString &why) { return QVariantMap{{"error", why}}; };
    const QFileInfo from(file.toLocalFile());
    QFile source(from.filePath());
    if (!source.open(QIODevice::ReadOnly)) return fail(QStringLiteral("打不开这个文件"));
    const bool sheet = from.fileName() == "plugin.json";
    if (!sheet && from.suffix().toLower() != "js") return fail(QStringLiteral("请选一个 .js 文件，或者插件文件夹里的 plugin.json"));
    const auto text = source.read(mostCode + 1);
    if (text.size() > mostCode) return fail(QStringLiteral("插件太大了，最多 512 KB"));
    const auto head = sheet ? QJsonDocument::fromJson(text).object() : written(text);
    static const QRegularExpression odd(QStringLiteral("[^a-z0-9._-]+")), name(QStringLiteral("^[a-z0-9][a-z0-9._-]{0,39}$"));
    auto id = head["id"].toString(from.completeBaseName().toLower().replace(odd, "-"));
    if (!name.match(id).hasMatch()) return fail(QStringLiteral("插件的 id 只能用小写字母、数字和 . _ -，最长 40"));
    if (!find(id) && int(m_all.size()) >= mostPlugins) return fail(QStringLiteral("最多装 32 个插件"));
    // 先放到旁边看看行不行，行了才换掉原来的；插件自己存的东西（data）留着
    const QDir box(m_folder);
    box.mkpath(".incoming");
    QDir fresh(box.filePath(".incoming"));
    const auto tidy = [&] { fresh.removeRecursively(); };
    if (sheet) {
        qint64 total = 0;
        for (const auto &item : from.dir().entryInfoList(QDir::Files)) {
            if ((total += item.size()) > 16 * 1024 * 1024) { tidy(); return fail(QStringLiteral("插件文件夹太大了，最多 16 MB")); }
            QFile::copy(item.filePath(), fresh.filePath(item.fileName()));
        }
    } else if (QSaveFile out(fresh.filePath("main.js")); !out.open(QIODevice::WriteOnly) || out.write(text) != text.size() || !out.commit()) { tidy(); return fail(QStringLiteral("存不进插件目录")); }
    return settle(id, false);
}

QJsonObject Plugins::headOf(const QString &id) const { const auto *one = find(id); return one ? one->head : QJsonObject(); }
QByteArray Plugins::code(const QString &id) const { const auto *one = find(id); return one ? one->code : QByteArray(); }
bool Plugins::single(const QString &id) const {
    const auto files = QDir(m_folder + '/' + id).entryList(QDir::Files);
    return std::all_of(files.begin(), files.end(), [](const QString &name) { return name == "plugin.json" || name.endsWith(".js"); }) && files.size() <= 2;
}

QVariantMap Plugins::adopt(const QString &id, const QJsonObject &head, const QByteArray &code) {
    const auto fail = [](const QString &why) { return QVariantMap{{"error", why}}; };
    const auto *old = find(id);
    if (old && !old->head["market"].toBool()) return fail(QStringLiteral("你已经导入过编号相同的插件「%1」，先删除它才能安装市场里的").arg(id));
    if (!old && int(m_all.size()) >= mostPlugins) return fail(QStringLiteral("最多装 32 个插件"));
    const QDir box(m_folder);
    box.mkpath(".incoming");
    const QDir fresh(box.filePath(".incoming"));
    for (const auto &[name, data] : {std::pair(QStringLiteral("main.js"), code), std::pair(QStringLiteral("plugin.json"), QJsonDocument(head).toJson())})
        if (QSaveFile out(fresh.filePath(name)); !out.open(QIODevice::WriteOnly) || out.write(data) != data.size() || !out.commit()) { QDir(fresh).removeRecursively(); return fail(QStringLiteral("存不进插件目录")); }
    return settle(id, old != nullptr);
}

QVariantMap Plugins::settle(const QString &id, bool keep) {
    const auto fail = [](const QString &why) { return QVariantMap{{"error", why}}; };
    const QDir box(m_folder);
    QDir fresh(box.filePath(".incoming"));
    const auto tidy = [&] { fresh.removeRecursively(); };
    const bool off = keep && !m_book["on"].toObject()[id].toBool();
    auto one = std::make_unique<One>();
    one->id = ".incoming";
    QString why;
    if (!read(*one, &why)) { tidy(); return fail(why); }
    if (auto *old = find(id)) stop(*old);
    m_all.erase(id);
    box.mkpath(id);
    QDir home(box.filePath(id));
    for (const auto &item : home.entryInfoList(QDir::Files)) QFile::remove(item.filePath());
    for (const auto &item : fresh.entryInfoList(QDir::Files)) QFile::rename(item.filePath(), home.filePath(item.fileName()));
    tidy();
    one->id = id;
    auto *kept = one.get();
    m_all[id] = std::move(one);
    const auto grants = kept->head["grant"].toArray();
    const bool free = grants.isEmpty() || m_book["allowed"].toObject()[id].toString() == QString::fromLatin1(digest(kept->code));
    if (free) setOn(id, !off); else { auto on = m_book["on"].toObject(); on[id] = false; m_book["on"] = on; save(); emit listChanged(); }
    QStringList asks;
    if (!free && !off) for (const auto &grant : grants) asks << grantText(grant.toString());
    return {{"id", id}, {"name", kept->head["name"].toString(id)}, {"grants", asks}, {"error", QString()}};
}

void Plugins::allow(const QString &id) {
    auto *one = find(id);
    if (!one) return;
    // 记的是这一份代码的校验值，代码换了要重新问
    auto allowed = m_book["allowed"].toObject();
    allowed[id] = QString::fromLatin1(digest(one->code));
    m_book["allowed"] = allowed;
    setOn(id, true);
}

void Plugins::setOn(const QString &id, bool on) {
    auto *one = find(id);
    if (!one) return;
    if (on && !one->head["grant"].toArray().isEmpty() && m_book["allowed"].toObject()[id].toString() != QString::fromLatin1(digest(one->code))) {
        QStringList asks;
        for (const auto &grant : one->head["grant"].toArray()) asks << grantText(grant.toString());
        emit listChanged();
        return emit dialog({}, {{"plugin", id}, {"name", one->head["name"].toString(id)}, {"grants", asks}});
    }
    auto book = m_book["on"].toObject();
    book[id] = on;
    m_book["on"] = book;
    save();
    if (on && !one->engine) start(*one);
    if (!on) stop(*one);
    emit listChanged();
}

void Plugins::remove(const QString &id) {
    auto *one = find(id);
    if (!one) return;
    stop(*one);
    if (one->depth) one->doomed = true; else m_all.erase(id);
    for (const auto part : {"on", "allowed", "values"}) {
        auto book = m_book[QLatin1String(part)].toObject();
        book.remove(id);
        m_book[QLatin1String(part)] = book;
    }
    save();
    QDir(m_folder + '/' + id).removeRecursively();
    emit listChanged();
}

QVariantList Plugins::list() const {
    QVariantList out;
    for (const auto &[id, one] : m_all) {
        if (one->doomed) continue;
        QVariantList settings;
        const auto values = m_book["values"].toObject()[id].toObject();
        for (const auto &item : one->settings) {
            auto row = item.toObject().toVariantMap();
            row["value"] = values.contains(row["key"].toString()) ? values[row["key"].toString()].toVariant() : row["default"];
            settings << row;
        }
        out << QVariantMap{{"id", id}, {"name", one->head["name"].toString(id)}, {"version", one->head["version"].toString()}, {"description", one->head["description"].toString()}, {"author", one->head["author"].toString()}, {"market", one->head["market"].toBool()}, {"single", single(id)},
            {"on", m_book["on"].toObject()[id].toBool()}, {"running", bool(one->engine)}, {"problem", one->problem}, {"grants", one->head["grant"].toVariant()}, {"settings", settings}};
    }
    return out;
}

QVariantMap Plugins::skin() const {
    QVariantMap all;
    for (const auto &[id, one] : m_all) all.insert(one->skin);
    return all;
}

QVariantList Plugins::gather(const QString &kind) const {
    QVariantList out;
    for (const auto &[id, one] : m_all)
        for (auto it = one->things.cbegin(); it != one->things.cend(); ++it)
            if (it.value()["kind"] == kind) { auto thing = it.value(); thing["plugin"] = id; thing["id"] = it.key(); out << thing; }
    return out;
}

QString Plugins::log(const QString &id) const { const auto *one = find(id); return one ? one->log.join('\n') : QString(); }

// ---------- 跑

void Plugins::start(One &one) {
    one.problem.clear();
    one.faults = 0;
    one.engine = std::make_unique<QJSEngine>();
    one.host = std::make_unique<PluginHost>(this, one.id);
    QJSEngine::setObjectOwnership(one.host.get(), QJSEngine::CppOwnership);
    emit listChanged();
    QFile kit(QStringLiteral(":/qt/qml/BiliSpace/assets/open/api.js"));
    if (!kit.open(QIODevice::ReadOnly)) return;
    auto &engine = *one.engine;
    const auto shell = engine.evaluate(QString::fromUtf8(kit.readAll()), "api.js");
    const auto made = shell.isError() ? shell : shell.call({engine.newQObject(one.host.get()), compact(one.head), QStringLiteral(BILI_VERSION), one.id});
    if (made.isError()) { one.problem = made.toString(); one.engine.reset(); return; }
    one.fire = made.property("fire");
    one.through = made.property("through");
    if (!m_beat.isActive()) m_beat.start();
    const auto id = one.id;
    guarded(one, [&engine, &one, &made] {
        const auto body = engine.evaluate("(function(api, setTimeout, clearTimeout, setInterval, clearInterval, console) { " + QString::fromUtf8(one.code) + "\n})", one.id + ".js");
        return body.isError() ? body : body.call({made.property("api"), made.property("setTimeout"), made.property("clear"), made.property("setInterval"), made.property("clear"), made.property("console")});
    });
    emit listChanged();
}

void Plugins::stop(One &one) {
    if (!one.engine || one.ending) return;
    one.ending = true;
    fire(one, "destroy", {});
    for (auto *timer : std::as_const(one.timers)) { timer->stop(); timer->deleteLater(); }
    one.timers.clear();
    one.things.clear();
    one.skin.clear();
    one.settings = {};
    one.fire = {};
    one.through = {};
    const bool bent = !one.wraps.isEmpty();
    one.wraps.clear();
    one.ending = false;
    // 可能正从它自己的代码里走到这儿，引擎等会儿再拆
    auto *engine = one.engine.release();
    auto *host = one.host.release();
    QTimer::singleShot(0, qApp, [engine, host] { delete engine; delete host; });
    emit panelClosed(one.id);
    emit stopped(one.id);
    if (bent) emit wrapsChanged();
    emit skinChanged();
    emit buttonsChanged();
    emit hotkeysChanged();
}

void Plugins::guarded(One &one, const std::function<QJSValue()> &work, int ms) {
    if (!one.engine) return;
    const auto id = one.id;
    auto *engine = one.engine.get();
    ++one.depth;
    m_guard.enter(engine, ms ? ms : longest);
    const auto result = work();
    const bool cut = m_guard.leave();
    --one.depth;
    if (cut) fault(one, ms ? QStringLiteral("改软件的步骤时太慢，已经打断") : QStringLiteral("一次运行超过两秒，已经打断"));
    else if (result.isError()) fault(one, result.toString() + (result.hasProperty("lineNumber") ? QStringLiteral("（第 %1 行）").arg(result.property("lineNumber").toInt()) : QString()));
    if (one.doomed && !one.depth) QTimer::singleShot(0, this, [this, id] { if (auto *gone = find(id); gone && gone->doomed) m_all.erase(id); });
}

bool Plugins::wrapped(const QString &step) const {
    for (const auto &[id, one] : m_all) if (one->engine && one->wraps.contains(step)) return true;
    return false;
}

QVariant Plugins::through(const QString &step, const QVariant &value) {
    if (!wrapped(step)) return value;
    auto now = QJsonValue::fromVariant(value.canConvert<QJSValue>() ? value.value<QJSValue>().toVariant() : value);
    QStringList ids;
    for (const auto &[id, one] : m_all) if (one->engine && one->wraps.contains(step)) ids << id;
    for (const auto &id : ids) {
        auto *one = find(id);
        if (!one || !one->through.isCallable()) continue;
        QString back;
        // 出错、太慢都当它没管过，用原来的
        guarded(*one, [&] {
            const auto result = one->through.call({step, compact(now)});
            if (result.isString()) back = result.toString();
            return result;
        }, 500);
        if (!back.isEmpty()) now = parsed(back);
    }
    return now.toVariant();
}

void Plugins::broke(const QString &id, const QString &what) { if (auto *one = find(id)) fault(*one, what); }

void Plugins::send(const QString &id, const QString &name, const QVariant &data) {
    if (auto *one = find(id)) fire(*one, "message", QJsonObject{{"name", name}, {"data", QJsonValue::fromVariant(data.canConvert<QJSValue>() ? data.value<QJSValue>().toVariant() : data)}, {"view", "qml"}});
}

// 出错只影响它自己。错得太多就停掉，软件照常用
void Plugins::fault(One &one, const QString &what) {
    one.log << QStringLiteral("出错：") + what;
    while (one.log.size() > 200) one.log.removeFirst();
    one.problem = what;
    if (++one.faults >= mostFaults && !one.ending) { one.problem = QStringLiteral("连续出错太多，已停下：") + what; stop(one); }
    emit listChanged();
}

void Plugins::fire(One &one, const QString &event, const QJsonValue &data) {
    if (!one.engine || !one.fire.isCallable()) return;
    guarded(one, [&one, event, data] { return one.fire.call({event, compact(data)}); });
}

void Plugins::forward(const QString &event, const QJsonValue &data) {
    QStringList ids;
    for (const auto &[id, one] : m_all) if (one->engine) ids << id;
    // 处理事件的时候插件可能被关掉、删掉，每次重新找
    for (const auto &id : ids) if (auto *one = find(id)) fire(*one, event, data);
    if (ids.isEmpty() && event == "tick") m_beat.stop();
}

void Plugins::press(const QString &id, int callback, const QVariant &value) {
    if (auto *one = find(id)) fire(*one, "call", QJsonObject{{"id", callback}, {"value", QJsonValue::fromVariant(value.canConvert<QJSValue>() ? value.value<QJSValue>().toVariant() : value)}});
}

void Plugins::setSetting(const QString &id, const QString &key, const QVariant &value) {
    auto *one = find(id);
    if (!one) return;
    auto all = m_book["values"].toObject(), mine = all[id].toObject();
    const auto next = QJsonValue::fromVariant(value);
    if (mine[key] == next || compact(next).size() > 65536 || (!mine.contains(key) && mine.size() >= 200)) return;
    mine[key] = next;
    all[id] = mine;
    m_book["values"] = all;
    save();
    emit listChanged();
    fire(*one, "settings", QJsonObject{{"key", key}, {"value", next}});
}

// ---------- 插件引擎里的那个对象

QString PluginHost::run(const QString &name, const QString &args) {
    if (name.startsWith("bili.")) return QStringLiteral("{\"error\":\"这个命令要等，用 .then 接结果\"}");
    // 结果可能在这个函数结束以后才回来，所以放在大家都拿着的一份里
    const auto out = std::make_shared<QJsonObject>();
    m_owner->m_open->run(name, parsed(args).toObject(), [out](const QJsonValue &data, const QString &error) { *out = {{"data", data}, {"error", error}}; });
    return out->isEmpty() ? QStringLiteral("{\"error\":\"这个命令要等，用 .then 接结果\"}") : QString::fromUtf8(QJsonDocument(*out).toJson(QJsonDocument::Compact));
}

void PluginHost::ask(const QString &name, const QString &args, int ticket) {
    const auto back = [owner = m_owner, id = m_id, ticket](const QJsonValue &data, const QString &error) {
        QTimer::singleShot(0, owner, [=] { if (auto *one = owner->find(id)) owner->fire(*one, "answer", QJsonObject{{"id", ticket}, {"data", data}, {"error", error}}); });
    };
    const auto *one = me();
    if (name == "bili.get" && one && !one->head["grant"].toArray().contains("account")) return back({}, QStringLiteral("插件要先在开头写 // @grant account"));
    m_owner->m_open->run(name, parsed(args).toObject(), back);
}

void PluginHost::http(const QString &address, const QString &options, int ticket) {
    const auto back = [owner = m_owner, id = m_id, ticket](const QJsonValue &data, const QString &error) {
        QTimer::singleShot(0, owner, [=] { if (auto *one = owner->find(id)) owner->fire(*one, "answer", QJsonObject{{"id", ticket}, {"data", data}, {"error", error}}); });
    };
    const auto *one = me();
    if (!one || !one->head["grant"].toArray().contains("network")) return back({}, QStringLiteral("插件要先在开头写 // @grant network"));
    const QUrl url(address);
    if ((url.scheme() != "https" && url.scheme() != "http") || url.host().isEmpty()) return back({}, QStringLiteral("只能连 http 和 https 的地址"));
    const auto how = parsed(options).toObject();
    QNetworkRequest request(url);
    request.setTransferTimeout(std::clamp(how["timeout"].toInt(30000), 1000, 120000));
    const auto heads = how["headers"].toObject();
    for (auto it = heads.begin(); it != heads.end(); ++it) request.setRawHeader(it.key().toUtf8(), it.value().toString().toUtf8());
    QByteArray body;
    if (how["body"].isString()) body = how["body"].toString().toUtf8();
    else if (how.contains("body")) { body = compact(how["body"]).toUtf8(); if (!request.hasRawHeader("Content-Type")) request.setRawHeader("Content-Type", "application/json"); }
    // 这里的 Cookie 和 B站账号是分开的，不会带上登录资料
    auto *reply = m_owner->m_net.sendCustomRequest(request, how["method"].toString(body.isEmpty() ? "GET" : "POST").toUpper().toLatin1(), body);
    QObject::connect(reply, &QNetworkReply::downloadProgress, reply, [reply](qint64 got, qint64) { if (got > 8 * 1024 * 1024) reply->abort(); });
    QObject::connect(reply, &QNetworkReply::finished, m_owner, [reply, back] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (!status) return back({}, QStringLiteral("连不上：") + reply->errorString());
        QJsonObject heads;
        for (const auto &[key, value] : reply->rawHeaderPairs()) heads[QString::fromUtf8(key).toLower()] = QString::fromUtf8(value);
        back(QJsonObject{{"status", status}, {"headers", heads}, {"text", QString::fromUtf8(reply->readAll())}}, {});
    });
}

int PluginHost::timer(int ms, bool again, int callback) {
    auto *one = me();
    if (!one || one->timers.size() >= 200) return 0;
    const int id = ++one->next;
    auto *timer = new QTimer(m_owner);
    timer->setSingleShot(!again);
    timer->setInterval(std::max(ms, again ? 50 : 0));
    QObject::connect(timer, &QTimer::timeout, m_owner, [owner = m_owner, name = m_id, id, again, callback] {
        auto *one = owner->find(name);
        if (!one) return;
        if (!again) if (auto *done = one->timers.take(id)) done->deleteLater();
        owner->fire(*one, "call", QJsonObject{{"id", callback}, {"keep", again}});
    });
    one->timers[id] = timer;
    timer->start();
    return id;
}

void PluginHost::stopTimer(int id) {
    if (auto *one = me()) if (auto *timer = one->timers.take(id)) { timer->stop(); timer->deleteLater(); }
}

void PluginHost::log(const QString &text) {
    auto *one = me();
    if (!one) return;
    one->log << text.left(2000);
    while (one->log.size() > 200) one->log.removeFirst();
}

void PluginHost::define(const QString &settings) {
    auto *one = me();
    if (!one) return;
    one->settings = {};
    for (const auto &item : parsed(settings).toArray()) {
        const auto row = item.toObject();
        if (row["key"].toString().isEmpty() || one->settings.size() >= 40 || !QStringList{"toggle", "text", "number", "color", "select"}.contains(row["type"].toString())) continue;
        one->settings << row;
    }
    emit m_owner->listChanged();
}

QString PluginHost::settings() {
    const auto *one = me();
    QJsonObject all;
    if (one) for (const auto &row : one->settings) all[row.toObject()["key"].toString()] = row.toObject()["default"];
    const auto values = m_owner->m_book["values"].toObject()[m_id].toObject();
    for (auto it = values.begin(); it != values.end(); ++it) all[it.key()] = it.value();
    return compact(all);
}

void PluginHost::setSetting(const QString &key, const QString &value) { m_owner->setSetting(m_id, key, parsed(value).toVariant()); }

void PluginHost::theme(const QString &colors) {
    auto *one = me();
    if (!one) return;
    one->skin.clear();
    const auto all = parsed(colors).toObject();
    static const QStringList known{"accent", "bg", "panel", "ink", "muted", "line", "field", "page", "text1", "text2", "text3", "blue", "bone", "edge"};
    for (auto it = all.begin(); it != all.end(); ++it) {
        // 旧版的写法是 --accent，也认
        const auto name = it.key().startsWith("--") ? it.key().mid(2) : it.key();
        if (const QColor color(it.value().toString()); known.contains(name) && color.isValid()) one->skin[name] = color;
    }
    emit m_owner->skinChanged();
}

int PluginHost::put(const QString &kind, const QString &what) {
    auto *one = me();
    if (!one || one->things.size() >= 60) return 0;
    auto thing = parsed(what).toObject().toVariantMap();
    thing["kind"] = kind;
    const int id = ++one->next;
    one->things[id] = thing;
    kind == "button" ? emit m_owner->buttonsChanged() : emit m_owner->hotkeysChanged();
    return id;
}

void PluginHost::drop(int id) {
    auto *one = me();
    if (!one || !one->things.contains(id)) return;
    one->things.take(id)["kind"] == "button" ? emit m_owner->buttonsChanged() : emit m_owner->hotkeysChanged();
}

void PluginHost::dialog(const QString &what) { emit m_owner->dialog(m_id, parsed(what).toObject().toVariantMap()); }
void PluginHost::panel(const QString &what) { emit m_owner->panel(m_id, parsed(what).toObject().toVariantMap()); }
void PluginHost::closePanel() { emit m_owner->panelClosed(m_id); }

void PluginHost::wrap(const QString &step, bool on) {
    auto *one = me();
    if (!one || one->wraps.contains(step) == on) return;
    if (on) one->wraps << step; else one->wraps.remove(step);
    emit m_owner->wrapsChanged();
}

bool PluginHost::component(const QString &source) {
    const auto *one = me();
    if (!one || !one->head["grant"].toArray().contains("interface")) return false;
    emit m_owner->component(m_id, source);
    return true;
}

// 只认文件名，不认路径，出不了自己的文件夹
QString PluginHost::place(const QString &name) const {
    static const QRegularExpression plain(QStringLiteral("^[\\w\\-][\\w.\\- ]{0,79}$"), QRegularExpression::UseUnicodePropertiesOption);
    return plain.match(name).hasMatch() && !name.endsWith('.') && !name.endsWith(' ') ? m_owner->m_folder + '/' + m_id + "/data/" + name : QString();
}

QString PluginHost::readFile(const QString &name) {
    QFile file(place(name));
    return !file.fileName().isEmpty() && file.open(QIODevice::ReadOnly) ? compact(QString::fromUtf8(file.read(16 * 1024 * 1024))) : QStringLiteral("null");
}

bool PluginHost::writeFile(const QString &name, const QString &text) {
    const auto path = place(name);
    if (path.isEmpty() || text.size() > 8 * 1024 * 1024) return false;
    QDir().mkpath(QFileInfo(path).path());
    QDir home(QFileInfo(path).path());
    qint64 total = 0;
    for (const auto &item : home.entryInfoList(QDir::Files)) if (item.fileName() != name) total += item.size();
    if (total + text.size() > 64 * 1024 * 1024 || home.count() > 500) return false;
    QSaveFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(text.toUtf8()) >= 0 && file.commit();
}

bool PluginHost::removeFile(const QString &name) { const auto path = place(name); return !path.isEmpty() && QFile::remove(path); }
QString PluginHost::files() { return compact(QJsonArray::fromStringList(QDir(m_owner->m_folder + '/' + m_id + "/data").entryList(QDir::Files, QDir::Name))); }
