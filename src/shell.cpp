#include "shell.h"
#include "framewindow.h"

#include "app.h"
#include "prefs.h"

#include <QCoreApplication>
#include <QCursor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QSaveFile>
#include <QStandardPaths>
#include <QKeyEvent>
#include <QPainter>
#include <QPainterPath>
#include <QPixmap>
#include <QQuickWindow>
#include <QScreen>
#include <QWheelEvent>
#include <private/qhighdpiscaling_p.h>
#include <qpa/qplatformwindow.h>
#include <qpa/qwindowsysteminterface.h>

#ifdef Q_OS_WIN
#include <QWinEventNotifier>
#define NOMINMAX
#include <windows.h>
#include <shellapi.h>

namespace {
constexpr UINT trayMessage = WM_APP + 61;
constexpr int bossId = 291;
constexpr auto wakeName = L"BiliSpaceNative.Show";
}

// 托盘图标和全局按键都挂在一个从不显示的小窗口上
struct Shell::Native {
    Shell *shell;
    HWND hwnd{};
    NOTIFYICONDATAW icon{};
    UINT rebuilt = RegisterWindowMessageW(L"TaskbarCreated");
    HANDLE wake{};
    bool ready = false, armed = false;

    explicit Native(Shell *owner) : shell(owner) {
        WNDCLASSW kind{};
        kind.lpfnWndProc = &Native::proc;
        kind.hInstance = GetModuleHandleW(nullptr);
        kind.lpszClassName = L"BiliSpaceNativeTray";
        RegisterClassW(&kind);
        hwnd = CreateWindowExW(WS_EX_TOOLWINDOW, kind.lpszClassName, L"", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, kind.hInstance, this);
    }
    ~Native() {
        if (ready && icon.cbSize) Shell_NotifyIconW(NIM_DELETE, &icon);
        if (armed) UnregisterHotKey(hwnd, bossId);
        if (hwnd) DestroyWindow(hwnd);
        if (wake) CloseHandle(wake);
    }
    void install() {
        icon = {};
        icon.cbSize = sizeof icon;
        icon.hWnd = hwnd;
        icon.uID = 1;
        icon.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
        icon.uCallbackMessage = trayMessage;
        icon.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(1));
        lstrcpynW(icon.szTip, L"Bili-Space · 双击打开", 128);
        ready = Shell_NotifyIconW(NIM_ADD, &icon) != FALSE;
    }
    void menu() {
        const HMENU list = CreatePopupMenu();
        AppendMenuW(list, MF_STRING, 1, L"打开 Bili Space");
        AppendMenuW(list, MF_STRING, 2, L"隐藏窗口");
        AppendMenuW(list, MF_STRING, 4, L"反馈问题…");
        AppendMenuW(list, MF_SEPARATOR, 0, nullptr);
        AppendMenuW(list, MF_STRING, 3, L"退出");
        POINT at{};
        GetCursorPos(&at);
        SetForegroundWindow(hwnd);
        const int picked = TrackPopupMenu(list, TPM_RETURNCMD | TPM_RIGHTBUTTON, at.x, at.y, 0, hwnd, nullptr);
        DestroyMenu(list);
        if (picked == 1) shell->bring();
        else if (picked == 2) shell->tuck();
        else if (picked == 3) QCoreApplication::quit();
        else if (picked == 4) { shell->bring(); emit shell->pressed(QStringLiteral("feedback"), 0); }
        PostMessageW(hwnd, WM_NULL, 0, 0);
    }
    static LRESULT CALLBACK proc(HWND hwnd, UINT message, WPARAM w, LPARAM l) {
        if (message == WM_NCCREATE) SetWindowLongPtrW(hwnd, GWLP_USERDATA, LONG_PTR(reinterpret_cast<CREATESTRUCTW *>(l)->lpCreateParams));
        const auto self = reinterpret_cast<Native *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
        if (self && self->hwnd) {
            // 资源管理器重启以后图标没了，要再放一次
            if (message == self->rebuilt && self->ready && self->icon.cbSize) { self->install(); return 0; }
            if (message == WM_HOTKEY && w == bossId) { self->shell->boss(); return 0; }
            if (message == trayMessage && l == WM_LBUTTONDBLCLK) { self->shell->bring(); return 0; }
            if (message == trayMessage && (l == WM_RBUTTONUP || l == WM_CONTEXTMENU)) { self->menu(); return 0; }
        }
        return DefWindowProcW(hwnd, message, w, l);
    }
};

