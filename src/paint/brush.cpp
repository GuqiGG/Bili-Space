#include "brush.h"
#include "icon.h"

#include <QMutex>
#include <QPainter>
#include <QQuickWindow>
#include <QSGMaterialShader>
#include <QSGRendererInterface>
#include <cstring>
#include <rhi/qrhi.h>

const QSGGeometry::AttributeSet &brush::layout() {
    static const QSGGeometry::Attribute list[] = {
        QSGGeometry::Attribute::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
        QSGGeometry::Attribute::createWithAttributeType(1, 2, QSGGeometry::FloatType, QSGGeometry::TexCoordAttribute),
        QSGGeometry::Attribute::createWithAttributeType(2, 2, QSGGeometry::FloatType, QSGGeometry::TexCoord1Attribute),
        QSGGeometry::Attribute::createWithAttributeType(3, 4, QSGGeometry::FloatType, QSGGeometry::TexCoord2Attribute),
        QSGGeometry::Attribute::createWithAttributeType(4, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        QSGGeometry::Attribute::createWithAttributeType(5, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        QSGGeometry::Attribute::createWithAttributeType(6, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
    };
    static const QSGGeometry::AttributeSet set{7, sizeof(Dab), list};
    return set;
}

class BrushShader : public QSGMaterialShader {
public:
    BrushShader() {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/paint.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/BiliSpace/shaders/paint.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *, QSGMaterial *) override {
        auto *data = state.uniformData();
        bool changed = false;
        if (state.isMatrixDirty()) {
            const auto matrix = state.combinedMatrix();
            memcpy(data->data(), matrix.constData(), 64);
            changed = true;
        }
        if (state.isOpacityDirty()) {
            const float opacity = state.opacity();
            memcpy(data->data() + 64, &opacity, 4);
            changed = true;
        }
        return changed;
    }
    void updateSampledImage(RenderState &state, int binding, QSGTexture **texture, QSGMaterial *now, QSGMaterial *) override {
        if (binding != 1) return;
        auto *sheet = static_cast<BrushMaterial *>(now)->sheet;
        sheet->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
        *texture = sheet;
    }
};

QSGMaterialShader *BrushMaterial::createShader(QSGRendererInterface::RenderMode) const { return new BrushShader; }

// ---- 图标的大图

static QMutex gate;
static QHash<QQuickWindow *, IconSheet *> sheets;

IconSheet *IconSheet::of(QQuickWindow *window) {
    QMutexLocker lock(&gate);
    auto &sheet = sheets[window];
    if (!sheet) {
        sheet = new IconSheet;
        // 显卡换了、窗口关了，这张图就不能再用
        QObject::connect(window, &QQuickWindow::sceneGraphInvalidated, window, [window] {
            QMutexLocker lock(&gate);
            delete sheets.take(window);
        }, Qt::ConnectionType(Qt::DirectConnection | Qt::SingleShotConnection));
    }
    return sheet;
}

IconSheet::IconSheet() : m_sheet(1024, 1024, QImage::Format_RGBA8888) {
    m_sheet.fill(Qt::transparent);
    setFiltering(Linear);
    setHorizontalWrapMode(ClampToEdge);
    setVerticalWrapMode(ClampToEdge);
}

IconSheet::~IconSheet() { if (m_texture) m_texture->deleteLater(); }

QRectF IconSheet::spot(const QString &name, int pixels, float stroke) {
    const auto key = name + QLatin1Char('|') + QString::number(pixels) + QLatin1Char('|') + QString::number(stroke, 'f', 2);
    auto it = m_spots.constFind(key);
    if (it == m_spots.cend()) {
        const auto art = Icon::draw(name, pixels, stroke, margin);
        if (art.isNull()) return {};
        const QSize room = art.size() + QSize(2, 2);
        if (m_pen.x() + room.width() > m_sheet.width()) { m_pen = {0, m_pen.y() + m_row}; m_row = 0; }
        if (m_pen.y() + room.height() > m_sheet.height()) {
            // 装不下了，往下加一倍。原来的位置不变，但是比例变了，要让用到的重算
            if (m_sheet.height() >= 8192) return {};
            QImage taller(m_sheet.width(), m_sheet.height() * 2, m_sheet.format());
            taller.fill(Qt::transparent);
            for (int y = 0; y < m_sheet.height(); ++y) memcpy(taller.scanLine(y), m_sheet.constScanLine(y), size_t(m_sheet.bytesPerLine()));
            m_sheet = taller;
            if (m_texture) std::exchange(m_texture, nullptr)->deleteLater();
            Icon::again();
        }
        const QRect box(m_pen + QPoint(1, 1), art.size());
        for (int y = 0; y < art.height(); ++y) memcpy(m_sheet.scanLine(box.y() + y) + box.x() * 4, art.constScanLine(y), size_t(art.width()) * 4);
        m_pen.rx() += room.width();
        m_row = qMax(m_row, room.height());
        m_fresh << box;
        it = m_spots.insert(key, box);
    }
    const auto &box = *it;
    return {box.x() / qreal(m_sheet.width()), box.y() / qreal(m_sheet.height()), box.width() / qreal(m_sheet.width()), box.height() / qreal(m_sheet.height())};
}

void IconSheet::commitTextureOperations(QRhi *rhi, QRhiResourceUpdateBatch *updates) {
    if (!m_texture) {
        m_texture = rhi->newTexture(QRhiTexture::RGBA8, m_sheet.size());
        m_texture->create();
        m_fresh = {m_sheet.rect()};
    }
    if (m_fresh.isEmpty()) return;
    QVarLengthArray<QRhiTextureUploadEntry, 16> parts;
    for (const auto &box : std::as_const(m_fresh)) {
        QRhiTextureSubresourceUploadDescription part(m_sheet.copy(box));
        part.setDestinationTopLeft(box.topLeft());
        parts << QRhiTextureUploadEntry(0, 0, part);
    }
    QRhiTextureUploadDescription all;
    all.setEntries(parts.cbegin(), parts.cend());
    updates->uploadTexture(m_texture, all);
    m_fresh.clear();
}

// ---- 四边形

DabNode::DabNode(QQuickWindow *window) : m_shape(brush::layout(), 4, 6), m_ink(IconSheet::of(window)) {
    m_shape.setDrawingMode(QSGGeometry::DrawTriangles);
    auto *order = m_shape.indexDataAsUShort();
    for (const quint16 at : {0, 1, 2, 2, 1, 3}) *order++ = at;
    setGeometry(&m_shape);
    setMaterial(&m_ink);
}

void DabNode::lay(const QRectF &where, const QRectF &local, const Dab &look, bool fading) {
    auto *dab = static_cast<Dab *>(m_shape.vertexData());
    for (int i = 0; i < 4; ++i, ++dab) {
        *dab = look;
        const bool right = i & 1, low = i & 2;
        dab->at[0] = float(right ? where.right() : where.left());
        dab->at[1] = float(low ? where.bottom() : where.top());
        dab->local[0] = float(right ? local.right() : local.left());
        dab->local[1] = float(low ? local.bottom() : local.top());
        if (fading) dab->more[3] = low ? 1.f : 0.f;
    }
    markDirty(DirtyGeometry);
}
