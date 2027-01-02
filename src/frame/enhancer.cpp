#include "enhancer.h"

#include <QDebug>
#include <QFile>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <complex>
#include <numbers>

static constexpr auto PLAIN = DXGI_FORMAT_R8G8B8A8_UNORM, DEEP = DXGI_FORMAT_R10G10B10A2_UNORM;
static constexpr int TW = 48, TH = 27;

double Enhancer::now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
double Enhancer::clock() const { return (m_paused ? m_pausedAt : now()) - m_slept; }

static QByteArray asset(const QString &name) {
    QFile file(":/frame/" + name);
    return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
}
static QByteArray weights() {
#ifdef Q_OS_WIN
    // 11 MB 的权重放在 exe 的资源段里，用到才读进内存
    const auto module = GetModuleHandleW(nullptr);
    if (const auto found = FindResourceW(module, L"RIFE", MAKEINTRESOURCEW(10)))
        if (const auto loaded = LoadResource(module, found)) return QByteArray::fromRawData(static_cast<const char *>(LockResource(loaded)), qsizetype(SizeofResource(module, found)));
#endif
    return {};
}

// 显卡驱动第一次见到 AI 模型的计算程序要现编，好几秒，编的时候用它的线程整个停住。所以另开一块设备在旁边先跑一遍，
// 编好的驱动自己会存着；这期间照常放原来的画面。整个程序只做一次
namespace {
struct Warmer {
    std::thread thread;
    std::atomic<int> state = 0; // 0 没开始，1 在编，2 好了
    std::atomic<bool> quit = false;
    ~Warmer() {
        quit = true;
        if (thread.joinable()) thread.join();
    }
    bool ready(ID3D11Device *like) {
        int fresh = 0;
        if (state.compare_exchange_strong(fresh, 1)) {
            thread = std::thread([this, like = Com<ID3D11Device>(like)] {
                SetThreadDescription(GetCurrentThread(), L"enhance warm");
                SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_BELOW_NORMAL);
                if (const auto gpu = Gpu::open(like.Get())) {
                    for (const auto name : {"rife-conv", "rife-conv-tile", "rife-conv-small", "rife-conv-point", "rife-conv-picture", "rife-grow", "rife-grow-small", "rife-grow-picture", "rife-shuffle", "rife-gather", "rife-gather-first", "rife-advance", "rife-reduce", "rife-merge"})
                        if (!quit) gpu->shader(name);
                    if (!quit)
                        if (Rife rife(*gpu, weights(), asset("rife-v4.25-lite.json")); rife.good()) {
                            const auto grid = gpu->store(TW * TH, DXGI_FORMAT_R32_FLOAT);
                            // 驱动按尺寸分开编，会用到的几种都要过一遍。从小的开始：没优化好的版本慢得多，一上来就算大的会把整块显卡占住
                            // 没优化好的什么时候换掉说不准，所以看实际快慢：每种尺寸连着三次都快才往下走，全部走完再回头过一遍，有慢的就重来。
                            // 显卡本来就慢的，半分钟以后也不等了
                            const double from = Enhancer::now();
                            bool calm = false;
                            while (!quit && !calm && Enhancer::now() - from < 30) {
                                calm = true;
                                for (const int h : {72, 360, 432, 540, 720}) {
                                    const QSize size(h * 16 / 9, h);
                                    const auto a = gpu->picture(size.width(), h, PLAIN), b = gpu->picture(size.width(), h, PLAIN), out = gpu->picture(size.width(), h, PLAIN);
                                    const float shape[8]{float(size.width()), float(h)};
                                    const auto fixed = gpu->constants(shape, sizeof shape);
                                    gpu->run({"basic-thumb", {a.in.Get()}, {grid.out.Get()}, {fixed.Get()}, groups(TW), groups(TH), 1});
                                    gpu->run({"basic-stir", {a.in.Get(), b.in.Get()}, {grid.out.Get()}, {fixed.Get()}, groups(TW), groups(TH), 1});
                                    for (int quick = 0; quick < 3 && !quit && Enhancer::now() - from < 30;) {
                                        const double begin = Enhancer::now();
                                        const auto first = rife.prepare(a, size), second = rife.prepare(b, size);
                                        if (first && second) rife.between(*first, *second, .5, a, b, out);
                                        gpu->settle();
                                        const double took = Enhancer::now() - begin;
                                        if (took < .02) ++quick;
                                        else {
                                            quick = 0;
                                            calm = false;
                                        }
                                        std::this_thread::sleep_for(std::chrono::duration<double>(.02 + qMin(took, .3)));
                                    }
                                }
                            }
                        }
                }
                state = 2;
            });
        }
        return state == 2;
    }
};
Warmer warmer;
}