bool Shell::wakeOther() {
    const HANDLE other = OpenEventW(EVENT_MODIFY_STATE, FALSE, wakeName);
    if (!other) return false;
    AllowSetForegroundWindow(ASFW_ANY);
    SetEvent(other);
    CloseHandle(other);
    return true;
}
#else
#include <QLocalServer>
#include <QLocalSocket>
struct Shell::Native {
    explicit Native(Shell *owner) : shell(owner) {}
    Shell *shell;
    bool ready = false, armed = false;
    QLocalServer door;
    void install() {
#ifdef Q_OS_MACOS
        // 点程序坞里的图标就回来
        ready = true;
        QObject::connect(qGuiApp, &QGuiApplication::applicationStateChanged, shell, [this](Qt::ApplicationState state) { if (state == Qt::ApplicationActive && shell->tucked()) shell->bring(); });
#endif
        // 再开一个时，新的那个敲一下门就走
        QLocalServer::removeServer(name());
        door.setSocketOptions(QLocalServer::UserAccessOption);
        QObject::connect(&door, &QLocalServer::newConnection, shell, [this] { while (auto *guest = door.nextPendingConnection()) guest->deleteLater(); shell->bring(); });
        door.listen(name());
    }
    static QString name() { return QStringLiteral("BiliSpaceNative"); }
};
bool Shell::wakeOther() {
    QLocalSocket knock;
    knock.connectToServer(Native::name());
    return knock.waitForConnected(300);
}
#endif

Shell::Shell(App *app, Prefs *prefs, bool testing, QObject *parent) : QObject(parent), m_app(app), m_prefs(prefs), m_native(new Native(this)), m_testing(testing) {
    m_glide.setDuration(200);
    m_glide.setEasingCurve(QEasingCurve::OutCubic);
    connect(&m_glide, &QVariantAnimation::valueChanged, this, [this](const QVariant &now) { scale(now.toDouble()); });
    // 在设置里拖滑块时，松手了再缩放，不然滑块会从手底下跑掉
    m_later.setSingleShot(true);
    m_later.setInterval(40);
    connect(&m_later, &QTimer::timeout, this, [this] { if (QGuiApplication::mouseButtons()) m_later.start(); else follow(false); });
    connect(prefs, &QQmlPropertyMap::valueChanged, this, [this](const QString &key) {
        if (key == "zoom" || key == "autoZoom" || key == "autoZoomTarget") { m_manual = 1; m_later.start(); }
        if (key == "bossHotkey") QTimer::singleShot(0, this, &Shell::arm);
        if (key == "autoStart") QTimer::singleShot(0, this, &Shell::boot);
    });
}
Shell::~Shell() = default;

void Shell::start(QQuickWindow *window) {
    m_window = window;
    window->installEventFilter(this);
    connect(window, &QWindow::windowStateChanged, this, [this] {
        QTimer::singleShot(0, this, [this] { follow(true); });
        // 最大化以后窗口多宽，要等一下才知道
        QTimer::singleShot(90, this, [this] { follow(true); });
    });
    follow(true);
#ifdef Q_OS_WIN
    // 测试时不往用户的托盘里放东西，也不占全局按键
    if (m_testing) { m_native->ready = true; return; }
    m_native->install();
    // 软件换了地方，启动项里的地址也跟着换
    if (m_prefs->value("autoStart").toBool()) boot();
    // 刚开机时任务栏可能还没好，图标放不上去，隔一秒再试。一直放不上去就别藏着了，不然找不到窗口
    if (m_tucked && !m_native->ready) {
        auto *again = new QTimer(this);
        connect(again, &QTimer::timeout, this, [this, again, left = 30]() mutable {
            if (m_tucked && !m_native->ready) m_native->install();
            if (m_tucked && !m_native->ready && --left > 0) return;
            again->deleteLater();
            if (m_tucked && !m_native->ready) bring();
        });
        again->start(1000);
    }
    if (m_native->wake = CreateEventW(nullptr, FALSE, FALSE, wakeName); m_native->wake) connect(new QWinEventNotifier(m_native->wake, this), &QWinEventNotifier::activated, this, &Shell::bring);
    // 单文件版要换新版本时，外壳用这个请我们退出
    if (const auto quit = CreateEventW(nullptr, FALSE, FALSE, (L"BiliSpaceNative.Quit." + std::to_wstring(GetCurrentProcessId())).c_str()))
        connect(new QWinEventNotifier(quit, this), &QWinEventNotifier::activated, qApp, [] { QCoreApplication::quit(); });
#endif
#ifndef Q_OS_WIN
    if (m_testing) { m_native->ready = true; return; }
    m_native->install();
    if (m_prefs->value("autoStart").toBool()) boot();
    if (m_tucked && !m_native->ready) QTimer::singleShot(0, this, &Shell::bring);
#endif
    arm();
}

