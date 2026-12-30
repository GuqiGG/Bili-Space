#pragma once
#include "mpv/client.h"
#include "mpv/render_gl.h"
#include "mpv/stream_cb.h"

// libmpv 用到的函数。第一次放视频时才加载那个大文件，不拖慢启动
struct Mpv {
#define BILI_MPV(name) decltype(&::mpv_##name) name = nullptr;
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
    // 找不到或者版本不对时返回空
    static const Mpv *get();
};
