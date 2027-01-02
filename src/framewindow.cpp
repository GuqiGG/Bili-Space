#include "framewindow.h"

#include <QCoreApplication>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QOperatingSystemVersion>
#include <QPlatformSurfaceEvent>
#include <QSaveFile>
#include <qpa/qwindowsysteminterface.h>

#ifdef Q_OS_WIN
#include <windows.h>
#include <windowsx.h>
#include <dwmapi.h>
#else
#include <QGuiApplication>
#include <QMouseEvent>
#include <QScreen>
#ifndef Q_OS_MACOS
#include <xcb/xcb.h>
#include <cstdlib>
#endif
#endif
#include <utility>

FrameWindow::FrameWindow(QWindow *parent) : QQuickWindow(parent) {
#ifdef Q_OS_MACOS
    const Qt::WindowFlags shape = Qt::ExpandedClientAreaHint | Qt::NoTitleBarBackgroundHint;
#else
    const Qt::WindowFlags shape = Qt::FramelessWindowHint;
#endif
    setFlags(Qt::Window | shape | (quiet ? Qt::WindowStaysOnBottomHint | Qt::WindowDoesNotAcceptFocus : Qt::WindowFlags()));
    connect(this, &QWindow::windowStateChanged, this, &FrameWindow::maximizedChanged);
    connect(this, &QWindow::windowStateChanged, this, &FrameWindow::judge);
    // 拖动时一直在变，停下来再写
    m_patience.setSingleShot(true);
    m_patience.setInterval(500);
    connect(&m_patience, &QTimer::timeout, this, [this] { m_waiting = 0; cloak(false); });
    // 画过两帧才露面
    connect(this, &QQuickWindow::frameSwapped, this, [this] {
        if (m_waiting <= 0) return;
        if (--m_waiting) return update();
        m_patience.stop();
        cloak(false);
    }, Qt::QueuedConnection);
    connect(this, &QQuickWindow::frameSwapped, this, [this] {
        if (!m_phase) return;
        if (--m_left > 0) return update();
        advance();
    }, Qt::QueuedConnection);
    // 画面一直没换的话也不能卡在半路
    m_hold.setSingleShot(true);
    m_hold.setInterval(300);
    connect(&m_hold, &QTimer::timeout, this, &FrameWindow::advance);
    m_settle.setSingleShot(true);
    m_settle.setInterval(500);
    connect(&m_settle, &QTimer::timeout, this, &FrameWindow::remember);
    connect(qApp, &QCoreApplication::aboutToQuit, this, [this] { if (m_settle.isActive()) { m_settle.stop(); remember(); } });
}

bool FrameWindow::event(QEvent *event) {
    // 系统窗口一建好就套边框，这时还没露面。等到要画的时候再套就晚了：
    // 以前刚打开时没有阴影，边上也拖不动，要改过一次大小才有
    if (event->type() == QEvent::PlatformSurface) {
        if (static_cast<QPlatformSurfaceEvent *>(event)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceCreated) { applyFrame(); recall(); }
        else m_framed = false;
    }
#ifndef Q_OS_WIN
    if (grip(event)) return true;
    if ((event->type() == QEvent::Move || event->type() == QEvent::Resize) && !memory.isEmpty() && isVisible()) m_settle.start();
#endif
    return QQuickWindow::event(event);
}

void FrameWindow::judge() {
#ifdef Q_OS_WIN
    mend();
#endif
    bool round = clear() && !(windowStates() & (Qt::WindowMaximized | Qt::WindowFullScreen));
#ifdef Q_OS_WIN
    // 贴边分屏也是直角。这个函数 Windows 10 后期才有，所以现找
    using Arranged = BOOL(WINAPI *)(HWND);
    static const auto arranged = reinterpret_cast<Arranged>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "IsWindowArranged"));
    if (round && m_framed && arranged && arranged(reinterpret_cast<HWND>(winId()))) round = false;
#endif
    if (round == m_rounded) return;
    m_rounded = round;
    emit roundedChanged();
}