std::unique_ptr<Enhancer> Enhancer::open(ID3D11Device *face, std::function<void()> ring) {
    std::unique_ptr<Enhancer> self(new Enhancer);
    self->m_ring = std::move(ring);
    Com<ID3D11DeviceContext> draw;
    face->GetImmediateContext(&draw);
    if (FAILED(face->QueryInterface(IID_PPV_ARGS(&self->m_face))) || FAILED(draw.As(&self->m_draw))) return nullptr;
    self->m_gpu = Gpu::open(face);
    if (!self->m_gpu) return nullptr;
    // 两个方向各一个栅栏，都由这边开、那边打开同一个
    const auto fence = [&](Com<ID3D11Fence> &mine, Com<ID3D11Fence> &theirs) {
        HANDLE handle = nullptr;
        if (FAILED(self->m_gpu->device()->CreateFence(0, D3D11_FENCE_FLAG_SHARED, IID_PPV_ARGS(&mine))) || FAILED(mine->CreateSharedHandle(nullptr, GENERIC_ALL, nullptr, &handle))) return false;
        const bool ok = SUCCEEDED(self->m_face->OpenSharedFence(handle, IID_PPV_ARGS(&theirs)));
        CloseHandle(handle);
        return ok;
    };
    if (!fence(self->m_mineDone, self->m_theirsDone) || !fence(self->m_mineSeen, self->m_theirsSeen)) return nullptr;
    self->m_thread = std::thread([raw = self.get()] { raw->work(); });
    return self;
}

Enhancer::~Enhancer() {
    m_quit = true;
    m_wake.notify_all();
    if (m_thread.joinable()) m_thread.join();
}

// ---------- 渲染线程 ----------

void Enhancer::wish(const EnhanceWish &wish, QSize shown) {
    const std::lock_guard hold(m_lock);
    if (wish == m_wish && shown == m_shown) return;
    if (shown != m_shown) m_shownSince = now();
    m_wish = wish;
    m_shown = shown;
    m_wake.notify_all();
}

Enhancer::SheetPtr Enhancer::sheet(std::vector<SheetPtr> &pool, QSize size, size_t most) {
    // 尺寸变了的旧画面，没人用就扔掉
    std::erase_if(pool, [&](const SheetPtr &one) { return one.use_count() == 1 && (QSize(one->mine.w, one->mine.h) != size || one->deep != m_wish.deep); });
    // 先用最久没碰过的那张，不用等对面还在读的
    size_t mine = 0;
    SheetPtr best;
    for (const auto &one : pool) {
        if (QSize(one->mine.w, one->mine.h) != size || one->deep != m_wish.deep) continue;
        ++mine;
        if (one.use_count() == 1 && (!best || one->used + one->done < best->used + best->done)) best = one;
    }
    const auto finished = m_theirsDone->GetCompletedValue();
    if (best && (best->used <= finished || mine >= most)) return best;
    if (mine >= most) return nullptr;
    auto out = std::make_shared<Sheet>();
    out->mine = m_gpu->picture(size.width(), size.height(), m_wish.deep ? DEEP : PLAIN, Gpu::Shared);
    out->deep = m_wish.deep;
    Com<IDXGIResource1> share;
    if (!out->mine || FAILED(out->mine.it.As(&share)) || FAILED(share->CreateSharedHandle(nullptr, DXGI_SHARED_RESOURCE_READ | DXGI_SHARED_RESOURCE_WRITE, nullptr, &out->handle))) return nullptr;
    out->id = ++m_ids;
    pool.push_back(out);
    return out;
}

static bool meet(ID3D11Device5 *face, Enhancer::Sheet &sheet) {
    if (sheet.theirs) return true;
    if (!sheet.handle || FAILED(face->OpenSharedResource1(sheet.handle, IID_PPV_ARGS(&sheet.theirs)))) return false;
    CloseHandle(sheet.handle);
    sheet.handle = nullptr;
    return true;
}

void Enhancer::feed(ID3D11Texture2D *picture, QSize size, double at, bool still) {
    if (m_broken) return;
    const std::lock_guard hold(m_lock);
    if (m_paused && now() < m_revealUntil) still = true;
    const auto into = sheet(m_rawPool, size, size.width() * size.height() > 1920 * 1080 * 2 ? 10 : 18);
    if (!into || !meet(m_face.Get(), *into)) {
        ++m_dropped;
        return;
    }
    // 工作线程上次读它的活还没干完就排在后面写
    m_draw->Wait(m_theirsDone.Get(), into->used);
    m_draw->CopyResource(into->theirs.Get(), picture);
    m_draw->Signal(m_theirsSeen.Get(), ++m_faceMark);
    m_draw->Flush();
    into->done = m_faceMark.load();
    Frame frame;
    frame.at = still ? clock() : at - m_slept;
    frame.raw = into;
    frame.still = still;
    m_in.push_back(std::move(frame));
    if (!still) m_behind = qBound(0., m_behind <= 0 ? at - now() : m_behind * .9 + (at - now()) * .1, .5);
    m_wake.notify_all();
}

void Enhancer::reveal() {
    const std::lock_guard hold(m_lock);
    m_revealUntil = now() + .3;
    if (m_in.empty()) m_reveal = true;
    else {
        m_in.back().still = true;
        m_in.back().at = clock();
    }
    m_wake.notify_all();
}

void Enhancer::hold(bool paused) {
    const std::lock_guard hold(m_lock);
    if (paused == m_paused) return;
    // 暂停的这段时间从钟里扣掉，排好的画面接着用
    if (paused) m_pausedAt = now();
    else m_slept += now() - m_pausedAt;
    m_paused = paused;
    m_lastPick = 0;
    m_wake.notify_all();
}

