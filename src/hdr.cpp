#ifndef NOMINMAX
#define NOMINMAX
#endif
#include "hdr.h"

#include <QQuickWindow>
#include <QRunnable>
#include <QScreen>
#include <QtMath>
#include <private/qquickwindow_p.h>
#include <rhi/qrhi.h>
#ifdef Q_OS_WIN
#include <dxgi1_6.h>
#include <windows.h>
#include <wrl/client.h>
#include <vector>
#endif

Hdr::Hdr(QObject *parent) : QObject(parent) {
    here = this;
    // 亮度滑块、换屏幕、开关 HDR 都没有一个统一的通知，隔两秒看一眼
    m_beat.setInterval(2000);
    connect(&m_beat, &QTimer::timeout, this, &Hdr::look);
    // BILI_HDR=普通白,最亮：不管显示器，按这两个数把整条路走一遍，截图能量亮度；后面加 ,on 是一直开着；no 是当显示器不支持
    const auto fake = qgetenv("BILI_HDR").split(',');
    if (fake[0] == "no") m_test = -1;
    if (fake.size() >= 2) {
        m_white = fake[0].toDouble();
        m_peak = fake[1].toDouble();
        m_test = m_peak / m_white;
        m_able = m_on = true;
        if (fake.size() > 2) m_wanted << this;
    }
}

void Hdr::attend(QQuickWindow *window) {
    m_window = window;
    // 查屏幕要把显卡驱动整个叫起来，等第一屏画出来再说。真要用 HDR 时已经有视频在放了
    if (m_test != 0) look(); else QTimer::singleShot(500, this, &Hdr::look);
    if (m_test == 0) m_beat.start(); else judge();
}

void Hdr::want(const QObject *who, bool on) {
    if (on) {
        if (!m_wanted.contains(who)) connect(who, &QObject::destroyed, this, [this, who] { m_wanted.remove(who); judge(); });
        m_wanted << who;
    } else m_wanted.remove(who);
    judge();
}

void Hdr::judge() { turn(m_on && !m_wanted.isEmpty()); }

// 换输出格式：把交换链拆了照新的格式重建。只能在渲染线程上、两帧之间做。
// 这边同时把界面那一层打开或者关掉，下一帧两样一起生效，不会有一帧亮度不对
void Hdr::turn(bool live) {
    if (live == m_live || !m_window) return;
    m_live = live;
    // 窗口收起来再打开、换了系统窗口时，Qt Quick 重建交换链会看这个
    m_window->setProperty("_qt_sg_hdr_format", live && m_test <= 0 ? QByteArrayLiteral("scrgb") : QByteArray());
    m_window->scheduleRenderJob(QRunnable::create([window = m_window, format = live && m_test <= 0 ? QRhiSwapChain::HDRExtendedSrgbLinear : QRhiSwapChain::SDR] {
        if (!window) return;
        auto *inside = QQuickWindowPrivate::get(window);
        auto *chain = inside->swapchain;
        // 测试时格式不变，但是照样拆一次，看会不会出事
        if (!chain || (chain->format() == format && qEnvironmentVariableIsEmpty("BILI_HDR"))) return;
        // 刚好这时候系统不给 HDR 了：不换，回头告诉界面那边
        if (!chain->isFormatSupported(format)) {
            if (here) QMetaObject::invokeMethod(here, [] { here->m_live = false; here->look(); emit here->changed(); }, Qt::QueuedConnection);
            return;
        }
        auto *old = inside->rpDescForSwapchain;
        chain->destroy();
        chain->setFormat(format);
        inside->rpDescForSwapchain = chain->newCompatibleRenderPassDescriptor();
        chain->setRenderPassDescriptor(inside->rpDescForSwapchain);
        inside->hasActiveSwapchain = chain->createOrResize();
        if (old) old->deleteLater();
    }), QQuickWindow::NoStage);
    emit changed();
    m_window->update();
}

#ifdef Q_OS_WIN
using Microsoft::WRL::ComPtr;

void Hdr::look() {
    if (m_test != 0 || !m_window) return;
    const auto monitor = MonitorFromWindow(reinterpret_cast<HWND>(m_window->winId()), MONITOR_DEFAULTTONEAREST);
    bool able = false, on = false;
    double white = 80, peak = 80;
    MONITORINFOEXW named{};
    named.cbSize = sizeof named;
    GetMonitorInfoW(monitor, &named);

    ComPtr<IDXGIFactory1> factory;
    ComPtr<IDXGIAdapter1> card;
    if (SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(&factory))))
        for (UINT i = 0; factory->EnumAdapters1(i, card.ReleaseAndGetAddressOf()) == S_OK; ++i) {
            ComPtr<IDXGIOutput> plug;
            for (UINT k = 0; card->EnumOutputs(k, plug.ReleaseAndGetAddressOf()) == S_OK; ++k) {
                ComPtr<IDXGIOutput6> screen;
                DXGI_OUTPUT_DESC1 about{};
                if (FAILED(plug.As(&screen)) || FAILED(screen->GetDesc1(&about)) || about.Monitor != monitor) continue;
                on = about.ColorSpace == DXGI_COLOR_SPACE_RGB_FULL_G2084_NONE_P2020;
                if (about.MaxLuminance > 80) peak = about.MaxLuminance;
            }
        }
    UINT32 paths = 0, modes = 0;
    if (GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &paths, &modes) == ERROR_SUCCESS) {
        std::vector<DISPLAYCONFIG_PATH_INFO> path(paths);
        std::vector<DISPLAYCONFIG_MODE_INFO> mode(modes);
        if (QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &paths, path.data(), &modes, mode.data(), nullptr) == ERROR_SUCCESS)
            for (UINT32 i = 0; i < paths; ++i) {
                DISPLAYCONFIG_SOURCE_DEVICE_NAME from{};
                from.header = {DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME, sizeof from, path[i].sourceInfo.adapterId, path[i].sourceInfo.id};
                if (DisplayConfigGetDeviceInfo(&from.header) != ERROR_SUCCESS || wcscmp(from.viewGdiDeviceName, named.szDevice)) continue;
                DISPLAYCONFIG_GET_ADVANCED_COLOR_INFO color{};
                color.header = {DISPLAYCONFIG_DEVICE_INFO_GET_ADVANCED_COLOR_INFO, sizeof color, path[i].targetInfo.adapterId, path[i].targetInfo.id};
                if (DisplayConfigGetDeviceInfo(&color.header) == ERROR_SUCCESS) able = color.advancedColorSupported;
                DISPLAYCONFIG_SDR_WHITE_LEVEL level{};
                level.header = {DISPLAYCONFIG_DEVICE_INFO_GET_SDR_WHITE_LEVEL, sizeof level, path[i].targetInfo.adapterId, path[i].targetInfo.id};
                if (on && DisplayConfigGetDeviceInfo(&level.header) == ERROR_SUCCESS && level.SDRWhiteLevel) white = level.SDRWhiteLevel * 80. / 1000;
            }
    }
    // 没开 HDR 的屏幕上，scRGB 的 1.0 就是白，更亮的会被截掉
    if (!on) peak = white = 80;
    peak = qMax(peak, white);
    if (able == m_able && on == m_on && qFuzzyCompare(white, m_white) && qFuzzyCompare(peak, m_peak)) return;
    m_able = able; m_on = on; m_white = white; m_peak = peak;
    judge();
    emit changed();
}
#else
void Hdr::look() {}
#endif
