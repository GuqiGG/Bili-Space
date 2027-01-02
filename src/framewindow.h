#pragma once
#include <QQuickWindow>
#include <QTimer>
#include <qqmlregistration.h>

// 没有系统标题栏的窗口，但保留系统的边框行为：贴边分屏、最大化动画、阴影、圆角、拖边改大小。
class FrameWindow : public QQuickWindow {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool maximized READ maximized NOTIFY maximizedChanged)
    // 正按着窗口边拖
    Q_PROPERTY(bool dragging MEMBER m_dragging NOTIFY draggingChanged)
    // 窗口要不要大圆角：最大化、全屏、贴边分屏时是直角，Windows 10 也是直角
    Q_PROPERTY(bool rounded READ rounded NOTIFY roundedChanged)
    // 四个角能不能透明，不能的话窗口底色要不透明
    Q_PROPERTY(bool clear READ clear CONSTANT)
    // 进出全屏换大小的那几帧：hollow 时整个界面要画成透明的，veiled 时原处盖着一张贴纸
    Q_PROPERTY(bool hollow MEMBER m_hollow NOTIFY veilChanged)
    Q_PROPERTY(bool veiled READ veiled NOTIFY veilChanged)
    // HDR 的画面拍不准，那时候不用贴纸
    Q_PROPERTY(bool veilable MEMBER m_veilable)
public:
    // 自动测试时：待在最底层，不抢焦点
    static inline bool quiet = false;
    // 上次的位置、大小和是不是最大化存在这个文件里，空的就不存
    static inline QString memory;
    explicit FrameWindow(QWindow *parent = nullptr);
    bool rounded() const { return m_rounded; }
    static bool clear();
    bool maximized() const { return windowStates() & Qt::WindowMaximized; }
    bool veiled() const { return m_phase > 0; }
    // 第一次露面：上次关的时候是最大化就直接最大化
    void appear();
    // 进出全屏。不用 Qt 的：它从全屏退到最大化时，会先变成小窗口、再挪到左上角、再最大化，每一步都画出来，闪好几下。
    // 这里一次就把样式和大小换到位
    Q_INVOKABLE void fill(bool on);
    // 露面：先藏着画好，再让人看见。从托盘出来、刚打开时用，不然会看到几帧没画好的
    void rise();
    Q_INVOKABLE void toggleMaximized() { maximized() ? showNormal() : showMaximized(); }

signals:
    void draggingChanged();
    void maximizedChanged();
    void roundedChanged();
    void veilChanged();

protected:
    bool event(QEvent *event) override;
    bool nativeEvent(const QByteArray &type, void *message, qintptr *result) override;

private:
    void applyFrame();
    // Linux 没有系统边框，拖边改大小自己来
    bool grip(QEvent *event);
    Qt::Edges m_edge;
    void judge();
    // 摆回上次的地方；记下现在的地方
    void recall();
    void remember();
    QTimer m_settle;
    bool m_recalled = false, m_big = false;
    // 不是最大化时的位置，照系统的写法（从工作区左上角算）
    void mend();
    QRect m_plain;
    // 全屏之前的样子
    bool m_full = false;
    bool m_dragging = false;
    qintptr m_style = 0;
    QRect m_back;
    void cloak(bool on);
    // 换大小时系统会把旧画面先摆到新位置显示一帧，窗口不在屏幕左上角的话就会看到它跳一下。
    // 所以先拿贴纸盖住，把窗口画空，换大小，画好，再揭掉。一步一步由 advance 往下走
    void swap(bool on);
    bool cover();
    void advance();
    void uncover();
    bool m_hollow = false, m_veilable = true;
    int m_phase = 0, m_left = 0;
    QTimer m_hold;
    void *m_sticker = nullptr;
    int m_waiting = 0;
    QTimer m_patience;
    bool m_framed = false, m_rounded = clear();
};
