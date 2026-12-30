#include "upscale.h"

#include <QtMath>

struct Shape { float from[2], to[2], amount = 0, time = 0, rest[2]{}; };
static constexpr auto HALF = DXGI_FORMAT_R16G16B16A16_FLOAT;
static constexpr auto PLAIN = DXGI_FORMAT_R8G8B8A8_UNORM;

Upscale::Upscale(Gpu &gpu, const QByteArray &ravu) : m_gpu(gpu), m_ravu(ravu), m_watch(gpu) {
    if (!ravu.isEmpty()) m_table = gpu.store(quint32(ravu.size() / 16), DXGI_FORMAT_R32G32B32A32_FLOAT, ravu.constData());
    if (FAILED(gpu.device()->QueryInterface(IID_PPV_ARGS(&m_video))) || FAILED(gpu.context()->QueryInterface(IID_PPV_ARGS(&m_blit)))) m_works = 0;
}

// 三个小工具都只往 m_steps 里加一步：输入是上一步的输出
void Upscale::scale(QSize from, QSize to, double amount) {
    const Shape s{{float(from.width()), float(from.height())}, {float(to.width()), float(to.height())}, float(amount)};
    m_steps.push_back({"basic-scale", {m_steps.empty() ? Picture() : m_steps.back().out[0]}, {to == m_to ? Picture() : m_gpu.picture(to.width(), to.height(), form())}, {}, m_gpu.constants(&s, sizeof s), groups(to.width()), groups(to.height())});
}

void Upscale::net(const QByteArray &name, int layers, int wide, bool restore, QSize size) {
    const int w = size.width(), h = size.height();
    const Picture source = m_steps.empty() ? Picture() : m_steps.back().out[0];
    std::vector<Picture> before{source}, all;
    for (int i = 0; i < layers; ++i) {
        std::vector<Picture> now;
        for (int k = 0; k < wide; ++k) now.push_back(m_gpu.picture(w, h, HALF));
        m_steps.push_back({name + '-' + QByteArray::number(i), before, now, {}, {}, groups(w), groups(h)});
        // 修复网络的最后一层不看第一层（宽的那种）
        if (!(restore && wide == 2 && i == 0)) all.insert(all.end(), now.begin(), now.end());
        before = now;
    }
    if (restore) {
        m_steps.push_back({name + '-' + QByteArray::number(layers), all, {m_gpu.picture(w, h, form())}, source, {}, groups(w), groups(h)});
        return;
    }
    std::vector<Picture> last;
    for (int k = 0; k < (wide == 2 ? 3 : 1); ++k) last.push_back(m_gpu.picture(w, h, HALF));
    m_steps.push_back({name + '-' + QByteArray::number(layers), all, last, {}, {}, groups(w), groups(h)});
    const Shape s{{float(w), float(h)}, {float(w * 2), float(h * 2)}, wide == 2 ? 3.f : 1.f};
    std::vector<Picture> in{source};
    in.insert(in.end(), last.begin(), last.end());
    m_steps.push_back({"basic-spread", in, {size * 2 == m_to ? Picture() : m_gpu.picture(w * 2, h * 2, form())}, {}, m_gpu.constants(&s, sizeof s), groups(w * 2), groups(h * 2)});
}

