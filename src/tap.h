#pragma once
#include <QtQuick/private/qquicktaphandler_p.h>

// 界面里的点击都用它，不直接用 TapHandler。
// Qt 会把同一下点击发给这个位置上所有的 TapHandler，上面盖着菜单、垫着 MouseArea 也照样发，
// 结果点菜单的时候下面的视频也被点开。这里按下时先看上面有没有盖着能点的东西，有就不理
class Tap : public QQuickTapHandler {
    Q_OBJECT
    QML_ELEMENT
public:
    explicit Tap(QQuickItem *parent = nullptr) : QQuickTapHandler(parent) {}

protected:
    bool wantsEventPoint(const QPointerEvent *event, const QEventPoint &point) override;
};