#ifdef Q_OS_WIN
bool FrameWindow::clear() { return QOperatingSystemVersion::current() >= QOperatingSystemVersion::Windows11; }

void FrameWindow::applyFrame() {
    m_framed = true;
    const auto hwnd = reinterpret_cast<HWND>(winId());
    SetWindowLongPtrW(hwnd, GWL_STYLE, GetWindowLongPtrW(hwnd, GWL_STYLE) | WS_CAPTION | WS_THICKFRAME | WS_MAXIMIZEBOX | WS_MINIMIZEBOX | WS_SYSMENU);
    // 伸上边：系统在最上面一行像素画着标题栏的边，伸进来 1 像素那一行才透明，不然圆角旁边会露出一截白线
    const MARGINS shadow{0, 0, 1, 0};
    DwmExtendFrameIntoClientArea(hwnd, &shadow);
    // 圆角是我们自己擦出来的，叫系统别切。系统的圆角各个版本大小不一样，阴影也跟着它走，和我们的对不上，浅色背景上会露出一圈边；
    // 按直角画的阴影处处一样，四个角缺的那一点由 CornerCut 补上
    const DWORD square = 1; // DWMWCP_DONOTROUND
    DwmSetWindowAttribute(hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &square, sizeof square);
    // 系统沿着窗口描一圈细线，我们的圆角里会露出来，去掉
    if (clear()) {
        const DWORD none = 0xFFFFFFFE; // DWMWA_COLOR_NONE
        DwmSetWindowAttribute(hwnd, 34 /* DWMWA_BORDER_COLOR */, &none, sizeof none);
    }
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
}

void FrameWindow::recall() {
    if (memory.isEmpty() || std::exchange(m_recalled, true)) return;
    QFile file(memory);
    if (!file.open(QIODevice::ReadOnly)) return;
    const auto kept = QJsonDocument::fromJson(file.readAll()).object();
    const auto r = kept["rect"].toArray();
    if (r.size() != 4) return;
    const RECT rect{r[0].toInt(), r[1].toInt(), r[2].toInt(), r[3].toInt()};
    if (rect.right - rect.left < 320 || rect.bottom - rect.top < 240) return;
    // 那块屏幕拔掉了，或者顶栏大半在屏幕外面，就用默认的位置，不然窗口找不回来
    const RECT head{rect.left + 40, rect.top + 10, rect.right - 40, rect.top + 60};
    if (!MonitorFromRect(&head, MONITOR_DEFAULTTONULL)) return;
    const auto hwnd = reinterpret_cast<HWND>(winId());
    WINDOWPLACEMENT place{sizeof place};
    GetWindowPlacement(hwnd, &place);
    place.flags = 0;
    place.showCmd = SW_HIDE;
    place.rcNormalPosition = rect;
    SetWindowPlacement(hwnd, &place);
    // 不能在这里就说自己最大化了：系统窗口还藏着，Qt 会记成最大化，露面时却还是小的
    m_big = kept["maximized"].toBool();
    m_plain = QRect(QPoint(rect.left, rect.top), QPoint(rect.right, rect.bottom));
}

// 顶上有任务栏或者状态栏时，Qt 让无边框窗口最大化会把还原的位置多算一条栏的高度，还原一次就往下掉一截。
// 平时记着位置，最大化以后改回来
void FrameWindow::mend() {
    if (!m_framed || !isVisible() || windowStates() & (Qt::WindowFullScreen | Qt::WindowMinimized)) return;
    const auto hwnd = reinterpret_cast<HWND>(winId());
    WINDOWPLACEMENT place{sizeof place};
    if (!GetWindowPlacement(hwnd, &place)) return;
    auto &r = place.rcNormalPosition;
    const QRect now(QPoint(r.left, r.top), QPoint(r.right, r.bottom));
    if (!IsZoomed(hwnd)) { if (!(windowStates() & Qt::WindowMaximized)) m_plain = now; return; }
    if (m_plain.isNull() || now == m_plain) return;
    r = {m_plain.left(), m_plain.top(), m_plain.right(), m_plain.bottom()};
    place.showCmd = SW_SHOWMAXIMIZED;
    SetWindowPlacement(hwnd, &place);
}

