#pragma once
// 超分：NVIDIA 驱动的 RTX 视频超分，或者自己算的动画模型（Anime4K）、通用模型（RAVU）
#include "gpu.h"

#include <QSize>
#include <vector>

class Upscale {
public:
    enum Way { Plain, Rtx, Anime, General };
    explicit Upscale(Gpu &gpu, const QByteArray &ravu);
    // from → to，detail 是片源真实细节比画面小几倍（先缩回去再放大），fine 是质量模式，polish 是最后提多少细节
    void shape(QSize from, QSize to, Way way, bool fine, double detail = 1, double polish = 0, bool deep = false);
    void run(const Picture &from, const Picture &to);
    // 驱动真的接手了没有：开和不开各画一遍比一比。NVIDIA App 里没打开的话两张一样
    bool rtxWorks();
    QSize inner() const { return m_low; }
    double cost() const { return m_cost; }

private:
    // 一个动画网络：restore 是只修复不放大。返回它的输出
    void net(const QByteArray &name, int layers, int wide, bool restore, QSize size);
    void scale(QSize from, QSize to, double amount);
    void video(const Picture &from, const Picture &to, bool super);
    Gpu &m_gpu;
    Store m_table;
    QByteArray m_ravu;
    Way m_way = Plain;
    QSize m_from, m_to, m_low;
    bool m_fine = false, m_deep = false;
    // 中间画面用几位的
    DXGI_FORMAT form() const { return m_deep ? DXGI_FORMAT_R10G10B10A2_UNORM : DXGI_FORMAT_R8G8B8A8_UNORM; }
    double m_detail = 1, m_amount = 0;
    Picture m_mid;
    Com<ID3D11Buffer> m_polish;
    // 每一步：着色器、读什么、写什么。第一步的输入和最后一步的输出留空，用的时候接上
    struct Step {
        QByteArray shader;
        std::vector<Picture> in, out;
        Picture whole;
        Com<ID3D11Buffer> fixed;
        quint32 x, y;
        bool table = false;
    };
    std::vector<Step> m_steps;
    Com<ID3D11VideoDevice> m_video;
    Com<ID3D11VideoContext> m_blit;
    Com<ID3D11VideoProcessorEnumerator> m_kinds;
    Com<ID3D11VideoProcessor> m_engine;
    QSize m_engineFrom, m_engineTo;
    int m_works = -1;
    Stopwatch m_watch;
    double m_cost = 0;
    int m_runs = 0;
};
