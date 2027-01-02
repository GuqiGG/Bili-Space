#include "mpvlib.h"

#include <QCoreApplication>
#include <QDebug>
#include <QFile>
#include <QLibrary>

const Mpv *Mpv::get() {
    static const Mpv *const loaded = []() -> const Mpv * {
        static Mpv api;
        // 开发时用环境变量指到别的地方，正式版就在程序旁边
        const auto folder = qEnvironmentVariable("BILI_MPV", QCoreApplication::applicationDirPath());
#if defined(Q_OS_WIN)
        static QLibrary library(folder + "/libmpv-2");
#elif defined(Q_OS_MACOS)
        static QLibrary library(qEnvironmentVariableIsSet("BILI_MPV") ? folder + "/libmpv.2.dylib" : folder + "/../Frameworks/libmpv.2.dylib");
#else
        // 先用自己带的，没带就用系统装的
        static QLibrary library(QFile::exists(folder + "/libmpv.so.2") ? folder + "/libmpv.so.2" : QStringLiteral("mpv"), 2);
#endif
        bool ok = library.load();
        if (!ok) qWarning().noquote() << "mpv:" << library.errorString();
#define BILI_MPV(name) ok = ok && (api.name = reinterpret_cast<decltype(api.name)>(library.resolve("mpv_" #name)));
        BILI_MPV(create)
        BILI_MPV(initialize)
        BILI_MPV(terminate_destroy)
        BILI_MPV(set_option_string)
        BILI_MPV(set_property)
        BILI_MPV(set_property_string)
        BILI_MPV(get_property)
        BILI_MPV(free)
        BILI_MPV(command_async)
        BILI_MPV(observe_property)
        BILI_MPV(wait_event)
        BILI_MPV(set_wakeup_callback)
        BILI_MPV(request_log_messages)
        BILI_MPV(error_string)
        BILI_MPV(render_context_create)
        BILI_MPV(render_context_set_update_callback)
        BILI_MPV(render_context_update)
        BILI_MPV(render_context_render)
        BILI_MPV(render_context_free)
        BILI_MPV(render_context_get_info)
        BILI_MPV(get_time_ns)
        BILI_MPV(stream_cb_add_ro)
#undef BILI_MPV
        return ok ? &api : nullptr;
    }();
    return loaded;
}
