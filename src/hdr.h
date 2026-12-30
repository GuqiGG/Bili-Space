#pragma once
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QTimer>

class QQuickWindow;

// 主窗口在不在用 HDR 输出，普通白多亮、屏幕最亮能到多少。
// 只有正在放 HDR 画质、显示器在 Windows 里又开着 HDR 时才切过去，放完、换回普通画质就切回来，不用重开软件
class Hdr : public QObject {
    Q_OBJECT
    // 现在的输出是 HDR 的
    Q_PROPERTY(bool live READ live NOTIFY changed)
    // 窗口所在的屏幕：支不支持、Windows 里开没开
    Q_PROPERTY(bool able READ able NOTIFY changed)
    Q_PROPERTY(bool on READ on NOTIFY changed)
    // 尼特
    Q_PROPERTY(double white READ white NOTIFY changed)
    Q_PROPERTY(double peak READ peak NOTIFY changed)
    // 自动测试：截图里 1 代表几倍普通白，0 是没在测
    Q_PROPERTY(double test READ test CONSTANT)
public:
    explicit Hdr(QObject *parent = nullptr);
    static inline Hdr *here = nullptr;
    void attend(QQuickWindow *window);
    // 谁在放 HDR、谁不放了
    void want(const QObject *who, bool on);
    bool live() const { return m_live; }
    bool able() const { return m_able; }
    bool on() const { return m_on; }
    double white() const { return m_white; }
    double peak() const { return m_peak; }
    double test() const { return m_test; }
    // 是不是归这里管的那个窗口（画中画的小窗不管，一直是普通的）
    bool minds(const QQuickWindow *window) const { return window && window == m_window; }

signals:
    void changed();

private:
    void look();
    void judge();
    void turn(bool live);
    QSet<const QObject *> m_wanted;
    QPointer<QQuickWindow> m_window;
    QTimer m_beat;
    bool m_live = false, m_able = false, m_on = false;
    double m_white = 80, m_peak = 80, m_test = 0;
};
