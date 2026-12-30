#pragma once
#include <QColor>
#include <QObject>
#include <QSet>

// 主题里最常用的几样，抄一份给 C++ 写的组件直接用，不用每段文字都去绑一遍
class Look : public QObject {
    Q_OBJECT
    Q_PROPERTY(QColor ink MEMBER ink NOTIFY changed)
    Q_PROPERTY(QString font MEMBER font NOTIFY changed)
    Q_PROPERTY(QString display MEMBER display NOTIFY changed)
    // 加粗时每个字要收回多少字距
    Q_PROPERTY(double gain MEMBER gain NOTIFY changed)
    // 正在改大小、缩放：图片先不换尺寸
    Q_PROPERTY(bool sizing MEMBER sizing NOTIFY sizingChanged)
    // 系统里关了动画
    Q_PROPERTY(bool still MEMBER still NOTIFY changed)
public:
    explicit Look(QObject *parent = nullptr) : QObject(parent) { self = this; }
    static inline Look *self = nullptr;
    QColor ink = Qt::white;
    QString font, display;
    double gain = 0;
    bool sizing = false, still = false;
signals:
    void changed();
    void sizingChanged();
};
