#include "cornercut.h"

#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>

class CutMaterial;
class CutShader : public QSGMaterialShader {
public:
    CutShader() {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/cornercut.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/cornercut.frag.qsb"));
        setFlag(UpdatesGraphicsPipelineState);
    }
    bool updateUniformData(RenderState &state, QSGMaterial *now, QSGMaterial *before) override;
    // 底下已经画好的颜色和透明度都乘上这里给的透明度：圆角外面乘 0，就擦没了
    bool updateGraphicsPipelineState(RenderState &, GraphicsPipelineState *pipe, QSGMaterial *, QSGMaterial *) override {
        pipe->blendEnable = true;
        pipe->srcColor = GraphicsPipelineState::Zero;
        pipe->dstColor = GraphicsPipelineState::SrcAlpha;
        return true;
    }
};

class CutMaterial : public QSGMaterial {
public:
    CutMaterial() { setFlag(Blending); setFlag(NoBatching); }
    QSGMaterialType *type() const override { static QSGMaterialType type; return &type; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new CutShader; }
    int compare(const QSGMaterial *other) const override { return radius < static_cast<const CutMaterial *>(other)->radius ? -1 : radius > static_cast<const CutMaterial *>(other)->radius; }
    float radius = 0;
};

bool CutShader::updateUniformData(RenderState &state, QSGMaterial *now, QSGMaterial *before) {
    auto *data = state.uniformData();
    bool changed = false;
    if (state.isMatrixDirty()) {
        const auto matrix = state.combinedMatrix();
        memcpy(data->data(), matrix.constData(), 64);
        changed = true;
    }
    if (!before || now->compare(before)) {
        memcpy(data->data() + 64, &static_cast<CutMaterial *>(now)->radius, 4);
        changed = true;
    }
    return changed;
}

void CornerCut::setRadius(qreal radius) {
    if (qFuzzyCompare(radius + 1, m_radius + 1)) return;
    m_radius = radius;
    update();
    emit radiusChanged();
}

void CornerCut::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    update();
}

QSGNode *CornerCut::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    if (m_radius <= 0 || width() < m_radius * 2 || height() < m_radius * 2) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        auto *shape = new QSGGeometry(QSGGeometry::defaultAttributes_TexturedPoint2D(), 16, 24);
        shape->setDrawingMode(QSGGeometry::DrawTriangles);
        auto *order = shape->indexDataAsUShort();
        for (int corner = 0; corner < 4; ++corner)
            for (const int at : {0, 1, 2, 2, 1, 3}) *order++ = quint16(corner * 4 + at);
        node->setGeometry(shape);
        node->setMaterial(new CutMaterial);
        node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial);
    }
    // 贴图坐标是离窗口角尖有多远。往外多盖一点，边上不会漏半个像素
    const float r = float(m_radius), over = 1;
    auto *point = node->geometry()->vertexDataAsTexturedPoint2D();
    for (int corner = 0; corner < 4; ++corner)
        for (int at = 0; at < 4; ++at) {
            const float u = at & 1 ? r : -over, v = at & 2 ? r : -over;
            (point++)->set(corner & 1 ? float(width()) - u : u, corner & 2 ? float(height()) - v : v, u, v);
        }
    static_cast<CutMaterial *>(node->material())->radius = r;
    node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);
    return node;
}
