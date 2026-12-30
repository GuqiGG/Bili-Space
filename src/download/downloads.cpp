#include "downloads.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkAccessManager>
#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>
#include <algorithm>

#include "account.h"
#include "grab.h"
#include "join.h"
#include "net/nodes.h"
#include "prefs.h"

static constexpr int mostItems = 200;

// ---------- 正在下的那一个

void Job::clean(const QString &target) {
    Grab::clean(part(target, false));
    Grab::clean(part(target, true));
    QFile::remove(target + ".part");
}

void Job::begin(QNetworkAccessManager *net) {
    m_net = net;
    const bool sound = !m_plan.audio.isEmpty();
    // 声音小，分四分之一的连接就够
    const int side = sound ? std::max(1, m_plan.lanes / 4) : 0, main = std::max(1, m_plan.lanes - side);
    m_video = new Grab(net, m_plan.video, part(m_plan.target, false), m_plan.who + ":v", main);
    if (sound) m_audio = new Grab(net, m_plan.audio, part(m_plan.target, true), m_plan.who + ":a", side);
    m_left = sound ? 2 : 1;
    // 只许一条连接：先下声音，下完再下画面
    if (sound && m_plan.lanes < 2) { connect(m_audio, &Grab::finished, this, [this] { start(m_video); }); start(m_audio); return; }
    start(m_video);
    if (m_audio && !m_ended) start(m_audio);
}

void Job::start(Grab *grab) {
    grab->setParent(this);
    connect(grab, &Grab::moved, this, &Job::count);
    connect(grab, &Grab::finished, this, [this] { count(); if (!--m_left) QMetaObject::invokeMethod(this, &Job::check, Qt::QueuedConnection); });
    connect(grab, &Grab::failed, this, [this](const QString &why) { if (m_ended) return; rest(); m_ended = true; emit over(why); });
    grab->go();
}

void Job::count() {
    qint64 got = 0, all = 0;
    for (const auto *grab : {m_video, m_audio}) if (grab) { got += grab->have(); all += std::max<qint64>(0, grab->total()); }
    have = got;
    total = all;
}

void Job::rest() {
    for (auto *grab : {m_video, m_audio}) if (grab) grab->rest();
}

void Job::check() {
    if (m_ended) return;
    m_ended = true;
    joining = true;
    const auto fresh = m_plan.target + ".part";
    auto why = joinTracks(part(m_plan.target, false), m_audio ? part(m_plan.target, true) : QString(), fresh, stop, [this](double p) { joined = int(p * 100); });
    // 不盖掉已经有的文件
    if (why.isEmpty() && !QFile::rename(fresh, m_plan.target)) { QFile::remove(fresh); why = QStringLiteral("同名文件已存在，未覆盖"); }
    if (why.isEmpty()) clean(m_plan.target);
    emit over(why);
}

// ---------- 队列

Downloads::Downloads(Account *account, Prefs *prefs, const QString &folder, QObject *parent) : QObject(parent), m_account(account), m_prefs(prefs), m_file(folder + "/downloads.json") {
    load();
    m_beat.setInterval(400);
    connect(&m_beat, &QTimer::timeout, this, &Downloads::measure);
    m_paint.setSingleShot(true);
    m_paint.setInterval(0);
    connect(&m_paint, &QTimer::timeout, this, &Downloads::changed);
}

Downloads::~Downloads() {
    if (m_job) halt("paused", QStringLiteral("客户端已退出，断点保留"));
    else if (auto *item = find(m_resolving)) { item->state = "paused"; save(); }
    if (m_thread.isRunning()) { if (m_net) m_net->deleteLater(); m_thread.quit(); m_thread.wait(); }
}

Downloads::Item *Downloads::find(const QString &id) {
    for (auto &item : m_items) if (!id.isEmpty() && item.id == id) return &item;
    return nullptr;
}

void Downloads::load() {
    QFile file(m_file);
    if (!file.open(QIODevice::ReadOnly) || file.size() > 4 * 1024 * 1024) return;
    const auto root = QJsonDocument::fromJson(file.readAll()).object();
    m_folder = root["folder"].toString();
    static const QRegularExpression code(QStringLiteral("^BV[A-Za-z0-9]{10}$"));
    for (const auto &value : root["items"].toArray()) {
        const auto one = value.toObject();
        Item item{one["id"].toString(), one["bvid"].toString(), one["title"].toString(), one["target"].toString(), one["state"].toString(), one["message"].toString(), one["cid"].toInteger(), one["p"].toInt(1), one["quality"].toInt()};
        item.ep = one["ep"].toString();
        if (item.id.isEmpty() || item.cid <= 0 || !code.match(item.bvid).hasMatch() || !QFileInfo(item.target).isAbsolute() || !item.target.endsWith(".mp4") || m_items.size() >= mostItems) continue;
        // 重新打开不会自己接着下，等用户点继续
        if (item.state != "completed" && item.state != "failed" && item.state != "cancelled") item.state = "paused";
        if (item.state == "completed") item.percent = 100;
        m_items << item;
    }
}

