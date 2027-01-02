#include "account.h"
#include "app.h"
#include "curves.h"
#include "danmaku.h"
#include "feed.h"
#include "search.h"
#include "shell.h"
#include "tongue.h"
#include "fonts.h"
#include "paint/icon.h"
#include "paint/label.h"
#include "paint/look.h"
#include "skips.h"
#include "livetalk.h"
#include "words.h"
#include "framewindow.h"
#include "hdr.h"
#include "pictures.h"
#include "prefs.h"
#include "probe.h"
#include "download/downloads.h"
#include "net/nodes.h"
#include "news.h"
#include "memo.h"
#include "fx.h"
#include "open/door.h"
#include "open/market.h"
#include "open/open.h"
#include "open/plugins.h"
#include "update/update.h"
#include "vault.h"
#include "verify.h"
#include "video.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QSurfaceFormat>

// 抖音美好体自己标的字重是 400，名字却叫 Bold。浏览器看字重，粗体时会再加粗一层；Qt 看名字，以为已经是粗体就不加了。
// 装进内存时把名字里的 Bold 换成一样长的 Book，粗细就和网页版一致。磁盘上的字体文件不动。
static QByteArray displayFont() {
    QFile file(QStringLiteral(":/qt/qml/BiliSpace/assets/fonts/DouyinSansBold.ttf"));
    if (!file.open(QIODevice::ReadOnly)) return {};
    auto data = file.readAll();
    const auto word = [&](qsizetype at, int bytes) {
        quint32 n = 0;
        for (int i = 0; i < bytes; ++i) n = n << 8 | quint8(data[at + i]);
        return qsizetype(n);
    };
    for (qsizetype i = 0; i < word(4, 2); ++i) {
        const auto entry = 12 + 16 * i;
        if (data.mid(entry, 4) != "name") continue;
        const auto at = word(entry + 8, 4), size = word(entry + 12, 4);
        if (at + size > data.size()) break;
        auto names = data.mid(at, size);
        names.replace("Bold", "Book");
        names.replace(QByteArray("\0B\0o\0l\0d", 8), QByteArray("\0B\0o\0o\0k", 8));
        data.replace(at, size, names);
    }
    return data;
}

#ifdef Q_OS_WIN
#include <windows.h>
// 正在装更新时被点开：说一声「装完请打开」就退，占着文件它就装不上了
static bool updating() {
    const auto busy = OpenMutexW(SYNCHRONIZE, FALSE, L"Local\\BiliSpaceUpdateInstalling");
    if (!busy) return false;
    CloseHandle(busy);
    if (const auto wanted = OpenEventW(EVENT_MODIFY_STATE, FALSE, L"Local\\BiliSpaceUpdateWanted")) { SetEvent(wanted); CloseHandle(wanted); }
    return true;
}
#else
static bool updating() { return false; }
#endif

#ifdef Q_OS_WIN
#include <d3d11.h>
#include <thread>
// 第一次用显卡时，驱动要加载几十 MB 的库、验签名，要一两百毫秒。趁界面还在准备，先在旁边叫醒它
static void wakeCard() {
    std::thread([] {
        ID3D11Device *device = nullptr;
        D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0, D3D11_SDK_VERSION, &device, nullptr, nullptr);
        Sleep(3000);
        if (device) device->Release();
    }).detach();
}
#endif

