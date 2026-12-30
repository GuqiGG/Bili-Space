import QtQuick
import BiliSpace

// 控制栏上面弹出来的深色小框。鼠标在按钮或框里就开着。
// 框不能直接挂在按钮下面：Qt 会记住「这一块里没有东西伸出去」，后来才弹出来的框伸到外面，鼠标就碰不到。
// 所以打开时挂到整页（网页全屏时是整个画面）最上面的 popLayer 里
Item {
    id: menu
    property bool open: false
    // 从哪个按钮弹出来
    property Item button: null
    property real gap: 9
    default property alias content: inner.data
    readonly property alias hovered: over.hovered
    function place() {
        let layer = null
        for (let up = button; up; up = up.parent) if (up.popLayer) layer = up.popLayer
        if (!layer) return
        parent = layer
        const at = button.mapToItem(layer, button.width / 2, 0)
        x = Math.max(4, Math.min(layer.width - width - 4, at.x - width / 2))
        y = Math.max(4, at.y - height - gap)
    }
    Connections { target: menu; function onOpenChanged() { if (menu.open) menu.place() } }
    onWidthChanged: if (open) place()
    onHeightChanged: if (open) place()
    Connections { target: menu.open ? menu.parent : null; function onWidthChanged() { menu.place() } function onHeightChanged() { menu.place() } }
    // 网页的这些框没有渐显，直接出现、直接消失
    visible: open
    // 里面有输入框时，点在框里不算离开
    readonly property bool nest: true
    // 要挂在框自己身上：里面的每一行也会收悬停，挂在旁边的收不到。margin 填上按钮和框之间的缝
    HoverHandler { id: over; margin: menu.gap + 2 }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: "#e6141414" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    Item { id: inner; anchors.fill: parent }
}
