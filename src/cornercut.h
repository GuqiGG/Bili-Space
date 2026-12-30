#pragma once
#include <QQuickItem>
#include <qqmlregistration.h>

// 把窗口四个角擦成透明，窗口外形就有了 macOS 那种大圆角。放在最上面，盖满整个窗口。
// 只画四个小方块，用「乘以透明度」的方式混合；不用整窗口的遮罩，那要多画一遍整个界面
class CornerCut : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)
public:
    explicit CornerCut(QQuickItem *parent = nullptr) : QQuickItem(parent) { setFlag(ItemHasContents); }
    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);

signals:
    void radiusChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;

private:
    qreal m_radius = 0;
};
