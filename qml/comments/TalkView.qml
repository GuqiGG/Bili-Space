import QtQuick
import BiliSpace
import BiliSpace.Core

// 评论区。side 是右栏那份。只有看得见的几条真的画出来，滚走的拆掉、留着高度
Item {
    id: panel
    property Talk talk
    property var desk
    property bool side: false
    // 外面滚动的那一层，和这一块在里面的位置
    property Flickable view
    property real base: 0
    readonly property real seenTop: view ? view.contentY - base : 0
    readonly property real seenBottom: seenTop + (view ? view.height : 0)
    // 上面的输入框滚出去了、评论还在屏幕上：底下补一个
    readonly property bool sunk: seenTop > 50 + box.height && seenBottom < height + 200
    height: list.y + column.height + tail.height
    Accessible.role: Accessible.Grouping
    Accessible.name: "评论"

    Label { id: title; y: -1; height: 30; text: "评论"; px: 20; bold: true; color: Theme.text1 }
    Label { x: 46; y: 4.2; height: 19.5; text: panel.talk.count > 0 ? panel.talk.amount(panel.talk.count) : ""; px: 13; bold: true; color: Theme.text3; Component.onCompleted: panel.wide = Qt.binding(() => implicitWidth) }
    property real wide: 20
    Row {
        x: 46 + panel.wide + 30; height: 28
        component Way: Label { id: way; property int mode; height: 28; width: 38; leftPadding: 6; px: 13; bold: panel.talk.mode === mode; color: panel.talk.mode === mode || on.hovered ? Theme.text1 : Theme.text3; HoverHandler { id: on; cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.talk.flip(way.mode) } }
        Way { objectName: "talkHot"; mode: 3; text: "最热" }
        Item { width: 12.8; height: 28; Rectangle { x: 6; y: 8.6; width: .8; height: 11; color: Theme.text3 } }
        Way { objectName: "talkNew"; mode: 2; text: "最新" }
    }
    RemarkBox { id: box; objectName: panel.side ? "sideBox" : "mainBox"; visible: !panel.talk.shut; y: 50; width: parent.width; height: implicitHeight; talk: panel.talk; desk: panel.desk }
    Item {
        id: list
        y: panel.talk.shut ? 50 : 64 + box.height; width: parent.width; height: column.height
        Column {
            id: column
            width: parent.width
            Repeater {
                id: slots
                model: panel.talk.rows
                Item {
                    id: slot
                    required property int n
                    required property int index
                    readonly property Remark note: panel.talk.all[n] ?? null
                    objectName: "remark-" + index
                    width: column.width
                    height: body.item ? body.item.implicitHeight : (panel.side ? note?.tallSide : note?.tallMain) || 150
                    onHeightChanged: if (body.item && note) { if (panel.side) note.tallSide = height; else note.tallMain = height }
                    readonly property real top_: list.y + y
                    property bool near: false
                    // 正在写回复的不拆
                    property bool held: false
                    Loader {
                        id: body
                        width: parent.width
                        active: !!slot.note && (slot.near || slot.held)
                        asynchronous: true
                        sourceComponent: Thread { width: slot.width; note: slot.note; talk: panel.talk; desk: panel.desk; onBusyChanged: slot.held = busy }
                    }
                }
            }
        }
    }
    readonly property bool hungry: visible && seenBottom > height - 1200 && talk.oid !== "" && !talk.busy && !talk.done && !talk.shut && !talk.problem
    // 等新来的几条排好了、高度对了再看还要不要
    onHungryChanged: if (hungry) feed.restart()
    Timer { id: feed; interval: 50; onTriggered: if (panel.hungry) panel.talk.more() }
    // 看得见的才画。放到这一轮事件最后统一算，不和高度互相牵着
    function sweep() {
        const from = seenTop - 1000, to = seenBottom + 1000
        for (let i = 0; i < slots.count; i++) { const slot = slots.itemAt(i); if (slot) slot.near = visible && slot.top_ < to && slot.top_ + slot.height > from }
    }
    onSeenTopChanged: Qt.callLater(sweep)
    onSeenBottomChanged: Qt.callLater(sweep)
    onVisibleChanged: Qt.callLater(sweep)
    onHeightChanged: Qt.callLater(sweep)
    Component.onCompleted: Qt.callLater(sweep)
    Item {
        id: tail
        y: list.y + column.height; width: parent.width; height: 90
        readonly property bool guest: !Account.signedIn && panel.talk.done && panel.talk.all.length < panel.talk.count
        Label {
            objectName: "talkTail"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 30; px: 13; color: tail.guest && more.hovered ? "#00aeec" : Theme.text3
            text: panel.talk.shut ? "评论功能已关闭" : panel.talk.problem ? panel.talk.problem : panel.talk.busy || !panel.talk.done ? "正在加载…" : tail.guest ? "登录后查看更多评论" : panel.talk.all.length ? "没有更多评论" : "你还没有评论！"
            HoverHandler { id: more; enabled: tail.guest; cursorShape: Qt.PointingHandCursor }
            Tap { enabled: tail.guest; onTapped: panel.talk.login() }
        }
        PillButton { objectName: "talkRetry"; visible: !!panel.talk.problem; anchors.horizontalCenter: parent.horizontalCenter; y: 54; text: "再试一次"; onClicked: { panel.talk.problem = ""; panel.talk.more() } }
    }
}