void FrameWindow::cloak(bool on) {
    const BOOL value = on;
    DwmSetWindowAttribute(reinterpret_cast<HWND>(winId()), 13 /* DWMWA_CLOAK */, &value, sizeof value);
}

void FrameWindow::rise() {
    if (isVisible()) return;
    cloak(true);
    m_waiting = 2;
    m_patience.start();
    setVisible(true);
    update();
}

void FrameWindow::fill(bool on) {
    if (on == m_full || !m_framed) return;
    // 上一次还没换完就又要换，先走完
    while (m_phase) advance();
    const auto hwnd = reinterpret_cast<HWND>(winId());
    MONITORINFO about{sizeof about};
    if (!GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &about)) return;
    if (on) {
        RECT now;
        GetWindowRect(hwnd, &now);
        m_back = QRect(QPoint(now.left, now.top), QPoint(now.right, now.bottom));
        m_style = GetWindowLongPtrW(hwnd, GWL_STYLE);
    }
    // 最大化的窗口本来就在左上角，不会跳
    const bool hops = !(m_style & WS_MAXIMIZE) && (m_back.left() != about.rcMonitor.left || m_back.top() != about.rcMonitor.top);
    if (!hops || !m_veilable || !clear() || !isVisible() || !cover()) return swap(on);
    m_full = on;
    m_phase = 1;
    m_left = 2;
    m_hollow = true;
    emit veilChanged();
    m_hold.start();
    update();
}

void FrameWindow::advance() {
    if (!m_phase) return;
    m_hold.stop();
    m_left = 2;
    if (m_phase == 1) {
        DwmFlush();
        m_phase = 2;
        swap(m_full);
    } else if (m_phase == 2) {
        m_phase = 3;
        m_hollow = false;
        emit veilChanged();
    } else {
        DwmFlush();
        uncover();
        m_phase = 0;
        emit veilChanged();
        return;
    }
    m_hold.start();
    update();
}

bool FrameWindow::cover() {
    const auto hwnd = reinterpret_cast<HWND>(winId());
    const auto picture = grabWindow().convertToFormat(QImage::Format_ARGB32_Premultiplied);
    if (picture.isNull()) return false;
    static const auto kind = [] {
        WNDCLASSW about{};
        about.lpfnWndProc = DefWindowProcW;
        about.hInstance = GetModuleHandleW(nullptr);
        about.lpszClassName = L"BiliSpaceVeil";
        RegisterClassW(&about);
        return about.lpszClassName;
    }();
    // 鼠标穿过去，不抢焦点，任务栏上也没有
    const auto sticker = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW, kind, L"", WS_POPUP, 0, 0, 1, 1, hwnd, nullptr, GetModuleHandleW(nullptr), nullptr);
    if (!sticker) return false;
    BITMAPINFO info{};
    info.bmiHeader = {sizeof(BITMAPINFOHEADER), picture.width(), -picture.height(), 1, 32, BI_RGB};
    void *bits = nullptr;
    const auto screen = GetDC(nullptr);
    const auto canvas = CreateCompatibleDC(screen);
    const auto sheet = CreateDIBSection(screen, &info, DIB_RGB_COLORS, &bits, nullptr, 0);
    bool done = false;
    if (sheet && bits) {
        for (int y = 0; y < picture.height(); ++y) memcpy(static_cast<char *>(bits) + qsizetype(y) * picture.width() * 4, picture.constScanLine(y), size_t(picture.width()) * 4);
        const auto old = SelectObject(canvas, sheet);
        POINT at{0, 0}, from{0, 0};
        ClientToScreen(hwnd, &at);
        SIZE size{picture.width(), picture.height()};
        BLENDFUNCTION blend{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
        done = UpdateLayeredWindow(sticker, screen, &at, &size, canvas, &from, 0, &blend, ULW_ALPHA);
        SelectObject(canvas, old);
    }
    if (sheet) DeleteObject(sheet);
    DeleteDC(canvas);
    ReleaseDC(nullptr, screen);
    if (!done) { DestroyWindow(sticker); return false; }
    // 紧挨着放在自己上面，不跑到别的程序前面去
    const auto above = GetWindow(hwnd, GW_HWNDPREV);
    SetWindowPos(sticker, above && above != sticker ? above : HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER | SWP_SHOWWINDOW);
    m_sticker = sticker;
    DwmFlush();
    return true;
}