Enhancer::SheetPtr Enhancer::pick(SheetPtr *raw) {
    const std::lock_guard hold(m_lock);
    const double t = clock();
    ++m_picks;
    if (!m_paused) {
        // 每画一次就是过了一次刷新，正好往前走一格；实际画的时刻有早有晚，只拿来慢慢校准，漏了刷新才跳格
        const double nominal = 1 / qBound(24., m_wish.refresh, 600.);
        if (qAbs(m_period - nominal) > nominal * .1) m_period = nominal;
        if (m_lastPick > 0 && t - m_lastPick < .1) {
            m_phase += m_period;
            const double off = t - m_phase;
            if (qAbs(off) > m_period * 1.2) m_phase += std::round(off / m_period) * m_period;
            else {
                m_phase += off * .03;
                m_period += qBound(-nominal * .002, off * .0004, nominal * .002);
            }
        } else m_phase = t;
        m_lastPick = t;
    }
    const quint64 finished = m_theirsDone->GetCompletedValue();
    const double due = m_paused ? t + .04 : m_wish.fill == EnhanceWish::None ? t + m_period : m_phase + m_period * .5;
    bool fresh = false;
    while (!m_shots.empty() && (m_shots.front().at <= due || !m_current.sheet) && m_shots.front().sheet->written <= finished) {
        if (fresh) ++m_skipped;
        // 换下来的这张，界面前面的画都交出去了才能再写
        if (m_current.sheet) {
            m_draw->Signal(m_theirsSeen.Get(), ++m_faceMark);
            m_draw->Flush();
            m_current.sheet->done = m_faceMark.load();
            if (m_current.raw) m_current.raw->done = m_faceMark.load();
        }
        m_current = m_shots.front();
        m_shots.pop_front();
        fresh = true;
    }
    if (!fresh && !m_shots.empty() && m_shots.front().at <= due) ++m_late;
    if (fresh) {
        ++(m_current.made ? m_made : m_real);
        // 画面里的时间和屏幕上的时间走得齐不齐
        if (m_lastAt > 0 && m_phase - m_lastShown < .1) m_jitter = m_jitter * .98 + qAbs((m_current.at - m_lastAt) - (m_phase - m_lastShown)) * .02;
        m_lastAt = m_current.at;
        m_lastShown = m_phase;
        m_shownTimes.push_back(now());
        while (m_shownTimes.size() > 600 || (!m_shownTimes.empty() && m_shownTimes.back() - m_shownTimes.front() > 2)) m_shownTimes.pop_front();
        m_wake.notify_all();
    }
    if (m_current.sheet && !meet(m_face.Get(), *m_current.sheet)) {
        m_broken = true;
        return nullptr;
    }
    if (raw && m_current.raw && meet(m_face.Get(), *m_current.raw)) *raw = m_current.raw;
    return m_current.sheet;
}

bool Enhancer::pending() const {
    const std::lock_guard hold(m_lock);
    return !m_paused && !m_shots.empty();
}

QVariantMap Enhancer::facts() const {
    const std::lock_guard hold(m_lock);
    const double span = m_shownTimes.size() > 1 ? m_shownTimes.back() - m_shownTimes.front() : 0;
    return {{"super", m_wish.super ? m_superNote : QString()}, {"fill", m_wish.fill ? m_fillNote : QString()}, {"rate", span > .2 && now() - m_shownTimes.back() < .5 ? double(m_shownTimes.size() - 1) / span : 0.}, {"real", m_real}, {"made", m_made}, {"late", m_late}, {"dropped", m_dropped}, {"skipped", m_skipped}, {"picks", m_picks}, {"repeats", m_repeats},
            {"queue", int(m_shots.size())}, {"width", m_current.sheet ? m_current.sheet->mine.w : 0}, {"height", m_current.sheet ? m_current.sheet->mine.h : 0}, {"jitter", m_jitter * 1000}, {"refresh", 1 / m_period}, {"gpu", m_gpu->name()}};
}

// ---------- 工作线程 ----------

void Enhancer::work() {
    SetThreadDescription(GetCurrentThread(), L"enhance");
    m_up = std::make_unique<Upscale>(*m_gpu, asset("ravu-lite-ar-r3.lut"));
    m_flowWatch = std::make_unique<Stopwatch>(*m_gpu);
    m_thumbStore = m_gpu->store(TW * TH, DXGI_FORMAT_R32_FLOAT);
    while (!m_quit) {
        std::optional<Frame> next;
        {
            std::unique_lock hold(m_lock);
            const auto ready = [&] { return m_quit || !m_in.empty() || m_reveal || !(m_wish == m_now) || (m_shown != m_out && now() - m_shownSince > .15); };
            // 补帧时醒得勤一点：到点了、有空位了都要接着算
            if (!ready()) m_wake.wait_for(hold, std::chrono::milliseconds(m_now.fill && !m_paused ? 3 : 100), ready);
            if (m_quit) break;
            const bool sized = m_shown != m_out && (m_out.isEmpty() || now() - m_shownSince > .15);
            if (!(m_wish == m_now) || sized) {
                const bool fill = m_wish.fill != m_now.fill;
                // 只是帧率、刷新率变了，手上的画面不用重做
                auto same = m_wish;
                same.file = m_now.file;
                same.refresh = m_now.refresh;
                same.most = m_now.most;
                const bool redo = sized || !(same == m_now);
                m_now = m_wish;
                if (sized) m_out = m_shown;
                if (fill) {
                    m_flowOnly = false;
                    m_retries = 0;
                }
                if (redo) {
                    hold.unlock();
                    retouch();
                    hold.lock();
                }
            }
            if (!m_in.empty()) {
                next = std::move(m_in.front());
                m_in.pop_front();
            } else if (m_reveal && !m_frames.empty()) {
                next = m_frames.back();
                next->still = true;
                next->at = clock();
            }
            m_reveal = false;
        }
        if (next) take(std::move(*next));
        if (m_now.fill) fill();
        if (m_needRing) {
            m_needRing = false;
            m_ring();
        }
        if (!m_gpu->good()) {
            m_broken = true;
            m_ring();
            break;
        }
    }
    m_frames.clear();
}

