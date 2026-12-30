#include "icon.h"
#include "brush.h"
#include "look.h"

#include <QCoreApplication>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <cmath>

struct Art { QPainterPath line, solid; float width = 0, box = 24; };
static QHash<QString, Art> arts;
static QSet<Icon *> living;

// SVG 路径 → QPainterPath。图标是我们自己画的，只会用到标准写法
static QPainterPath trace(const QString &d) {
    QPainterPath path;
    const QChar *at = d.constData(), *const end = at + d.size();
    const auto skip = [&] { while (at < end && (at->isSpace() || *at == ',')) ++at; };
    const auto number = [&]() -> qreal {
        skip();
        const QChar *from = at;
        if (at < end && (*at == '-' || *at == '+')) ++at;
        bool dot = false;
        for (; at < end; ++at) {
            if (at->isDigit()) continue;
            if (*at == '.' && !dot) { dot = true; continue; }
            if ((*at == 'e' || *at == 'E') && at > from) { ++at; if (at < end && (*at == '-' || *at == '+')) continue; --at; continue; }
            break;
        }
        return QStringView(from, at).toDouble();
    };
    // 圆弧的两个开关可以连着写，不隔开
    const auto flag = [&] { skip(); return at < end && *at++ == '1'; };
    const auto more = [&] { skip(); return at < end && (at->isDigit() || *at == '-' || *at == '+' || *at == '.'); };
    QPointF now, start, turn;
    char last = 0;
    while (true) {
        skip();
        if (at >= end) break;
        const char order = at->toLatin1();
        if (!at->isLetter()) break;
        ++at;
        const bool near = std::islower(order);
        const char kind = char(std::toupper(order));
        const auto point = [&] { const qreal x = number(), y = number(); return near ? now + QPointF(x, y) : QPointF(x, y); };
        if (kind == 'Z') { path.closeSubpath(); now = start; last = kind; continue; }
        bool first = true;
        do {
            if (kind == 'M') {
                const auto to = point();
                if (first) { path.moveTo(to); start = to; } else path.lineTo(to);
                now = to;
            } else if (kind == 'L') { now = point(); path.lineTo(now); }
            else if (kind == 'H') { const qreal x = number(); now.setX(near ? now.x() + x : x); path.lineTo(now); }
            else if (kind == 'V') { const qreal y = number(); now.setY(near ? now.y() + y : y); path.lineTo(now); }
            else if (kind == 'C') { const auto a = point(), b = point(), c = point(); path.cubicTo(a, b, c); turn = b; now = c; }
            else if (kind == 'S') { const auto a = last == 'C' || last == 'S' ? now * 2 - turn : now; const auto b = point(), c = point(); path.cubicTo(a, b, c); turn = b; now = c; }
            else if (kind == 'Q') { const auto a = point(), b = point(); path.quadTo(a, b); turn = a; now = b; }
            else if (kind == 'T') { const auto a = last == 'Q' || last == 'T' ? now * 2 - turn : now; const auto b = point(); path.quadTo(a, b); turn = a; now = b; }
            else if (kind == 'A') {
                qreal rx = std::abs(number()), ry = std::abs(number());
                const qreal tilt = number() * M_PI / 180;
                const bool large = flag(), sweep = flag();
                const auto to = point();
                if (rx < 1e-9 || ry < 1e-9 || to == now) { path.lineTo(to); now = to; first = false; last = kind; continue; }
                // SVG 规范附录 B.2.4：两个端点换成圆心和角度
                const qreal c = std::cos(tilt), s = std::sin(tilt), dx = (now.x() - to.x()) / 2, dy = (now.y() - to.y()) / 2;
                const qreal x1 = c * dx + s * dy, y1 = -s * dx + c * dy;
                if (const qreal grow = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry); grow > 1) { rx *= std::sqrt(grow); ry *= std::sqrt(grow); }
                const qreal top = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1, low = rx * rx * y1 * y1 + ry * ry * x1 * x1;
                const qreal k = (large == sweep ? -1 : 1) * std::sqrt(std::max(0., top / low));
                const qreal cx1 = k * rx * y1 / ry, cy1 = -k * ry * x1 / rx, cx = c * cx1 - s * cy1 + (now.x() + to.x()) / 2, cy = s * cx1 + c * cy1 + (now.y() + to.y()) / 2;
                const qreal from = std::atan2((y1 - cy1) / ry, (x1 - cx1) / rx);
                qreal span = std::atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - from;
                if (sweep && span < 0) span += 2 * M_PI;
                if (!sweep && span > 0) span -= 2 * M_PI;
                const int parts = int(std::ceil(std::abs(span) / (M_PI / 2) - 1e-9));
                const qreal each = span / parts, hand = 4. / 3 * std::tan(each / 4);
                const auto on = [&](qreal u, qreal v) { return QPointF(cx + c * rx * u - s * ry * v, cy + s * rx * u + c * ry * v); };
                for (int i = 0; i < parts; ++i) {
                    const qreal a = from + each * i, b = a + each;
                    path.cubicTo(on(std::cos(a) - hand * std::sin(a), std::sin(a) + hand * std::cos(a)), on(std::cos(b) + hand * std::sin(b), std::sin(b) - hand * std::cos(b)), i + 1 == parts ? to : on(std::cos(b), std::sin(b)));
                }
                now = to;
            } else return path;
            first = false;
            last = kind;
        } while (more());
    }
    return path;
}

