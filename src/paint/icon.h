#pragma once
#include <QColor>
#include <QImage>
#include <QQuickItem>
#include <qqmlregistration.h>

// 小图标。样子在 Icons.qml 里（路径），第一次用到某个大小时画进大图（IconSheet），以后都从那里取
class Icon : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY named FINAL)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY tinted FINAL)
    Q_PROPERTY(qreal size READ size WRITE setSize_ NOTIFY sized FINAL)
    // 线条粗细，不写就用图标自己的
    Q_PROPERTY(qreal stroke READ stroke WRITE setStroke NOTIFY looked FINAL)
    // 线条里面填什么颜色
    Q_PROPERTY(QColor inside READ inside WRITE setInside NOTIFY looked FINAL)
public:
    explicit Icon(QQuickItem *parent = nullptr);
    ~Icon() override;
    QString name() const { return m_name; }
    QColor color() const;
    qreal size() const { return m_size; }
    qreal stroke() const;
    QColor inside() const { return m_inside; }
    void setName(const QString &to) { if (m_name == to) return; m_name = to; update(); emit named(); }
    void setColor(const QColor &to) { if (m_own && m_color == to) return; m_own = true; m_color = to; update(); emit tinted(); }
    void setSize_(qreal to);
    void setStroke(qreal to) { put(m_stroke, to); }
    void setInside(const QColor &to) { put(m_inside, to); }

    // 画一个：红色通道是线条和实心的部分，绿色通道是线条围起来的里面。四边各留 margin
    static QImage draw(const QString &name, int pixels, float stroke, float margin);
    // Icons.qml 里那张表，界面建好以前就要给
    static void teach(const QVariantMap &set);
    // 大图加大了，所有图标的位置要重算
    static void again();

signals:
    void looked();
    void sized();
    void named();
    void tinted();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    template <class T> void put(T &mine, const T &to) {
        if (mine == to) return;
        mine = to;
        update();
        emit looked();
    }
    QString m_name;
    QColor m_color, m_inside = Qt::transparent;
    qreal m_size = 24, m_stroke = -1;
    bool m_own = false;
};
