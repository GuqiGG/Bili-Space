#include <functional>
#include "probe.h"
#include <atomic>
#include <QElapsedTimer>

#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJSValue>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QQuickItem>
#include <QGuiApplication>
#include <QQuickWindow>
#include <QTextStream>
#include <QTimer>
#include <QWheelEvent>
#include <algorithm>

#ifdef Q_OS_WIN
#include <windows.h>
#include <dbghelp.h>
#include <psapi.h>
#include <cstdio>

// 测试时崩溃了，把调用栈打出来
static LONG WINAPI crashed(EXCEPTION_POINTERS *info) {
    const auto process = GetCurrentProcess();
    SymSetOptions(SYMOPT_UNDNAME | SYMOPT_DEFERRED_LOADS);
    SymInitialize(process, nullptr, TRUE);
    std::fprintf(stderr, "崩溃 %08lx 线程 %lu 读写 %llx 地址 %llx\n", info->ExceptionRecord->ExceptionCode, GetCurrentThreadId(), info->ExceptionRecord->NumberParameters ? info->ExceptionRecord->ExceptionInformation[0] : 0, info->ExceptionRecord->NumberParameters > 1 ? info->ExceptionRecord->ExceptionInformation[1] : 0);
    auto context = *info->ContextRecord;
    STACKFRAME64 frame{};
    frame.AddrPC = {context.Rip, 0, AddrModeFlat};
    frame.AddrFrame = {context.Rbp, 0, AddrModeFlat};
    frame.AddrStack = {context.Rsp, 0, AddrModeFlat};
    for (int i = 0; i < 40 && StackWalk64(IMAGE_FILE_MACHINE_AMD64, process, GetCurrentThread(), &frame, &context, nullptr, SymFunctionTableAccess64, SymGetModuleBase64, nullptr); ++i) {
        char buffer[sizeof(SYMBOL_INFO) + 256]{};
        auto symbol = reinterpret_cast<SYMBOL_INFO *>(buffer);
        symbol->SizeOfStruct = sizeof(SYMBOL_INFO);
        symbol->MaxNameLen = 255;
        DWORD64 offset = 0;
        IMAGEHLP_MODULE64 module{sizeof(IMAGEHLP_MODULE64)};
        SymGetModuleInfo64(process, frame.AddrPC.Offset, &module);
        std::fprintf(stderr, "  %2d %s+%llx!%s\n", i, module.ModuleName, frame.AddrPC.Offset - module.BaseOfImage, SymFromAddr(process, frame.AddrPC.Offset, &offset, symbol) ? symbol->Name : "?");
    }
    // 别的软件塞进来的模块：不在系统目录、也不在自己目录里的
    HMODULE all[1024];
    DWORD got = 0;
    wchar_t own[MAX_PATH]{};
    GetModuleFileNameW(nullptr, own, MAX_PATH);
    if (auto cut = wcsrchr(own, L'\\')) *cut = 0;
    if (EnumProcessModules(process, all, sizeof all, &got))
        for (DWORD i = 0; i < got / sizeof(HMODULE) && i < 1024; ++i) {
            wchar_t path[MAX_PATH]{};
            GetModuleFileNameW(all[i], path, MAX_PATH);
            if (_wcsnicmp(path, L"C:\\Windows\\", 11) && _wcsnicmp(path, own, wcslen(own))) std::fprintf(stderr, "  外来 %ls\n", path);
        }
    std::fflush(stderr);
    return EXCEPTION_EXECUTE_HANDLER;
}
#endif

void Probe::watchCrashes() {
#ifdef Q_OS_WIN
    SetUnhandledExceptionFilter(crashed);
    // 窗口消息里的异常会被系统先接走，在那之前就记下来
    AddVectoredExceptionHandler(1, [](EXCEPTION_POINTERS *info) -> LONG {
        const auto code = info->ExceptionRecord->ExceptionCode;
        if (code == EXCEPTION_ACCESS_VIOLATION || code == 0xC0000374 || code == EXCEPTION_STACK_OVERFLOW || code == 0xC0000409) crashed(info);
        return EXCEPTION_CONTINUE_SEARCH;
    });
#endif
}

static QTextStream &out() {
    static QTextStream stream(stdout);
    return stream;
}

