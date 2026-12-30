#include "update.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLockFile>
#include <QNetworkReply>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSessionManager>
#include <QThread>

#include "api.h"
#include "prefs.h"
#ifdef Q_OS_WIN
#include <windows.h>
#endif

static const QString site(QStringLiteral("https://bili.gvqi.top/updates/windows-x64.json"));
static const QString spare(QStringLiteral("https://raw.githubusercontent.com/GuqiGG/Bili-Space/master/update-site/public/updates/windows-x64.json"));
// 重制版专用的一份：内测时只推给重制版，旧版的人看不到。没有这份很正常，要不到不算出错
static const QString own(QStringLiteral("https://bili.gvqi.top/updates/remaster-x64.json"));
static const QString ownSpare(QStringLiteral("https://raw.githubusercontent.com/GuqiGG/Bili-Space/master/update-site/public/updates/remaster-x64.json"));
static constexpr qint64 most = 1024LL * 1024 * 1024;
static constexpr int mostTries = 4;

static QList<int> parts(const QString &version) {
    static const QRegularExpression shape(QStringLiteral("^(0|[1-9]\\d{0,5})\\.(0|[1-9]\\d{0,5})\\.(0|[1-9]\\d{0,5})$"));
    const auto match = shape.match(version);
    return match.hasMatch() ? QList<int>{match.captured(1).toInt(), match.captured(2).toInt(), match.captured(3).toInt()} : QList<int>();
}

int Update::compare(const QString &a, const QString &b) {
    const auto x = parts(a), y = parts(b);
    return x == y ? 0 : x < y ? -1 : 1;
}

QJsonObject Update::judged(const QJsonObject &manifest, const QString &current, QString *why) {
    const auto no = [why](const QString &text) { if (why) *why = text; return QJsonObject(); };
    static const QRegularExpression hash(QStringLiteral("^[a-f0-9]{64}$"));
    if (manifest["schema"].toInt() != 1 || manifest["appId"] != "bili-space" || manifest["platform"] != "windows-x64") return no(QStringLiteral("更新清单不适用于此客户端"));
    const auto version = manifest["version"].toString(), least = manifest["minimumSupportedVersion"].toString();
    if (parts(version).isEmpty() || parts(least).isEmpty()) return no(QStringLiteral("版本号格式无效"));
    if (compare(least, version) > 0 || !manifest["force"].isBool() || (manifest.contains("silent") && !manifest["silent"].isBool())) return no(QStringLiteral("更新清单校验失败"));
    if (manifest.contains("setupUrl")) {
        const auto size = manifest["setupSize"].toInteger(-1);
        if (manifest["setupUrl"].toString() != QStringLiteral("https://github.com/GuqiGG/Bili-Space/releases/download/v%1/Bili-Space-%1-Setup.exe").arg(version) || !hash.match(manifest["setupSha256"].toString()).hasMatch() || size < 1 || size > most)
            return no(QStringLiteral("安装包清单校验失败"));
    }
    const auto notes = manifest["changelog"].toArray();
    if (notes.isEmpty() || notes.size() > 100) return no(QStringLiteral("缺少更新日志"));
    for (const auto &note : notes)
        if (!note.isString() || note.toString().size() > 4000) return no(QStringLiteral("更新日志无效"));
    auto good = manifest;
    const bool newer = compare(version, current) > 0;
    good["available"] = newer;
    good["required"] = newer && (manifest["force"].toBool() || compare(current, least) < 0);
    return good;
}

// 取版本高的；同一版缺安装包地址就从另一份补上；任何一份说必须更新都算数
QJsonObject Update::merged(const QList<QJsonObject> &all) {
    QJsonObject best;
    bool must = false;
    for (const auto &one : all) {
        must = must || one["required"].toBool();
        if (best.isEmpty() || compare(one["version"].toString(), best["version"].toString()) > 0) best = one;
        else if (one["version"] == best["version"] && !best.contains("setupUrl") && one.contains("setupUrl"))
            for (const auto key : {"setupUrl", "setupSize", "setupSha256"}) best[QLatin1String(key)] = one[QLatin1String(key)];
    }
    if (must && best["available"].toBool()) best["required"] = best["force"] = true; // 存下来以后会重新判断一次，选中的这份自己可能没写停用，要一起带上
    return best;
}