void Icon::teach(const QVariantMap &set) {
    for (auto it = set.cbegin(); it != set.cend(); ++it) {
        const auto one = it->toMap();
        Art art;
        art.line = trace(one["d"].toString());
        art.solid = trace(one["f"].toString());
        art.solid.setFillRule(Qt::OddEvenFill);
        art.line.setFillRule(Qt::OddEvenFill);
        art.width = one["w"].toFloat();
        art.box = qMax(1.f, one["b"].toFloat());
        arts.insert(it.key(), art);
    }
    again();
}

void Icon::again() {
    // 可能是从画图的线程喊的，回到界面线程再动手
    QMetaObject::invokeMethod(qApp, [] { for (auto *icon : std::as_const(living)) icon->update(); }, Qt::QueuedConnection);
}

QImage Icon::draw(const QString &name, int pixels, float stroke, float margin) {
    const auto it = arts.constFind(name);
    if (it == arts.cend()) return {};
    const int pad = qCeil(pixels * margin), side = pixels + pad * 2;
    const auto paint = [&](const std::function<void(QPainter &)> &act) {
        QImage sheet(side, side, QImage::Format_Alpha8);
        sheet.fill(0);
        QPainter pen(&sheet);
        pen.setRenderHint(QPainter::Antialiasing);
        pen.translate(pad, pad);
        pen.scale(pixels / it->box, pixels / it->box);
        act(pen);
        return sheet;
    };
    const auto ink = paint([&](QPainter &pen) {
        if (stroke > 0 && !it->line.isEmpty()) pen.strokePath(it->line, QPen(Qt::black, stroke, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        if (!it->solid.isEmpty()) pen.fillPath(it->solid, Qt::black);
    });
    const auto fill = paint([&](QPainter &pen) { if (!it->line.isEmpty()) pen.fillPath(it->line, Qt::black); });
    QImage out(side, side, QImage::Format_RGBA8888);
    for (int y = 0; y < side; ++y) {
        const auto *a = ink.constScanLine(y), *b = fill.constScanLine(y);
        auto *to = out.scanLine(y);
        for (int x = 0; x < side; ++x, to += 4) { to[0] = a[x]; to[1] = b[x]; to[2] = 0; to[3] = 255; }
    }
    return out;
}

Icon::Icon(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    setImplicitSize(m_size, m_size);
    living.insert(this);
}
Icon::~Icon() { living.remove(this); }

QColor Icon::color() const { return m_own ? m_color : Look::self->ink; }
qreal Icon::stroke() const { if (m_stroke >= 0) return m_stroke; const auto it = arts.constFind(m_name); return it == arts.cend() ? 0 : it->width; }

void Icon::setSize_(qreal to) {
    if (m_size == to) return;
    m_size = to;
    setImplicitSize(to, to);
    update();
    emit sized();
}

void Icon::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    if (now.size() != before.size()) update();
}

void Icon::itemChange(ItemChange change, const ItemChangeData &value) {
    if (change == ItemDevicePixelRatioHasChanged || change == ItemSceneChange) update();
    QQuickItem::itemChange(change, value);
}

QSGNode *Icon::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    const auto ink = color();
    if (m_name.isEmpty() || m_size <= 0 || (ink.alpha() == 0 && m_inside.alpha() == 0) || !arts.contains(m_name)) {
        delete old;
        return nullptr;
    }
    // 画大一倍再缩回去：放大一点点的动画里也清楚。大小在变的时候取整，不会每一帧都重画一张
    const int pixels = qBound(8, qCeil(m_size * window()->effectiveDevicePixelRatio() / 2) * 4, 512);
    const auto spot = IconSheet::of(window())->spot(m_name, pixels, float(stroke()));
    if (spot.isNull()) { delete old; return nullptr; }
    auto *node = static_cast<DabNode *>(old);
    if (!node) node = new DabNode(window());
    Dab look{};
    brush::pack(look.fill, ink);
    brush::pack(look.stroke, m_inside);
    look.more[0] = brush::Mask;
    look.more[3] = 1;
    const qreal pad = m_size * qCeil(pixels * IconSheet::margin) / pixels;
    node->lay({-pad, -pad, m_size + pad * 2, m_size + pad * 2}, spot, look);
    return node;
}
