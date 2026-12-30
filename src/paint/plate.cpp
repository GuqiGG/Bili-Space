#include "plate.h"
#include "brush.h"

#include <QtQuick/private/qquickanchors_p.h>
#include <QtQuick/private/qquickitem_p.h>

Plate::Plate(QQuickItem *parent) : QQuickItem(parent) { setFlag(ItemHasContents); }

void Plate::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    if (now.size() != before.size()) update();
}

QSGNode *Plate::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    // 全透明的不用画。鼠标放上去才显色的底板占了一大半
    if (width() <= 0 || height() <= 0 || (m_color.alpha() == 0 && (m_border <= 0 || m_edge.alpha() == 0))) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<DabNode *>(old);
    if (!node) node = new DabNode(window());
    Dab look{};
    const qreal w = width() / 2, h = height() / 2;
    look.half[0] = float(w);
    look.half[1] = float(h);
    for (int i = 0; i < 4; ++i) look.radii[i] = float(corner(i));
    brush::pack(look.fill, m_color);
    brush::pack(look.stroke, m_edge);
    look.more[0] = brush::Box;
    look.more[1] = float(m_border);
    look.more[2] = m_plain ? 2.f : 2.8284271f;
    look.more[3] = 1;
    node->lay({0, 0, width(), height()}, {-w, -h, width(), height()}, look, m_fading);
    return node;
}

Shade::Shade(QQuickItem *parent) : QQuickItem(parent) { setFlag(ItemHasContents); }

void Shade::componentComplete() {
    // 没说放哪儿就铺满上级
    if (auto *up = parentItem(); up && !QQuickItemPrivate::get(this)->widthValid() && !QQuickItemPrivate::get(this)->_anchors) QQuickItemPrivate::get(this)->anchors()->setFill(up);
    QQuickItem::componentComplete();
}

void Shade::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    if (now.size() != before.size()) update();
}

QSGNode *Shade::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    if (width() <= 0 || height() <= 0 || m_color.alpha() == 0) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<DabNode *>(old);
    if (!node) node = new DabNode(window());
    // 这几个比例是拿 Qt 自带的 RectangularShadow 拍图反推的，平均差 0.5/255
    const qreal reach = qMax(.5, m_blur * 2.1), in = m_blur * .82, w = width() / 2 + m_spread, h = height() / 2 + m_spread;
    Dab look{};
    look.half[0] = float(w - in);
    look.half[1] = float(h - in);
    look.radii[0] = float(qMax(0., qMin(radius() + m_spread, qMin(w, h)) - m_blur * .8));
    brush::pack(look.fill, m_color);
    look.more[0] = brush::Shadow;
    look.more[1] = float(reach);
    look.more[3] = 1;
    const qreal out = qMax(1., reach - in);
    node->lay({m_offset.x() - m_spread - out, m_offset.y() - m_spread - out, (w + out) * 2, (h + out) * 2}, {-w - out, -h - out, (w + out) * 2, (h + out) * 2}, look);
    return node;
}