void Downloads::save() const {
    QJsonArray items;
    // 不记下载地址，那里面有签名
    for (const auto &item : m_items) items << QJsonObject{{"id", item.id}, {"bvid", item.bvid}, {"cid", item.cid}, {"p", item.p}, {"ep", item.ep}, {"title", item.title}, {"target", item.target}, {"state", item.state}, {"message", item.message}, {"quality", item.quality}};
    QSaveFile file(m_file);
    if (file.open(QIODevice::WriteOnly)) { file.write(QJsonDocument(QJsonObject{{"folder", m_folder}, {"items", items}}).toJson()); file.commit(); }
}

void Downloads::touch() { save(); if (!m_paint.isActive()) m_paint.start(); }

QVariantList Downloads::items() const {
    QVariantList out;
    for (const auto &item : m_items)
        out << QVariantMap{{"id", item.id}, {"bvid", item.bvid}, {"cid", QString::number(item.cid)}, {"p", item.p}, {"title", item.title}, {"target", item.target}, {"state", item.state}, {"message", item.message}, {"percent", item.percent}, {"speed", item.speed}, {"eta", item.eta}, {"quality", item.quality}};
    return out;
}

QString Downloads::tidy(const QString &title) {
    static const QRegularExpression odd(QStringLiteral("[<>:\"/\\\\|?*\\x00-\\x1f]+")), gap(QStringLiteral("\\s+")), taken(QStringLiteral("^(con|prn|aux|nul|com\\d|lpt\\d)$"), QRegularExpression::CaseInsensitiveOption);
    auto name = QString(title).replace(odd, " ").replace(gap, " ").trimmed().left(110).trimmed();
    while (name.endsWith('.')) name.chop(1);
    if (name.isEmpty()) name = "Bili-video";
    return taken.match(name).hasMatch() ? name + "_" : name;
}

// 只用标题，分 P 才标出第几 P；重名就加 (1)
QString Downloads::freeName(const QString &title, int p, const QString &suffix) const {
    const auto base = QDir(m_folder).filePath(tidy(title) + (p > 1 ? QStringLiteral(" P%1").arg(p) : QString()));
    for (int n = 0; n < 1000; ++n) {
        const auto path = base + (n ? QStringLiteral(" (%1)").arg(n) : QString()) + suffix;
        if (!QFile::exists(path) && std::none_of(m_items.begin(), m_items.end(), [&](const Item &item) { return item.target == path; })) return path;
    }
    return {};
}

int Downloads::add(const QVariantList &items) {
    if (m_folder.isEmpty() || !QFileInfo(m_folder).isDir()) { m_held = items; emit folderNeeded(); return 0; }
    static const QRegularExpression code(QStringLiteral("^BV[A-Za-z0-9]{10}$"));
    int fresh = 0;
    for (const auto &value : items) {
        const auto one = value.toMap();
        Item item;
        item.bvid = one["bvid"].toString();
        item.cid = one["cid"].toString().toLongLong();
        item.p = std::max(1, one["p"].toInt());
        item.title = one["title"].toString().left(300);
        item.quality = one["quality"].toInt();
        if (const auto ep = one["ep"].toString(); !ep.isEmpty() && ep.toLongLong() > 0) item.ep = QString::number(ep.toLongLong());
        if (!code.match(item.bvid).hasMatch() || item.cid <= 0) continue;
        if (m_items.size() >= mostItems) { emit say(QStringLiteral("下载队列最多保留 200 项")); break; }
        // 已经在队里的不重复加；下好了、换一档清晰度的可以再下
        if (std::any_of(m_items.begin(), m_items.end(), [&](const Item &old) { return old.bvid == item.bvid && old.cid == item.cid && old.quality == item.quality && old.state != "cancelled" && old.state != "completed" && old.state != "failed"; })) continue;
        item.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
        item.target = freeName(item.title, item.p, ".mp4");
        if (item.target.isEmpty()) continue;
        item.state = "pending";
        item.message = QStringLiteral("等待下载");
        m_items << item;
        ++fresh;
    }
    touch();
    kick();
    return fresh;
}

