import QtQuick
import BiliSpace
import BiliSpace.Core

// 推荐里的视频和直播。字号跟着卡片宽度走：240 像素以上是原来的大小，再窄就缩小。
// 悬停才用得到的东西都等鼠标上来再建，滚动时一屏几十张卡片才不会卡
Item {
    id: tile
    property var card
    // 特别宽的窗口里图标和行高大一号
    property bool big: false
    readonly property real infoH: Math.max(big ? 71 : 65, title.height + 4 + owner_.height)
    property bool menuOpen: false
    readonly property bool live: card?.kind === "live"
    readonly property bool angry: !!card?.disliked
    readonly property real coverH: width * 9 / 16
    readonly property real titlePx: live ? 15 : Math.max(11, Math.min(15, width * .0625))
    readonly property real smallPx: live ? 13 : Math.max(10, Math.min(13, width * .054))
    readonly property bool over: coverHover.hovered || infoHover.hovered
    signal play
    signal owner
    signal menu(Item dots)

    height: angry ? coverH : coverH + 8 + infoH
    opacity: card?.leaving ? 0 : 1
    Behavior on opacity { enabled: tile.card?.leaving === true; NumberAnimation { duration: 300 } }

    property Item page
    Loader { active: Theme.frost && !tile.angry && !!tile.page; x: -8; y: -8; width: tile.width + 16; height: tile.height + 14; sourceComponent: FrostPane { page: tile.page } }
    Item {
        id: cover
        width: parent.width; height: tile.coverH
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Picture { visible: !tile.angry; anchors.fill: parent; radius: 6; plain: true; address: tile.card?.cover ?? ""; opacity: tile.card?.seen ? .62 : 1 }
        Loader { anchors.fill: parent; active: coverHover.hovered && !tile.live && !tile.angry && !!tile.card?.cid; sourceComponent: Glimpse { card: tile.card } }
        CoverStats { visible: !tile.angry; width: parent.width; anchors.bottom: parent.bottom; card: tile.card; px: tile.smallPx; eye: tile.live; dark: tile.live ? .5 : .8; icon: tile.live ? 16 : tile.big ? 20 : 18; hushed: coverHover.hovered && !tile.live }
        Loader {
            x: 8; y: 8
            active: tile.card?.seen === true && !tile.angry
            sourceComponent: Item {
                width: seen.implicitWidth + 14; height: 22
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#9e000000" }
                Label { id: seen; anchors.centerIn: parent; text: "看过"; color: "white"; px: 12 }
            }
        }
        HoverHandler { id: coverHover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (!tile.live && !tile.angry) { if (hovered) Ahead.aim(tile.card); else Ahead.calm(tile.card) } }
        // 预加载到哪了：空心圈是没有，转圈是正在，绿勾是好了
        Loader {
            anchors { right: parent.right; rightMargin: coverHover.hovered ? 44 : 10; top: parent.top; topMargin: 13 }
            active: Ahead.on && !tile.live && !tile.angry && !!tile.card?.bvid
            sourceComponent: Rectangle {
                id: mark
                readonly property string now: Ahead.bvid === tile.card.bvid ? Ahead.stage : ""
                width: 16; height: 16; radius: 8
                color: now === "ready" ? "#2fbf5b" : "#59000000"
                border { width: now === "ready" ? 0 : 2; color: now === "busy" ? "#59ffffff" : "#d9ffffff" }
                Icon { visible: mark.now === "ready"; anchors.centerIn: parent; size: 12; name: "check"; color: "white" }
                Item { visible: mark.now === "busy"; anchors.fill: parent; Rectangle { x: 6; y: 0; width: 4; height: 4; radius: 2; color: "white" } RotationAnimator on rotation { running: mark.now === "busy"; from: 0; to: 360; duration: 700; loops: Animation.Infinite } }
            }
        }
        Tap { enabled: !tile.angry; onTapped: tile.play() }
        // 稍后再看：放上去才展开文字
        Loader {
            anchors { right: parent.right; rightMargin: 8 }
            y: 8
            active: coverHover.hovered && !tile.live && !tile.angry
            sourceComponent: Item {
                objectName: "later"
                readonly property bool on: tile.card?.later === true
                width: laterHover.hovered && tile.width >= 150 ? words.implicitWidth + 32 : 28; height: 28
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc212121" }
                Glyph { x: 3; y: 3; name: parent.on ? "check" : "watchNext"; size: 22 }
                Label { id: words; visible: parent.width > 28; x: 29; anchors.verticalCenter: parent.verticalCenter; text: parent.on ? "已添加稍后再看" : "添加至稍后再看"; color: "white"; px: 14 }
                HoverHandler { id: laterHover; cursorShape: Qt.PointingHandCursor }
                Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: Feed.later(tile.card) }
            }
        }
        Loader { anchors.fill: parent; active: tile.angry; sourceComponent: Dismissed { card: tile.card; onUndo: Feed.forgive(tile.card) } }
    }
    Item {
        visible: !tile.angry
        y: tile.coverH + 8
        width: parent.width
        height: tile.infoH
        Label {
            id: title
            width: parent.width - 30
            text: (tile.live ? "\u00a0".repeat(Math.ceil(64.6 / (Theme.blank * tile.titlePx))) : "") + (tile.card?.shown ?? tile.card?.title ?? "")
            px: tile.titlePx
            line: tile.live ? 22 : tile.titlePx * 1.45
            bold: true
            wrapMode: Text.Wrap
            lines: 2
            elide: Text.ElideRight
            color: titleHover.hovered ? Theme.blue : Theme.text1
            Behavior on color { ColorAnimation { duration: 200 } }
            HoverHandler { id: titleHover; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: tile.play() }
        }
        Loader { active: tile.live; y: 1.2; sourceComponent: Living { px: 12 } }
        Loader {
            x: parent.width - 18; y: 2
            active: tile.over || tile.menuOpen
            sourceComponent: Item {
                id: dots
                objectName: "dots"
                width: 18; height: 18
                Plate { anchors.fill: parent; radius: 4; plain: true; color: dotsHover.hovered || tile.menuOpen ? Theme.bone : "transparent" }
                Glyph { name: "dots"; size: 18; color: Theme.text2 }
                HoverHandler { id: dotsHover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) tile.menu(dots) }
                Tap { onTapped: tile.menu(dots) }
            }
        }
        Owner { id: owner_; mark: tile.live ? 16 : tile.big ? 19 : 17; y: title.height + 4; width: parent.width; card: tile.card; px: tile.smallPx; block: Prefs.blacklistButtons && !tile.live; onPicked: tile.owner(); onBlocked: Feed.block(tile.card) }
        HoverHandler { id: infoHover }
    }
}