// 只找看得见、中心在窗口里的：同名的控件可能有好几份，比如每一页都有的开关、列表提前建好的下面几行
static QQuickItem *findItem(QQuickItem *from, const QString &name) {
    if (!from->isVisible()) return nullptr;
    if (from->objectName() == name) {
        const auto at = from->mapToScene({from->width() / 2, from->height() / 2});
        if (QRectF(QPointF(), from->window()->size()).contains(at)) return from;
    }
    for (auto child : from->childItems())
        if (auto hit = findItem(child, name)) return hit;
    return nullptr;
}

Probe::Probe(QQuickWindow *window, const QString &script, QObject *parent) : QObject(parent), m_window(window), m_dir(QFileInfo(script).absolutePath()) {
    QFile file(script);
    if (file.open(QIODevice::ReadOnly)) m_steps = QJsonDocument::fromJson(file.readAll()).array();
    connect(window, &QQuickWindow::frameSwapped, this, [this] {
        // 计时的时候不停要下一帧：画面静止时 Qt 不出帧，会被误当成卡顿
        if (m_timing) {
            if (m_clock.isValid()) m_frames << m_clock.nsecsElapsed() / 1e6;
            m_clock.restart();
            QMetaObject::invokeMethod(m_window, &QQuickWindow::update, Qt::QueuedConnection);
        }
    }, Qt::DirectConnection);
    QTimer::singleShot(900, this, &Probe::next);
}

void Probe::mouse(int type, QPointF at, Qt::MouseButton button) {
    m_pos = at;
    const auto kind = QEvent::Type(type);
    const auto held = kind == QEvent::MouseButtonPress || (kind == QEvent::MouseMove && button != Qt::NoButton) ? button : Qt::NoButton;
    QMouseEvent event(kind, at, m_window->mapToGlobal(at), kind == QEvent::MouseMove ? Qt::NoButton : button, held, m_alt ? Qt::AltModifier : Qt::NoModifier);
    QCoreApplication::sendEvent(m_window, &event);
}

