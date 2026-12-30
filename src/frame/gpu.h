#pragma once
// 画质增强用的显卡小工具：自己的一块 D3D11 设备，和界面那块分开，算得再重也不会卡住界面。只在 Windows 上有
#include <QByteArray>
#include <QString>
#include <d3d11_4.h>
#include <initializer_list>
#include <map>
#include <memory>
#include <wrl/client.h>

template <class T> using Com = Microsoft::WRL::ComPtr<T>;

struct Picture {
    Com<ID3D11Texture2D> it;
    Com<ID3D11ShaderResourceView> in;
    Com<ID3D11UnorderedAccessView> out;
    int w = 0, h = 0;
    explicit operator bool() const { return it != nullptr; }
};
struct Store {
    Com<ID3D11Buffer> it;
    Com<ID3D11ShaderResourceView> in;
    Com<ID3D11UnorderedAccessView> out;
};

class Gpu {
public:
    // like：界面用的设备，新设备开在同一块显卡上。开不了（系统太老）返回空
    static std::unique_ptr<Gpu> open(ID3D11Device *like = nullptr);
    ID3D11Device5 *device() const { return m_device.Get(); }
    ID3D11DeviceContext4 *context() const { return m_context.Get(); }
    // 任何一步失败都会记下来，做完一轮看一次就行
    bool good() const { return m_good && SUCCEEDED(m_device->GetDeviceRemovedReason()); }
    void fail(const char *what);
    QString name() const { return m_name; }
    bool nvidia() const { return m_vendor == 0x10de; }
    // 有没有 RTX 视频超分：型号名字可以被改，所以也看设备编号
    static bool rtx(quint32 vendor, quint32 model, const QString &name);
    bool rtx() const { return rtx(m_vendor, m_model, m_name); }

    enum Kind { Inner, Shared, Target };
    Picture picture(int w, int h, DXGI_FORMAT format, Kind kind = Inner);
    Store store(quint32 count, DXGI_FORMAT format, const void *data = nullptr);
    Com<ID3D11Buffer> constants(const void *data, size_t bytes, bool changing = false);
    void change(ID3D11Buffer *buffer, const void *data, size_t bytes);
    ID3D11ComputeShader *shader(const char *name);

    struct Job {
        const char *shader = nullptr;
        std::initializer_list<ID3D11ShaderResourceView *> in;
        std::initializer_list<ID3D11UnorderedAccessView *> out;
        std::initializer_list<ID3D11Buffer *> fixed;
        quint32 x = 1, y = 1, z = 1;
    };
    void run(const Job &job);
    void run(ID3D11ComputeShader *shader, ID3D11ShaderResourceView *const *in, int ins, ID3D11UnorderedAccessView *const *out, int outs, ID3D11Buffer *const *fixed, int fixes, quint32 x, quint32 y, quint32 z);
    // 读回来，只给测试和缩略图用
    QByteArray read(ID3D11Buffer *buffer);
    QByteArray read(ID3D11Texture2D *texture, int bytesPerPixel);
    // 等前面交出去的都算完
    void settle();

private:
    Com<ID3D11Device5> m_device;
    Com<ID3D11DeviceContext4> m_context;
    Com<ID3D11SamplerState> m_smooth;
    // 不能用 QHash：ComPtr 的取地址会把自己清空
    std::map<QByteArray, Com<ID3D11ComputeShader>> m_shaders;
    QString m_name;
    quint32 m_vendor = 0, m_model = 0;
    bool m_good = true;
};

// 显卡自己打的时间戳：量一段计算真正花了多久，不含排队
class Stopwatch {
public:
    explicit Stopwatch(Gpu &gpu);
    void start();
    void stop();
    // 上一次的结果，毫秒；还没出来返回 -1
    double take();
    bool busy() const { return m_state != 0; }

private:
    Gpu &m_gpu;
    Com<ID3D11Query> m_whole, m_from, m_to;
    int m_state = 0;
};

inline quint32 groups(int size, int each = 8) { return quint32((size + each - 1) / each); }
