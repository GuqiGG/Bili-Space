#include "gpu.h"

#include <QDebug>
#include <QFile>
#include <dxgi1_2.h>

std::unique_ptr<Gpu> Gpu::open(ID3D11Device *like) {
    std::unique_ptr<Gpu> self(new Gpu);
    Com<IDXGIAdapter> adapter;
    if (like) {
        Com<IDXGIDevice> face;
        if (SUCCEEDED(like->QueryInterface(IID_PPV_ARGS(&face)))) face->GetAdapter(&adapter);
    }
    Com<ID3D11Device> device;
    Com<ID3D11DeviceContext> context;
    const D3D_FEATURE_LEVEL wanted[]{D3D_FEATURE_LEVEL_11_1, D3D_FEATURE_LEVEL_11_0};
    if (FAILED(D3D11CreateDevice(adapter.Get(), adapter ? D3D_DRIVER_TYPE_UNKNOWN : D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_VIDEO_SUPPORT, wanted, 2, D3D11_SDK_VERSION, &device, nullptr, &context))) return nullptr;
    if (FAILED(device.As(&self->m_device)) || FAILED(context.As(&self->m_context))) return nullptr;
    Com<IDXGIDevice> face;
    if (SUCCEEDED(device.As(&face))) {
        // 界面要画的排在前面，这边让着它
        face->SetGPUThreadPriority(-7);
        face->GetAdapter(&adapter);
        DXGI_ADAPTER_DESC about{};
        if (adapter && SUCCEEDED(adapter->GetDesc(&about))) {
            self->m_name = QString::fromWCharArray(about.Description);
            self->m_vendor = about.VendorId;
            self->m_model = about.DeviceId;
        }
    }
    D3D11_SAMPLER_DESC smooth{};
    smooth.Filter = D3D11_FILTER_MIN_MAG_LINEAR_MIP_POINT;
    smooth.AddressU = smooth.AddressV = smooth.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
    smooth.MaxLOD = D3D11_FLOAT32_MAX;
    if (FAILED(device->CreateSamplerState(&smooth, &self->m_smooth))) return nullptr;
    return self;
}

bool Gpu::rtx(quint32 vendor, quint32 model, const QString &name) {
    // 0x1E00–0x1F7F 是 RTX 20 系，0x2200 以后是 30、40、50 系；中间是 GTX 16 系，没有
    return vendor == 0x10de && (name.contains("RTX") || (model >= 0x1e00 && model < 0x1f80) || (model >= 0x2200 && model < 0x3000));
}

void Gpu::fail(const char *what) {
    if (m_good) qWarning("画质增强停了：%s", what);
    m_good = false;
}

Picture Gpu::picture(int w, int h, DXGI_FORMAT format, Kind kind) {
    Picture out;
    out.w = w;
    out.h = h;
    D3D11_TEXTURE2D_DESC shape{};
    shape.Width = UINT(w);
    shape.Height = UINT(h);
    shape.MipLevels = shape.ArraySize = shape.SampleDesc.Count = 1;
    shape.Format = format;
    shape.BindFlags = D3D11_BIND_SHADER_RESOURCE | (kind == Target ? D3D11_BIND_RENDER_TARGET : D3D11_BIND_UNORDERED_ACCESS);
    // 共享的还要能当视频处理器的输出
    if (kind == Shared) {
        shape.BindFlags |= D3D11_BIND_RENDER_TARGET;
        shape.MiscFlags = D3D11_RESOURCE_MISC_SHARED_NTHANDLE | D3D11_RESOURCE_MISC_SHARED;
    }
    if (FAILED(m_device->CreateTexture2D(&shape, nullptr, &out.it))) {
        fail("显存不够，开不出贴图");
        return {};
    }
    bool ok = SUCCEEDED(m_device->CreateShaderResourceView(out.it.Get(), nullptr, &out.in));
    if (kind != Target) ok = SUCCEEDED(m_device->CreateUnorderedAccessView(out.it.Get(), nullptr, &out.out)) && ok;
    if (!ok) fail("贴图不能用来计算");
    return out;
}

static UINT sizeOf(DXGI_FORMAT format) {
    switch (format) {
    case DXGI_FORMAT_R32G32B32A32_FLOAT: return 16;
    case DXGI_FORMAT_R16G16B16A16_FLOAT: return 8;
    default: return 4;
    }
}

