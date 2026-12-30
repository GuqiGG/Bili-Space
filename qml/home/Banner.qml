import QtQuick
import QtQuick.Effects
import BiliSpace
import BiliSpace.Core

// 首页顶上的横幅，跟着鼠标左右挪一点点
Item {
    id: banner
    clip: true
    height: Math.max(100, Math.min(142, width * .08))
    property real lean: 0
    Behavior on lean { enabled: !Theme.still; NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
    Rectangle { anchors.fill: parent; color: Theme.dark ? "#161618" : "#e3e5e7" }
    Picture { anchors.fill: parent; scale: 1.025; transform: Translate { x: banner.lean } address: Feed.banner }
    Rectangle { anchors.fill: parent; visible: !!Feed.banner; gradient: Gradient { GradientStop { position: 0; color: "#66000000" } GradientStop { position: 1; color: "transparent" } } }
    Item {
        id: brand
        readonly property real px: Math.max(26, Math.min(38, banner.width * .025))
        anchors.centerIn: parent
        width: words.width + 40; height: words.height + 40
        visible: false
        layer.enabled: true
        Row {
            id: words
            anchors.centerIn: parent
            Label { text: "Bili "; family: App.displayFont; px: brand.px; tracking: -1; color: "white" }
            Label { text: "Space"; family: App.displayFont; px: brand.px; tracking: -1; color: Theme.accent }
        }
    }
    MultiEffect { anchors.fill: brand; source: brand; shadowEnabled: true; shadowColor: "#0a2019"; shadowBlur: .5; shadowVerticalOffset: 2; blurMax: 20 }
    HoverHandler { onPointChanged: banner.lean = hovered ? (point.position.x / banner.width - .5) * 12 : 0; onHoveredChanged: if (!hovered) banner.lean = 0 }
}
