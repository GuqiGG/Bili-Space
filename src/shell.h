#pragma once
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QPointer>
#include <QQuickItem>
#include <QTimer>
#include <QVariantAnimation>
#include <memory>

class App;
class Prefs;

class QQuickWindow;

// 收到「退出」就记下来：这时关窗口是真的要走，不能再缩进托盘
class Leaver : public QGuiApplication {
public:
    using QGuiApplication::QGuiApplication;
    static inline bool leaving = false;
protected:
    bool event(QEvent *event) override { if (event->type() == QEvent::Quit) leaving = true; return QGuiApplication::event(event); }
};

// 窗口外面这一圈的事：快捷键、整个界面放大缩小、托盘、老板键、再点一次图标时把窗口叫回来
class Shell : public QObject {
    Q_OBJECT
    // 正在用的缩放，1 是原样。窗口太小时会比设置里的小一点
    Q_PROPERTY(double zoom READ zoom NOTIFY zoomChanged)
    Q_PROPERTY(bool tucked READ tucked NOTIFY tuckedChanged)
public:
    Shell(App *app, Prefs *prefs, bool testing, QObject *parent = nullptr);
    ~Shell() override;
    // 已经开着一个了，就让它出来，返回 true
    static bool wakeOther();
    void start(QQuickWindow *window);
    // 开机自动打开的：窗口先不露面，待在托盘里
    void begin() { m_tucked = m_fresh = true; }
    double zoom() const { return m_zoom; }
    bool tucked() const { return m_tucked; }
    // 关窗口时该不该缩进托盘
    Q_INVOKABLE bool stays() const;
    Q_INVOKABLE void tuck();
    Q_INVOKABLE void bring();
    Q_INVOKABLE void boss();
    // 鼠标在哪儿、按没按着 Alt、窗口所在的屏幕能用的范围。测试时不看真的鼠标
    Q_INVOKABLE QPointF cursor() const;
    // 中键滚动时的鼠标：圆点加箭头。way 是 -1 只朝上，1 只朝下，0 两边都有
    Q_INVOKABLE void point(QQuickItem *item, int way) const;
    Q_INVOKABLE bool alt() const;
    Q_INVOKABLE QRectF area() const;
    // 往大往小一档，0 是回到 100%
    Q_INVOKABLE void step(int way);

signals:
    void zoomChanged();
    void tuckedChanged();
    void say(const QString &text);
    // 缩进去之前，让画面先停
    void hiding();
    // back forward home close refresh settings panels，或者 film 加第几个
    void pressed(const QString &what, int n);

protected:
    bool eventFilter(QObject *object, QEvent *event) override;

private:
    struct Native;
    bool strike(class QKeyEvent *event);
    void follow(bool still);
    void scale(double zoom);
    double most() const;
    // 不算滚轮调的，这时候该多大。big：最大化时自动放大在管
    double base(bool *big = nullptr) const;
    void arm();
    // 开机自动启动：照设置写进或者拿出系统的启动项
    void boot();

    App *m_app;
    Prefs *m_prefs;
    QPointer<QQuickWindow> m_window;
    std::unique_ptr<Native> m_native;
    QVariantAnimation m_glide;
    bool m_skim = false;
    // 还一次都没露过面
    bool m_fresh = false;
    QTimer m_later;
    QElapsedTimer m_notch;
    // manual：自动放大管着的时候，滚轮在它上面再调多少
    double m_zoom = 1, m_manual = 1;
    bool m_testing, m_tucked = false, m_lone = false;
};