void Enhancer::restart() {
    m_frames.clear();
    m_raw.clear();
    m_thumb.clear();
    m_kept = nullptr;
    m_lastFill = m_shift = 0;
    m_fieldFor = -1;
}

// 模式或者窗口大小变了：手上这几张照新的重做一遍，暂停着的画面也跟着变
void Enhancer::retouch() {
    Shot current;
    {
        const std::lock_guard hold(m_lock);
        current = m_current;
    }
    for (auto &frame : m_frames) {
        frame.sheet = nullptr;
        frame.ready = nullptr;
    }
    m_lastFill = 0;
    m_fieldFor = -1;
    if (!current.raw) return;
    Frame again;
    again.raw = current.raw;
    dress(again);
    const std::lock_guard hold(m_lock);
    m_shots.clear();
    if (again.sheet) m_shots.push_back({current.at, again.sheet, again.raw, false});
    m_needRing = true;
}

// 放大到播放器大小，最多放大设置里那么多倍（按真实细节算），剩下的交给界面拉伸
QSize Enhancer::goal(QSize from) const {
    if (!m_now.super) return from;
    const double shown = double(m_out.height()) / from.height(), times = qMin(shown, m_now.scale * m_detail);
    return times >= shown ? m_out : QSize(qRound(from.width() * times / 2) * 2, qRound(from.height() * times / 2) * 2);
}

// 一张真画面：等界面拷完，超分到要显示的大小
void Enhancer::dress(Frame &frame) {
    if (!frame.raw || m_out.isEmpty()) return;
    const QSize from(frame.raw->mine.w, frame.raw->mine.h);
    if (from != m_from) {
        m_from = from;
        m_detail = m_vote = 1;
        m_votes = 0;
        m_drops.clear();
        m_measured = 0;
    }
    if (!m_now.super) {
        frame.sheet = frame.raw;
        return;
    }
    const QSize to = goal(from);
    const bool useful = this->useful(from);
    SheetPtr into;
    for (int i = 0; i < 40 && !into && !m_quit; ++i) {
        {
            const std::lock_guard hold(m_lock);
            into = sheet(m_outPool, to, 24);
        }
        if (!into) std::this_thread::sleep_for(std::chrono::milliseconds(2));
    }
    if (!into) return;
    auto *context = m_gpu->context();
    context->Wait(m_mineSeen.Get(), qMax(frame.raw->done.load(), into->done.load()));
    auto way = useful ? m_now.way : Upscale::Plain;
    const bool asleep = way == Upscale::Rtx && !m_up->rtxWorks();
    if (asleep) way = Upscale::General;
    m_up->shape(from, to, way, m_now.fine, useful ? m_detail : 1, m_now.fine ? 1.1 : .8, m_now.deep);
    m_up->run(frame.raw->mine, into->mine);
    context->Signal(m_mineDone.Get(), ++m_mark);
    context->Flush();
    into->written = into->used = m_mark;
    frame.raw->used = m_mark;
    frame.sheet = into;
    const auto low = m_up->inner();
    static const char *const names[]{"", "NVIDIA RTX", "动画模型（Anime4K）", "通用模型（RAVU）"};
    QString note = !useful ? QStringLiteral("画面不比片源大，不用放大，只增强细节") : QStringLiteral("%1 %2×%3 → %4×%5").arg(names[way]).arg(low.width()).arg(low.height()).arg(to.width()).arg(to.height());
    if (useful && low != from) note += QStringLiteral("（文件 %1×%2，真实细节没那么多）").arg(from.width()).arg(from.height());
    if (asleep) note += QStringLiteral("（NVIDIA App 里没打开「RTX 视频增强」，先用通用模型）");
    const std::lock_guard hold(m_lock);
    m_superNote = note;
}