Update::Update(Prefs *prefs, const QString &folder, bool testing, QObject *parent) : QObject(parent), m_prefs(prefs), m_folder(folder + "/updates"), m_testing(testing) {
    m_net.setTransferTimeout(20000);
    m_beat.setInterval(6 * 3600 * 1000);
    connect(&m_beat, &QTimer::timeout, this, &Update::check);
    // 关机、注销时不装，来不及
    connect(qApp, &QGuiApplication::commitDataRequest, this, [this](QSessionManager &) { m_ending = true; }, Qt::DirectConnection);
    connect(qApp, &QCoreApplication::aboutToQuit, this, &Update::leave);
    if (const auto last = readJson("install-result.json"); !last.isEmpty()) {
        QFile::remove(m_folder + "/install-result.json");
        if (last["success"].toBool()) QTimer::singleShot(1500, this, [this, last] { emit say(QStringLiteral("已更新到 ") + last["version"].toString()); });
        else m_message = QStringLiteral("上次更新未完成：") + last["message"].toString();
        write(last["success"].toBool() ? "installed " + last["version"].toString() : "install failed: " + last["message"].toString());
    }
    honour();
}

// 上次就知道这个版本停用了，断网也一样
bool Update::honour() {
    const auto noted = readJson("required.json");
    if (const auto must = judged(noted, QStringLiteral(BILI_VERSION), nullptr); must["required"].toBool()) {
        m_required = true;
        m_found = must;
        m_message = QStringLiteral("此版本已停止支持，请更新后继续使用");
        return true;
    }
    if (!noted.isEmpty()) QFile::remove(m_folder + "/required.json"); // 没读出来可能只是被别的程序占着，不能删
    return false;
}

void Update::start() {
    if (m_testing) return;
    QTimer::singleShot(m_required ? 200 : 8000, this, &Update::check);
    m_beat.start();
}

QStringList Update::notes() const {
    QStringList lines;
    for (const auto &note : m_found["changelog"].toArray()) lines << note.toString();
    return lines;
}

QString Update::package() const { return m_folder + "/Bili-Space-" + version() + "-Setup.exe"; }

void Update::set(const QString &stage, const QString &message) {
    m_stage = stage;
    m_message = message;
    emit changed();
}

void Update::write(const QString &line) {
    QDir().mkpath(m_folder);
    QFile file(m_folder + "/update.log");
    // 太长就从头记
    if (!file.open(file.size() > 256 * 1024 ? QIODevice::WriteOnly : QIODevice::Append)) return;
    file.write((QDateTime::currentDateTimeUtc().toString(Qt::ISODate) + ' ' + line + '\n').toUtf8());
}

QString Update::log() const {
    QFile file(m_folder + "/update.log");
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll().right(24000)) : QString();
}

void Update::saveJson(const QString &name, const QJsonObject &body) const {
    QDir().mkpath(m_folder);
    for (int turn = 0; turn < 7; ++turn) {
        QSaveFile file(m_folder + '/' + name);
        if (file.open(QIODevice::WriteOnly) && file.write(QJsonDocument(body).toJson()) >= 0 && file.commit()) return;
        QThread::msleep(40 + 40 * turn);
    }
}

QJsonObject Update::readJson(const QString &name) const {
    QFile file(m_folder + '/' + name);
    // 刚写完的文件常被杀毒软件扫着，打不开就等一下再试
    for (int turn = 0; file.exists() && turn < 7; ++turn) {
        if (file.open(QIODevice::ReadOnly)) return QJsonDocument::fromJson(file.read(512 * 1024)).object();
        QThread::msleep(40 + 40 * turn);
    }
    return {};
}

QVariantMap Update::news() const {
    auto saved = readJson("notes.json");
    if (saved["version"].toString() != QStringLiteral(BILI_VERSION)) {
        QFile file(QStringLiteral(":/qt/qml/BiliSpace/assets/whats-new.json"));
        saved = file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
    }
    return saved.toVariantMap();
}