Store Gpu::store(quint32 count, DXGI_FORMAT format, const void *data) {
    Store out;
    D3D11_BUFFER_DESC shape{};
    shape.ByteWidth = qMax(16u, count * sizeOf(format));
    shape.Usage = data ? D3D11_USAGE_IMMUTABLE : D3D11_USAGE_DEFAULT;
    shape.BindFlags = D3D11_BIND_SHADER_RESOURCE | (data ? 0 : D3D11_BIND_UNORDERED_ACCESS);
    const D3D11_SUBRESOURCE_DATA first{data, 0, 0};
    if (FAILED(m_device->CreateBuffer(&shape, data ? &first : nullptr, &out.it))) {
        fail("显存不够，开不出缓冲区");
        return {};
    }
    D3D11_SHADER_RESOURCE_VIEW_DESC in{};
    in.Format = format;
    in.ViewDimension = D3D11_SRV_DIMENSION_BUFFER;
    in.Buffer.NumElements = count;
    bool ok = SUCCEEDED(m_device->CreateShaderResourceView(out.it.Get(), &in, &out.in));
    if (!data) {
        D3D11_UNORDERED_ACCESS_VIEW_DESC to{};
        to.Format = format;
        to.ViewDimension = D3D11_UAV_DIMENSION_BUFFER;
        to.Buffer.NumElements = count;
        ok = SUCCEEDED(m_device->CreateUnorderedAccessView(out.it.Get(), &to, &out.out)) && ok;
    }
    if (!ok) fail("缓冲区不能用来计算");
    return out;
}

Com<ID3D11Buffer> Gpu::constants(const void *data, size_t bytes, bool changing) {
    D3D11_BUFFER_DESC shape{};
    shape.ByteWidth = UINT((bytes + 15) / 16 * 16);
    shape.Usage = changing ? D3D11_USAGE_DYNAMIC : D3D11_USAGE_IMMUTABLE;
    shape.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
    shape.CPUAccessFlags = changing ? D3D11_CPU_ACCESS_WRITE : 0;
    QByteArray padded(reinterpret_cast<const char *>(data), qsizetype(bytes));
    padded.resize(qsizetype(shape.ByteWidth), '\0');
    const D3D11_SUBRESOURCE_DATA first{padded.constData(), 0, 0};
    Com<ID3D11Buffer> out;
    if (FAILED(m_device->CreateBuffer(&shape, &first, &out))) fail("开不出常量区");
    return out;
}

void Gpu::change(ID3D11Buffer *buffer, const void *data, size_t bytes) {
    D3D11_MAPPED_SUBRESOURCE where{};
    if (!buffer || FAILED(m_context->Map(buffer, 0, D3D11_MAP_WRITE_DISCARD, 0, &where))) return fail("写不进常量区");
    memcpy(where.pData, data, bytes);
    m_context->Unmap(buffer, 0);
}

ID3D11ComputeShader *Gpu::shader(const char *name) {
    const auto found = m_shaders.find(name);
    if (found != m_shaders.end()) return found->second.Get();
    Com<ID3D11ComputeShader> made;
    QFile file(QStringLiteral(":/frame/%1.cso").arg(QLatin1String(name)));
    if (file.open(QIODevice::ReadOnly)) {
        const auto code = file.readAll();
        m_device->CreateComputeShader(code.constData(), SIZE_T(code.size()), nullptr, &made);
    }
    if (!made) {
        qWarning("没有着色器 %s", name);
        fail("着色器加载不了");
    }
    m_shaders[name] = made;
    return made.Get();
}

void Gpu::run(ID3D11ComputeShader *shader, ID3D11ShaderResourceView *const *in, int ins, ID3D11UnorderedAccessView *const *out, int outs, ID3D11Buffer *const *fixed, int fixes, quint32 x, quint32 y, quint32 z) {
    if (!shader || !m_good) return;
    static ID3D11ShaderResourceView *const noIn[32]{};
    static ID3D11UnorderedAccessView *const noOut[8]{};
    m_context->CSSetShader(shader, nullptr, 0);
    m_context->CSSetSamplers(0, 1, m_smooth.GetAddressOf());
    m_context->CSSetConstantBuffers(0, UINT(fixes), fixed);
    m_context->CSSetUnorderedAccessViews(0, UINT(outs), out, nullptr);
    m_context->CSSetShaderResources(0, UINT(ins), in);
    m_context->Dispatch(x, y, z);
    // 刚写完的下一步就要读，先松开
    m_context->CSSetShaderResources(0, UINT(ins), noIn);
    m_context->CSSetUnorderedAccessViews(0, UINT(outs), noOut, nullptr);
}