// 256×256 的频谱：高频比中频低多少分贝。真清楚的画面低 7–14，放大来的低 16–22
static double drop(const std::vector<float> &light, int n) {
    double mean = 0, spread = 0;
    for (const float v : light) mean += v;
    mean /= n * n;
    for (const float v : light) spread += (v - mean) * (v - mean);
    // 暗场、纯色判断不了
    if (std::sqrt(spread / (n * n)) < 12) return NAN;
    using C = std::complex<double>;
    std::vector<C> data(size_t(n) * n), wave(size_t(n) / 2);
    std::vector<double> window(static_cast<size_t>(n));
    const double tau = 2 * std::numbers::pi;
    for (int i = 0; i < n; ++i) window[size_t(i)] = .5 - .5 * std::cos(tau * i / (n - 1));
    for (int i = 0; i < n / 2; ++i) wave[size_t(i)] = std::polar(1., -tau * i / n);
    for (int y = 0; y < n; ++y)
        for (int x = 0; x < n; ++x) data[size_t(y) * n + x] = (light[size_t(y) * n + x] - mean) * window[size_t(x)] * window[size_t(y)];
    std::vector<C> line(static_cast<size_t>(n));
    const auto turn = [&](size_t from, size_t gap) {
        for (int i = 0, j = 0; i < n; ++i) {
            line[size_t(j)] = data[from + size_t(i) * gap];
            int bit = n >> 1;
            for (; j & bit; bit >>= 1) j ^= bit;
            j |= bit;
        }
        for (int size = 2; size <= n; size *= 2)
            for (int start = 0; start < n; start += size)
                for (int k = 0; k < size / 2; ++k) {
                    auto &a = line[size_t(start + k)], &b = line[size_t(start + k + size / 2)];
                    const C t = b * wave[size_t(k * (n / size))];
                    b = a - t;
                    a += t;
                }
        for (int i = 0; i < n; ++i) data[from + size_t(i) * gap] = line[size_t(i)];
    };
    for (int y = 0; y < n; ++y) turn(size_t(y) * n, 1);
    for (int x = 0; x < n; ++x) turn(size_t(x), size_t(n));
    constexpr int bands = 32;
    double sum[bands]{}, count[bands]{};
    for (int y = 0; y < n; ++y)
        for (int x = 0; x < n; ++x) {
            const int ky = y < n / 2 ? y : y - n, kx = x < n / 2 ? x : x - n, i = qMax(qAbs(kx), qAbs(ky)) * bands / (n / 2);
            if (i >= bands) continue;
            sum[i] += std::norm(data[size_t(y) * n + x]);
            ++count[i];
        }
    const auto band = [&](double a, double b) {
        double total = 0;
        int seen = 0;
        for (int i = 0; i < bands; ++i)
            if (const double r = (i + .5) / bands; r >= a && r < b && count[i]) {
                total += 10 * std::log10(sum[i] / count[i] + 1e-9);
                ++seen;
            }
        return total / seen;
    };
    return band(.55, .95) - band(.2, .4);
}

// 看一眼这张画面：是不是和上一张重复、换镜头没有；隔一会儿量一次片源真实细节
void Enhancer::look(Frame &frame) {
    auto *context = m_gpu->context();
    const auto &raw = frame.raw->mine;
    context->Wait(m_mineSeen.Get(), frame.raw->done);
    if (m_now.fill) {
        const float shape[8]{float(raw.w), float(raw.h)};
        const auto fixed = m_gpu->constants(shape, sizeof shape);
        m_gpu->run({"basic-thumb", {raw.in.Get()}, {m_thumbStore.out.Get()}, {fixed.Get()}, groups(TW), groups(TH), 1});
        const auto data = m_gpu->read(m_thumbStore.it.Get());
        if (data.size() < TW * TH * 4) return;
        const auto *light = reinterpret_cast<const float *>(data.constData());
        double gap = 0, moved = 0;
        if (!m_thumb.empty())
            for (int i = 0; i < TW * TH; ++i) {
                const double d = qAbs(light[i] - m_thumb[size_t(i)]);
                gap += d;
                if (d > .1) ++moved;
            }
        gap /= TW * TH;
        // 压缩出来的重复帧最多差 0.19/255，真正 60 帧的画面最少也差 0.33/255
        bool same = !m_thumb.empty() && gap < .25 / 255;
        // 背景不动、只有一小块在动（录屏里的鼠标、静态图上的小人）：平均下来几乎没差别，可是扔掉的话那一小块就一跳一跳的。
        // 所以再一块一块地看，哪怕只有一块里有几个点明显变了，也算新的
        if (same && m_kept && m_kept->mine.w == raw.w && m_kept->mine.h == raw.h) {
            m_gpu->run({"basic-stir", {raw.in.Get(), m_kept->mine.in.Get()}, {m_thumbStore.out.Get()}, {fixed.Get()}, groups(TW), groups(TH), 1});
            const auto stirred = m_gpu->read(m_thumbStore.it.Get());
            const auto *count = reinterpret_cast<const float *>(stirred.constData());
            if (stirred.size() >= TW * TH * 4 && *std::max_element(count, count + TW * TH) >= 4) same = false;
        }
        if (same) frame.serial = -1;
        else {
            m_kept = frame.raw;
            // 大半个画面都变了是换镜头，中间不能硬补
            frame.cut = !m_thumb.empty() && gap > .09 && moved > TW * TH * .5;
            m_thumb.assign(light, light + TW * TH);
        }
    }
    // 稳了（连续 3 次一样）以后 10 秒量一次。只管 1080P 以下
    const double t = now();
    if (!m_now.super || raw.w < 256 || raw.h < 256 || raw.w * raw.h > 1920 * 1088 || t - m_measured < (m_votes >= 3 ? 10 : 2)) return;
    m_measured = t;
    constexpr int n = 256;
    D3D11_TEXTURE2D_DESC shape{};
    shape.Width = shape.Height = n;
    shape.MipLevels = shape.ArraySize = shape.SampleDesc.Count = 1;
    D3D11_TEXTURE2D_DESC mine{};
    raw.it->GetDesc(&mine);
    const bool deep = mine.Format == DEEP;
    shape.Format = mine.Format;
    shape.Usage = D3D11_USAGE_STAGING;
    shape.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    Com<ID3D11Texture2D> copy;
    if (FAILED(m_gpu->device()->CreateTexture2D(&shape, nullptr, &copy))) return;
    const UINT x = UINT(raw.w - n) / 2, y = UINT(raw.h - n) / 2;
    const D3D11_BOX part{x, y, 0, x + n, y + n, 1};
    context->CopySubresourceRegion(copy.Get(), 0, 0, 0, 0, raw.it.Get(), 0, &part);
    D3D11_MAPPED_SUBRESOURCE where{};
    if (FAILED(context->Map(copy.Get(), 0, D3D11_MAP_READ, 0, &where))) return;
    std::vector<float> light(n * n);
    for (int j = 0; j < n; ++j)
        for (int i = 0; i < n; ++i) {
            const auto *at = static_cast<const uchar *>(where.pData) + size_t(where.RowPitch) * j + i * 4;
            if (deep) {
                const auto word = *reinterpret_cast<const quint32 *>(at);
                light[size_t(j) * n + i] = ((word & 1023) * .299f + (word >> 10 & 1023) * .587f + (word >> 20 & 1023) * .114f) / 4;
            } else light[size_t(j) * n + i] = at[0] * .299f + at[1] * .587f + at[2] * .114f;
        }
    context->Unmap(copy.Get(), 0);
    const double got = drop(light, n);
    if (std::isnan(got)) return;
    m_drops.push_back(got);
    if (m_drops.size() > 5) m_drops.erase(m_drops.begin());
    if (m_drops.size() < 3) return;
    auto sorted = m_drops;
    std::sort(sorted.begin(), sorted.end());
    const double middle = sorted[sorted.size() / 2], detail = middle > -15.5 ? 1 : middle > -18.5 ? 1.5 : 2;
    if (qFuzzyCompare(detail, m_vote)) ++m_votes;
    else {
        m_vote = detail;
        m_votes = 1;
    }
    if (m_votes >= 3) m_detail = detail;
}

