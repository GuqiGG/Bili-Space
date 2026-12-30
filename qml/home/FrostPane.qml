import QtQuick
import BiliSpace
import BiliSpace.Core

// 测试版磨砂的底：有壁纸就透出抹匀了的壁纸，没有就是带一点强调色的底色
Item {
    id: pane
    property Item page
    property real radius: 16
    // 列表滚动、窗口变大时重新找位置
    readonly property point at: { const watch = [page?.offset, page?.width, page?.height, width, height]; return page ? mapToItem(page, 0, 0) : Qt.point(0, 0) }
    readonly property Image paper: page?.paper ?? null
    Shade { corner: pane.radius; blur: 24; offset: Qt.vector2d(0, 7); color: Theme.dark ? "#26000000" : "#12272733" }
    Rectangle { visible: !glass.visible; anchors.fill: parent; radius: pane.radius; color: Theme.glass }
    ShaderEffect {
        id: glass
        anchors.fill: parent
        visible: pane.paper?.status === Image.Ready
        readonly property var paper: pane.paper
        readonly property real radius: pane.radius
        readonly property size size: Qt.size(width, height)
        readonly property color tint: Theme.glass
        // 壁纸是铺满裁切的，换算到图上
        readonly property vector4d area: {
            const w = pane.page?.width || 1, h = pane.page?.height || 1, iw = pane.paper?.implicitWidth || 1, ih = pane.paper?.implicitHeight || 1, k = Math.max(w / iw, h / ih), ox = (iw * k - w) / 2, oy = (ih * k - h) / 2
            return Qt.vector4d((pane.at.x + ox) / (iw * k), (pane.at.y + oy) / (ih * k), pane.width / (iw * k), pane.height / (ih * k))
        }
        fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/frost.frag.qsb"
    }
}
