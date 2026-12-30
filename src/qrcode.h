#pragma once
#include <QQuickPaintedItem>
#include <QVector>
#include <qqmlregistration.h>

// 二维码。text 变了就重画，深色模块、透明底
class QrCode : public QQuickPaintedItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY textChanged)
public:
    explicit QrCode(QQuickItem *parent = nullptr);
    QString text() const { return m_text; }
    void setText(const QString &text);
    void paint(QPainter *painter) override;

    // 按标准编码：字节模式、纠错等级 M。返回每一行的黑白，太长时返回空
    static QVector<QVector<bool>> encode(const QByteArray &data);

signals:
    void textChanged();

private:
    QString m_text;
    QVector<QVector<bool>> m_grid;
};