void FrameWindow::uncover() {
    if (m_sticker) DestroyWindow(static_cast<HWND>(std::exchange(m_sticker, nullptr)));
}

void FrameWindow::swap(bool on) {
    const auto hwnd = reinterpret_cast<HWND>(winId());
    const auto stay = UINT(SWP_FRAMECHANGED | SWP_NOOWNERZORDER | SWP_NOACTIVATE | (quiet ? SWP_NOZORDER : 0));
    if (on) {
        MONITORINFO about{sizeof about};
        if (!GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &about)) return;
        m_full = true;
        SetWindowLongPtrW(hwnd, GWL_STYLE, m_style & ~qintptr(WS_MAXIMIZE | WS_CAPTION | WS_THICKFRAME));
        const auto &all = about.rcMonitor;
        SetWindowPos(hwnd, HWND_TOP, all.left, all.top, all.right - all.left, all.bottom - all.top, stay);
    } else {
        m_full = false;
        SetWindowLongPtrW(hwnd, GWL_STYLE, (GetWindowLongPtrW(hwnd, GWL_STYLE) & WS_VISIBLE) | (m_style & ~qintptr(WS_VISIBLE)));
        SetWindowPos(hwnd, nullptr, m_back.left(), m_back.top(), m_back.right() - m_back.left(), m_back.bottom() - m_back.top(), stay | SWP_NOZORDER);
    }
    // 平时 Qt 看到大小正好铺满屏幕，自己会认成全屏；没认出来就告诉它
    const auto want = on ? Qt::WindowFullScreen : m_style & WS_MAXIMIZE ? Qt::WindowMaximized : Qt::WindowNoState;
    if (windowState() != want) QWindowSystemInterface::handleWindowStateChanged<QWindowSystemInterface::SynchronousDelivery>(this, want);
}

void FrameWindow::appear() {
    create();
    // 测试窗口不抢焦点，系统不让这样的窗口一露面就最大化
    if (m_big && quiet) show();
    if (!quiet) { cloak(true); m_waiting = 2; m_patience.start(); }
    if (m_big) showMaximized(); else show();
}

void FrameWindow::remember() {
    // 全屏时窗口就是整块屏幕，要记的是全屏之前的样子
    if (memory.isEmpty() || !m_framed || !m_recalled || windowStates() & Qt::WindowFullScreen) return;
    WINDOWPLACEMENT place{sizeof place};
    if (!GetWindowPlacement(reinterpret_cast<HWND>(winId()), &place)) return;
    const auto &r = place.rcNormalPosition;
    if (r.right - r.left < 320 || r.bottom - r.top < 240) return;
    const bool big = place.showCmd == SW_SHOWMAXIMIZED || (place.showCmd == SW_SHOWMINIMIZED && place.flags & WPF_RESTORETOMAXIMIZED);
    QSaveFile file(memory);
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write(QJsonDocument(QJsonObject{{"rect", QJsonArray{int(r.left), int(r.top), int(r.right), int(r.bottom)}}, {"maximized", big}}).toJson(QJsonDocument::Compact));
    file.commit();
}

