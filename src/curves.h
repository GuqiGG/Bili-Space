#pragma once
#include <QEasingCurve>
#include <QObject>

// 动画曲线。只在这里生成一次，界面里写 easing: Curves.ease。
// 段数多的曲线不能用 BezierSpline：Qt 6.12.1 里 40 段的 bezierCurve 会写越界，悬停一下按钮就崩（十行 QML 能复现，10 段没事）。
// 弹簧这种要很多采样点的，用 setCustomType 自己插值。
class Curves : public QObject {
    Q_OBJECT
    Q_PROPERTY(QEasingCurve ease MEMBER m_ease CONSTANT)
    Q_PROPERTY(QEasingCurve quick MEMBER m_quick CONSTANT)
    Q_PROPERTY(QEasingCurve soft MEMBER m_soft CONSTANT)
    Q_PROPERTY(QEasingCurve leave MEMBER m_leave CONSTANT)
    Q_PROPERTY(QEasingCurve out MEMBER m_out CONSTANT)
    Q_PROPERTY(QEasingCurve flip MEMBER m_flip CONSTANT)
    Q_PROPERTY(QEasingCurve sweep MEMBER m_sweep CONSTANT)
    Q_PROPERTY(QEasingCurve retreat MEMBER m_retreat CONSTANT)
    Q_PROPERTY(QEasingCurve grab MEMBER m_grab CONSTANT)
    Q_PROPERTY(QEasingCurve home MEMBER m_home CONSTANT)
    Q_PROPERTY(QEasingCurve race MEMBER m_race CONSTANT)
    Q_PROPERTY(QEasingCurve turn MEMBER m_turn CONSTANT)
    Q_PROPERTY(QEasingCurve spring MEMBER m_spring CONSTANT)
    Q_PROPERTY(QEasingCurve twang MEMBER m_twang CONSTANT)
    Q_PROPERTY(QEasingCurve pop MEMBER m_pop CONSTANT)
public:
    explicit Curves(QObject *parent = nullptr);

private:
    QEasingCurve m_ease, m_quick, m_soft, m_leave, m_out, m_flip, m_sweep, m_retreat, m_grab, m_home, m_race, m_turn, m_spring, m_twang, m_pop;
};
