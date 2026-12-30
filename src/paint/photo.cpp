#include "photo.h"
#include "look.h"
#include "../api.h"

#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QScreen>
#include <QVariantAnimation>
#include <QtQuick/private/qquickimage_p_p.h>
#include <cstring>
#include <memory>

struct Spot { float at[2], spot[2], half[2], radii[4], crop[4]; };

class PhotoShader : public QSGMaterialShader {
public:
    PhotoShader() {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/photo.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/photo.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *, QSGMaterial *) override {
        auto *data = state.uniformData();
        bool changed = false;
        if (state.isMatrixDirty()) { const auto matrix = state.combinedMatrix(); memcpy(data->data(), matrix.constData(), 64); changed = true; }
        if (state.isOpacityDirty()) { const float opacity = state.opacity(); memcpy(data->data() + 64, &opacity, 4); changed = true; }
        return changed;
    }
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture, QSGMaterial *now, QSGMaterial *before) override;
};

class PhotoMaterial : public QSGMaterial {
public:
    PhotoMaterial() { setFlag(Blending); }
    QSGMaterialType *type() const override { static QSGMaterialType type; return &type; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new PhotoShader; }
    int compare(const QSGMaterial *other) const override {
        const auto a = texture->comparisonKey(), b = static_cast<const PhotoMaterial *>(other)->texture->comparisonKey();
        return a == b ? 0 : a < b ? -1 : 1;
    }
    QSGTexture *texture = nullptr;
};

void PhotoShader::updateSampledImage(RenderState &state, int binding, QSGTexture **texture, QSGMaterial *now, QSGMaterial *) {
    if (binding != 1) return;
    auto *art = static_cast<PhotoMaterial *>(now)->texture;
    art->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
    *texture = art;
}

class PhotoNode : public QSGGeometryNode {
public:
    PhotoNode() : shape(layout(), 4, 6) {
        shape.setDrawingMode(QSGGeometry::DrawTriangles);
        auto *order = shape.indexDataAsUShort();
        for (const quint16 at : {0, 1, 2, 2, 1, 3}) *order++ = at;
        setGeometry(&shape);
        setMaterial(&ink);
    }
    static const QSGGeometry::AttributeSet &layout() {
        static const QSGGeometry::Attribute list[] = {
            QSGGeometry::Attribute::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
            QSGGeometry::Attribute::createWithAttributeType(1, 2, QSGGeometry::FloatType, QSGGeometry::TexCoordAttribute),
            QSGGeometry::Attribute::createWithAttributeType(2, 2, QSGGeometry::FloatType, QSGGeometry::TexCoord1Attribute),
            QSGGeometry::Attribute::createWithAttributeType(3, 4, QSGGeometry::FloatType, QSGGeometry::TexCoord2Attribute),
            QSGGeometry::Attribute::createWithAttributeType(4, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        };
        static const QSGGeometry::AttributeSet set{5, sizeof(Spot), list};
        return set;
    }
    QSGGeometry shape;
    PhotoMaterial ink;
    // 自己的一块显存。不用 Qt 的公共大图：那里面的图不能逐级缩小，新开一张大图时还会卡一下
    std::unique_ptr<QSGTexture> art;
    qint64 key = 0;
};

Photo::Photo(QQuickItem *parent) : QQuickImage(parent) {
    setAsynchronous(true);
    setMipmap(true);
    // 换尺寸的时候旧的先留着，新的下好了直接换上，不闪
    setRetainWhileLoading(true);
    connect(this, &QQuickImageBase::statusChanged, this, &Photo::arrived);
    connect(Look::self, &Look::sizingChanged, this, [this] { if (!Look::self->sizing) want(); });
}

Photo::~Photo() = default;

void Photo::componentComplete() {
    QQuickImage::componentComplete();
    want();
}

QString Photo::wanted() const {
    if (m_address.isEmpty() || width() <= 0 || height() <= 0) return {};
    if (m_full) return m_address;
    // 大小取整到 32 像素一档，窗口缩放时不会反复重新下载
    const qreal dpr = window() && window()->screen() ? window()->screen()->devicePixelRatio() : 1;
    const int w = qCeil(width() * dpr / 32) * 32;
    return Api::thumb(m_address, w, qRound(w * height() / width()));
}

void Photo::want() {
    if (!isComponentComplete()) return;
    if (m_about == m_address && !source().isEmpty() && Look::self->sizing) return;
    const auto next = wanted();
    // 换了一张图：旧的不能留着
    if (m_about != m_address) { setSource({}); m_about = m_address; }
    setSource(QUrl(next));
}

void Photo::setAddress(const QString &to) {
    if (m_address == to) return;
    m_address = to;
    want();
    emit addressChanged();
    emit settled();
}

void Photo::arrived() {
    const bool now = ready();
    if (now != m_was) {
        m_was = now;
        slide(m_shown, now ? 1 : 0, m_fade, true, m_fading);
    }
    emit settled();
}

void Photo::pixmapChange() {
    QQuickImage::pixmapChange();
    // 大小由用的人定，不跟着图走
    setImplicitSize(0, 0);
}

void Photo::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickImage::geometryChange(now, before);
    setImplicitSize(0, 0);
    if (now.size() != before.size()) { want(); update(); }
}