void Shell::boot() {
#ifdef Q_OS_WIN
    // 测试时写在自己的地方，不碰用户真的启动项
    const wchar_t *const place = m_testing ? L"Software\\Bili-Space Test\\Run" : L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", *const name = L"Bili-Space";
    if (!m_prefs->value("autoStart").toBool()) {
        RegDeleteKeyValueW(HKEY_CURRENT_USER, place, name);
        return;
    }
    const auto line = ('"' + QDir::toNativeSeparators(QCoreApplication::applicationFilePath()) + "\" --tray").toStdWString();
    if (RegSetKeyValueW(HKEY_CURRENT_USER, place, name, REG_SZ, line.c_str(), DWORD((line.size() + 1) * sizeof(wchar_t))) == ERROR_SUCCESS) return;
    m_prefs->set("autoStart", false);
    emit say(QStringLiteral("系统不让写启动项，开机自动启动没打开"));
#else
#ifdef Q_OS_MACOS
    const auto place = QDir::homePath() + "/Library/LaunchAgents/top.gvqi.bilispace.plist";
    const auto text = QStringLiteral("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">\n<plist version=\"1.0\"><dict><key>Label</key><string>top.gvqi.bilispace</string>"
        "<key>ProgramArguments</key><array><string>%1</string><string>--tray</string></array><key>RunAtLoad</key><true/></dict></plist>\n").arg(QCoreApplication::applicationFilePath().toHtmlEscaped());
#else
    const auto place = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/autostart/bili-space.desktop";
    // 从 AppImage 里跑的，要写外面那个文件
    const auto self = qEnvironmentVariable("APPIMAGE", QCoreApplication::applicationFilePath());
    const auto text = QStringLiteral("[Desktop Entry]\nType=Application\nName=Bili-Space\nExec=\"%1\"\nX-GNOME-Autostart-enabled=true\n").arg(self);
#endif
    const auto real = m_testing ? QDir::tempPath() + "/bili-space-test-autostart" : place;
    if (!m_prefs->value("autoStart").toBool()) {
        QFile::remove(real);
        return;
    }
    QDir().mkpath(QFileInfo(real).absolutePath());
    QSaveFile file(real);
    if (file.open(QIODevice::WriteOnly) && file.write(text.toUtf8()) > 0 && file.commit()) return;
    m_prefs->set("autoStart", false);
    emit say(QStringLiteral("系统不让写启动项，开机自动启动没打开"));
#endif
}

void Shell::arm() {
#ifdef Q_OS_WIN
    const bool want = m_prefs->value("bossHotkey").toBool();
    if (m_testing || want == m_native->armed) return;
    if (!want) {
        UnregisterHotKey(m_native->hwnd, bossId);
        m_native->armed = false;
        return;
    }
    m_native->armed = RegisterHotKey(m_native->hwnd, bossId, MOD_ALT | MOD_NOREPEAT, 'Q') != FALSE;
    if (m_native->armed) return;
    m_prefs->set("bossHotkey", false);
    emit say(QStringLiteral("Alt+Q 已被占用，老板键未开启"));
#endif
}

