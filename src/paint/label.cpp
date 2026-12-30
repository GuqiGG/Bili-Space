#include "label.h"
#include "look.h"
#include "../tongue.h"

#include <QtQuick/private/qquickitem_p.h>
#include <cmath>

static QSet<Label *> living;

// componentComplete 是受保护的，借个壳喊它
class Words : public QQuickText {
public:
    using QQuickText::QQuickText;
    using QQuickText::classBegin;
    using QQuickText::componentComplete;
};

static QQuickText *make(QQuickItem *parent) {
    auto *words = new Words(parent);
    words->classBegin();
    words->setTransformOrigin(QQuickItem::TopLeft);
    words->setScale(.125);
    words->setTextFormat(QQuickText::PlainText);
    words->setVAlign(QQuickText::AlignVCenter);
    return words;
}

Label::Label(QQuickItem *parent) : QQuickItem(parent), m_words(make(this)) {
    m_words->setColor(Look::self->ink);
    QQuickItemPrivate::get(m_words)->addItemChangeListener(this, QQuickItemPrivate::ImplicitWidth | QQuickItemPrivate::ImplicitHeight);
    connect(m_words, &QQuickText::contentWidthChanged, this, &Label::inkedChanged);
    living.insert(this);
}

Label::~Label() {
    living.remove(this);
    QQuickItemPrivate::get(m_words)->removeItemChangeListener(this, QQuickItemPrivate::ImplicitWidth | QQuickItemPrivate::ImplicitHeight);
}

void Label::refresh() {
    for (auto *label : std::as_const(living)) {
        if (!label->m_own && label->m_words->color() != Look::self->ink) { label->m_words->setColor(Look::self->ink); emit label->colorChanged(); }
        label->dress();
        label->say();
    }
}

void Label::classBegin() {
    QQuickItem::classBegin();
    m_done = false;
}

void Label::componentComplete() {
    m_done = true;
    dress();
    say();
    m_words->setLineHeightMode(m_line > 0 ? QQuickText::FixedHeight : QQuickText::ProportionalHeight);
    m_words->setLineHeight(m_line > 0 ? m_line * 8 : 1);
    fit();
    static_cast<Words *>(m_words)->componentComplete();
    if (m_dark) static_cast<Words *>(m_dark)->componentComplete();
    measure();
    mirror();
    QQuickItem::componentComplete();
}

QString Label::family() const { return m_family.isNull() ? Look::self->font : m_family; }

bool Label::bound() const {
    return m_words->wrapMode() != QQuickText::NoWrap || m_words->elideMode() != QQuickText::ElideNone || m_words->hAlign() == QQuickText::AlignHCenter || m_words->hAlign() == QQuickText::AlignRight;
}

void Label::say() {
    m_words->setText(m_raw || !Tongue::self || !Tongue::self->on() ? m_text : Tongue::self->say(m_text));
    if (m_dark) mirror();
}

void Label::dress() {
    QFont font;
    const auto name = family();
    font.setFamily(name);
    font.setPixelSize(qMax(1, qRound(m_px * 8)));
    font.setWeight(m_heavy ? QFont::Black : m_bold ? QFont::DemiBold : QFont::Normal);
    font.setItalic(m_italic);
    font.setUnderline(m_underline);
    // 浏览器加粗不改字距，Qt 会把每个字撑宽 1/50，减回去
    font.setLetterSpacing(QFont::AbsoluteSpacing, (m_tracking - (m_bold && name == Look::self->display ? m_px * Look::self->gain : 0)) * 8);
    m_words->setFont(font);
    if (m_dark) mirror();
}

void Label::fit() {
    if (m_fitting) return;
    m_fitting = true;
    auto *mine = QQuickItemPrivate::get(this);
    m_words->setPosition({m_left, m_top});
    if (bound()) m_words->setWidth(qMax(0., width() - m_left) * 8); else m_words->resetWidth();
    if (mine->heightValid()) m_words->setHeight(qMax(0., height() - m_top - m_bottom) * 8); else m_words->resetHeight();
    m_fitting = false;
    if (m_dark) mirror();
}

void Label::measure() {
    if (!m_done) return;
    setImplicitSize(std::ceil(m_words->implicitWidth() / 8 * 100) / 100 + m_left, m_words->implicitHeight() / 8 + m_top + m_bottom);
}

void Label::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    if (m_done && now.size() != before.size()) fit();
}

// 影子和字一模一样，往下错一点
void Label::mirror() {
    if (!m_dark) return;
    m_dark->setTextFormat(m_words->textFormat());
    m_dark->setText(m_words->text());
    m_dark->setFont(m_words->font());
    m_dark->setHAlign(m_words->hAlign());
    m_dark->setVAlign(m_words->vAlign());
    m_dark->setElideMode(m_words->elideMode());
    m_dark->setWrapMode(m_words->wrapMode());
    m_dark->setMaximumLineCount(m_words->maximumLineCount());
    m_dark->setLineHeightMode(m_words->lineHeightMode());
    m_dark->setLineHeight(m_words->lineHeight());
    m_dark->setPosition(m_words->position() + QPointF(0, 1));
    m_dark->setSize(m_words->size());
}

void Label::setShadow(bool to) {
    if (m_shade == to) return;
    m_shade = to;
    if (to) {
        m_dark = make(this);
        m_dark->setColor(QColor(0, 0, 0, 0x99));
        m_dark->stackBefore(m_words);
        if (m_done) { static_cast<Words *>(m_dark)->componentComplete(); mirror(); }
    } else delete std::exchange(m_dark, nullptr);
    emit looked();
}

void Label::setText(const QString &to) {
    if (m_text == to) return;
    m_text = to;
    if (m_done) say();
    emit textChanged();
}

void Label::setRaw(bool to) {
    if (m_raw == to) return;
    m_raw = to;
    if (m_done) say();
    emit looked();
}

void Label::setColor(const QColor &to) {
    m_own = true;
    if (m_words->color() == to) return;
    m_words->setColor(to);
    emit colorChanged();
}

void Label::setElide(QQuickText::TextElideMode to) { if (elide() == to) return; m_words->setElideMode(to); if (m_done) fit(); emit looked(); }
void Label::setWrapMode(QQuickText::WrapMode to) { if (wrapMode() == to) return; m_words->setWrapMode(to); if (m_done) fit(); emit looked(); }
void Label::setLines(int to) { if (lines() == to) return; m_words->setMaximumLineCount(to); if (m_dark) mirror(); emit looked(); }
void Label::setFormat(QQuickText::TextFormat to) { if (format() == to) return; m_words->setTextFormat(to); if (m_dark) mirror(); emit looked(); }
void Label::setHorizontalAlignment(QQuickText::HAlignment to) { if (horizontalAlignment() == to) return; m_words->setHAlign(to); if (m_done) fit(); emit looked(); }
void Label::setLine(qreal to) {
    if (m_line == to) return;
    m_line = to;
    if (m_done) {
        m_words->setLineHeightMode(to > 0 ? QQuickText::FixedHeight : QQuickText::ProportionalHeight);
        m_words->setLineHeight(to > 0 ? to * 8 : 1);
        if (m_dark) mirror();
    }
    emit looked();
}