void Enhancer::push(double at, const SheetPtr &sheet, const SheetPtr &raw, bool made) {
    if (!sheet) return;
    const std::lock_guard hold(m_lock);
    // 时间倒着来说明跳过进度了，后面那些作废
    while (!m_shots.empty() && m_shots.back().at >= at) m_shots.pop_back();
    m_shots.push_back({at, sheet, raw, made});
    if (!m_now.fill) m_needRing = true;
}

void Enhancer::take(Frame frame) {
    const QSize size(frame.raw->mine.w, frame.raw->mine.h);
    // 刚继续播放时，新画面的时刻可能和排好的差几十毫秒，接着往后排就行；差得多才是跳了进度
    if (!frame.still && !m_frames.empty() && frame.at <= m_frames.back().at + .001 && frame.at > m_frames.back().at - .06) frame.at = m_frames.back().at + qMax(.004, m_gap * .5);
    const bool jumped = !m_frames.empty() && (frame.at < m_frames.back().at + .001 || frame.at - m_frames.back().at > .5 || size != QSize(m_frames.back().raw->mine.w, m_frames.back().raw->mine.h));
    if (frame.still || jumped) {
        restart();
        const std::lock_guard hold(m_lock);
        while (!m_shots.empty() && m_shots.back().at >= frame.at) m_shots.pop_back();
    }
    // AI 补帧还在准备：先当没开，也不去碰那些没编好的小步骤
    if (m_now.fill == EnhanceWish::Smart && !m_flowOnly && !m_rife && !warmer.ready(m_gpu->device())) {
        dress(frame);
        push(frame.at, frame.sheet, frame.raw, false);
        m_lastFill = frame.at;
        m_needRing = true;
        m_frames.assign(1, frame);
        return;
    }
    look(frame);
    if (frame.still) {
        dress(frame);
        push(frame.at, frame.sheet, frame.raw, false);
        m_needRing = true;
        if (m_now.fill) m_frames.push_back(std::move(frame));
        return;
    }
    if (!m_now.fill) {
        dress(frame);
        push(frame.at, frame.sheet, frame.raw, false);
        m_frames.assign(1, frame);
        return;
    }
    const double t = now();
    if (frame.serial < 0) {
        // 重复帧扔掉，运动从上一张不一样的算到下一张不一样的
        m_lastRepeat = t;
        // 不是片源帧率低，是画面真的停住了：手上最后一张的时间跟着往后延，动起来的那一下才不会被拉长
        if (!m_frames.empty()) {
            auto &last = m_frames.back();
            if (frame.at - last.at > .17) last.frozen = true;
            if (last.frozen) last.at = frame.at;
        }
        const std::lock_guard hold(m_lock);
        ++m_repeats;
        return;
    }
    frame.serial = ++m_serial;
    if (!m_frames.empty()) {
        const double gap = frame.at - m_frames.back().at;
        // 扔掉重复帧以后真画面的间隔是长短交替的（24 帧放进 60 帧是 50、33 毫秒），按最近十几张的平均间隔排匀
        if (gap > .25) m_raw.clear();
        else if (t - m_lastRepeat < 1.5 && m_raw.size() >= 5) {
            const double beat = (m_raw.back() - m_raw.front()) / double(m_raw.size() - 1), wanted = m_frames.back().at + beat;
            if (beat > .004 && qAbs(frame.at - wanted) < beat * .6) frame.at = wanted + (frame.at - wanted) * .15;
        }
        const double even = frame.at - m_frames.back().at;
        // 片源多久一张：最近几次间隔里和中位数差不多的取平均，偶尔少一张不算数
        if (even > 0 && even < .2) {
            m_gaps.push_back(even);
            if (m_gaps.size() > 24) m_gaps.pop_front();
            auto sorted = m_gaps;
            std::sort(sorted.begin(), sorted.end());
            const double middle = sorted[sorted.size() / 2];
            double sum = 0;
            int count = 0;
            for (const double one : m_gaps)
                if (qAbs(one - middle) < middle * .2) {
                    sum += one;
                    ++count;
                }
            m_gap = sum / count;
            // 和文件写的差不多就用文件的，更准
            if (m_now.file > 1 && qAbs(m_gap * m_now.file - 1) < .08) m_gap = 1 / m_now.file;
        }
    }
    m_raw.push_back(frame.at);
    if (m_raw.size() > 13) m_raw.pop_front();
    // 超分留到要用的时候再做，提前拿来的画面先放着原样，省显存
    m_frames.push_back(std::move(frame));
}

