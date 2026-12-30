#include "tap.h"

#include <QQuickWindow>
#include <QtQuick/private/qquickitem_p.h>
#include <algorithm>

// 真正接收哪些键（MouseArea、列表、输入框）。只挂着 Tap、PointHandler 的不算，它们只是看着，
// 可是 acceptedMouseButtons() 会把它们也算成全收
static Qt::MouseButtons takes(QQuickItem *item) {
    // MouseArea 的 enabled 是它自己的，和 isEnabled() 不是一回事，要按属性名读
    if (!item->property("enabled").toBool()) return Qt::NoButton;
    const auto *d = QQuickItemPrivate::get(item);
    if (!d->hasPointerHandlers()) return item->acceptedMouseButtons();
    Qt::MouseButtons buttons = d->extra->acceptedMouseButtonsWithoutHandlers;
    return buttons.setFlag(Qt::LeftButton, d->extra.tag().testFlag(QQuickItemPrivate::LeftMouseButtonAccepted));
}

enum class Found { Nothing, Me, Cover };

// 从最上面往下找，先碰到自己就是没被盖住，先碰到别的接收点击的东西就是被盖住了。
// 自己里面的东西（输入框、小按钮）不算盖住自己
static Found search(QQuickItem *item, const QQuickItem *me, QPointF scene, Qt::MouseButtons buttons) {
    if (item == me) return Found::Me;
    if (!item->isVisible() || !item->isEnabled()) return Found::Nothing;
    const auto at = item->mapFromScene(scene);
    const bool inside = item->contains(at);
    if (item->clip() && !inside) return Found::Nothing;
    auto children = item->childItems();
    std::stable_sort(children.begin(), children.end(), [](auto *a, auto *b) { return a->z() < b->z(); });
    auto child = children.crbegin();
    for (; child != children.crend() && (*child)->z() >= 0; ++child)
        if (const auto found = search(*child, me, scene, buttons); found != Found::Nothing) return found;
    // 自己的上级垫在自己下面，不会先碰到：要么已经在孩子里找到自己，要么自己在 z 小于 0 的那几个里
    if (inside && (takes(item) & buttons) && !item->isAncestorOf(me)) return Found::Cover;
    for (; child != children.crend(); ++child)
        if (const auto found = search(*child, me, scene, buttons); found != Found::Nothing) return found;
    return Found::Nothing;
}

bool Tap::wantsEventPoint(const QPointerEvent *event, const QEventPoint &point) {
    if (point.state() == QEventPoint::Pressed && parentItem() && parentItem()->window()) {
        const auto *mouse = event->isSinglePointEvent() ? static_cast<const QSinglePointEvent *>(event) : nullptr;
        const Qt::MouseButtons buttons = mouse && mouse->button() != Qt::NoButton ? mouse->button() : Qt::LeftButton;
        if (search(parentItem()->window()->contentItem(), parentItem(), point.scenePosition(), buttons) == Found::Cover) return false;
    }
    return QQuickTapHandler::wantsEventPoint(event, point);
}