// 只走 https，只去这几个地方。跳转也一步一步核对
void Update::fetch(const QUrl &url, const QByteArray &range, std::function<void(QNetworkReply *)> begun, std::function<void(QNetworkReply *)> done) {
    auto to = url;
    if (!Api::mirror.isEmpty()) { to = Api::mirror; to.setPath(url.path().endsWith(".json") ? QString(url.path().contains("remaster") ? "/updates/remaster-" : "/updates/") + (url.host() == "bili.gvqi.top" ? "site.json" : "spare.json") : "/updates/" + url.fileName()); }
    QNetworkRequest request(to);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::UserVerifiedRedirectPolicy);
    request.setMaximumRedirectsAllowed(6);
    request.setRawHeader("Cache-Control", "no-cache");
    request.setRawHeader("Accept-Encoding", "identity");
    request.setHeader(QNetworkRequest::UserAgentHeader, "Bili-Space/" BILI_VERSION);
    if (!range.isEmpty()) request.setRawHeader("Range", range);
    auto *reply = m_net.get(request);
    connect(reply, &QNetworkReply::redirected, this, [reply](const QUrl &next) {
        static const QStringList known{"bili.gvqi.top", "raw.githubusercontent.com", "github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"};
        if (next.scheme() == "https" && next.port(443) == 443 && next.userInfo().isEmpty() && known.contains(next.host())) emit reply->redirectAllowed();
        else reply->abort();
    });
    if (begun) connect(reply, &QNetworkReply::readyRead, this, [reply, begun] { begun(reply); });
    connect(reply, &QNetworkReply::finished, this, [reply, done] { reply->deleteLater(); done(reply); });
}

void Update::check() {
    if (m_left || m_stage == "downloading" || m_stage == "verifying" || m_stage == "installing") return;
    // 已经下好、等着装的，不用再查
    if (m_ready && m_onExit) return emit changed();
    m_answers.clear();
    m_trouble.clear();
    m_left = 4;
    set("checking", QStringLiteral("正在检查更新…"));
    write("check started");
    for (const auto &from : {site, spare, own, ownSpare})
        fetch(QUrl(from), {}, {}, [this, extra = from == own || from == ownSpare](QNetworkReply *reply) {
            QString why;
            if (reply->error() != QNetworkReply::NoError) why = QStringLiteral("无法连接更新服务器");
            else if (const auto body = reply->read(256 * 1024 + 1); body.size() > 256 * 1024) why = QStringLiteral("更新清单太大");
            else if (const auto good = judged(QJsonDocument::fromJson(body).object(), QStringLiteral(BILI_VERSION), &why); !good.isEmpty()) m_answers << good;
            // 两边都不行时，说得更具体的那个优先
            if (!why.isEmpty() && !extra) { if (m_trouble.isEmpty() || reply->error() == QNetworkReply::NoError) m_trouble = why; write(reply->url().host() + ": " + why); }
            if (--m_left) return;
            // 刚打开时那份记录可能被占着没读到，连不上网就再看一次
            if (m_answers.isEmpty()) { if (!m_required) honour(); return set("error", m_trouble); }
            decide(merged(m_answers));
        });
}

void Update::decide(const QJsonObject &found) {
    m_found = found;
    m_required = found["required"].toBool();
    m_quiet = found["silent"].toBool() && !m_required;
    m_ready = false;
    write("latest " + version() + (m_required ? " required" : m_quiet ? " silent" : ""));
    if (m_required) saveJson("required.json", found); else QFile::remove(m_folder + "/required.json");
    if (!found["available"].toBool()) return set("latest", QStringLiteral("当前已是最新版本"));
    if (m_quiet && m_prefs->value("updateChannel").toString() == "stable") return set("skipped", QStringLiteral("稳定版通道：已跳过小更新 ") + version() + QStringLiteral("，等下一个大更新"));
    if (!m_required && readJson("preferences.json")["ignoredVersion"].toString() == version()) return set("ignored", QStringLiteral("发现新版本 ") + version() + QStringLiteral("，已忽略此版本，可手动下载"));
    if (!found.contains("setupUrl")) return set("found", QStringLiteral("发现新版本 ") + version() + QStringLiteral("，安装包还没传好，过一会儿再试"));
    download();
}

