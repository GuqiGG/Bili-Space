#pragma once
#include <QPointer>
#include <QtQuick/private/qquickimage_p.h>
#include <qqmlregistration.h>

class QVariantAnimation;

// 网上的图：裁切铺满、圆角、下载好以后淡入。address 填接口给的地址，按显示大小自动要小图。
// 界面里用的是 Picture.qml，它在这上面加了会动的图
class Photo : public QQuickImage {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString address READ address WRITE setAddress NOTIFY addressChanged FINAL)
    // 不要小图，要原图
    Q_PROPERTY(bool full READ full WRITE setFull NOTIFY looked FINAL)
    Q_PROPERTY(bool circle READ circle WRITE setCircle NOTIFY looked FINAL)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged FINAL)
    Q_PROPERTY(bool plain READ plain WRITE setPlain NOTIFY looked FINAL)
    Q_PROPERTY(qreal topLeft READ topLeft WRITE setTopLeft NOTIFY looked FINAL)
    Q_PROPERTY(qreal topRight READ topRight WRITE setTopRight NOTIFY looked FINAL)
    Q_PROPERTY(qreal bottomRight READ bottomRight WRITE setBottomRight NOTIFY looked FINAL)
    Q_PROPERTY(qreal bottomLeft READ bottomLeft WRITE setBottomLeft NOTIFY looked FINAL)
    // 淡入多少毫秒
    Q_PROPERTY(int fade MEMBER m_fade FINAL)
    // 只放大里面的图，边框不动
    Q_PROPERTY(qreal zoom READ zoom WRITE setZoom NOTIFY looked FINAL)
    Q_PROPERTY(bool ready READ ready NOTIFY settled FINAL)
    Q_PROPERTY(bool broken READ broken NOTIFY settled FINAL)
    // 右键菜单认它
    Q_PROPERTY(QString artwork READ artwork NOTIFY settled FINAL)
    Q_PROPERTY(bool moves READ moves NOTIFY settled FINAL)
    // 会动的图自己在画，这张先不画
    Q_PROPERTY(bool covered READ covered WRITE setCovered NOTIFY looked FINAL)
public:
    explicit Photo(QQuickItem *parent = nullptr);
    ~Photo() override;

    QString address() const { return m_address; }
    bool full() const { return m_full; }
    bool circle() const { return m_circle; }
    qreal radius() const { return m_radius; }
    bool plain() const { return m_plain; }
    qreal topLeft() const { return corner(0); }
    qreal topRight() const { return corner(1); }
    qreal bottomRight() const { return corner(2); }
    qreal bottomLeft() const { return corner(3); }
    qreal zoom() const { return m_zoom; }
    bool ready() const { return status() == Ready; }
    bool broken() const { return status() == Error || (m_address.isEmpty() && source().isEmpty()); }
    QString artwork() const { return broken() ? QString() : m_address.section('@', 0, 0); }
    bool moves() const { return artwork().endsWith(QLatin1String(".gif"), Qt::CaseInsensitive); }
    bool covered() const { return m_covered; }

    void setAddress(const QString &to);
    void setFull(bool to) { if (m_full == to) return; m_full = to; want(); emit looked(); }
    void setCircle(bool to) { put(m_circle, to); }
    void setRadius(qreal to) { if (m_radius == to) return; m_radius = to; update(); emit radiusChanged(); emit looked(); }
    void setPlain(bool to) { put(m_plain, to); }
    void setTopLeft(qreal to) { put(m_corner[0], to); }
    void setTopRight(qreal to) { put(m_corner[1], to); }
    void setBottomRight(qreal to) { put(m_corner[2], to); }
    void setBottomLeft(qreal to) { put(m_corner[3], to); }
    void setZoom(qreal to);
    void setCovered(bool to) { put(m_covered, to); }

signals:
    void addressChanged();
    void radiusChanged();
    void looked();
    void settled();

protected:
    void componentComplete() override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void pixmapChange() override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *data) override;

private:
    template <class T> void put(T &mine, const T &to) {
        if (mine == to) return;
        mine = to;
        update();
        emit looked();
    }
    qreal corner(int n) const { return m_corner[n] < 0 ? m_radius : m_corner[n]; }
    // 该要哪个地址
    QString wanted() const;
    void want();
    void arrived();
    void slide(qreal &value, qreal to, int time, bool quick, QPointer<QVariantAnimation> &with);

    QString m_address, m_about;
    bool m_full = false, m_circle = false, m_plain = false, m_covered = false, m_was = false;
    qreal m_radius = 0, m_corner[4] = {-1, -1, -1, -1}, m_zoom = 1, m_zoomed = 1, m_shown = 0;
    int m_fade = 280;
    QPointer<QVariantAnimation> m_growing, m_fading;
};
