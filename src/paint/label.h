#pragma once
#include <QColor>
#include <QQuickItem>
#include <QtQuick/private/qquickitemchangelistener_p.h>
#include <QtQuick/private/qquicktext_p.h>
#include <qqmlregistration.h>

// 文字。Qt 会把字号取整（13.5 变 13），所以按 8 倍大小排版再缩回来，精度到 1/8 像素。
// px 是字号，line 是 CSS 的 line-height，tracking 是字距。
// 界面上最多的就是它，所以用 C++ 写：里面只有一个 Qt 的文字，不用脚本来回绑
class Label : public QQuickItem, public QQuickItemChangeListener {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY textChanged FINAL)
    // 别人写的内容（标题、名字、评论），换语言时不翻译
    Q_PROPERTY(bool raw READ raw WRITE setRaw NOTIFY looked FINAL)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged FINAL)
    Q_PROPERTY(QQuickText::TextElideMode elide READ elide WRITE setElide NOTIFY looked FINAL)
    Q_PROPERTY(QQuickText::WrapMode wrapMode READ wrapMode WRITE setWrapMode NOTIFY looked FINAL)
    Q_PROPERTY(int lines READ lines WRITE setLines NOTIFY looked FINAL)
    Q_PROPERTY(QQuickText::TextFormat format READ format WRITE setFormat NOTIFY looked FINAL)
    // 省略以后真正占的宽度
    Q_PROPERTY(qreal inked READ inked NOTIFY inkedChanged FINAL)
    Q_PROPERTY(QQuickText::HAlignment horizontalAlignment READ horizontalAlignment WRITE setHorizontalAlignment NOTIFY looked FINAL)
    Q_PROPERTY(bool underline READ underline WRITE setUnderline NOTIFY looked FINAL)
    Q_PROPERTY(qreal px READ px WRITE setPx NOTIFY pxChanged FINAL)
    Q_PROPERTY(qreal line READ line WRITE setLine NOTIFY looked FINAL)
    Q_PROPERTY(bool bold READ bold WRITE setBold NOTIFY looked FINAL)
    Q_PROPERTY(bool italic READ italic WRITE setItalic NOTIFY looked FINAL)
    // 排行榜的大数字那种特粗
    Q_PROPERTY(bool heavy READ heavy WRITE setHeavy NOTIFY looked FINAL)
    // 压在图片上的字，下面垫一层影子
    Q_PROPERTY(bool shadow READ shadow WRITE setShadow NOTIFY looked FINAL)
    Q_PROPERTY(qreal tracking READ tracking WRITE setTracking NOTIFY looked FINAL)
    Q_PROPERTY(QString family READ family WRITE setFamily NOTIFY familyChanged FINAL)
    Q_PROPERTY(qreal leftPadding READ leftPadding WRITE setLeftPadding NOTIFY looked FINAL)
    Q_PROPERTY(qreal topPadding READ topPadding WRITE setTopPadding NOTIFY looked FINAL)
    Q_PROPERTY(qreal bottomPadding READ bottomPadding WRITE setBottomPadding NOTIFY looked FINAL)
public:
    explicit Label(QQuickItem *parent = nullptr);
    ~Label() override;

    QString text() const { return m_text; }
    bool raw() const { return m_raw; }
    QColor color() const { return m_words->color(); }
    QQuickText::TextElideMode elide() const { return m_words->elideMode(); }
    QQuickText::WrapMode wrapMode() const { return m_words->wrapMode(); }
    int lines() const { return m_words->maximumLineCount(); }
    QQuickText::TextFormat format() const { return m_words->textFormat(); }
    qreal inked() const { return m_words->contentWidth() / 8; }
    QQuickText::HAlignment horizontalAlignment() const { return m_words->hAlign(); }
    bool underline() const { return m_underline; }
    qreal px() const { return m_px; }
    qreal line() const { return m_line; }
    bool bold() const { return m_bold; }
    bool italic() const { return m_italic; }
    bool heavy() const { return m_heavy; }
    bool shadow() const { return m_shade; }
    qreal tracking() const { return m_tracking; }
    QString family() const;
    qreal leftPadding() const { return m_left; }
    qreal topPadding() const { return m_top; }
    qreal bottomPadding() const { return m_bottom; }

    void setText(const QString &to);
    void setRaw(bool to);
    void setColor(const QColor &to);
    void setElide(QQuickText::TextElideMode to);
    void setWrapMode(QQuickText::WrapMode to);
    void setLines(int to);
    void setFormat(QQuickText::TextFormat to);
    void setHorizontalAlignment(QQuickText::HAlignment to);
    void setUnderline(bool to) { style(m_underline, to); }
    void setPx(qreal to) { if (m_px == to) return; m_px = to; if (m_done) dress(); emit pxChanged(); }
    void setLine(qreal to);
    void setBold(bool to) { style(m_bold, to); }
    void setItalic(bool to) { style(m_italic, to); }
    void setHeavy(bool to) { style(m_heavy, to); }
    void setShadow(bool to);
    void setTracking(qreal to) { style(m_tracking, to); }
    void setFamily(const QString &to) { if (m_family == to) return; m_family = to; if (m_done) dress(); emit familyChanged(); }
    void setLeftPadding(qreal to) { place(m_left, to); }
    void setTopPadding(qreal to) { place(m_top, to); }
    void setBottomPadding(qreal to) { place(m_bottom, to); }

    // 换了主题、字体、语言，全部重来
    static void refresh();

signals:
    void textChanged();
    void colorChanged();
    void inkedChanged();
    // 字号常被行高引用，通知要分开，不然会互相喊
    void pxChanged();
    void familyChanged();
    void looked();

protected:
    void classBegin() override;
    void componentComplete() override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void itemImplicitWidthChanged(QQuickItem *) override { measure(); }
    void itemImplicitHeightChanged(QQuickItem *) override { measure(); }

private:
    template <class T> void style(T &mine, const T &to) {
        if (mine == to) return;
        mine = to;
        if (m_done) dress();
        emit looked();
    }
    void place(qreal &mine, qreal to) {
        if (mine == to) return;
        mine = to;
        if (m_done) { fit(); measure(); }
        emit looked();
    }
    void say();
    void dress();
    // 里面那段文字多宽多高、放在哪
    void fit();
    // 自己该多大
    void measure();
    bool bound() const;
    void mirror();

    QQuickText *m_words;
    QQuickText *m_dark = nullptr;
    QString m_text, m_family;
    qreal m_px = 14, m_line = 0, m_tracking = 0, m_left = 0, m_top = 0, m_bottom = 0;
    bool m_raw = false, m_bold = false, m_italic = false, m_heavy = false, m_underline = false, m_shade = false, m_own = false, m_done = true, m_fitting = false;
};