bool FrameWindow::nativeEvent(const QByteArray &type, void *message, qintptr *result) {
    const auto msg = static_cast<MSG *>(message);
    if (!m_framed || !msg) return QQuickWindow::nativeEvent(type, message, result);
    if (msg->message == WM_NCCALCSIZE && msg->wParam) {
        // 从最大化进全屏：样式先换掉、位置还没换的那一下，也要照最大化的算，不然会多画一帧大一圈的
        const auto &asked = reinterpret_cast<NCCALCSIZE_PARAMS *>(msg->lParam)->rgrc[0];
        const bool between = m_full && (m_style & WS_MAXIMIZE) && asked.left == m_back.left() && asked.top == m_back.top() && asked.right == m_back.right() && asked.bottom == m_back.bottom();
        if (IsZoomed(msg->hwnd) || between) {
            // 最大化时系统把窗口放大到屏幕外一圈边框，收回来才不会切掉内容
            auto &client = reinterpret_cast<NCCALCSIZE_PARAMS *>(msg->lParam)->rgrc[0];
            const UINT dpi = GetDpiForWindow(msg->hwnd);
            const int pad = GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
            const int x = GetSystemMetricsForDpi(SM_CXFRAME, dpi) + pad, y = GetSystemMetricsForDpi(SM_CYFRAME, dpi) + pad;
            client.left += x;
            client.right -= x;
            client.top += y;
            client.bottom -= y;
        }
        *result = 0;
        return true;
    }
    if (msg->message == WM_ENTERSIZEMOVE || msg->message == WM_EXITSIZEMOVE) {
        m_dragging = msg->message == WM_ENTERSIZEMOVE;
        emit draggingChanged();
    }
    if (msg->message == WM_WINDOWPOSCHANGED && !memory.isEmpty() && isVisible()) m_settle.start();
    if (msg->message == WM_WINDOWPOSCHANGED || msg->message == WM_EXITSIZEMOVE) QMetaObject::invokeMethod(this, &FrameWindow::judge, Qt::QueuedConnection);
    if (msg->message == WM_NCHITTEST) {
        *result = HTCLIENT;
        if (IsZoomed(msg->hwnd) || (windowStates() & Qt::WindowFullScreen)) return true;
        RECT r;
        GetWindowRect(msg->hwnd, &r);
        const int edge = MulDiv(6, GetDpiForWindow(msg->hwnd), 96), x = GET_X_LPARAM(msg->lParam), y = GET_Y_LPARAM(msg->lParam);
        const bool left = x < r.left + edge, right = x >= r.right - edge, top = y < r.top + edge, bottom = y >= r.bottom - edge;
        if (top) *result = left ? HTTOPLEFT : right ? HTTOPRIGHT : HTTOP;
        else if (bottom) *result = left ? HTBOTTOMLEFT : right ? HTBOTTOMRIGHT : HTBOTTOM;
        else if (left) *result = HTLEFT;
        else if (right) *result = HTRIGHT;
        return true;
    }
    return QQuickWindow::nativeEvent(type, message, result);
}
#else
// Mac：系统自己的圆角、阴影和红绿灯，内容伸到标题栏底下。
// Linux：没有系统边框，四个角自己擦圆，拖边也自己来
#ifdef Q_OS_MACOS
bool FrameWindow::clear() { return false; }
#else
bool FrameWindow::clear() {
    static const bool yes = [] {
        // X11 上没开桌面特效时透明的地方是黑的
        if (QGuiApplication::platformName() != "xcb") return true;
        const auto *x = qGuiApp->nativeInterface<QNativeInterface::QX11Application>();
        if (!x || !x->connection()) return false;
        const auto manager = QByteArray("_NET_WM_CM_S0");
        const auto atom = xcb_intern_atom_reply(x->connection(), xcb_intern_atom(x->connection(), false, quint16(manager.size()), manager.constData()), nullptr);
        if (!atom) return false;
        const auto owner = xcb_get_selection_owner_reply(x->connection(), xcb_get_selection_owner(x->connection(), atom->atom), nullptr);
        const bool on = owner && owner->owner;
        free(atom);
        free(owner);
        return on;
    }();
    return yes;
}
#endif
void FrameWindow::applyFrame() { m_framed = true; }
void FrameWindow::advance() {}
void FrameWindow::mend() {}
void FrameWindow::cloak(bool) {}
void FrameWindow::swap(bool) {}
bool FrameWindow::cover() { return false; }
void FrameWindow::uncover() {}
void FrameWindow::rise() { setVisible(true); }
void FrameWindow::appear() {
    create();
    if (m_big) showMaximized(); else show();
}
void FrameWindow::fill(bool on) {
    if (on == m_full) return;
    if (on) m_big = maximized();
    m_full = on;
    if (on) showFullScreen(); else if (m_big) showMaximized(); else showNormal();
}
void FrameWindow::recall() {
    if (memory.isEmpty() || std::exchange(m_recalled, true)) return;
    QFile file(memory);
    if (!file.open(QIODevice::ReadOnly)) return;
    const auto kept = QJsonDocument::fromJson(file.readAll()).object();
    const auto r = kept["rect"].toArray();
    if (r.size() != 4) return;
    const QRect rect(r[0].toInt(), r[1].toInt(), r[2].toInt() - r[0].toInt(), r[3].toInt() - r[1].toInt());
    if (rect.width() < 320 || rect.height() < 240) return;
    m_big = kept["maximized"].toBool();
    // 那块屏幕拔掉了，只记大小
    const QRect head(rect.x() + 40, rect.y() + 10, rect.width() - 80, 50);
    bool there = false;
    for (const auto *screen : QGuiApplication::screens()) there = there || screen->geometry().intersects(head);
    if (there) setGeometry(rect); else resize(rect.size());
}
void FrameWindow::remember() {
    if (memory.isEmpty() || !m_framed || !m_recalled || windowStates() & (Qt::WindowFullScreen | Qt::WindowMinimized)) return;
    const bool big = maximized();
    if (!big) m_plain = geometry();
    const auto r = m_plain;
    if (r.width() < 320 || r.height() < 240) return;
    QSaveFile file(memory);
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write(QJsonDocument(QJsonObject{{"rect", QJsonArray{r.x(), r.y(), r.x() + r.width(), r.y() + r.height()}}, {"maximized", big}}).toJson(QJsonDocument::Compact));
    file.commit();
}
#ifndef Q_OS_MACOS
// 离窗口边 6 个点以内算边。按下去就交给桌面自己拖
static Qt::Edges edgeAt(const QWindow *window, QPointF at) {
    constexpr qreal near = 6;
    Qt::Edges out;
    if (at.x() < near) out |= Qt::LeftEdge; else if (at.x() >= window->width() - near) out |= Qt::RightEdge;
    if (at.y() < near) out |= Qt::TopEdge; else if (at.y() >= window->height() - near) out |= Qt::BottomEdge;
    return out;
}
bool FrameWindow::grip(QEvent *event) {
    if (event->type() != QEvent::MouseButtonPress && event->type() != QEvent::MouseMove) return false;
    const auto *mouse = static_cast<QMouseEvent *>(event);
    const bool free = !(windowStates() & (Qt::WindowMaximized | Qt::WindowFullScreen));
    const auto edge = free && !(mouse->buttons() & ~Qt::LeftButton) ? edgeAt(this, mouse->position()) : Qt::Edges();
    if (event->type() == QEvent::MouseMove) {
        if (mouse->buttons()) return false;
        if (edge == m_edge) return false;
        m_edge = edge;
        if (!edge) QGuiApplication::restoreOverrideCursor();
        else {
            const auto shape = edge == (Qt::LeftEdge | Qt::TopEdge) || edge == (Qt::RightEdge | Qt::BottomEdge) ? Qt::SizeFDiagCursor : edge == (Qt::RightEdge | Qt::TopEdge) || edge == (Qt::LeftEdge | Qt::BottomEdge) ? Qt::SizeBDiagCursor
                : edge & (Qt::LeftEdge | Qt::RightEdge) ? Qt::SizeHorCursor : Qt::SizeVerCursor;
            if (QGuiApplication::overrideCursor()) QGuiApplication::changeOverrideCursor(shape); else QGuiApplication::setOverrideCursor(shape);
        }
        return false;
    }
    return edge && mouse->button() == Qt::LeftButton && startSystemResize(edge);
}
#else
bool FrameWindow::grip(QEvent *) { return false; }
#endif
bool FrameWindow::nativeEvent(const QByteArray &type, void *message, qintptr *result) { return QQuickWindow::nativeEvent(type, message, result); }
#endif
