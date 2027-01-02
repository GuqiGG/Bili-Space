#include "rife.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtEndian>
#include <cstring>

// 着色器里的 Shape
struct Shape {
    quint32 ci = 0, h = 0, w = 0, co = 0, oh = 0, ow = 0, stride = 1, flags = 0, wofs = 0, bofs = 0, beta = 0, extra = 0;
    float gain = 1;
    quint32 rest[3]{};
};
static constexpr auto HALF = DXGI_FORMAT_R16G16B16A16_FLOAT;
static int slices(int channels) { return (channels + 3) / 4; }

static float widen(quint16 half) {
    const quint32 sign = quint32(half & 0x8000) << 16, power = (half >> 10) & 31, part = half & 1023;
    if (!power) return (sign ? -1.f : 1.f) * float(part) * 5.9604645e-8f;
    const quint32 bits = sign | (power == 31 ? 0x7f800000 : (power + 112) << 23) | part << 13;
    float out;
    memcpy(&out, &bits, 4);
    return out;
}

struct Rife::Plan {
    QSize inner, padded;
    std::vector<Com<ID3D11Buffer>> fixed;
    std::vector<Store> stores;
    std::vector<Picture> pictures;
    std::vector<Step> encode, main;
    Com<ID3D11Buffer> time, reduce, merge;
    Store headA, headB;
    // 两组光流和遮罩轮流写
    Picture flow[2], mask[2];
    int last = 0;
    // 用完的画面和特征留着下次用；同一条指令队列里前后有序，不用等
    std::vector<std::shared_ptr<Ready>> spare;
    std::unique_ptr<Stopwatch> watch;
    double cost = 0;
    // 量过几次。头两次多半赶上驱动还在编，慢得离谱，不算数
    int weighed = 0;
    int runs = 0;
};

Rife::~Rife() = default;

Rife::Rife(Gpu &gpu, const QByteArray &weights, const QByteArray &index) : m_gpu(gpu) {
    const auto list = QJsonDocument::fromJson(index).array();
    const auto *raw = reinterpret_cast<const quint16 *>(weights.constData());
    const auto total = quint32(weights.size() / 2);
    if (list.isEmpty() || !total) return;
    // 权重重排成「输出组 × 输入组 × 卷积核 × 4 个输入通道」，每份是 4 个输出通道，着色器一次读一份
    std::vector<quint16> packed;
    packed.reserve(total + total / 4);
    const auto place = [&packed](size_t count) { const auto at = packed.size(); packed.resize(at + count, 0); return at; };
    for (const auto &entry : list) {
        const auto item = entry.toObject();
        const auto name = item["name"].toString();
        const auto shape = item["shape"].toArray();
        const auto from = quint32(item["offset"].toInteger()), count = quint32(item["count"].toInteger());
        if (from + count > total) return;
        const auto owner = name.section('.', 0, -2);
        if (name.endsWith(".weight")) {
            auto &layer = m_layers[owner];
            layer.grow = shape[2].toInt() == 4;
            // 反卷积的形状是 [输入, 输出, 4, 4]
            layer.in = shape[layer.grow ? 0 : 1].toInt();
            layer.out = shape[layer.grow ? 1 : 0].toInt();
            const int k = layer.grow ? 16 : 9, si = slices(layer.in), so = slices(layer.out);
            const auto at = place(size_t(so) * si * k * 16);
            layer.offset = quint32(at / 4);
            for (int o = 0; o < layer.out; ++o)
                for (int i = 0; i < layer.in; ++i)
                    for (int c = 0; c < k; ++c) {
                        const auto source = from + quint32(layer.grow ? (i * layer.out + o) * k + c : (o * layer.in + i) * k + c);
                        packed[at + size_t(((o / 4 * si + i / 4) * k + c) * 16 + (i & 3) * 4 + (o & 3))] = qFromLittleEndian(raw[source]);
                    }
            // 不大的权重另存一份在常量区
            const size_t rows = size_t(so) * si * k * 4;
            if (rows <= 4096) {
                std::vector<float> quick(rows * 4);
                for (size_t i = 0; i < quick.size(); ++i) quick[i] = widen(packed[at + i]);
                layer.quick = gpu.constants(quick.data(), quick.size() * 4);
            }
        } else {
            const bool beta = name.endsWith(".beta");
            // beta 挂在 convblock.N 下面，和它的 .conv 是同一层
            auto &layer = m_layers[beta ? owner + ".conv" : owner];
            const auto at = place(size_t(slices(int(count))) * 4);
            for (quint32 i = 0; i < count; ++i) packed[at + i] = qFromLittleEndian(raw[from + i]);
            (beta ? layer.beta : layer.bias) = quint32(at / 4);
        }
    }
    m_weights = gpu.store(quint32(packed.size() / 4), HALF, packed.data());
    m_good = gpu.good();
}