// 内部尺寸按显卡的能力挑：每秒要补的张数 × 补一张的耗时，不超过六成时间。最小也算不过来返回空
QSize Enhancer::choose(double gap, int per) {
    const QSize whole = goal({m_frames.back().raw->mine.w, m_frames.back().raw->mine.h});
    const int H = whole.height(), W = whole.width();
    const double known = m_inner.isEmpty() ? 0 : m_rife->cost(m_inner);
    // 没量过的按像素数折算；都没量过先用最小的跑几张，量出来再说
    if (known <= 0) return QSize(qRound(double(W) * 360 / H / 2) * 2, 360);
    const double each = known > 0 ? known / (m_inner.width() * m_inner.height()) : 0;
    for (const int h : {720, 540, 432, 360}) {
        if (h > H && h != 360) continue;
        const QSize size(qRound(double(W) * h / H / 2) * 2, h);
        const double own = m_rife->cost(size), cost = own > 0 ? own : size.width() * size.height() * each;
        if (double(per) * cost / 1000 / gap <= .6) return size;
    }
    return {};
}

bool Enhancer::fill() {
    if (m_frames.empty() || m_out.isEmpty()) return false;
    double t, phase, period;
    size_t ahead, waiting;
    {
        const std::lock_guard hold(m_lock);
        if (m_paused) return false;
        t = clock();
        phase = m_phase;
        period = m_period;
        waiting = m_shots.size();
        const QSize like = goal({m_frames.back().raw->mine.w, m_frames.back().raw->mine.h});
        ahead = size_t(qBound(6., 3e8 / (double(like.width()) * like.height() * 4), 12.));
    }
    const double cap = 1 / qMax(24., m_now.most), source = m_gap > 0 ? m_gap : 1 / 30.;
    // 上限 120 在 165、170、180 Hz 的屏幕上每次刷新都换，不会隔一次只换 82.5 帧
    m_stride = qMax(1, int(std::ceil(cap / period / 1.5 - .01)));
    const double beat = period * m_stride;
    // 说过算不过来的，过十秒再给一次机会：可能只是那会儿显卡正忙
    if (m_flowOnly && m_retries < 2 && now() - m_slowSince > 12) {
        m_flowOnly = false;
        m_slowSince = 0;
        ++m_retries;
    }
    bool smart = m_now.fill == EnhanceWish::Smart && !m_flowOnly;
    if (smart && !m_rife && !warmer.ready(m_gpu->device())) {
        const std::lock_guard hold(m_lock);
        m_fillNote = QStringLiteral("第一次用，正在准备 AI 补帧…");
        return true;
    }
    if (source / beat < 1.1) {
        // 屏幕刷新没比片源高多少，补不进去：真画面到点就显示
        for (auto &frame : m_frames)
            if (frame.at > m_lastFill && waiting < ahead) {
                if (!frame.sheet) dress(frame);
                push(frame.at, frame.sheet, frame.raw, false);
                m_lastFill = frame.at;
                ++waiting;
            }
        while (m_frames.size() > 1 && m_frames[1].at <= m_lastFill) m_frames.pop_front();
        const std::lock_guard hold(m_lock);
        m_fillNote = QStringLiteral("片源 %1 帧，已经到上限了，不用补").arg(qRound(1 / source));
        return true;
    }
    if (smart && !m_rife) {
        m_rife = std::make_unique<Rife>(*m_gpu, weights(), asset("rife-v4.25-lite.json"));
        if (!m_rife->good()) qWarning("AI 补帧的模型读不出来");
    }
    if (smart && !m_rife->good()) smart = false;
    if (smart) {
        const int per = qMax(1, int(std::ceil(source / beat - .05)));
        const auto best = choose(source, per);
        if (best.isEmpty()) {
            if (m_slowSince <= 0) m_slowSince = now();
            // 连续两秒最小的也算不过来，这个视频改用光流，不来回换
            if (now() - m_slowSince > 2) {
                m_flowOnly = true;
                smart = false;
            }
        } else {
            m_slowSince = 0;
            // 换尺寸至少隔 3 秒，免得来回跳；第一次例外
            if (best != m_inner && (m_inner.isEmpty() || now() - m_innerSince > 3)) {
                m_inner = best;
                m_innerSince = now();
                for (auto &frame : m_frames) frame.ready = nullptr;
            }
        }
        if (m_inner.isEmpty()) m_inner = QSize(qRound(double(m_out.width()) * 360 / m_out.height() / 2) * 2, 360);
    }
    bool did = false;
    auto *context = m_gpu->context();
    while (waiting < ahead && !m_quit) {
        // 下一次要换画面的时刻：上一次往后数固定几次刷新，再对准屏幕刷新的相位。落后了就跳过赶不上的
        const double wanted = m_lastFill + beat, tick = wanted > t + period * .5 ? phase + std::round((wanted - phase) / period) * period : phase + std::ceil((t - phase) / period + .5) * period;
        // 用不着的旧画面放掉
        while (m_frames.size() > 1 && m_frames[1].at <= tick + m_shift) m_frames.pop_front();
        auto &a = m_frames.front();
        if (!a.sheet) dress(a);
        if (m_frames.size() < 2) {
            // 后面还没来。快到点了就先显示手上这张
            if (tick - t > period * 1.5 || a.at > tick + beat || m_lastFill >= a.at) break;
            push(tick, a.sheet, a.raw, false);
            m_lastFill = tick;
            ++waiting;
            continue;
        }
        auto &b = m_frames[1];
        if (!b.sheet) dress(b);
        if (!a.sheet || !b.sheet) break;
        const double span = b.at - a.at, whole = span / beat;
        double at = (tick + m_shift - a.at) / span;
        // 正好是整数倍的（60 帧补到 120）整体挪一点，让真画面正好落在刷新上，中间的位置也均匀
        if (const double units = std::round(whole); units >= 1 && qAbs(whole / units - 1) < .01) {
            const double place = at * units, off = place - std::round(place);
            if (qAbs(off) > .25) m_shift -= off * beat;
            at = std::round(place) / units;
        }
        const double close = .08 * beat / span;
        const bool plain = at <= close || span > .19 || b.cut;
        if (plain || at >= 1 - close) {
            const auto &one = !plain || (b.cut && at > .999) ? b : a;
            push(tick, one.sheet, one.raw, false);
        } else {
            SheetPtr into;
            {
                const std::lock_guard hold(m_lock);
                into = sheet(m_outPool, {a.sheet->mine.w, a.sheet->mine.h}, 30);
            }
            if (!into) break;
            context->Wait(m_mineSeen.Get(), qMax(into->done.load(), qMax(a.raw->done.load(), b.raw->done.load())));
            if (smart) {
                if (!a.ready) a.ready = m_rife->prepare(a.sheet->mine, m_inner);
                if (!b.ready) b.ready = m_rife->prepare(b.sheet->mine, m_inner);
                if (!a.ready || !b.ready) break;
                m_rife->between(*a.ready, *b.ready, at, a.sheet->mine, b.sheet->mine, into->mine);
            } else {
                // 光流：在 960 宽左右的尺寸上找块的运动，每对画面只找一次
                const auto &like = a.sheet->mine;
                const double low = qMin(1., 1280. / like.w);
                const int w = qRound(like.w * low), h = qRound(like.h * low), cw = (w + 31) / 32, ch = (h + 31) / 32;
                if (m_rough.w != cw || m_rough.h != ch) {
                    m_rough = m_gpu->picture(cw, ch, DXGI_FORMAT_R16G16B16A16_FLOAT);
                    m_field = m_gpu->picture((w + 15) / 16, (h + 15) / 16, DXGI_FORMAT_R16G16B16A16_FLOAT);
                    m_fieldFor = -1;
                }
                if (const auto ms = m_flowWatch->take(); ms > 0) m_flowCost = m_flowCost > 0 ? m_flowCost * .9 + ms * .1 : ms;
                const bool timed = !m_flowWatch->busy();
                if (timed) m_flowWatch->start();
                const float shape[8]{float(w), float(h), float(like.w), float(like.h), 0, float(at)};
                const auto fixed = m_gpu->constants(shape, sizeof shape);
                if (m_fieldFor != b.serial) {
                    m_gpu->run({"basic-coarse", {a.sheet->mine.in.Get(), b.sheet->mine.in.Get()}, {m_rough.out.Get()}, {fixed.Get()}, groups(m_rough.w), groups(m_rough.h), 1});
                    m_gpu->run({"basic-fine", {a.sheet->mine.in.Get(), b.sheet->mine.in.Get(), m_rough.in.Get()}, {m_field.out.Get()}, {fixed.Get()}, groups(m_field.w), groups(m_field.h), 1});
                    m_fieldFor = b.serial;
                }
                m_gpu->run({"basic-blend", {a.sheet->mine.in.Get(), b.sheet->mine.in.Get(), m_field.in.Get()}, {into->mine.out.Get()}, {fixed.Get()}, groups(like.w), groups(like.h), 1});
                if (timed) m_flowWatch->stop();
            }
            context->Signal(m_mineDone.Get(), ++m_mark);
            context->Flush();
            into->written = into->used = a.sheet->used = b.sheet->used = m_mark;
            push(tick, into, a.raw, true);
        }
        m_lastFill = tick;
        ++waiting;
        did = true;
    }
    const double cost = smart ? m_rife->cost(m_inner) : m_flowCost;
    const std::lock_guard hold(m_lock);
    m_fillNote = smart ? QStringLiteral("AI 补帧（RIFE 4.25，内部 %1P）").arg(m_inner.height()) : m_flowOnly ? QStringLiteral("光流补帧（AI 算不过来）") : QStringLiteral("光流补帧");
    m_fillNote += QStringLiteral(" · 片源 %1 帧 → %2 帧 · 每张 %3 毫秒").arg(qRound(1 / source)).arg(qRound(1 / beat)).arg(cost, 0, 'f', 1);
    if (m_repeats) m_fillNote += QStringLiteral(" · 跳过重复帧 %1").arg(m_repeats);
    return did;
}
