#pragma once
#include <QColor>
#include <QImage>
#include <QQuickItem>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGTexture>
#include <memory>

class QRhiTexture;

// 界面最底下的画笔。圆角色块、阴影、图标都是一个四边形，样子写在顶点里、材质是同一个，
// Qt 就能把挨着的几十上百个并成一次绘制，不用每个都单独交给显卡
struct Dab {
    float at[2], local[2], half[2], radii[4];
    quint8 fill[4], stroke[4];
    float more[4];
};
static_assert(sizeof(Dab) == 64);

namespace brush {
enum Kind { Box, Shadow, Mask };
const QSGGeometry::AttributeSet &layout();
inline void pack(quint8 *to, const QColor &color) {
    const auto c = color.toRgb();
    to[0] = quint8(c.red()); to[1] = quint8(c.green()); to[2] = quint8(c.blue()); to[3] = quint8(c.alpha());
}
}

// 所有图标画在一张大图里，一个窗口一张。红色通道是线条，绿色通道是里面
class IconSheet : public QSGTexture {
public:
    static IconSheet *of(QQuickWindow *window);
    ~IconSheet() override;
    // 名字、像素大小、线条粗细 → 在大图里的位置（0 到 1）。没有就现画
    QRectF spot(const QString &name, int pixels, float stroke);
    // 四边留的空，占图标大小的几分之几。线条会画到框外面一点
    static constexpr float margin = .125f;

    qint64 comparisonKey() const override { return qint64(this); }
    QSize textureSize() const override { return m_sheet.size(); }
    bool hasAlphaChannel() const override { return true; }
    bool hasMipmaps() const override { return false; }
    QRhiTexture *rhiTexture() const override { return m_texture; }
    void commitTextureOperations(QRhi *rhi, QRhiResourceUpdateBatch *updates) override;

private:
    IconSheet();
    QImage m_sheet;
    QHash<QString, QRect> m_spots;
    QList<QRect> m_fresh;
    QPoint m_pen;
    int m_row = 0;
    QRhiTexture *m_texture = nullptr;
};

class BrushMaterial : public QSGMaterial {
public:
    explicit BrushMaterial(IconSheet *sheet) : sheet(sheet) { setFlag(Blending); }
    QSGMaterialType *type() const override { static QSGMaterialType type; return &type; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override {
        const auto *that = static_cast<const BrushMaterial *>(other);
        return sheet == that->sheet ? 0 : sheet < that->sheet ? -1 : 1;
    }
    IconSheet *sheet;
};

// 一个四边形
class DabNode : public QSGGeometryNode {
public:
    explicit DabNode(QQuickWindow *window);
    // 四个角的位置，左上右下；local 是对应的 local 坐标
    void lay(const QRectF &where, const QRectF &local, const Dab &look, bool fading = false);
private:
    QSGGeometry m_shape;
    BrushMaterial m_ink;
};