void Rife::run(const Step &s) {
    m_gpu.run(s.shader, s.in.data(), int(s.in.size()), s.out.data(), int(s.out.size()), s.fixed.data(), int(s.fixed.size()), s.x, s.y, s.z);
}

Rife::Plan *Rife::plan(QSize inner) {
    auto &slot = m_plans[{inner.width(), inner.height()}];
    if (slot) return slot.get();
    slot = std::make_unique<Plan>();
    auto &p = *slot;
    p.inner = inner;
    // 网络要求边长是 128 的倍数，不够的地方补黑
    const int w = (inner.width() + 127) / 128 * 128, h = (inner.height() + 127) / 128 * 128;
    p.padded = {w, h};
    p.watch = std::make_unique<Stopwatch>(m_gpu);
    const auto fix = [&](const Shape &shape) { p.fixed.push_back(m_gpu.constants(&shape, sizeof shape)); return p.fixed.back().Get(); };
    const auto store = [&](int channels, int hh, int ww) { return m_gpu.store(quint32(slices(channels) * hh * ww), HALF); };
    const auto keep = [&](Store s) { p.stores.push_back(s); return s; };
    const auto canvas = [&](int ww, int hh, DXGI_FORMAT format) { p.pictures.push_back(m_gpu.picture(ww, hh, format)); return p.pictures.back(); };
    const float zero[4]{};
    p.time = m_gpu.constants(zero, sizeof zero, true);

    // 3×3 卷积：小的、大的、通道多的各走各的写法。flags 1 是 LeakyReLU，2 是残差
    const auto conv = [&](std::vector<Step> &into, const QString &name, ID3D11ShaderResourceView *src, const Store &dst, int hh, int ww, int stride, quint32 flags, bool picture = false) {
        const auto &layer = m_layers[name];
        Shape s;
        s.ci = quint32(slices(layer.in));
        s.h = quint32(hh);
        s.w = quint32(ww);
        s.co = quint32(slices(layer.out));
        s.oh = quint32((hh - 1) / stride + 1);
        s.ow = quint32((ww - 1) / stride + 1);
        s.stride = quint32(stride);
        s.flags = flags;
        s.wofs = layer.offset;
        s.bofs = layer.bias;
        s.beta = layer.beta;
        Step step{nullptr, {src, m_weights.in.Get()}, {dst.out.Get()}, {fix(s)}, groups(int(s.ow)), groups(int(s.oh)), s.co};
        if (picture) step.shader = m_gpu.shader("rife-conv-picture");
        else if (s.oh * s.ow <= 128) {
            step.shader = m_gpu.shader("rife-conv-point");
            step.x = s.oh * s.ow;
            step.y = s.co;
            step.z = 1;
        } else if (layer.quick) step.shader = m_gpu.shader("rife-conv-small");
        else if (stride == 1) {
            step.shader = m_gpu.shader("rife-conv-tile");
            step.x = groups(int(s.ow), 16);
            step.z = (s.co + 1) / 2;
        } else step.shader = m_gpu.shader("rife-conv");
        if (layer.quick) step.fixed.push_back(layer.quick.Get());
        into.push_back(step);
        return QSize(int(s.ow), int(s.oh));
    };
    // 反卷积，输出两倍大。most 限制只算前几个通道
    const auto grow = [&](std::vector<Step> &into, const QString &name, const Store &src, ID3D11UnorderedAccessView *dst, int hh, int ww, bool picture, int most = 999) {
        const auto &layer = m_layers[name];
        Shape s;
        s.ci = quint32(slices(layer.in));
        s.h = quint32(hh);
        s.w = quint32(ww);
        s.co = quint32(slices(qMin(most, layer.out)));
        s.oh = quint32(hh * 2);
        s.ow = quint32(ww * 2);
        s.wofs = layer.offset;
        s.bofs = layer.bias;
        Step step{m_gpu.shader(picture ? "rife-grow-picture" : layer.quick ? "rife-grow-small" : "rife-grow"), {src.in.Get(), m_weights.in.Get()}, {dst}, {fix(s)}, groups(ww * 2), groups(hh * 2), s.co};
        if (layer.quick) step.fixed.push_back(layer.quick.Get());
        into.push_back(step);
    };

    // 每张真画面算一次特征：3→16（半尺寸）→16→16→4（回到原尺寸）。画面和特征到用的时候才接上（空着的那格）
    p.headA = store(16, h / 2, w / 2);
    p.headB = store(16, h / 2, w / 2);
    conv(p.encode, "encode.cnn0", nullptr, p.headA, h, w, 2, 1, true);
    conv(p.encode, "encode.cnn1", p.headA.in.Get(), p.headB, h / 2, w / 2, 1, 1);
    conv(p.encode, "encode.cnn2", p.headB.in.Get(), p.headA, h / 2, w / 2, 1, 1);
    grow(p.encode, "encode.cnn3", p.headA, nullptr, h / 2, w / 2, true);

    for (int i = 0; i < 2; ++i) {
        p.flow[i] = m_gpu.picture(w, h, DXGI_FORMAT_R32G32B32A32_FLOAT);
        p.mask[i] = m_gpu.picture(w, h, DXGI_FORMAT_R32_FLOAT);
    }
    const int wide[]{192, 128, 96, 64, 24}, scale[]{32, 16, 8, 4, 1};
    Picture u[4];
    for (int i = 0; i < 5; ++i) {
        const auto name = QStringLiteral("block%1.").arg(i);
        const int s = scale[i], bw = w / s, bh = h / s, c = wide[i];
        const auto x = keep(store(i ? 28 : 15, bh, bw)), a = keep(store(c / 2, bh / 2, bw / 2)), f0 = keep(store(c, bh / 4, bw / 4)), f1 = keep(store(c, bh / 4, bw / 4));
        Shape g;
        g.h = quint32(h);
        g.w = quint32(w);
        g.oh = quint32(bh);
        g.ow = quint32(bw);
        g.stride = quint32(s);
        // 前四格是两张画面和特征，用的时候接上
        Step gather{m_gpu.shader(i ? "rife-gather" : "rife-gather-first"), {nullptr, nullptr, nullptr, nullptr}, {x.out.Get()}, {fix(g), nullptr, p.time.Get()}, groups(bw), groups(bh), 1};
        const int now = i & 1, before = now ^ 1;
        if (i) gather.in.insert(gather.in.end(), {p.flow[before].in.Get(), p.mask[before].in.Get(), u[1].in.Get(), u[2].in.Get(), u[3].in.Get()});
        p.main.push_back(gather);
        auto half = conv(p.main, name + "conv0.0.0", x.in.Get(), a, bh, bw, 2, 1);
        auto tiny = conv(p.main, name + "conv0.1.0", a.in.Get(), f0, half.height(), half.width(), 2, 1);
        const Store *from = &f0, *to = &f1;
        for (int r = 0; r < 8; ++r) {
            conv(p.main, name + QStringLiteral("convblock.%1.conv").arg(r), from->in.Get(), *to, tiny.height(), tiny.width(), 1, 3);
            std::swap(from, to);
        }
        // 最后一层只要光流和遮罩，后面 8 个特征通道没人用
        const int most = i == 4 ? 20 : 52;
        const auto t = keep(store(most, tiny.height() * 2, tiny.width() * 2));
        grow(p.main, name + "lastconv.0", *from, t.out.Get(), tiny.height(), tiny.width(), false, most);
        for (int k = 0; k < (i == 4 ? 2 : 4); ++k) u[k] = canvas(bw, bh, HALF);
        Shape d;
        d.h = quint32(tiny.height() * 2);
        d.w = quint32(tiny.width() * 2);
        d.co = quint32(most / 4);
        p.main.push_back({m_gpu.shader("rife-shuffle"), {t.in.Get()}, {u[0].out.Get(), u[1].out.Get(), u[2].out.Get(), u[3].out.Get()}, {fix(d)}, groups(bw), groups(bh), 1});
        if (i == 4) p.main.back().out.resize(2);
        Shape v;
        v.h = quint32(h);
        v.w = quint32(w);
        v.gain = float(s);
        v.flags = i ? 0 : 1;
        p.main.push_back({m_gpu.shader("rife-advance"), {p.flow[before].in.Get(), u[0].in.Get(), u[1].in.Get()}, {p.flow[now].out.Get(), p.mask[now].out.Get()}, {fix(v)}, groups(w), groups(h), 1});
        p.last = now;
    }
    Shape r;
    r.h = quint32(h);
    r.w = quint32(w);
    r.oh = quint32(inner.height());
    r.ow = quint32(inner.width());
    p.reduce = m_gpu.constants(&r, sizeof r);
    return &p;
}