void Shell::point(QQuickItem *item, int way) const {
    if (!item) return;
    const qreal sharp = item->window() ? item->window()->devicePixelRatio() : 1;
    QPixmap art(QSize(32, 32) * sharp);
    art.setDevicePixelRatio(sharp);
    art.fill(Qt::transparent);
    QPainterPath shape;
    shape.addEllipse(QPointF(16, 16), 2.2, 2.2);
    const auto arrow = [&shape](qreal tip, qreal base) { shape.addPolygon(QPolygonF{{16, tip}, {21, base}, {11, base}, {16, tip}}); };
    if (way <= 0) arrow(4.5, 10);
    if (way >= 0) arrow(27.5, 22);
    QPainter pen(&art);
    pen.setRenderHint(QPainter::Antialiasing);
    // 白边黑心，深色浅色的页面上都看得清
    pen.strokePath(shape, QPen(Qt::white, 2.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    pen.fillPath(shape, QColor(30, 30, 30));
    pen.end();
    item->setCursor(QCursor(art, 16, 16));
}

QPointF Shell::cursor() const { return m_testing ? QPointF(-1e5, -1e5) : QPointF(QCursor::pos()); }
bool Shell::alt() const { return QGuiApplication::queryKeyboardModifiers() & Qt::AltModifier; }
QRectF Shell::area() const { const auto *screen = m_window ? m_window->screen() : QGuiApplication::primaryScreen(); return screen ? QRectF(screen->availableGeometry()) : QRectF(); }

bool Shell::stays() const { return !Leaver::leaving && m_native->ready && m_prefs->value("closeAction").toString() == "tray"; }

void Shell::tuck() {
    if (!m_window || m_tucked) return;
    emit hiding();
    m_tucked = true;
    m_window->setVisible(false);
    emit tuckedChanged();
}

void Shell::bring() {
    if (!m_window) return;
    const bool was = m_tucked;
    m_tucked = false;
    // 用 setVisible，最大化和全屏会照原样回来
    if (auto *frame = qobject_cast<FrameWindow *>(m_window); frame && m_fresh) frame->appear(); else if (frame && !frame->isVisible()) frame->rise(); else m_window->setVisible(true);
    m_fresh = false;
    if (m_window->windowStates() & Qt::WindowMinimized) m_window->setWindowStates(m_window->windowStates() & ~Qt::WindowMinimized);
    if (!m_testing) { m_window->raise(); m_window->requestActivate(); }
    if (was) emit tuckedChanged();
}

void Shell::boss() {
    if (!m_window) return;
    if (m_tucked || (m_window->windowStates() & Qt::WindowMinimized)) bring(); else tuck();
}

// ---- 缩放。改的是 Qt 自己的倍数，等于把窗口挪到一块缩放不同的屏幕上：字、图、视频、弹幕都按新的大小重画，不会糊
double Shell::most() const {
    // 界面最窄 760、最矮 520，再放大就放不下了
    return m_window ? std::max(1., m_zoom * std::min(m_window->width() / 760., m_window->height() / 520.)) : 1;
}

double Shell::base(bool *big) const {
    const double mine = m_prefs->value("zoom").toDouble() / 100;
    if (big) *big = false;
    if (!m_window || !m_prefs->value("autoZoom").toBool() || !(m_window->windowStates() & Qt::WindowMaximized)) return mine;
    const double wide = std::min(2.5, m_window->width() * m_zoom / std::max(800., m_prefs->value("autoZoomTarget").toDouble()));
    if (wide <= mine) return mine;
    if (big) *big = true;
    return wide;
}

void Shell::follow(bool still) {
    if (!m_window || !m_window->handle() || (m_window->windowStates() & Qt::WindowMinimized)) return;
    // 全屏时不改，免得进出全屏时跳几下
    if (m_window->windowStates() & Qt::WindowFullScreen) return;
    bool big;
    double to = base(&big);
    if (big) to *= m_manual; else m_manual = 1;
    to = std::min(to, most());
    const double from = m_zoom;
    m_glide.stop();
    if (to <= 0 || qAbs(to - from) < .001) return;
    if (still || m_app->reduceMotion()) return scale(to);
    {
        // 停在终点的动画一换起点终点，会马上报一次终点的值，界面就先跳过去又跳回来，闪一下
        const QSignalBlocker hush(&m_glide);
        m_glide.setStartValue(from);
        m_glide.setEndValue(to);
        m_glide.setCurrentTime(0);
    }
    m_glide.start();
}

void Shell::scale(double zoom) {
    if (!m_window || qAbs(zoom - m_zoom) < .0005) return;
    m_zoom = zoom;
    // 它觉得有窗口时不该改，会念叨一句；下面马上把每个窗口都通知到，所以不要紧
    const auto before = qInstallMessageHandler([](QtMsgType, const QMessageLogContext &, const QString &) {});
    QHighDpiScaling::setGlobalFactor(zoom);
    qInstallMessageHandler(before);
    // 滑动中间那些步不告诉页面像素密度变了，不然全部文字每步要多排一遍；最后一步再告诉
    m_skim = m_glide.state() == QAbstractAnimation::Running && qAbs(zoom - m_glide.endValue().toDouble()) > .0005;
    for (QWindow *one : QGuiApplication::topLevelWindows()) {
        if (!one->handle()) continue;
        QWindowSystemInterface::handleWindowDevicePixelRatioChanged<QWindowSystemInterface::SynchronousDelivery>(one);
        QWindowSystemInterface::handleGeometryChange<QWindowSystemInterface::SynchronousDelivery>(one, one->handle()->geometry());
    }
    emit zoomChanged();
}

void Shell::step(int way) {
    // 全屏时不缩放
    if (!m_window || (m_window->windowStates() & Qt::WindowFullScreen)) return;
    static constexpr int steps[]{75, 80, 90, 100, 110, 125, 150, 175, 200};
    const double now = (m_glide.state() == QAbstractAnimation::Running ? m_glide.endValue().toDouble() : m_zoom) * 100;
    int next = way ? 0 : 100;
    if (way > 0) { for (const int s : steps) if (s > now + .5) { next = s; break; } }
    else if (way < 0) for (const int s : steps) if (s < now - .5) next = s;
    if (!next || (way > 0 && most() * 100 < now + .5)) return;
    bool big;
    const double mine = base(&big);
    if (big) m_manual = way ? next / 100. / mine : 1;
    else m_prefs->set("zoom", next);
    m_later.stop();
    follow(false);
}

bool Shell::strike(QKeyEvent *event) {
    const auto with = event->modifiers() & ~Qt::KeypadModifier;
    const int key = event->key();
    const auto tell = [&](const char *what, int n = 0) { if (!event->isAutoRepeat()) emit pressed(QLatin1String(what), n); return true; };
    if ((with == Qt::AltModifier && key == Qt::Key_Left) || key == Qt::Key_Back) return tell("back");
    if ((with == Qt::AltModifier && key == Qt::Key_Right) || key == Qt::Key_Forward) return tell("forward");
    if (with == Qt::NoModifier && key == Qt::Key_F5) return tell("refresh");
    // 加号在有的键盘上要按着 Shift
    if ((with & ~Qt::ShiftModifier) == Qt::ControlModifier) {
        if (key == Qt::Key_Plus || key == Qt::Key_Equal) { step(1); return true; }
        if (key == Qt::Key_Minus || key == Qt::Key_Underscore) { step(-1); return true; }
    }
    if (with != Qt::ControlModifier) return false;
    if (key == Qt::Key_0) { step(0); return true; }
    if (key >= Qt::Key_1 && key <= Qt::Key_9) return tell("film", key - Qt::Key_0);
    if (key == Qt::Key_T) return tell("home");
    if (key == Qt::Key_W) return tell("close");
    if (key == Qt::Key_R) return tell("refresh");
    if (key == Qt::Key_Comma) return tell("settings");
    return false;
}

// 在窗口这一层先看，所以焦点在哪儿都管用
bool Shell::eventFilter(QObject *object, QEvent *event) {
    if (object != m_window) return false;
    if (m_skim && event->type() == QEvent::DevicePixelRatioChange) return true;
    // 单独按一下右 Shift：悬浮设置面板
    if (event->type() == QEvent::KeyPress || event->type() == QEvent::KeyRelease) {
        const auto key = static_cast<QKeyEvent *>(event);
        const bool right = key->key() == Qt::Key_Shift && key->nativeScanCode() == 0x36;
        if (event->type() == QEvent::KeyPress) m_lone = right && (m_lone || !key->isAutoRepeat());
        else if (right && std::exchange(m_lone, false)) emit pressed("panels", 0);
    }
    if (event->type() == QEvent::KeyPress) return strike(static_cast<QKeyEvent *>(event));
    if (event->type() == QEvent::Wheel) {
        const auto wheel = static_cast<QWheelEvent *>(event);
        if (!(wheel->modifiers() & Qt::ControlModifier)) return false;
        // 触控板捏合会一下来很多格，九十毫秒最多走一档
        if (const int turn = wheel->angleDelta().y(); turn && (!m_notch.isValid() || m_notch.elapsed() >= 90)) { m_notch.start(); step(turn > 0 ? 1 : -1); }
        return true;
    }
    return false;
}
