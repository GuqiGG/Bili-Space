import QtQuick
import BiliSpace
import BiliSpace.Core

// 顶栏下面弹出来的卡片。出现和消失都从当前状态接着走，来回快速移动鼠标不会跳
Item {
    id: card
    property bool open: false
    property real corner: 21
    property bool plain: false
    // 磨砂：要糊的是哪一层。这一层不能是自己的上级，所以卡片要放到界面那层外面
    property Item behind: null
    property bool frosted: false
    property color color: Theme.panel
    property color outline: "transparent"
    property real rise: -6
    property real small: .97
    property real smallY: small
    property int enterMs: 300
    property real fadeAt: .45
    property int leaveMs: 140
    property var curve: Curves.ease
    property real shadeBlur: 48
    property real shadeY: 18
    property color shadeColor: "#55000000"
    property real shown: 0
    property real k: 0
    readonly property alias hovered: hover.hovered
    default property alias content: inner.data

    visible: shown > 0 || open
    enabled: open
    transformOrigin: Item.Top
    transform: [
        Scale { origin.x: card.originX; origin.y: card.originY; xScale: 1 - (1 - card.small) * (1 - card.k); yScale: 1 - (1 - card.smallY) * (1 - card.k) },
        Translate { y: card.rise * (1 - card.k) }
    ]
    property real originX: width / 2
    property real originY: height / 2
    onOpenChanged: {
        come.stop(); go.stop()
        if (Theme.still) { shown = k = open ? 1 : 0; return }
        if (open) come.start(); else go.start()
    }
    ParallelAnimation {
        id: come
        NumberAnimation { target: card; property: "shown"; to: 1; duration: card.enterMs * card.fadeAt }
        NumberAnimation { target: card; property: "k"; to: 1; duration: card.enterMs; easing: card.curve }
    }
    ParallelAnimation {
        id: go
        NumberAnimation { target: card; property: "shown"; to: 0; duration: card.leaveMs; easing: Curves.leave }
        NumberAnimation { target: card; property: "k"; to: .4; duration: card.leaveMs; easing: Curves.leave }
        onFinished: if (!card.open) card.k = 0
    }
    // 淡入淡出时整块一起变透明，不然底板、阴影、文字各淡各的，会互相透出来。四周多留一圈给阴影
    Item {
        x: -room; y: -room
        width: card.width + 2 * room; height: card.height + 2 * room
        readonly property real room: 90
        opacity: card.shown
        layer.enabled: card.shown > 0 && card.shown < 1
        layer.smooth: true
        Item {
            x: parent.room; y: parent.room
            width: card.width; height: card.height
            Shade { corner: card.corner; blur: card.shadeBlur; offset: Qt.vector2d(0, card.shadeY); color: card.shadeColor }
            Loader { anchors.fill: parent; active: card.frosted && card.visible; sourceComponent: Frost { radius: card.corner; behind: card.behind; nudge: [card.x, card.y, card.k] } }
            Plate { visible: !card.frosted; anchors.fill: parent; radius: card.corner; plain: card.plain; color: card.color; borderColor: card.outline; borderWidth: card.outline.a > 0 ? 1 : 0 }
            // 挡住点击，不漏给下面
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
            HoverHandler { id: hover }
            Item { id: inner; anchors.fill: parent }
        }
    }
}