std::shared_ptr<Rife::Ready> Rife::prepare(const Picture &frame, QSize inner) {
    auto *p = plan(inner);
    std::shared_ptr<Ready> out;
    for (const auto &one : p->spare)
        if (one.use_count() == 1) out = one;
    if (!out) {
        out = std::make_shared<Ready>();
        out->plan = p;
        out->tiny = m_gpu.picture(p->padded.width(), p->padded.height(), HALF);
        out->trait = m_gpu.picture(p->padded.width(), p->padded.height(), HALF);
        p->spare.push_back(out);
    }
    if (!m_gpu.good()) return nullptr;
    m_gpu.run({"rife-reduce", {frame.in.Get()}, {out->tiny.out.Get()}, {p->reduce.Get()}, groups(p->padded.width()), groups(p->padded.height()), 1});
    for (auto step : p->encode) {
        if (!step.in[0]) step.in[0] = out->tiny.in.Get();
        if (!step.out[0]) step.out[0] = out->trait.out.Get();
        run(step);
    }
    return out;
}

void Rife::between(const Ready &a, const Ready &b, double t, const Picture &frameA, const Picture &frameB, const Picture &out) {
    auto &p = *a.plan;
    if (const auto ms = p.watch->take(); ms > 0 && ms < 1000 && ++p.weighed > 2) p.cost = p.cost > 0 ? p.cost * .8 + ms * .2 : ms;
    const bool timed = !p.watch->busy() && p.runs++ % 8 == 0;
    if (timed) p.watch->start();
    const float now[4]{float(t)};
    m_gpu.change(p.time.Get(), now, sizeof now);
    for (auto step : p.main) {
        if (step.in.size() >= 4 && !step.in[0]) {
            step.in[0] = a.tiny.in.Get();
            step.in[1] = b.tiny.in.Get();
            step.in[2] = a.trait.in.Get();
            step.in[3] = b.trait.in.Get();
        }
        run(step);
    }
    m_gpu.run({"rife-merge", {frameA.in.Get(), frameB.in.Get(), p.flow[p.last].in.Get(), p.mask[p.last].in.Get()}, {out.out.Get()}, {p.reduce.Get()}, groups(out.w), groups(out.h), 1});
    if (timed) p.watch->stop();
}

double Rife::cost(QSize inner) const {
    const auto found = m_plans.find({inner.width(), inner.height()});
    return found == m_plans.end() ? 0 : found->second->cost;
}
QByteArray Rife::flow(QSize inner) const {
    const auto &p = *m_plans.at({inner.width(), inner.height()});
    return m_gpu.read(p.flow[p.last].it.Get(), 16);
}
QByteArray Rife::mask(QSize inner) const {
    const auto &p = *m_plans.at({inner.width(), inner.height()});
    return m_gpu.read(p.mask[p.last].it.Get(), 4);
}