void Upscale::shape(QSize from, QSize to, Way way, bool fine, double detail, double polish, bool deep) {
    if (from == m_from && to == m_to && way == m_way && fine == m_fine && qFuzzyCompare(detail, m_detail) && polish == m_amount && deep == m_deep) return;
    m_deep = deep;
    m_amount = polish;
    m_from = from;
    m_to = to;
    m_way = way;
    m_fine = fine;
    m_detail = detail;
    m_cost = 0;
    m_steps.clear();
    const auto even = [](double v) { return qMax(2, int(qRound(v / 2)) * 2); };
    m_low = detail > 1 && way != Plain ? QSize(even(from.width() / detail), even(from.height() / detail)) : from;
    if (m_low != from) scale(from, m_low, 0);
    const double times = double(to.height()) / m_low.height();
    QSize now = m_low;
    if (way == Anime) {
        // 540P 以下先修复压缩糊掉的线条，再放大；要放大 3 倍以上就接一次小的
        if (fine && now.width() * now.height() <= 960 * 540) net("anime-restore-vl", 8, 2, true, now);
        net(fine ? "anime-upscale-vl" : "anime-upscale-m", 7, fine ? 2 : 1, false, now);
        now *= 2;
        if (times > 2.6 && now.width() * now.height() <= 1920 * 1080) {
            net("anime-upscale-m", 7, 1, false, now);
            now *= 2;
        }
    } else if (way == General && m_table.in) {
        for (int i = 0; i < (times >= 3 ? 2 : 1); ++i) {
            m_steps.push_back({"ravu", {m_steps.empty() ? Picture() : m_steps.back().out[0]}, {now * 2 == to ? Picture() : m_gpu.picture(now.width() * 2, now.height() * 2, form())}, {}, {}, groups(now.width()), groups(now.height()), true});
            now *= 2;
        }
    }
    if (way != Rtx && (now != to || m_steps.empty())) scale(now, to, 0);
    // 先画到这里，最后再提一遍细节。画面比片源小、不用放大的时候也有这一步，不然开了和没开一样
    m_mid = polish > 0 ? m_gpu.picture(to.width(), to.height(), form(), way == Rtx ? Gpu::Target : Gpu::Inner) : Picture();
    const Shape s{{float(to.width()), float(to.height())}, {float(to.width()), float(to.height())}, float(polish)};
    m_polish = m_gpu.constants(&s, sizeof s);
}

void Upscale::run(const Picture &from, const Picture &end) {
    const auto &to = m_mid ? m_mid : end;
    if (const auto ms = m_watch.take(); ms > 0 && ms < 1000) m_cost = m_cost > 0 ? m_cost * .8 + ms * .2 : ms;
    const bool timed = !m_watch.busy() && m_runs++ % 8 == 0;
    if (timed) m_watch.start();
    for (const auto &step : m_steps) {
        ID3D11ShaderResourceView *in[32]{};
        ID3D11UnorderedAccessView *out[8]{};
        int ins = 0, outs = 0;
        for (const auto &one : step.in) in[ins++] = one ? one.in.Get() : from.in.Get();
        for (const auto &one : step.out) out[outs++] = one ? one.out.Get() : to.out.Get();
        if (step.table) in[ins++] = m_table.in.Get();
        if (step.shader.startsWith("anime-restore") && step.shader.endsWith("-8")) {
            in[31] = step.whole ? step.whole.in.Get() : from.in.Get();
            ins = 32;
        }
        m_gpu.run(m_gpu.shader(step.shader.constData()), in, ins, out, outs, step.fixed.GetAddressOf(), step.fixed ? 1 : 0, step.x, step.y, 1);
    }
    if (m_way == Rtx) video(m_steps.empty() ? from : m_steps.back().out[0], to, true);
    if (m_mid) {
        ID3D11ShaderResourceView *in = m_mid.in.Get();
        ID3D11UnorderedAccessView *out = end.out.Get();
        m_gpu.run(m_gpu.shader("basic-polish"), &in, 1, &out, 1, m_polish.GetAddressOf(), 1, groups(end.w), groups(end.h), 1);
    }
    if (timed) m_watch.stop();
}