void Downloads::setFolder(const QUrl &folder) {
    const auto path = folder.toLocalFile();
    if (!QFileInfo(path).isDir()) return;
    m_folder = path;
    touch();
    if (!m_held.isEmpty()) if (const int n = add(std::exchange(m_held, {}))) emit say(n > 1 ? QStringLiteral("已加入 %1 个下载任务").arg(n) : QStringLiteral("已加入下载任务"));
}

QUrl Downloads::shelf() const { return QUrl::fromLocalFile(m_folder.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) : m_folder); }

QString Downloads::saveText(const QString &name, const QString &text) {
    if (m_folder.isEmpty() || !QFileInfo(m_folder).isDir()) { emit folderNeeded(); return {}; }
    const auto path = freeName(QFileInfo(name).completeBaseName(), 1, "." + QFileInfo(name).suffix());
    QSaveFile file(path);
    return !path.isEmpty() && file.open(QIODevice::WriteOnly) && file.write(text.toUtf8()) >= 0 && file.commit() ? QFileInfo(path).fileName() : QString();
}

void Downloads::show(const QString &id) const {
    for (const auto &item : m_items) {
        if (item.id != id) continue;
        if (!qEnvironmentVariableIsEmpty("BILI_MIRROR")) { qInfo().noquote() << "打开文件夹" << item.target; return; }
#ifdef Q_OS_WIN
        // 打开文件夹并选中它
        QProcess explorer;
        explorer.setProgram("explorer.exe");
        explorer.setNativeArguments("/select,\"" + QDir::toNativeSeparators(item.target) + "\"");
        explorer.startDetached();
#endif
        return;
    }
}

// 排队的里面拿第一个，先去要下载地址
void Downloads::kick() {
    if (m_job || !m_resolving.isEmpty()) return;
    for (auto &item : m_items) if (item.state == "pending") return resolve(item);
}

void Downloads::resolve(Item &item) {
    m_resolving = item.id;
    item.state = "resolving";
    item.message = QStringLiteral("解析下载地址");
    touch();
    const auto id = item.id;
    m_account->ready([this, id, turn = ++m_turn] {
        auto *item = find(id);
        if (!item || turn != m_turn) return;
        QUrlQuery ask{{"bvid", item->bvid}, {"cid", QString::number(item->cid)}, {"qn", "127"}, {"fnver", "0"}, {"fnval", "4048"}, {"fourk", "1"}};
        if (!item->ep.isEmpty()) { ask.addQueryItem("ep_id", item->ep); ask.addQueryItem("from_client", "BROWSER"); }
        m_account->ask(item->ep.isEmpty() ? "/x/player/playurl" : "/pgc/player/web/v2/playurl", ask, [this, id, turn](const QJsonObject &body, const QString &error) {
            if (turn != m_turn) return;
            m_resolving.clear();
            auto *item = find(id);
            if (!item || item->state != "resolving") return kick();
            if (!error.isEmpty() || body["code"].toInt() != 0) {
                item->state = "failed";
                item->message = !error.isEmpty() ? error : body["message"].toString(QStringLiteral("下载地址获取失败"));
                touch();
                return kick();
            }
            if (item->ep.isEmpty()) return run(*item, body["data"].toObject());
            // 番剧：只下这个账号能完整看、没加密的
            const auto result = body[body.contains("result") ? "result" : "data"].toObject(), video = result["video_info"].toObject();
            const auto detail = result["play_check"].toObject()["play_detail"].toString();
            if (video["is_drm"].toBool() || detail == "PLAY_NONE" || detail == "PLAY_PREVIEW" || video["is_preview"].toInt() == 1 || video.isEmpty()) {
                item->state = "failed";
                item->message = video["is_drm"].toBool() ? QStringLiteral("这一集加了版权保护，不能下载") : QStringLiteral("要能完整观看才能下载");
                touch();
                return kick();
            }
            run(*item, video);
        });
    });
}