void Update::download() {
    if (m_found["setupUrl"].toString().isEmpty() || !m_found["available"].toBool() || m_stage == "downloading" || m_stage == "verifying" || m_ready) return;
    m_tries = 0;
    QDir().mkpath(m_folder);
    // 旧版本的包和没下完的都清掉，只留这次要的
    for (const auto &old : QDir(m_folder).entryInfoList({"Bili-Space-*-Setup.exe*"}, QDir::Files))
        if (!old.fileName().startsWith("Bili-Space-" + version() + "-")) QFile::remove(old.filePath());
    if (QFileInfo(package()).size() == m_found["setupSize"].toInteger()) { m_progress = 1; return verify(); }
    pull();
}

void Update::pull() {
    const auto part = package() + ".part";
    const auto total = m_found["setupSize"].toInteger();
    // 接着下的前提：版本、地址、大小、校验值都和上次一样
    const QJsonObject who{{"version", version()}, {"url", m_found["setupUrl"]}, {"sha256", m_found["setupSha256"]}, {"size", total}};
    if (readJson("download.json") != who) { QFile::remove(part); saveJson("download.json", who); }
    const auto lock = std::make_shared<QLockFile>(package() + ".lock");
    lock->setStaleLockTime(0);
    if (!lock->tryLock(100)) return set("error", QStringLiteral("另一个 Bili-Space 正在下载更新"));
    if (QFileInfo(part).size() > total) QFile::remove(part);
    const auto from = QFileInfo(part).size();
    m_progress = total ? qreal(from) / total : 0;
    set("downloading", QStringLiteral("正在下载 %1…").arg(version()));
    if (from == total) { lock->unlock(); QFile::remove(package()); QFile::rename(part, package()); return verify(); }
    const auto file = std::make_shared<QFile>(part);
    if (!file->open(QIODevice::Append)) return set("error", QStringLiteral("无法写入更新文件"));
    const auto started = std::make_shared<bool>(false);
    const auto take = [=, this](QNetworkReply *reply) {
        const int code = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (code != 200 && code != 206) return;
        if (!std::exchange(*started, true)) {
            // 服务器不认续传就从头来
            if (code == 200 && from) file->resize(0);
            if (code == 206 && reply->rawHeader("Content-Range") != QStringLiteral("bytes %1-%2/%3").arg(from).arg(total - 1).arg(total).toLatin1()) { file->resize(0); return reply->abort(); }
        }
        file->write(reply->readAll());
        if (file->size() > total) { file->resize(0); return reply->abort(); }
        m_progress = qreal(file->size()) / total;
        if (!m_told.isValid() || m_told.elapsed() > 200) { m_told.start(); m_message = QStringLiteral("正在下载 %1… %2%").arg(version()).arg(int(m_progress * 100)); emit changed(); }
    };
    fetch(QUrl(m_found["setupUrl"].toString()), from ? "bytes=" + QByteArray::number(from) + "-" : QByteArray(), take, [=, this](QNetworkReply *reply) {
        if (reply->bytesAvailable()) take(reply);
        file->close();
        lock->unlock();
        if (reply->error() == QNetworkReply::NoError && file->size() == total) {
            QFile::remove(package());
            QFile::rename(file->fileName(), package());
            return verify();
        }
        write("download stopped at " + QString::number(file->size()) + ": " + reply->errorString());
        if (++m_tries >= mostTries) { m_progress = -1; return set("error", QStringLiteral("更新下载失败，检查一下网络再试")); }
        QTimer::singleShot(m_testing ? 100 : 1500 << m_tries, this, &Update::pull);
    });
}