void Upscale::video(const Picture &from, const Picture &to, bool super) {
    if (!m_blit) return m_gpu.fail("显卡没有视频处理器");
    const QSize a(from.w, from.h), b(to.w, to.h);
    if (a != m_engineFrom || b != m_engineTo || !m_engine) {
        D3D11_VIDEO_PROCESSOR_CONTENT_DESC about{};
        about.InputFrameFormat = D3D11_VIDEO_FRAME_FORMAT_PROGRESSIVE;
        about.InputFrameRate = about.OutputFrameRate = {60, 1};
        about.InputWidth = UINT(a.width());
        about.InputHeight = UINT(a.height());
        about.OutputWidth = UINT(b.width());
        about.OutputHeight = UINT(b.height());
        about.Usage = D3D11_VIDEO_USAGE_PLAYBACK_NORMAL;
        m_engine.Reset();
        m_kinds.Reset();
        if (FAILED(m_video->CreateVideoProcessorEnumerator(&about, &m_kinds)) || FAILED(m_video->CreateVideoProcessor(m_kinds.Get(), 0, &m_engine))) return m_gpu.fail("开不出视频处理器");
        m_engineFrom = a;
        m_engineTo = b;
        // 不让驱动自己调颜色
        m_blit->VideoProcessorSetStreamAutoProcessingMode(m_engine.Get(), 0, FALSE);
        D3D11_VIDEO_PROCESSOR_COLOR_SPACE full{};
        m_blit->VideoProcessorSetStreamColorSpace(m_engine.Get(), 0, &full);
        m_blit->VideoProcessorSetOutputColorSpace(m_engine.Get(), &full);
    }
    // NVIDIA 驱动的视频超分开关，写法和 mpv、Chromium 一样：版本 1，方法 2（超分），开或关
    static const GUID nvidia{0xd43ce1b3, 0x1f4b, 0x48ac, {0xba, 0xee, 0xc3, 0xc2, 0x53, 0x75, 0xe6, 0xf7}};
    struct { UINT version = 1, method = 2, enable = 0; } ask;
    ask.enable = super;
    m_blit->VideoProcessorSetStreamExtension(m_engine.Get(), 0, &nvidia, sizeof ask, &ask);
    Com<ID3D11VideoProcessorInputView> in;
    Com<ID3D11VideoProcessorOutputView> out;
    D3D11_VIDEO_PROCESSOR_INPUT_VIEW_DESC take{};
    take.ViewDimension = D3D11_VPIV_DIMENSION_TEXTURE2D;
    D3D11_VIDEO_PROCESSOR_OUTPUT_VIEW_DESC give{};
    give.ViewDimension = D3D11_VPOV_DIMENSION_TEXTURE2D;
    const HRESULT one = m_video->CreateVideoProcessorInputView(from.it.Get(), m_kinds.Get(), &take, &in), two = m_video->CreateVideoProcessorOutputView(to.it.Get(), m_kinds.Get(), &give, &out);
    if (FAILED(one) || FAILED(two)) {
        qWarning("视频处理器 %lx %lx", static_cast<unsigned long>(one), static_cast<unsigned long>(two));
        return m_gpu.fail("视频处理器不收这种画面");
    }
    D3D11_VIDEO_PROCESSOR_STREAM stream{};
    stream.Enable = TRUE;
    stream.pInputSurface = in.Get();
    if (FAILED(m_blit->VideoProcessorBlt(m_engine.Get(), out.Get(), 0, 1, &stream))) m_gpu.fail("视频处理器画不了");
}

bool Upscale::rtxWorks() {
    if (m_works >= 0) return m_works;
    m_works = 0;
    if (!m_gpu.rtx()) return false;
    // 画一张有斜线和细点的小图，开、关各放大一次，差得够多才算接手了
    const int w = 640, h = 360;
    QByteArray dots(w * h * 4, '\xff');
    for (int y = 0; y < h; ++y)
        for (int x = 0; x < w; ++x) {
            const double wave = std::sin(x * .35 + y * .12) * std::cos(y * .28 - x * .07);
            const bool line = (x + y * 2) % 37 < 2 || (x * 3 - y + 2000) % 53 < 3;
            auto *at = reinterpret_cast<uchar *>(dots.data()) + (y * w + x) * 4;
            at[0] = uchar(qBound(0., 128 + wave * 90 + (line ? 60 : 0), 255.));
            at[1] = uchar(qBound(0., 120 + wave * 80 - (line ? 70 : 0), 255.));
            at[2] = uchar(qBound(0., 110 + wave * 70, 255.));
        }
    const auto from = m_gpu.picture(w, h, PLAIN, Gpu::Target);
    const auto on = m_gpu.picture(w * 3, h * 3, PLAIN, Gpu::Target), off = m_gpu.picture(w * 3, h * 3, PLAIN, Gpu::Target);
    if (!m_gpu.good()) return false;
    m_gpu.context()->UpdateSubresource(from.it.Get(), 0, nullptr, dots.constData(), w * 4, 0);
    video(from, off, false);
    for (int i = 0; i < 2; ++i) video(from, on, true);
    if (!m_gpu.good()) return false;
    const auto a = m_gpu.read(on.it.Get(), 4), b = m_gpu.read(off.it.Get(), 4);
    double gap = 0;
    for (qsizetype i = 0; i < a.size(); i += 4) gap += qAbs(int(uchar(a[i + 1])) - int(uchar(b[i + 1])));
    m_works = gap / double(a.size() / 4) > .15;
    return m_works;
}
