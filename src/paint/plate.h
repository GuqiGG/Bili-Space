#pragma once
#include <QColor>
#include <QQuickItem>
#include <QVector2D>
#include <qqmlregistration.h>

// 圆角色块。radius 直接填量到的值（连续曲线，已经是放大过 1.5 倍的）；plain 是 B站页面里那种普通圆角
class Plate : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged FINAL)
    Q_PROPERTY(QColor borderColor READ borderColor WRITE setBorderColor NOTIFY looked FINAL)
    Q_PROPERTY(qreal borderWidth READ borderWidth WRITE setBorderWidth NOTIFY looked FINAL)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged FINAL)
    // 四个角可以单独给，没给的跟 radius
    Q_PROPERTY(qreal topLeft READ topLeft WRITE setTopLeft NOTIFY topLeftChanged FINAL)
    Q_PROPERTY(qreal topRight READ topRight WRITE setTopRight NOTIFY topRightChanged FINAL)
    Q_PROPERTY(qreal bottomRight READ bottomRight WRITE setBottomRight NOTIFY bottomRightChanged FINAL)
    Q_PROPERTY(qreal bottomLeft READ bottomLeft WRITE setBottomLeft NOTIFY bottomLeftChanged FINAL)
    Q_PROPERTY(bool plain READ plain WRITE setPlain NOTIFY looked FINAL)
    // 从上到下由透明渐变到 color
    Q_PROPERTY(bool fading READ fading WRITE setFading NOTIFY looked FINAL)
public:
    explicit Plate(QQuickItem *parent = nullptr);
    QColor color() const { return m_color; }
    QColor borderColor() const { return m_edge; }
    qreal borderWidth() const { return m_border; }
    qreal radius() const { return m_radius; }
    qreal topLeft() const { return corner(0); }
    qreal topRight() const { return corner(1); }
    qreal bottomRight() const { return corner(2); }
    qreal bottomLeft() const { return corner(3); }
    bool plain() const { return m_plain; }
    bool fading() const { return m_fading; }
    void setColor(const QColor &to) { if (m_color == to) return; m_color = to; update(); emit colorChanged(); }
    void setBorderColor(const QColor &to) { put(m_edge, to); }
    void setBorderWidth(qreal to) { put(m_border, to); }
    void setRadius(qreal to) {
        if (m_radius == to) return;
        m_radius = to;
        update();
        emit radiusChanged();
        // 没单独给的角跟着变
        if (m_corner[0] < 0) emit topLeftChanged();
        if (m_corner[1] < 0) emit topRightChanged();
        if (m_corner[2] < 0) emit bottomRightChanged();
        if (m_corner[3] < 0) emit bottomLeftChanged();
    }
    void setTopLeft(qreal to) { if (m_corner[0] == to) return; m_corner[0] = to; update(); emit topLeftChanged(); }
    void setTopRight(qreal to) { if (m_corner[1] == to) return; m_corner[1] = to; update(); emit topRightChanged(); }
    void setBottomRight(qreal to) { if (m_corner[2] == to) return; m_corner[2] = to; update(); emit bottomRightChanged(); }
    void setBottomLeft(qreal to) { if (m_corner[3] == to) return; m_corner[3] = to; update(); emit bottomLeftChanged(); }
    void setPlain(bool to) { put(m_plain, to); }
    void setFading(bool to) { put(m_fading, to); }

signals:
    // 这几样常互相引用，通知要分开，不然会互相喊
    void colorChanged();
    void radiusChanged();
    void topLeftChanged();
    void topRightChanged();
    void bottomRightChanged();
    void bottomLeftChanged();
    void looked();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;

private:
    qreal corner(int n) const { return m_corner[n] < 0 ? m_radius : m_corner[n]; }
    template <class T> void put(T &mine, const T &to) {
        if (mine == to) return;
        mine = to;
        update();
        emit looked();
    }
    QColor m_color = Qt::transparent, m_edge = Qt::transparent;
    qreal m_border = 0, m_radius = 0, m_corner[4] = {-1, -1, -1, -1};
    bool m_plain = false, m_fading = false;
};

// CSS 的 box-shadow。连续曲线圆角比同半径的圆弧更方，阴影的半径按比例收一点。铺满上级，往外多画出去
class Shade : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY looked FINAL)
    Q_PROPERTY(qreal corner READ corner WRITE setCorner NOTIFY looked FINAL)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY looked FINAL)
    Q_PROPERTY(qreal blur READ blur WRITE setBlur NOTIFY looked FINAL)
    Q_PROPERTY(qreal spread READ spread WRITE setSpread NOTIFY looked FINAL)
    Q_PROPERTY(QVector2D offset READ offset WRITE setOffset NOTIFY looked FINAL)
public:
    explicit Shade(QQuickItem *parent = nullptr);
    QColor color() const { return m_color; }
    qreal corner() const { return m_corner; }
    qreal radius() const { return m_radius < 0 ? m_corner / 1.3 : m_radius; }
    qreal blur() const { return m_blur; }
    qreal spread() const { return m_spread; }
    QVector2D offset() const { return m_offset; }
    void setColor(const QColor &to) { put(m_color, to); }
    void setCorner(qreal to) { put(m_corner, to); }
    void setRadius(qreal to) { put(m_radius, to); }
    void setBlur(qreal to) { put(m_blur, to); }
    void setSpread(qreal to) { put(m_spread, to); }
    void setOffset(const QVector2D &to) { put(m_offset, to); }

signals:
    void looked();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void componentComplete() override;

private:
    template <class T> void put(T &mine, const T &to) {
        if (mine == to) return;
        mine = to;
        update();
        emit looked();
    }
    QColor m_color = Qt::black;
    qreal m_corner = 0, m_radius = -1, m_blur = 10, m_spread = 0;
    QVector2D m_offset;
};
