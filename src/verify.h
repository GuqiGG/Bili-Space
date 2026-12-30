#pragma once
#include <QColor>
#include <QElapsedTimer>
#include <QImage>
#include <QNetworkCookie>
#include <QPointer>
#include <QQuickItem>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <memory>
#include <qqmlregistration.h>

class Account;

// 界面里临时开的网页，三种用处：
// 一、登录时的安全验证。拖拼图、点文字这种验证是极验的网页脚本，只能在网页里跑，
// 所以这里临时开一个系统自带的 WebView2，用完就关，平时不占内存。
// 验证由用户自己完成，软件只负责把结果带回去。
// 二、微信、QQ、微博登录：打开 B站的登录页，替用户点那个图标，剩下的用户自己来。
// 三、漫画、课堂、活动这些还没有原生页面的 B站网页。
class VerifyBox : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    // 网页出来了没有。没出来时界面自己画「加载中」
    Q_PROPERTY(bool shown READ shown NOTIFY shownChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    // 网页至少要多宽。框没这么宽就整页缩小，0 是不管
    Q_PROPERTY(qreal span MEMBER m_span NOTIFY spanChanged)
public:
    // 第三种用处：网页的标题、地址，能不能后退，在不在加载
    Q_PROPERTY(QString title READ title NOTIFY pageChanged)
    Q_PROPERTY(QString address READ address NOTIFY pageChanged)
    Q_PROPERTY(bool canBack READ canBack NOTIFY pageChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY pageChanged)
    // 网页里的东西要全屏（小游戏、课堂的视频）
    Q_PROPERTY(bool filling READ filling NOTIFY fillingChanged)
    // 正用图顶着
    Q_PROPERTY(bool covered_ READ covering NOTIFY pageChanged)
    explicit VerifyBox(QQuickItem *parent = nullptr);
    ~VerifyBox() override;
    static inline Account *account = nullptr;
    // 浏览器的临时文件放哪儿，只给它用
    static inline QString folder;
    // 看网页用的，一直留着：Toy 小游戏的存档在里面。登录资料不留，每次关掉都清
    static inline QString kept;

    bool shown() const { return m_shown; }
    bool active() const { return m_active; }
    // captcha 是 B站给的那份验证参数；back 是底色
    Q_INVOKABLE void ask(const QVariantMap &captcha, const QColor &back);
    // B站觉得这次登录有风险，要再验证一次手机。打开的是 B站自己的页面
    Q_INVOKABLE void visit(const QString &address, const QColor &back);
    // kind：wechat weibo qq google facebook，后两个只有海外版的登录页上有
    Q_INVOKABLE void third(const QString &kind, const QColor &back);
    Q_INVOKABLE void browse(const QString &address, const QColor &back);
    Q_INVOKABLE void turn(int by);
    Q_INVOKABLE void reload();
    Q_INVOKABLE void stop();
    QString title() const { return m_title; }
    QString address() const { return m_at; }
    bool canBack() const { return m_canBack; }
    bool covering() const { return m_covered; }
    bool filling() const { return m_filling; }
    bool loading() const { return m_loading; }
    // 自动测试用
    Q_INVOKABLE bool run(const QString &script);
    Q_INVOKABLE bool photo(const QString &file);
    // 和 run 一样，但是算作用户点的，网页才肯全屏
    Q_INVOKABLE bool press(const QString &script);

signals:
    void shownChanged();
    void activeChanged();
    void spanChanged();
    // 验证通过，proof 里的几项要原样交给 B站
    void passed(const QVariantMap &proof);
    // 手机验证也过了，登录资料已经交给 Account
    void arrived();
    void cancelled();
    void pageChanged();
    void fillingChanged();
    // 点到了软件自己有的页面，或者别的网站
    void outside(const QString &address);
    void failed(const QString &why);

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    struct Web;
    enum Way { Check, Phone, Third, Site };
    bool signing() const { return m_way == Phone || m_way == Third; }
    // 网页是盖在界面上面的一个小窗口。有浮层压到它时先收起来，用刚拍的图顶着
    bool covered() const;
    void cover(bool on);
    void follow();
    void begin(const QUrl &address, const QByteArray &html, const QColor &back);
    void place();
    void show();
    void look();
    void told(const QJsonObject &message);
    bool allowed(const QUrl &url) const;
    std::unique_ptr<Web> m_web;
    QMetaObject::Connection m_follow;
    QTimer m_look, m_slow;
    QUrl m_address;
    QByteArray m_html;
    QColor m_back;
    bool m_shown = false, m_active = false, m_again = false, m_first = false, m_covered = false, m_canBack = false, m_loading = false, m_pressed = false, m_filling = false;
    Way m_way = Check;
    QString m_kind, m_title, m_at;
    QImage m_still;
    bool m_fresh = false;
    QElapsedTimer m_glance;
    qreal m_span = 0;
    int m_turn = 0;
};