void Photo::itemChange(ItemChange change, const ItemChangeData &value) {
    QQuickImage::itemChange(change, value);
    if (change == ItemDevicePixelRatioHasChanged || (change == ItemSceneChange && value.window)) want();
}

void Photo::slide(qreal &value, qreal to, int time, bool quick, QPointer<QVariantAnimation> &with) {
    if (with) with->stop();
    if (time <= 0 || Look::self->still || !window() || !isVisible()) { value = to; update(); return; }
    auto *run = new QVariantAnimation(this);
    with = run;
    run->setStartValue(value);
    run->setEndValue(to);
    run->setDuration(time);
    QEasingCurve curve(QEasingCurve::BezierSpline);
    if (quick) curve.addCubicBezierSegment({.2, .8}, {.2, 1}, {1, 1}); else curve.addCubicBezierSegment({.32, .72}, {0, 1}, {1, 1});
    run->setEasingCurve(curve);
    connect(run, &QVariantAnimation::valueChanged, this, [this, &value](const QVariant &now) { value = now.toReal(); update(); });
    run->start(QAbstractAnimation::DeleteWhenStopped);
}

void Photo::setZoom(qreal to) {
    if (m_zoom == to) return;
    m_zoom = to;
    slide(m_zoomed, to, isComponentComplete() ? 240 : 0, false, m_growing);
    emit looked();
}

QSGNode *Photo::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    auto *mine = static_cast<QQuickImagePrivate *>(QQuickItemPrivate::get(this));
    auto *factory = mine->currentPix->textureFactory();
    mine->pixmapChanged = false;
    if (!factory || m_covered || width() <= 0 || height() <= 0 || m_shown <= 0) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<PhotoNode *>(old);
    if (!node) node = new PhotoNode;
    if (const auto image = factory->image(); image.cacheKey() != node->key || !node->art) {
        node->key = image.cacheKey();
        node->art.reset(window()->createTextureFromImage(image, QQuickWindow::TextureHasMipmaps));
        if (!node->art) { delete node; return nullptr; }
    }
    auto *texture = node->art.get();
    texture->setFiltering(QSGTexture::Linear);
    texture->setMipmapFiltering(QSGTexture::Linear);
    texture->setHorizontalWrapMode(QSGTexture::ClampToEdge);
    texture->setVerticalWrapMode(QSGTexture::ClampToEdge);
    if (node->ink.texture != texture) { node->ink.texture = texture; node->markDirty(QSGNode::DirtyMaterial); }

    const qreal w = width(), h = height(), shape = w / h;
    const QSizeF size = texture->textureSize();
    const qreal art = size.height() > 0 ? size.width() / size.height() : shape;
    // 显示出来的部分占原图宽高的几分之几
    const qreal part[2] = {(art > shape ? shape / art : 1) / m_zoomed, (art > shape ? 1 : art / shape) / m_zoomed};
    const QRectF box = texture->normalizedTextureSubRect();
    auto *tile = static_cast<Spot *>(node->shape.vertexData());
    for (int i = 0; i < 4; ++i, ++tile) {
        const qreal x = i & 1, y = i >> 1;
        tile->at[0] = float(x * w); tile->at[1] = float(y * h);
        tile->spot[0] = float((x - .5) * w); tile->spot[1] = float((y - .5) * h);
        tile->half[0] = float(w / 2); tile->half[1] = float(h / 2);
        for (int n = 0; n < 4; ++n) tile->radii[n] = float(corner(n));
        tile->crop[0] = float(box.x() + ((x - .5) * part[0] + .5) * box.width());
        tile->crop[1] = float(box.y() + ((y - .5) * part[1] + .5) * box.height());
        tile->crop[2] = m_circle ? 0 : m_plain ? 2 : 2.8284271f;
        tile->crop[3] = float(m_shown);
    }
    node->markDirty(QSGNode::DirtyGeometry);
    return node;
}