void Gpu::run(const Job &job) {
    run(shader(job.shader), job.in.begin(), int(job.in.size()), job.out.begin(), int(job.out.size()), job.fixed.begin(), int(job.fixed.size()), job.x, job.y, job.z);
}

QByteArray Gpu::read(ID3D11Buffer *buffer) {
    D3D11_BUFFER_DESC shape{};
    buffer->GetDesc(&shape);
    shape.Usage = D3D11_USAGE_STAGING;
    shape.BindFlags = shape.MiscFlags = 0;
    shape.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    Com<ID3D11Buffer> copy;
    D3D11_MAPPED_SUBRESOURCE where{};
    if (FAILED(m_device->CreateBuffer(&shape, nullptr, &copy))) return {};
    m_context->CopyResource(copy.Get(), buffer);
    if (FAILED(m_context->Map(copy.Get(), 0, D3D11_MAP_READ, 0, &where))) return {};
    const QByteArray out(static_cast<const char *>(where.pData), qsizetype(shape.ByteWidth));
    m_context->Unmap(copy.Get(), 0);
    return out;
}

QByteArray Gpu::read(ID3D11Texture2D *texture, int bytesPerPixel) {
    D3D11_TEXTURE2D_DESC shape{};
    texture->GetDesc(&shape);
    shape.Usage = D3D11_USAGE_STAGING;
    shape.BindFlags = shape.MiscFlags = 0;
    shape.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    Com<ID3D11Texture2D> copy;
    D3D11_MAPPED_SUBRESOURCE where{};
    if (FAILED(m_device->CreateTexture2D(&shape, nullptr, &copy))) return {};
    m_context->CopyResource(copy.Get(), texture);
    if (FAILED(m_context->Map(copy.Get(), 0, D3D11_MAP_READ, 0, &where))) return {};
    const qsizetype line = qsizetype(shape.Width) * bytesPerPixel;
    QByteArray out(line * qsizetype(shape.Height), Qt::Uninitialized);
    for (UINT y = 0; y < shape.Height; ++y) memcpy(out.data() + line * y, static_cast<const char *>(where.pData) + size_t(where.RowPitch) * y, size_t(line));
    m_context->Unmap(copy.Get(), 0);
    return out;
}

void Gpu::settle() {
    const D3D11_QUERY_DESC ask{D3D11_QUERY_EVENT, 0};
    Com<ID3D11Query> done;
    if (FAILED(m_device->CreateQuery(&ask, &done))) return;
    m_context->End(done.Get());
    m_context->Flush();
    BOOL yes = FALSE;
    while (m_context->GetData(done.Get(), &yes, sizeof yes, 0) == S_FALSE) Sleep(0);
}

Stopwatch::Stopwatch(Gpu &gpu) : m_gpu(gpu) {
    const D3D11_QUERY_DESC whole{D3D11_QUERY_TIMESTAMP_DISJOINT, 0}, mark{D3D11_QUERY_TIMESTAMP, 0};
    if (FAILED(gpu.device()->CreateQuery(&whole, &m_whole)) || FAILED(gpu.device()->CreateQuery(&mark, &m_from)) || FAILED(gpu.device()->CreateQuery(&mark, &m_to))) gpu.fail("开不出计时器");
}

void Stopwatch::start() {
    if (m_state) return;
    m_gpu.context()->Begin(m_whole.Get());
    m_gpu.context()->End(m_from.Get());
    m_state = 1;
}

void Stopwatch::stop() {
    if (m_state != 1) return;
    m_gpu.context()->End(m_to.Get());
    m_gpu.context()->End(m_whole.Get());
    m_state = 2;
}

double Stopwatch::take() {
    if (m_state != 2) return -1;
    D3D11_QUERY_DATA_TIMESTAMP_DISJOINT whole{};
    UINT64 from = 0, to = 0;
    const auto ready = [this](ID3D11Query *query, void *into, UINT size) { return m_gpu.context()->GetData(query, into, size, D3D11_ASYNC_GETDATA_DONOTFLUSH) == S_OK; };
    if (!ready(m_whole.Get(), &whole, sizeof whole) || !ready(m_from.Get(), &from, sizeof from) || !ready(m_to.Get(), &to, sizeof to)) return -1;
    m_state = 0;
    return whole.Disjoint || !whole.Frequency ? -1 : double(to - from) * 1000 / double(whole.Frequency);
}
