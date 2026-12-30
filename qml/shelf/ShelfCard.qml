import QtQuick
import BiliSpace
import BiliSpace.Core

// 历史和稍后再看里的一条。listed 是一行一条；beside 时垃圾桶在标题右边（历史），不然在最下面一行（稍后再看）。
// card：title cover badge grey（灰底角标） left（播放量） right（时长、看到哪） part（看了多少） name person（有 UP 图标） date
//       note（右下角或第三行） device sub（番剧总共几话） said（弹幕数） gone
Item {
    id: tile
    property var card
    property bool listed: false
    property bool beside: false
    property bool managing: false
    property bool chosen: false
    property color tone: "#00aeec"
    property real gap: 10
    signal open
    signal owner
    signal drop
    signal choose
    readonly property real coverW: listed ? 178 : width
    readonly property real coverH: listed ? 100.1 : width * 9 / 16
    readonly property bool named: !!card?.name
    function hit() { if (managing) choose(); else open() }
    height: listed ? 100.1 : coverH + gap + 66
    component Bin: Item {
        id: bin
        property real size: 22
        objectName: "drop-" + tile.objectName
        width: size; height: size
        Icon { anchors.fill: parent; size: bin.size; name: "trash"; color: bin_.hovered ? "#00aeec" : tile.beside && !tile.listed ? Theme.text2 : Theme.text3; Behavior on color { ColorAnimation { duration: 200 } } }
        HoverHandler { id: bin_; enabled: !tile.managing; cursorShape: Qt.PointingHandCursor }
        Tap { enabled: !tile.managing; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: tile.drop() }
    }
    component Who: Item {
        id: who
        property real px: 13
        property real mark: 18
        readonly property color ink: hot.hovered && tile.card?.person ? "#00aeec" : Theme.text3
        width: Math.min(room, lead + name.implicitWidth); height: 18
        property real room: 100
        readonly property real lead: tile.card?.person ? mark + 2 : 0
        Glyph { visible: tile.card?.person === true; name: "up_"; size: who.mark; color: who.ink; anchors.verticalCenter: parent.verticalCenter }
        Label { id: name; x: who.lead; width: Math.max(0, parent.width - x); height: 18; elide: Text.ElideRight; raw: true; text: tile.card?.name ?? ""; px: who.px; color: who.ink }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (tile.managing) tile.choose(); else if (tile.card?.person) tile.owner(); else tile.open() }
    }
    Item {
        width: tile.coverW; height: tile.coverH
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 6; plain: true; address: tile.card?.cover ?? ""; opacity: tile.card?.gone ? .4 : 1 }
        Loader { anchors.fill: parent; active: over.hovered && !tile.managing && !!tile.card?.bvid && !tile.card?.gone; sourceComponent: Glimpse { card: tile.card } }
        Item {
            anchors.bottom: parent.bottom; width: parent.width; height: 38
            opacity: over.hovered && !!tile.card?.bvid && !tile.managing ? 0 : 1
            Behavior on opacity { enabled: !Theme.still; SequentialAnimation { PauseAnimation { duration: 200 } NumberAnimation { duration: 200 } } }
            // 稍后再看一行一条时没有渐变，时长自己带小黑底
            readonly property bool pill: tile.listed && !tile.beside
            Plate { visible: !parent.pill; anchors.fill: parent; plain: true; bottomLeft: 6; bottomRight: 6; color: "#cc000000"; fading: true }
            Row { visible: !!tile.card?.left && !tile.listed; x: 8; y: 14; spacing: 2; Glyph { name: "views"; size: 18 } Label { height: 18; text: tile.card?.left ?? ""; px: 13; color: "white" } }
            Rectangle { visible: parent.pill && !!tile.card?.right; x: time.x - 4; y: time.y; width: time.width + 8; height: 18; radius: 4; antialiasing: true; color: "#66000000" }
            Label { id: time; anchors { right: parent.right; rightMargin: parent.pill ? 10 : 8 } y: 14; height: 18; text: tile.card?.right ?? ""; px: 13; color: "white" }
            Item {
                visible: (tile.card?.part ?? 0) > 0
                anchors.bottom: parent.bottom; width: parent.width; height: 3; clip: true
                Rectangle { y: -3; width: parent.width; height: 6; bottomLeftRadius: 6; bottomRightRadius: 6; color: "#80000000" }
                Rectangle { y: -3; width: parent.width * Math.min(1, tile.card?.part ?? 0); height: 6; bottomLeftRadius: 6; bottomRightRadius: tile.card?.part >= .99 ? 6 : 0; color: "#fb7299" }
            }
        }
        Item {
            visible: !!tile.card?.badge
            anchors { right: parent.right; rightMargin: 8 }
            y: 8; width: tag.implicitWidth + 8; height: 20
            Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: tile.card?.grey ? "#99000000" : "#ff6699" }
            Label { id: tag; anchors.centerIn: parent; raw: true; text: tile.card?.badge ?? ""; px: 13; color: "white" }
        }
        // 批量管理时的勾
        Rectangle {
            objectName: "tick-" + tile.objectName
            visible: tile.managing
            x: 8; y: 8; width: 24; height: 24; radius: 3; antialiasing: true
            color: tile.chosen ? tile.tone : "#33000000"; border { width: .8; color: tile.chosen ? tile.tone : "white" }
            Icon { visible: tile.chosen; anchors.centerIn: parent; size: 18; name: "check"; stroke: 2.4; color: "white" }
        }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.hit() }
    }
    // ---- 格子
    Item {
        visible: !tile.listed
        y: tile.coverH + tile.gap; width: parent.width; height: 66
        Label { objectName: "title-" + tile.objectName; width: parent.width - (tile.beside ? 30 : 16); wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: tile.card?.gone ? "已失效视频" : tile.card?.title ?? ""; px: 15; line: 22; bold: true; color: named_.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } HoverHandler { id: named_; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.hit() } }
        Bin { visible: tile.beside; x: parent.width - 22 }
        Who { y: 48; room: parent.width - (tile.beside ? corner.width + 8 : 30 + date.implicitWidth) }
        Label { id: date; visible: !tile.beside; x: 20 + Math.min(parent.width - 30 - implicitWidth - 20, nameW.implicitWidth); y: 48; height: 18; text: tile.card?.date ? "· " + tile.card.date : ""; px: 13; color: Theme.text3; Label { id: nameW; visible: false; raw: true; text: tile.card?.name ?? ""; px: 13 } }
        Row { id: corner; visible: tile.beside; anchors.right: parent.right; y: 48; spacing: 2; Icon { visible: !!tile.card?.device; size: 18; name: tile.card?.device ?? ""; color: Theme.text3 } Label { height: 18; text: tile.card?.note ?? ""; px: 13; color: Theme.text3 } }
        Bin { visible: !tile.beside; size: 18; x: parent.width - 18; y: 48 }
    }
    // ---- 一行一条
    Item {
        visible: tile.listed
        x: 190; width: parent.width - x; height: parent.height
        Label { width: parent.width - 80; height: 24; elide: Text.ElideRight; text: tile.card?.gone ? "已失效视频" : tile.card?.title ?? ""; px: 16; bold: true; color: long_.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: long_; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.hit() } }
        Bin { x: parent.width - 22; y: 1; size: tile.beside ? 16 : 22 }
        Row { y: 31; spacing: 13; Who { room: 420; px: 14; mark: tile.beside ? 16 : 18 } Rectangle { visible: !!tile.card?.sub; y: 2; width: .8; height: 14; color: Theme.dark ? "#45454c" : "#c9ccd0" } Label { visible: !!tile.card?.sub; height: 18; text: tile.card?.sub ?? ""; px: 14; color: Theme.text3 } }
        Row { visible: tile.beside; y: 55; spacing: 2; Icon { visible: !!tile.card?.device; y: 1; size: 16; name: tile.card?.device ?? ""; color: Theme.text3 } Label { height: 18; text: tile.card?.note ?? ""; px: 14; color: Theme.text3 } }
        Row { visible: !tile.beside; y: 55; spacing: 2; Glyph { name: "viewsRow"; size: 18; color: Theme.text3 } Label { height: 18; text: tile.card?.left ?? ""; px: 14; color: Theme.text3 } Item { width: 16; height: 1 } Glyph { name: "danmakuRow"; size: 18; color: Theme.text3 } Label { height: 18; text: tile.card?.said ?? ""; px: 14; color: Theme.text3 } }
    }
}