int main(int argc, char *argv[]) {
    // 文字边缘用灰度，不要彩边，和网页版一致
    if (!qEnvironmentVariableIsSet("QSG_DISTANCEFIELD_ANTIALIASING")) qputenv("QSG_DISTANCEFIELD_ANTIALIASING", "gray");
    // 字形图一开始就建到最大。默认是不够了再加大，每次都要整张重传，首页滚动时新汉字不断，会一下一下地卡（最长九十多毫秒）
    // 每种字体各占一张。2048 比 4096 省将近一百兆内存，实测滚动一样顺；满了会再开一张
    if (!qEnvironmentVariableIsSet("QSG_PREFER_FULLSIZE_GLYPHCACHE_TEXTURES")) qputenv("QSG_PREFER_FULLSIZE_GLYPHCACHE_TEXTURES", "1");
    if (!qEnvironmentVariableIsSet("QSG_DISTANCEFIELD_MAX_TEXTURE_SIZE")) qputenv("QSG_DISTANCEFIELD_MAX_TEXTURE_SIZE", "2048");
    // 窗口底下不要系统的底图。圆角外面是透明的，会透出那张底图：有的电脑上是黑的，系统重画标题栏时是浅蓝的
    if (!qEnvironmentVariableIsSet("QT_QPA_DISABLE_REDIRECTION_SURFACE")) qputenv("QT_QPA_DISABLE_REDIRECTION_SURFACE", "1");
    QGuiApplication::setOrganizationName({});
    QGuiApplication::setApplicationName(QStringLiteral("Bili-Space Native"));
    QGuiApplication::setApplicationVersion(QStringLiteral(BILI_VERSION));
#ifndef Q_OS_WIN
    // libmpv 只会往 OpenGL 里画，界面也用它，画面就不用搬来搬去
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
    auto shape = QSurfaceFormat::defaultFormat();
#ifdef Q_OS_MACOS
    shape.setVersion(4, 1);
    shape.setProfile(QSurfaceFormat::CoreProfile);
#endif
    shape.setAlphaBufferSize(8);
    QSurfaceFormat::setDefaultFormat(shape);
#endif
    Leaver app(argc, argv);
    app.setQuitOnLastWindowClosed(false);
    app.setWindowIcon(QIcon(QStringLiteral(":/qt/qml/BiliSpace/assets/branding/bili-space-512.png")));

    const auto args = app.arguments();
    const int at = int(args.indexOf("--probe"));
    const auto script = at > 0 ? args.value(at + 1) : QString();
    const bool testing = !script.isEmpty();
    if (testing) Probe::watchCrashes();
    else if (updating() || Shell::wakeOther()) return 0;
#ifdef Q_OS_WIN
    wakeCard();
#endif
#ifdef Q_OS_WIN
    // 手动运行安装包时，它靠这个知道软件还开着
    if (!testing) CreateMutexW(nullptr, FALSE, L"BiliSpaceNative");
#endif

    fonts::gather();
    const int id = QFontDatabase::addApplicationFontFromData(displayFont());
    const auto family = QFontDatabase::applicationFontFamilies(id).value(0);
    // 抖音美好体没有箭头、⚠ 这些符号，缺的字先找这两个字体
    for (const auto writing : {QChar::Script_Common, QChar::Script_Han, QChar::Script_Latin})
        for (const auto name : {"Segoe UI Symbol", "Microsoft YaHei UI"}) QFontDatabase::addApplicationFallbackFontFamily(writing, QString::fromLatin1(name));
    fonts::teach(family);

    // 测试用自己的文件夹，不读也不写用户的设置
    const auto local = qEnvironmentVariable("LOCALAPPDATA");
    const auto file = testing ? QFileInfo(script).absolutePath() + "/prefs.json" : QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + "/settings.json";
    Prefs prefs(file, testing ? QFileInfo(script).absolutePath() + "/web.json" : local + "/BetterBiliSpace/settings.json");
    App core(&prefs, family, QFileInfo(file).absolutePath(), testing);
    Curves curves;
    QObject::connect(&prefs, &QQmlPropertyMap::valueChanged, &app, [&prefs](const QString &key) { if (key == "memorySaver") VideoView::thrifty = prefs.value(key).toBool(); });
    Shell shell(&core, &prefs, testing);
    Tongue tongue(&prefs);
    // 主题的几个值由 Theme.qml 填。换主题、字体、语言时，文字和图标一起重来
    Look look;
    look.font = look.display = family;
    QObject::connect(&look, &Look::changed, &app, [] { Label::refresh(); Icon::again(); });
    QObject::connect(&tongue, &Tongue::changed, &app, [] { Label::refresh(); });
    VideoView::thrifty = prefs.value("memorySaver").toBool();
    if (testing) vault::spare = QByteArray(32, 't');
    // 测试用本机的假 B站，不碰真账号
    if (const QUrl mirror(qEnvironmentVariable("BILI_MIRROR")); testing && mirror.host() == "127.0.0.1") Api::mirror = mirror;
    Account account(QFileInfo(file).absolutePath() + "/accounts.json");
    Nodes nodes(&prefs, QFileInfo(file).absolutePath());
    Open open;
    Plugins plugins(&open, QFileInfo(file).absolutePath());
    Market market(&plugins, QFileInfo(file).absolutePath(), testing);
    Feed feed(&account, &prefs, QFileInfo(file).absolutePath());
    Search search(&account, QFileInfo(file).absolutePath());
    Words words;
    Skips skips;
    Downloads downloads(&account, &prefs, QFileInfo(file).absolutePath());
    Update update(&prefs, QFileInfo(file).absolutePath(), testing);
    Door door(&open, &prefs, QFileInfo(file).absolutePath());

    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Prefs", &prefs);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "App", &core);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Shell", &shell);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Tongue", &tongue);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Curves", &curves);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Look", &look);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Account", &account);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Feed", &feed);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Search", &search);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Words", &words);
    Hdr hdr;
    News news(&prefs, testing);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "News", &news);
    Fx fx(&account, QFileInfo(file).absolutePath(), testing);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Fx", &fx);
    Memo memo(QFileInfo(file).absolutePath(), testing);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Memo", &memo);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Hdr", &hdr);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Skips", &skips);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Update", &update);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Open", &open);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Plugins", &plugins);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Market", &market);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Door", &door);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Nodes", &nodes);
    qmlRegisterSingletonInstance("BiliSpace.Core", 1, 0, "Downloads", &downloads);

    // BILI_LOUD：拍窗口外面的阴影时要能提到上面来
    FrameWindow::quiet = testing && !qEnvironmentVariableIsSet("BILI_LOUD");
    if (!testing || qEnvironmentVariableIsSet("BILI_PLACE")) FrameWindow::memory = QFileInfo(file).absolutePath() + "/window.json";
    VideoView::silent = testing;
    VideoView::shelf = testing ? QFileInfo(script).absolutePath() + "/shaders" : QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/shaders";
    DanmakuLayer::account = &account;
    LiveTalk::account = &account;
    VerifyBox::account = &account;
    VerifyBox::folder = QFileInfo(file).absolutePath() + "/verify-web";
    VerifyBox::kept = QFileInfo(file).absolutePath() + "/site-web";
    Pictures pictures(testing ? QFileInfo(script).absolutePath() + "/pictures" : QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/pictures");
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&pictures);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    // 图标的样子写在 Icons.qml 里
    if (auto *icons = engine.singletonInstance<QObject *>("BiliSpace", "Icons")) Icon::teach(icons->property("set").value<QJSValue>().toVariant().toMap());
    engine.loadFromModule("BiliSpace", "Main");
    if (engine.rootObjects().isEmpty()) return 1;
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    if (window) hdr.attend(window);
    // 开机自动打开的先待在托盘里
    const bool quietly = args.contains(QStringLiteral("--tray")) && window;
    if (quietly) shell.begin();
    else if (auto *frame = qobject_cast<FrameWindow *>(window)) frame->appear();
    else if (window) window->show();
    // 主窗口关了就整个退出，不留下画中画的小窗。缩进托盘的不算
    if (window) QObject::connect(window, &QWindow::visibleChanged, &app, [&shell](bool shown) { if (!shown && !shell.tucked()) QCoreApplication::quit(); });
    if (window) shell.start(window);
    if (testing) new Probe(window, script, &app);
    update.start();
    news.start();
    return app.exec();
}
