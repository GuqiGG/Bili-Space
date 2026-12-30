import QtQuick
import BiliSpace
import BiliSpace.Core

// 选话题：不打字时是推荐的，打字就去搜
PopCard {
    id: box
    property var pick: null
    property var topics: []
    property int page: 1
    property bool more: false
    property bool busy: false
    property int turn: 0
    signal say(string text)
    // 关掉以后键盘还回去
    signal shut
    onOpenChanged: if (!open && word.editing) shut()
    width: 360; height: 320
    corner: 6; plain: true; small: .97; originX: 40; originY: 12
    color: Theme.dark ? "#202023" : "#ffffff"
    function start() { word.text = ""; open = true; word.forceActiveFocus(); ask(1) }
    function ask(n) {
        const now = ++turn
        busy = true; page = n
        if (n === 1) { list.contentY = 0; topics = [] }
        Account.get("/x/topic/pub/search", { keywords: word.text.trim(), content: "", page_size: 20, page_num: n, web_location: "333.1365" }, (data, error) => {
            if (now !== turn) return
            busy = false
            if (error) return say(error)
            const fresh = Array.from(data?.topic_items ?? [])
            topics = topics.concat(fresh); more = fresh.length >= 20
        })
    }
    Timer { id: soon; interval: 250; onTriggered: box.ask(1) }
    Item {
        x: 16; y: 16; width: 328; height: 32
        Plate { anchors.fill: parent; radius: 16; plain: true; color: Theme.dark ? "#29292e" : "#f1f2f3" }
        Icon { x: 8; y: 8; size: 16; name: "search"; color: Theme.text3 }
        TextLine { id: word; name: "topicWord"; anchors { fill: parent; leftMargin: 30; rightMargin: 12 } px: 13.3; hint: "搜索话题"; hintColor: Theme.text3; color: Theme.text1; onEdited: soon.restart(); onAccepted: if (box.topics.length) { box.open = false; box.pick?.(box.topics[0]) } onEscaped: box.open = false }
    }
    Flickable {
        id: list
        y: 56; width: parent.width; height: 262; clip: true
        contentHeight: rows.height; boundsBehavior: Flickable.StopAtBounds
        onContentYChanged: if (box.more && !box.busy && contentY + height > contentHeight - 120) box.ask(box.page + 1)
        Wheel { view: list }
        Column {
            id: rows
            width: parent.width
            Repeater {
                model: box.topics
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    objectName: "topic-" + index
                    width: rows.width; height: 59
                    Rectangle { anchors.fill: parent; color: Theme.text1; opacity: on.hovered ? .06 : 0 }
                    Icon { x: 16; y: 12; size: 16; name: "topic"; color: "#00aeec" }
                    Label { x: 36; y: 10; width: parent.width - 52; height: 20; elide: Text.ElideRight; text: row.modelData.name; px: 14; bold: true; color: Theme.text1 }
                    Label { x: 36; y: 31; width: parent.width - 52; height: 17; elide: Text.ElideRight; text: row.modelData.stat_desc ?? ""; px: 12; color: Theme.text3 }
                    HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { box.open = false; box.pick?.(row.modelData) } }
                }
            }
        }
        Label { visible: !box.topics.length; width: list.width; height: 80; horizontalAlignment: Text.AlignHCenter; text: box.busy ? "加载中..." : "没有找到相关话题"; px: 13; color: Theme.text3 }
    }
}
