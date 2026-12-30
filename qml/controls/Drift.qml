import QtQuick
import BiliSpace
import BiliSpace.Core

// 中键滑动，规则和 Chrome 一样：点一下中键，鼠标离圆标越远滚得越快，再点一下或滚一下滚轮就停；按住拖动时松手就停。
// 铺在整个窗口上面，只接中键，左键和滚轮照常落到下面
Item {
    id: drift
    // 去哪里面找能滚的区域
    required property Item inside
    property Flickable view: null
    property point from
    property real gap: 0
    property bool stuck: false
    readonly property bool active: view !== null

    // 鼠标下面最里层、真的能滚的那个
    function find(item, x, y) {
        for (let i = item.children.length - 1; i >= 0; i--) {
            const kid = item.children[i]
            if (!kid.visible || kid === drift || !kid.enabled) continue
            const at = kid.mapFromItem(item, x, y)
            if (kid.clip && !kid.contains(at)) continue
            const deeper = find(kid, at.x, at.y)
            if (deeper) return deeper
            if (kid instanceof Flickable && kid.contains(at) && kid.contentHeight > kid.height + 1) return kid
        }
        return null
    }
    function begin(x, y) { view = find(inside, x, y); from = Qt.point(x, y); gap = 0; stuck = false }
    function stop() { if (view) view.returnToBounds(); view = null; stuck = false }
    // 停在那里滚的时候接管键盘：按任何键都停，Esc 不再往下传。停了以后焦点还给原来的
    property Item before: null
    onStuckChanged: {
        if (stuck) { before = Window.activeFocusItem; forceActiveFocus() }
        else if (activeFocus && before) before.forceActiveFocus()
    }
    Keys.onPressed: event => { if (!stuck) return; stop(); event.accepted = event.key === Qt.Key_Escape }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: drift.stuck ? Qt.AllButtons : Qt.MiddleButton
        hoverEnabled: drift.stuck
        // 点击区自己带着箭头形状，不去掉的话整个窗口的鼠标都被它定成箭头
        cursorShape: undefined
        onPressed: mouse => {
            if (drift.active) { drift.stop(); return }
            drift.begin(mouse.x, mouse.y)
            if (!drift.active) mouse.accepted = false
        }
        onPositionChanged: mouse => drift.gap = mouse.y - drift.from.y
        // 没怎么动就松手：留在那里继续滚，直到再点一下
        onReleased: if (drift.active) { if (Math.abs(drift.gap) > 15) drift.stop(); else drift.stuck = true }
        onCanceled: drift.stop()
        onWheel: wheel => { if (drift.stuck) drift.stop(); wheel.accepted = false }
    }
    // 滚的时候鼠标换成圆点加箭头，朝哪边滚就剩哪边的箭头。平时不能盖在上面：
    // 盖住了，下面的按钮和输入框就换不了鼠标形状
    Item {
        id: dress
        anchors.fill: parent
        visible: drift.active
        readonly property int way: drift.gap < -15 ? -1 : drift.gap > 15 ? 1 : 0
        onWayChanged: Shell.point(dress, way)
        Component.onCompleted: Shell.point(dress, way)
    }
    FrameAnimation {
        running: drift.active
        onTriggered: {
            const view = drift.view, far = Math.abs(drift.gap)
            if (!view || far <= 15) return
            const step = Math.sign(drift.gap) * .008 * Math.pow(far, 2.2) * Math.min(.05, frameTime)
            view.contentY = Math.max(view.originY, Math.min(view.originY + view.contentHeight - view.height, view.contentY + step))
        }
    }
    Connections { target: Application; function onActiveChanged() { if (!Application.active && drift.stuck) drift.stop() } }

    Item {
        x: drift.from.x - width / 2; y: drift.from.y - height / 2
        width: 30; height: 30
        opacity: drift.active ? 1 : 0
        scale: drift.active ? 1 : .6
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 120 } }
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 220; easing: Curves.ease } }
        Shade { corner: 30; blur: 12; offset: Qt.vector2d(0, 2); color: "#55000000" }
        Rectangle { anchors.fill: parent; radius: 15; color: Theme.panel; antialiasing: true }
        Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.ink; antialiasing: true }
        Icon { x: 9; y: 2; size: 12; name: "toTop"; color: drift.gap < -15 ? Theme.accent : Theme.ink }
        Icon { x: 9; y: 16; size: 12; name: "toTop"; rotation: 180; color: drift.gap > 15 ? Theme.accent : Theme.ink }
    }
}
