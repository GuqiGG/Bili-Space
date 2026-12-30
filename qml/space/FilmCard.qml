import QtQuick
import BiliSpace
import BiliSpace.Core

// 个人主页里的视频卡：标题 13 号两行，下面一行小字是日期或者 UP 主
Item {
    id: tile
    property var card
    property bool later: false
    // 有 UP 主的（收藏、点赞）写名字，note 接在后面
    property bool named: false
    property string note: card?.date ?? ""
    signal play
    signal owner
    signal keep
    property bool own: false
    signal dots(var from)
    readonly property real coverH: width * 9 / 16
    height: coverH + 66
    Item {
        width: parent.width; height: tile.coverH
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 6; plain: true; address: tile.card?.cover ?? ""; opacity: tile.card?.gone ? .4 : 1 }
        Loader { anchors.fill: parent; active: over.hovered && !tile.card?.gone; sourceComponent: Glimpse { card: tile.card } }
        CoverStats { width: parent.width; anchors.bottom: parent.bottom; card: tile.card; px: 13; dark: .8; hushed: over.hovered }
        // 看到哪了
        Item {
            visible: (tile.card?.part ?? 0) > 0 && !over.hovered
            anchors.bottom: parent.bottom; width: parent.width; height: 3; clip: true
            Rectangle { y: -3; width: parent.width; height: 6; bottomLeftRadius: 6; bottomRightRadius: 6; color: "#59ffffff" }
            Rectangle { y: -3; width: parent.width * (tile.card?.part ?? 0); height: 6; bottomLeftRadius: 6; bottomRightRadius: tile.card?.part >= .99 ? 6 : 0; color: "#fb7299" }
        }
        Item {
            visible: !!tile.card?.badge && !over.hovered
            anchors { right: parent.right; rightMargin: 8 }
            y: 8; width: mark.implicitWidth + 10; height: 20
            Plate { anchors.fill: parent; radius: 4; plain: true; color: "#ff6699" }
            Label { id: mark; anchors.centerIn: parent; raw: true; text: tile.card?.badge ?? ""; px: 12; color: "white" }
        }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.play() }
        Loader {
            x: 8; y: 8
            active: tile.own && over.hovered && !tile.card?.gone
            sourceComponent: Item {
                id: knob
                objectName: "filmDots"
                width: 28; height: 28
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc212121" }
                Icon { anchors.centerIn: parent; name: "dots"; size: 16; color: "white" }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: tile.dots(knob) }
            }
        }
        Loader {
            anchors { right: parent.right; rightMargin: 8 }
            y: 8
            active: over.hovered && !tile.card?.gone
            sourceComponent: Item {
                objectName: "filmLater"
                width: hot.hovered && tile.width >= 150 ? words.implicitWidth + 32 : 28; height: 28
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc212121" }
                Glyph { x: 3; y: 3; name: tile.later ? "check" : "watchNext"; size: 22 }
                Label { id: words; visible: parent.width > 28; x: 29; anchors.verticalCenter: parent.verticalCenter; text: tile.later ? "已添加稍后再看" : "添加至稍后再看"; color: "white"; px: 14 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: tile.keep() }
            }
        }
    }
    HitText {
        y: tile.coverH + 10; width: parent.width
        shown: tile.card?.gone ? "已失效视频" : tile.card?.shown ?? ""
        px: 13; line: 18; bold: true; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight
        color: titled.hovered ? "#00aeec" : Theme.text1
        Behavior on color { ColorAnimation { duration: 200 } }
        HoverHandler { id: titled; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.play() }
    }
    Label { visible: !tile.named; y: tile.coverH + 50; height: 16; text: tile.note; px: 12; color: Theme.text3 }
    Owner { visible: tile.named; y: tile.coverH + 50; width: parent.width; card: ({ name: tile.card?.name ?? "", date: tile.note }); px: 12; mark: 16; onPicked: tile.owner() }
}