void Probe::next() {
    if (m_at >= m_steps.size()) {
        out().flush();
        QCoreApplication::exit(0);
        return;
    }
    const auto step = m_steps[m_at++].toObject();
    int wait = step["wait"].toInt(30);
    // 电脑忙的时候控件和小窗会晚一点出来：要点的东西还没有就等一等，最多两秒，还没有才算找不到
    const auto ready = [&] {
        auto *in = m_window;
        if (const auto name = step["in"].toString(); !name.isEmpty()) {
            in = nullptr;
            for (auto *other : QGuiApplication::topLevelWindows())
                if (other->objectName() == name && other->isVisible()) in = qobject_cast<QQuickWindow *>(other);
        }
        if (!in) return false;
        for (const auto name : {"move", "press", "drag", "click", "context"})
            if (step[name].isString() && !findItem(in->contentItem(), step[name].toString())) return false;
        return true;
    };
    if (!ready() && m_tries++ < 20) {
        --m_at;
        QTimer::singleShot(100, this, &Probe::next);
        return;
    }
    m_tries = 0;
    // 这一步在别的窗口里做，比如画中画
    const auto home = m_window;
    if (const auto name = step["in"].toString(); !name.isEmpty())
        for (auto *other : QGuiApplication::topLevelWindows())
            if (other->objectName() == name && other->isVisible()) m_window = qobject_cast<QQuickWindow *>(other);
    if (step.contains("in") && m_window == home) out() << "找不到窗口 " << step["in"].toString() << "\n";
    auto root = m_window->contentItem();
    auto place = [&](const QJsonValue &v) -> QPointF {
        // [名字, x, y]：控件里面的某一点
        if (v.isArray() && v[0].isString()) { if (auto item = findItem(root, v[0].toString())) return item->mapToScene({v[1].toDouble(), v[2].toDouble()}); return {-50, -50}; }
        if (v.isArray()) return {v[0].toDouble(), v[1].toDouble()};
        // 按 objectName 找控件的中心
        if (auto item = findItem(root, v.toString())) return item->mapToScene({item->width() / 2, item->height() / 2});
        out() << "找不到 " << v.toString() << "\n";
        return {-50, -50};
    };
    if (step.contains("size")) m_window->resize(step["size"][0].toInt(), step["size"][1].toInt());
    if (step.contains("call")) {
        QVariant result;
        const auto name = step["call"].toString().toUtf8();
        const bool ok = step.contains("arg") ? QMetaObject::invokeMethod(m_window, name.constData(), Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, step["arg"].toVariant())) : QMetaObject::invokeMethod(m_window, name.constData(), Q_RETURN_ARG(QVariant, result));
        // until：结果里这几项都对上了才往下走，等不到（默认十秒）也往下走，由测试自己发现
        if (const auto want = step["until"].toObject(); ok && !want.isEmpty()) {
            if (result.canConvert<QJSValue>()) result = result.value<QJSValue>().toVariant();
            const auto got = QJsonObject::fromVariantMap(result.toMap());
            bool met = true;
            for (auto it = want.begin(); it != want.end(); ++it) met = met && got[it.key()] == it.value();
            if (!met && m_patience++ < step["limit"].toInt(100)) {
                --m_at;
                m_window = home;
                QTimer::singleShot(100, this, &Probe::next);
                return;
            }
            m_patience = 0;
        }
        if (!ok) out() << "调用失败 " << step["call"].toString() << "\n";
        else if (step["print"].toBool()) { if (result.canConvert<QJSValue>()) result = result.value<QJSValue>().toVariant(); out() << step["call"].toString() << " " << QString::fromUtf8(QJsonDocument::fromVariant(QVariantMap{{"r", result}}).toJson(QJsonDocument::Compact)) << "\n"; }
    }
    const auto which = step["with"].toString() == "middle" ? Qt::MiddleButton : Qt::LeftButton;
    m_alt = step["alt"].toBool();
    if (step.contains("move")) mouse(QEvent::MouseMove, place(step["move"]));
    if (step.contains("press")) {
        const auto at = place(step["press"]);
        mouse(QEvent::MouseMove, at);
        mouse(QEvent::MouseButtonPress, at, which);
    }
    if (step.contains("drag")) mouse(QEvent::MouseMove, place(step["drag"]), which);
    if (step.contains("release")) mouse(QEvent::MouseButtonRelease, m_pos, which);
    if (step.contains("click")) {
        const auto at = place(step["click"]);
        mouse(QEvent::MouseMove, at);
        mouse(QEvent::MouseButtonPress, at, which);
        // 真人按下和松开隔着好几帧，按下时排好的事先做完
        QCoreApplication::sendPostedEvents();
        mouse(QEvent::MouseButtonRelease, at, which);
    }
    if (step.contains("context")) {
        const auto at = place(step["context"]);
        mouse(QEvent::MouseMove, at);
        mouse(QEvent::MouseButtonPress, at, Qt::RightButton);
        mouse(QEvent::MouseButtonRelease, at, Qt::RightButton);
    }
    if (step.contains("wheel")) {
        QWheelEvent event(m_pos, m_window->mapToGlobal(m_pos), {}, {0, step["wheel"].toInt()}, Qt::NoButton, step["ctrl"].toBool() ? Qt::ControlModifier : Qt::NoModifier, Qt::NoScrollPhase, false);
        QCoreApplication::sendEvent(m_window, &event);
    }
    if (step.contains("type"))
        for (const QChar c : step["type"].toString()) {
            QKeyEvent press(QEvent::KeyPress, 0, Qt::NoModifier, QString(c)), release(QEvent::KeyRelease, 0, Qt::NoModifier, QString(c));
            QCoreApplication::sendEvent(m_window, &press);
            QCoreApplication::sendEvent(m_window, &release);
        }
    // key 按一下；down、up 分开按和松；again 是按住不放时的连发；shift、ctrl、alt 带上那个键
    const auto with = (step["shift"].toBool() ? Qt::ShiftModifier : Qt::NoModifier) | (step["ctrl"].toBool() ? Qt::ControlModifier : Qt::NoModifier) | (step["alt"].toBool() ? Qt::AltModifier : Qt::NoModifier);
    const auto strike = [&](QEvent::Type type, const char *name, bool repeat) {
        if (!step.contains(name)) return;
        QKeyEvent event(type, step[name].toInt(), with, {}, repeat);
        QCoreApplication::sendEvent(m_window, &event);
    };
    strike(QEvent::KeyPress, "key", false);
    strike(QEvent::KeyRelease, "key", false);
    strike(QEvent::KeyPress, "down", false);
    strike(QEvent::KeyPress, "again", true);
    strike(QEvent::KeyRelease, "up", false);
    if (step.contains("where")) {
        // 控件在截图里的位置，物理像素
        const auto item = findItem(root, step["where"].toString());
        const auto at = item ? item->mapRectToScene({0, 0, item->width(), item->height()}) : QRectF();
        const auto k = m_window->devicePixelRatio();
        out() << "where " << step["where"].toString() << " " << at.x() * k << " " << at.y() * k << " " << at.width() * k << " " << at.height() * k << "\n";
    }
    // cursor：窗口这会儿要的鼠标形状，0 箭头，4 工字，13 手
    if (step.contains("cursor")) out() << "cursor " << step["cursor"].toString() << " " << int(m_window->cursor().shape()) << "\n";
    // census：数一数建了多少个对象，哪几种最多。量性能用
    if (step.contains("census")) {
        QHash<QString, int> kinds;
        int all = 0, items = 0, shown = 0;
        std::function<void(QObject *)> count = [&](QObject *one) {
            ++all;
            ++kinds[QString::fromLatin1(one->metaObject()->className()).section("_QMLTYPE_", 0, 0).section("_QML_", 0, 0)];
            for (auto *kid : one->children()) count(kid);
        };
        std::function<void(QQuickItem *, bool)> walk = [&](QQuickItem *item, bool seen) {
            ++items;
            if (seen) ++shown;
            for (auto *kid : item->childItems()) walk(kid, seen && kid->isVisible());
        };
        // 藏着的大块头：自己看不见、里面又有很多东西的
        QStringList bulky;
        std::function<int(QQuickItem *)> weigh = [&](QQuickItem *item) { int n = 1; for (auto *kid : item->childItems()) n += weigh(kid); return n; };
        std::function<void(QQuickItem *, QString)> hunt = [&](QQuickItem *item, QString path) {
            const auto name = QString::fromLatin1(item->metaObject()->className()).section("_QMLTYPE_", 0, 0).section("_QML_", 0, 0);
            if (!name.startsWith("QQuick")) path += "/" + name;
            if (!item->isVisible() || item->opacity() == 0) { if (const int n = weigh(item); n > 25) bulky << QStringLiteral("%1 %2").arg(n, 5).arg(path + (item->objectName().isEmpty() ? QString() : "#" + item->objectName())); return; }
            for (auto *kid : item->childItems()) hunt(kid, path);
        };
        // inside：把某一种组件拆开，里面每一块有多少
        if (const auto inside = step["inside"].toString(); !inside.isEmpty()) {
            std::function<void(QQuickItem *, int, bool)> open = [&](QQuickItem *item, int deep, bool found) {
                const auto name = QString::fromLatin1(item->metaObject()->className()).section("_QMLTYPE_", 0, 0).section("_QML_", 0, 0);
                if (!found) { if (name == inside) { open(item, 0, true); return; } for (auto *kid : item->childItems()) open(kid, 0, false); return; }
                const int n = weigh(item);
                if (n < 22 || deep > 5) return;
                out() << "拆开 " << QString(deep * 2, ' ') << n << " " << name << (item->objectName().isEmpty() ? QString() : "#" + item->objectName()) << (item->isVisible() ? "" : " (藏)") << "\n";
                for (auto *kid : item->childItems()) open(kid, deep + 1, true);
            };
            open(m_window->contentItem(), 0, false);
        }
        hunt(m_window->contentItem(), {});
        std::sort(bulky.rbegin(), bulky.rend());
        for (const auto &one : bulky.first(qMin(40, bulky.size()))) out() << "藏着 " << one << "\n";
        count(m_window);
        walk(m_window->contentItem(), true);
        QList<std::pair<int, QString>> most;
        for (auto it = kinds.cbegin(); it != kinds.cend(); ++it) most << std::pair(it.value(), it.key());
        std::sort(most.rbegin(), most.rend());
        out() << step["census"].toString() << " 对象 " << all << " 元素 " << items << " 看得见的 " << shown << ":";
        for (const auto &[n, name] : most.first(qMin(28, most.size()))) out() << " " << name << "×" << n;
        out() << "\n";
    }
    // track：开始记窗口经过了哪几种大小，false 时报出来。中间多出来的都会被看成闪
    if (step.contains("track")) {
        static QMetaObject::Connection wide, tall;
        static QStringList way;
        static QElapsedTimer since;
        if (step["track"].toBool()) {
            way.clear();
            since.start();
            const auto note = [this] {
                const auto now = QStringLiteral("%1x%2").arg(m_window->width()).arg(m_window->height());
                // 宽和高是先后报的，合成一次
                QMetaObject::invokeMethod(this, [this, now] { const auto last = QStringLiteral("%1x%2").arg(m_window->width()).arg(m_window->height()); if (now == last && (way.isEmpty() || !way.last().startsWith(now + "@"))) way << now + "@" + QString::number(since.elapsed()) + (m_window->property("veiled").toBool() && m_window->property("hollow").toBool() ? QStringLiteral("盖") : QString()); }, Qt::DirectConnection);
            };
            wide = connect(m_window, &QWindow::widthChanged, this, note);
            tall = connect(m_window, &QWindow::heightChanged, this, note);
        } else {
            disconnect(wide);
            disconnect(tall);
            out() << step["name"].toString("经过") << " " << way.join(" ") << "\n";
        }
    }
    // sweep：像拖窗口边那样，一步一步改大小，量每一步从改到画出来要多久。[宽, 高, 到宽, 到高, 几步]，物理像素
    if (const auto way = step["sweep"].toArray(); way.size() == 5) {
#ifdef Q_OS_WIN
        const auto hwnd = reinterpret_cast<HWND>(m_window->winId());
        QList<double> cost, drawn;
        std::atomic<int> frames = 0;
        const auto count = connect(m_window, &QQuickWindow::frameSwapped, this, [&frames] { ++frames; }, Qt::DirectConnection);
        SendMessageW(hwnd, WM_ENTERSIZEMOVE, 0, 0);
        const int all = way[4].toInt();
        for (int i = 0; i <= all; ++i) {
            const double k = double(i) / all;
            const int before = frames;
            QElapsedTimer clock;
            clock.start();
            SetWindowPos(hwnd, nullptr, 0, 0, int(way[0].toInt() + (way[2].toInt() - way[0].toInt()) * k), int(way[1].toInt() + (way[3].toInt() - way[1].toInt()) * k), SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
            cost << clock.nsecsElapsed() / 1e6;
            while (frames == before && clock.elapsed() < 400) QCoreApplication::processEvents(QEventLoop::AllEvents, 4);
            drawn << clock.nsecsElapsed() / 1e6;
            QCoreApplication::processEvents();
        }
        SendMessageW(hwnd, WM_EXITSIZEMOVE, 0, 0);
        disconnect(count);
        const auto told = [](QList<double> v) { std::sort(v.begin(), v.end()); double sum = 0; for (const double one : v) sum += one; return QStringLiteral("平均 %1 中间 %2 最慢 %3").arg(sum / v.size(), 0, 'f', 1).arg(v[v.size() / 2], 0, 'f', 1).arg(v.last(), 0, 'f', 1); };
        out() << step["name"].toString("改大小") << " 改完 " << told(cost) << " 画出来 " << told(drawn) << " 毫秒\n";
#endif
    }
    if (step.contains("shot")) m_window->grabWindow().save(m_dir + "/" + step["shot"].toString());
    if (step.contains("timing")) {
        m_timing = step["timing"].toBool();
        if (m_timing) {
            m_frames.clear();
            m_clock.invalidate();
            m_window->update();
        }
        else if (!m_frames.isEmpty()) {
            auto sorted = m_frames;
            std::sort(sorted.begin(), sorted.end());
            double sum = 0;
            for (double f : sorted) sum += f;
            const auto slow = std::count_if(sorted.begin(), sorted.end(), [](double f) { return f > 16.7; });
            out() << step["name"].toString("帧") << " 超过16.7ms " << slow << " 帧数 " << sorted.size() << " 平均 " << QString::number(1000 * sorted.size() / sum, 'f', 0) << "fps 99%帧 " << QString::number(sorted[int(sorted.size() * .99)], 'f', 1) << "ms 最慢 "
                  << QString::number(sorted.last(), 'f', 1) << "ms\n";
        }
    }
    m_window = home;
    if (step.contains("say")) out() << step["say"].toString() << "\n";
    out().flush();
    QTimer::singleShot(wait, this, &Probe::next);
}