static QStringList addresses(const QJsonObject &stream) {
    QStringList all{stream["baseUrl"].toString(stream["base_url"].toString())};
    for (const auto &url : stream[stream.contains("backupUrl") ? "backupUrl" : "backup_url"].toArray()) all << url.toString();
    all.removeAll({});
    return all;
}
// 同一档里 AVC 最通用，什么播放器、剪辑软件都认；没有才用 HEVC、AV1
static int taste(const QJsonObject &stream) { const int kind = stream["codecid"].toInt(); return kind == 7 ? 0 : kind == 12 ? 1 : 2; }
static QJsonObject pickVideo(const QJsonObject &dash, int quality) {
    QJsonObject best;
    const auto better = [](const QJsonObject &a, const QJsonObject &b) { return a["id"].toInt() != b["id"].toInt() ? a["id"].toInt() > b["id"].toInt() : taste(a) != taste(b) ? taste(a) < taste(b) : a["bandwidth"].toInteger() > b["bandwidth"].toInteger(); };
    for (const auto &value : dash["video"].toArray()) {
        const auto one = value.toObject();
        // 要的那档没有了，用低一档里最好的
        if (quality && one["id"].toInt() > quality) continue;
        // 杜比视界单独抄出来颜色会不对
        if (one["id"].toInt() == 126 && quality != 126) continue;
        if (best.isEmpty() || better(one, best)) best = one;
    }
    return best;
}
static QJsonObject pickAudio(const QJsonObject &dash) {
    QJsonObject best;
    for (const auto &value : dash["audio"].toArray())
        if (const auto one = value.toObject(); one["codecs"].toString("mp4a").startsWith("mp4a") && one["bandwidth"].toInteger() > best["bandwidth"].toInteger(-1)) best = one;
    return best;
}

QVariantList Downloads::choices(const QVariantMap &data, double seconds) const {
    static const QHash<int, QString> names{{127, "8K 超高清"}, {126, "杜比视界"}, {125, "HDR 真彩"}, {120, "4K 超高清"}, {116, "1080P 60帧"}, {112, "1080P 高码率"}, {100, "智能修复"}, {80, "1080P 高清"}, {74, "720P 60帧"}, {64, "720P 准高清"}, {32, "480P 标清"}, {16, "360P 流畅"}};
    const auto dash = QJsonObject::fromVariantMap(data)["dash"].toObject();
    const auto sound = pickAudio(dash)["bandwidth"].toInteger();
    QList<int> seen;
    QVariantList out;
    for (const auto &value : dash["video"].toArray()) if (const int id = value.toObject()["id"].toInt(); !seen.contains(id)) seen << id;
    std::sort(seen.begin(), seen.end(), std::greater<>());
    for (const int id : seen) out << QVariantMap{{"id", id}, {"name", names.value(id, QString::number(id))}, {"size", double(pickVideo(dash, id)["bandwidth"].toInteger() + sound) / 8 * seconds}};
    return out;
}

void Downloads::run(Item &item, const QJsonObject &data) {
    Job::Plan plan;
    plan.target = item.target;
    plan.lanes = std::clamp(m_prefs->value("downloadConnections").toInt(), 1, 64);
    const auto fail = [&](const QString &why) { item.state = "failed"; item.message = why; touch(); kick(); };
    if (const auto dash = data["dash"].toObject(); !dash.isEmpty()) {
        const auto video = pickVideo(dash, item.quality), audio = pickAudio(dash);
        plan.video = addresses(video);
        plan.audio = addresses(audio);
        plan.who = QStringLiteral("%1:%2:%3:%4:%5:%6").arg(item.bvid).arg(item.cid).arg(video["id"].toInt()).arg(video["codecid"].toInt()).arg(video["bandwidth"].toInteger()).arg(audio["id"].toInt());
    }
    if (Nodes::here) { plan.video = Nodes::here->spread(plan.video); plan.audio = Nodes::here->spread(plan.audio); }
    if (plan.video.isEmpty()) return fail(QStringLiteral("没有能下载的地址"));
    if (QFile::exists(item.target)) return fail(QStringLiteral("同名文件已存在，未覆盖"));
    if (!QFileInfo(QFileInfo(item.target).path()).isDir()) return fail(QStringLiteral("保存文件夹不存在"));
    if (!m_thread.isRunning()) {
        m_thread.setObjectName("downloads");
        m_thread.start(QThread::LowPriority);
        m_net = new QNetworkAccessManager;
        m_net->moveToThread(&m_thread);
    }
    m_active = item.id;
    item.state = "downloading";
    item.message = QStringLiteral("下载中");
    m_job = new Job(plan);
    m_job->moveToThread(&m_thread);
    connect(m_job, &Job::over, this, [this, id = item.id, job = m_job](const QString &why) { if (job == m_job) finish(id, why); });
    QMetaObject::invokeMethod(m_job, [job = m_job, net = m_net] { job->begin(net); }, Qt::QueuedConnection);
    m_last = 0;
    m_clock.start();
    m_beat.start();
    touch();
}

