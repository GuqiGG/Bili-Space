import QtQuick
import BiliSpace
import BiliSpace.Core

// 频道页最上面的大图：几张轮着放，右边一列小图可以点
Item {
    id: banner
    property var cards: []
    property var desk
    // 文字和小图从哪开始、到哪结束
    property real from: 172
    property real to: width - 24
    property int at: 0
    readonly property var card: cards[at] ?? null
    readonly property bool turning: visible && cards.length > 1 && !over.hovered && Qt.application.state === Qt.ApplicationActive
    property real part: 0
    onCardsChanged: { at = 0; part = 0 }
    function turn(to_) { at = (to_ + cards.length) % cards.length; part = 0; if (turning) pace.restart() }
    height: Math.max(300, Math.min(440, width * .32))
    clip: true
    NumberAnimation { id: pace; target: banner; property: "part"; from: 0; to: 1; duration: 7000; running: banner.turning; onFinished: if (banner.turning) banner.turn(banner.at + 1) }
    HoverHandler { id: over }
    Repeater {
        model: banner.cards
        Item {
            id: slide
            required property var modelData
            required property int index
            readonly property bool on: index === banner.at
            // 只留前后两张，其他的不占内存
            readonly property bool close: Math.min(Math.abs(index - banner.at), banner.cards.length - Math.abs(index - banner.at)) <= 1
            anchors.fill: parent
            opacity: on ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 600; easing: Curves.ease } }
            Picture { anchors.horizontalCenter: parent.horizontalCenter; width: Math.max(banner.height * 8 / 3, banner.width * .86); height: banner.height; plain: true; address: slide.close ? slide.modelData.big : "" }
        }
    }
    // 四边化进页面的底色里
    Rectangle { width: Math.max(140, (parent.width - parent.height * 8 / 3) / 2 + 140); height: parent.height; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: .3; color: Theme.page } GradientStop { position: 1; color: Qt.alpha(Theme.page, 0) } } }
    Rectangle { anchors.right: parent.right; width: Math.max(140, (parent.width - parent.height * 8 / 3) / 2 + 140); height: parent.height; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(Theme.page, 0) } GradientStop { position: .7; color: Theme.page } } }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 110; gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(Theme.page, 0) } GradientStop { position: 1; color: Theme.page } } }
    Tap { onTapped: if (banner.card && !tools.hovered && !thumbs.hovered) banner.desk.enter(banner.card) }

    Item {
        id: tools
        readonly property bool hovered: inside.hovered
        x: banner.from; y: parent.height - 81; width: play.width + 70; height: 54
        HoverHandler { id: inside; cursorShape: Qt.PointingHandCursor }
        visible: !!banner.card
        Item {
            id: play
            objectName: "bannerPlay"
            readonly property real most: Math.min(440, banner.to - banner.from - 250)
            width: Math.min(most, 58 + name.width + 8 + brief.implicitWidth + 24); height: 54
            Plate { anchors.fill: parent; radius: 27; plain: true; color: Theme.dark ? (go.hovered ? "#4dffffff" : "#33ffffff") : go.hovered ? "#8c303034" : "#73303034" }
            Plate { x: 4; y: 4; width: 46; height: 46; radius: 23; plain: true; color: "#d44e7d" }
            Icon { x: 15; y: 14; size: 26; name: "playFull"; color: "white" }
            Label { id: name; x: 58; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 220); elide: Text.ElideRight; raw: true; text: banner.card?.title ?? ""; px: 20; bold: true; color: "white"; shadow: true }
            Label { id: brief; x: name.x + name.width + 8; anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, Math.min(implicitWidth, play.most - x - 20)); elide: Text.ElideRight; text: banner.card?.line ?? ""; px: 15; color: "white"; shadow: true }
            HoverHandler { id: go }
            Tap { onTapped: banner.desk.enter(banner.card) }
        }
        Item {
            objectName: "bannerFollow"
            visible: !!banner.card?.sid
            x: play.width + 16; width: 54; height: 54
            readonly property bool on: banner.desk.follows[banner.card?.sid ?? ""] ?? false
            Plate { anchors.fill: parent; radius: 27; plain: true; color: parent.on ? "#d44e7d" : Theme.dark ? (love.hovered ? "#4dffffff" : "#33ffffff") : love.hovered ? "#8c303034" : "#73303034" }
            Icon { anchors.centerIn: parent; size: 24; name: parent.on ? "check" : "heart"; color: "white" }
            HoverHandler { id: love }
            Tap { onTapped: banner.desk.follow(banner.card.sid) }
        }
    }
    // 右边一列小图，当前那张大一点，下面有一条进度
    Item {
        id: thumbs
        readonly property bool hovered: column.hovered
        visible: banner.width >= 860 && banner.cards.length > 1
        x: banner.to - 151; width: 151; y: 40; height: 78 + 54 * Math.min(banner.cards.length - 1, Math.floor((parent.height - 174) / 54))
        clip: true
        HoverHandler { id: column; cursorShape: Qt.PointingHandCursor }
        Item {
            readonly property real tall: 78 + 54 * (banner.cards.length - 1)
            y: -Math.max(0, Math.min(tall - thumbs.height, banner.at * 54 - (thumbs.height - 78) / 2))
            Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 400; easing: Curves.ease } }
            Repeater {
                model: banner.cards
                Item {
                    id: small
                    required property var modelData
                    required property int index
                    readonly property bool on: index === banner.at
                    objectName: "bannerThumb-" + index
                    x: 6; y: index * 54 + (index > banner.at ? 32 : 0); width: 139; height: on ? 78 : 46
                    Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 400; easing: Curves.ease } }
                    Behavior on height { enabled: !Theme.still; NumberAnimation { duration: 400; easing: Curves.ease } }
                    Shade { corner: 8; blur: 24; offset: Qt.vector2d(0, 8); color: small.on ? "#73000000" : "transparent" }
            Plate { anchors.fill: parent; radius: 8; plain: true; color: "#000000" }
                    Picture { anchors.fill: parent; radius: 8; plain: true; address: small.modelData.cover; opacity: small.on || dim.hovered ? 1 : .55; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 200 } } }
                    Label { x: 8; anchors { bottom: parent.bottom; bottomMargin: small.on ? 13 : 5 } width: parent.width - 16; elide: Text.ElideRight; raw: true; text: small.modelData.title; px: 12; bold: small.on; color: "white"; shadow: true }
                    Rectangle { visible: small.on; x: 8; anchors { bottom: parent.bottom; bottomMargin: 7 } width: parent.width - 16; height: 2; radius: 1; color: "#40ffffff"; Rectangle { height: 2; radius: 1; width: parent.width * banner.part; color: "white" } }
                    HoverHandler { id: dim }
                    Tap { onTapped: if (small.on) banner.desk.enter(small.modelData); else banner.turn(small.index) }
                }
            }
        }
    }
}