void Update::verify() {
    set("verifying", QStringLiteral("正在校验安装包…"));
    const auto result = std::make_shared<bool>(false);
    auto *worker = QThread::create([path = package(), want = m_found["setupSha256"].toString(), result] {
        QFile file(path);
        QCryptographicHash sum(QCryptographicHash::Sha256);
        if (!file.open(QIODevice::ReadOnly)) return;
        const bool program = file.peek(2) == "MZ";
        *result = sum.addData(&file) && program && QString::fromLatin1(sum.result().toHex()) == want;
    });
    connect(worker, &QThread::finished, this, [this, worker, result] {
        worker->deleteLater();
        m_progress = -1;
        if (!*result) {
            QFile::remove(package());
            write("checksum mismatch " + version());
            return set("error", QStringLiteral("安装包校验失败，已删除，请重新检查更新"));
        }
        write("ready " + version());
        m_ready = true;
        m_onExit = m_quiet;
        QFile::remove(m_folder + "/download.json");
        saveJson("notes.json", {{"version", version()}, {"notes", m_found["changelog"]}});
        set("ready", m_required ? QStringLiteral("更新已就绪，点击安装并重启。") : m_quiet ? QStringLiteral("小更新已下载，下次打开客户端时就是新版本。") : QStringLiteral("新版本 %1 已下载好").arg(version()));
    });
    worker->start(QThread::LowPriority);
}

void Update::later() {
    if (!m_ready) return;
    m_asked = version();
    m_onExit = true;
    set("ready", QStringLiteral("退出客户端时会自动安装，下次打开就是新版本。"));
}

void Update::ignore() {
    if (m_required || version().isEmpty()) return;
    saveJson("preferences.json", {{"ignoredVersion", version()}});
    m_ready = m_onExit = false;
    QFile::remove(package());
    write("ignored " + version());
    set("ignored", QStringLiteral("已忽略此版本，后续新版本仍会提醒"));
}

void Update::install() {
    if (!m_ready || m_launched) return;
    if (!launch(true)) return;
    set("installing", QStringLiteral("正在安装更新…"));
    QCoreApplication::quit();
}

void Update::leave() {
    if (m_ready && m_onExit && !m_launched && !m_ending) launch(false);
}

// 更新程序先复制到数据文件夹再开：安装时要换掉软件文件夹里的所有东西，包括它自己
bool Update::launch(bool reopen) {
#ifdef Q_OS_WIN
    auto home = QCoreApplication::applicationDirPath();
    if (m_testing && qEnvironmentVariableIsSet("BILI_INSTALL_DIR")) home = qEnvironmentVariable("BILI_INSTALL_DIR");
    const auto source = QCoreApplication::applicationDirPath() + "/Bili-Space-Update.exe", copy = m_folder + "/Bili-Space-Update.exe";
    QFile::remove(copy);
    if (!QFile::copy(source, copy)) { set("error", QStringLiteral("更新程序不见了，请到网页重新下载 Bili-Space")); return false; }
    const auto name = QStringLiteral("Local\\BiliSpaceUpdateReady-%1").arg(QCoreApplication::applicationPid());
    const auto ready = CreateEventW(nullptr, TRUE, FALSE, reinterpret_cast<const wchar_t *>(name.utf16()));
    QFile::remove(m_folder + "/install-result.json");
    QProcess worker;
    worker.setProgram(copy);
    worker.setWorkingDirectory(m_folder);
    worker.setArguments({QString::number(QCoreApplication::applicationPid()), QDir::toNativeSeparators(home), QDir::toNativeSeparators(package()), m_found["setupSha256"].toString(), version(), reopen ? "1" : "0", name});
    bool good = worker.startDetached();
    // 它核对完安装包、说一声准备好了，软件才退
    if (good && ready) good = WaitForSingleObject(ready, 10000) == WAIT_OBJECT_0;
    if (ready) CloseHandle(ready);
    write(good ? (reopen ? "installing " : "installing on exit ") + version() : QStringLiteral("updater did not start"));
    if (!good) { set("ready", QStringLiteral("更新器未就绪，客户端保持打开，请重试。")); return false; }
    return m_launched = true;
#else
    Q_UNUSED(reopen);
    set("error", QStringLiteral("这个系统还不能在软件里更新，请到网页下载"));
    return false;
#endif
}
