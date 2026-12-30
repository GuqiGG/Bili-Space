#pragma once
// AI 补帧：RIFE 4.25 lite，全部在显卡上算。网络在缩小的画面上找运动，补出来的帧用原尺寸的两张画面合成
#include "gpu.h"

#include <QHash>
#include <QSize>
#include <map>
#include <vector>

class Rife {
public:
    // weights：半精度权重；index：每个张量的名字、形状和位置
    Rife(Gpu &gpu, const QByteArray &weights, const QByteArray &index);
    ~Rife();
    bool good() const { return m_good; }

    struct Plan;
    // 一张真画面准备好以后的样子：缩小的画面和特征，可以和前后两张各配一次
    struct Ready {
        Picture tiny, trait;
        Plan *plan = nullptr;
    };
    std::shared_ptr<Ready> prepare(const Picture &frame, QSize inner);
    // 在两张之间的 t（0–1）处补一张，写进 out（任意尺寸）
    void between(const Ready &a, const Ready &b, double t, const Picture &frameA, const Picture &frameB, const Picture &out);
    // 这个内部尺寸补一张要多久（毫秒），没量过是 0
    double cost(QSize inner) const;
    // 测试用：直接给网络尺寸的画面，读回光流和遮罩
    QByteArray flow(QSize inner) const;
    QByteArray mask(QSize inner) const;

private:
    struct Step {
        ID3D11ComputeShader *shader;
        std::vector<ID3D11ShaderResourceView *> in;
        std::vector<ID3D11UnorderedAccessView *> out;
        std::vector<ID3D11Buffer *> fixed;
        quint32 x, y, z;
    };
    struct Weight { quint32 offset = 0, bias = 0, beta = 0; int in = 0, out = 0; bool grow = false; Com<ID3D11Buffer> quick; };
    Plan *plan(QSize inner);
    void run(const Step &step);
    Gpu &m_gpu;
    bool m_good = false;
    Store m_weights;
    QHash<QString, Weight> m_layers;
    std::map<std::pair<int, int>, std::unique_ptr<Plan>> m_plans;
};