// 停住正在下的那个。等它把进度记好再走
void Downloads::halt(const QString &state, const QString &message) {
    auto *job = std::exchange(m_job, nullptr);
    if (!job) return;
    m_beat.stop();
    job->stop = true;
    QMetaObject::invokeMethod(job, [job] { job->rest(); job->deleteLater(); }, Qt::BlockingQueuedConnection);
    if (auto *item = find(std::exchange(m_active, {}))) { item->state = state; item->message = message; item->speed = 0; item->eta = -1; }
    touch();
}

void Downloads::finish(const QString &id, const QString &why) {
    m_beat.stop();
    m_job->deleteLater();
    m_job = nullptr;
    m_active.clear();
    if (auto *item = find(id)) {
        item->speed = 0;
        item->eta = -1;
        // 地址有时效。下载服务器都不认了就重新要一次地址，从断的地方接着，最多两次
        if ((why.startsWith(QStringLiteral("下载服务器返回")) || why.startsWith(QStringLiteral("下载连接失败"))) && item->renewed < 2) {
            ++item->renewed;
            item->state = "pending";
            item->message = QStringLiteral("重新获取下载地址");
        } else {
            item->renewed = 0;
            item->state = why.isEmpty() ? "completed" : "failed";
            item->message = why;
            if (why.isEmpty()) { item->percent = 100; emit say(QStringLiteral("下载好了：") + item->title); }
        }
    }
    touch();
    kick();
}

void Downloads::measure() {
    auto *item = find(m_active);
    if (!m_job || !item) return;
    const auto have = m_job->have.load(), total = m_job->total.load();
    if (m_job->joining) {
        item->state = "merging";
        item->message = QStringLiteral("正在合并音视频");
        item->percent = m_job->joined;
        item->speed = 0;
        item->eta = -1;
    } else if (total > 0) {
        const double span = std::max<qint64>(1, m_clock.restart()) / 1000.;
        // 第一次不算：接着下的时候已经有的那些不是刚下的
        const double speed = m_last ? std::max<qint64>(0, have - m_last) / span : 0;
        m_last = have;
        item->speed = item->speed > 0 ? item->speed * .7 + speed * .3 : speed;
        item->percent = 100. * double(have) / double(total);
        item->eta = item->speed > 1024 ? int(double(total - have) / item->speed) : -1;
    }
    emit changed();
}

void Downloads::pause(const QString &id) {
    auto *item = find(id);
    if (!item) return;
    if (id == m_active) halt("paused", QStringLiteral("断点保留"));
    else if (item->state == "pending" || item->state == "resolving") {
        item->state = "paused";
        item->message.clear();
        if (id == m_resolving) { m_resolving.clear(); ++m_turn; }
        touch();
    }
    kick();
}

void Downloads::resume(const QString &id) {
    auto *item = find(id);
    if (!item || (item->state != "paused" && item->state != "failed" && item->state != "cancelled")) return;
    item->state = "pending";
    item->message = QStringLiteral("等待下载");
    item->renewed = 0;
    touch();
    kick();
}

void Downloads::cancel(const QString &id) {
    auto *item = find(id);
    if (!item || item->state == "completed") return;
    if (id == m_active) halt("cancelled", QStringLiteral("已取消，断点保留"));
    else {
        if (id == m_resolving) { m_resolving.clear(); ++m_turn; }
        item->state = "cancelled";
        item->message = QStringLiteral("已取消，断点保留");
        touch();
    }
    kick();
}

// 只删任务和没下完的碎片，下好的文件不动
void Downloads::remove(const QString &id) {
    auto *item = find(id);
    if (!item) return;
    if (id == m_active) halt("paused", {});
    if (id == m_resolving) { m_resolving.clear(); ++m_turn; }
    if ((item = find(id))) {
        if (item->state != "completed") Job::clean(item->target);
        m_items.removeIf([&](const Item &one) { return one.id == id; });
    }
    touch();
    kick();
}

void Downloads::pauseAll() {
    for (auto &item : m_items) if (item.state == "pending" || item.state == "resolving") { item.state = "paused"; item.message.clear(); }
    m_resolving.clear();
    ++m_turn;
    if (m_job) halt("paused", QStringLiteral("断点保留"));
    touch();
}

void Downloads::resumeAll() {
    for (auto &item : m_items) if (item.state == "paused") { item.state = "pending"; item.message = QStringLiteral("等待下载"); }
    touch();
    kick();
}
