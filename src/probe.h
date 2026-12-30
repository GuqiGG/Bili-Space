#pragma once
#include <atomic>
#include <QElapsedTimer>
#include <QJsonArray>
#include <QObject>
#include <QPointF>

class QQuickWindow;

// 自动测试：照脚本操作自己的窗口、截图、记帧时间。事件只发给这个窗口，不动系统的鼠标键盘。
class Probe : public QObject {
    Q_OBJECT
public:
    // 越早调用越好，启动阶段的崩溃也能打出调用栈
    static void watchCrashes();
    Probe(QQuickWindow *window, const QString &script, QObject *parent = nullptr);

private:
    void next();
    void mouse(int type, QPointF at, Qt::MouseButton button = Qt::NoButton);
    QQuickWindow *m_window;
    QJsonArray m_steps;
    QString m_dir;
    int m_at = 0;
    int m_tries = 0, m_patience = 0;
    bool m_alt = false;
    QPointF m_pos;
    QElapsedTimer m_clock;
    QList<double> m_frames;
    std::atomic<bool> m_timing = false;
};
