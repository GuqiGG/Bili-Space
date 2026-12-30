import QtQuick
import BiliSpace
import BiliSpace.Core

// 弹幕列表，点标题展开。点表头换排序，双击一条跳到它出现的时间
Item {
    id: box
    property DanmakuLayer rain
    property VideoView view
    property bool open: false
    property var rows: []
    // at text sent
    property string by: "sent"
    property bool down: false
    property string cid
    signal jump(real at)
    signal say(string text)
    signal login
    Connections { target: box.rain; function onFailed(reason) { box.say(reason) } }
    onCidChanged: calendar.open = false
    height: open ? 416 : 44
    Behavior on height { enabled: !Theme.still; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    clip: true
    function reload() {
        const all = open && rain ? rain.list() : [], k = by, way = down ? -1 : 1
        rows = all.sort((a, b) => way * (k === "text" ? a.text.localeCompare(b.text) : a[k] - b[k]))
    }
    function sort(key) { down = by === key && !down; by = key; reload() }
    onOpenChanged: reload()
    Connections { target: box.rain; function onCountChanged() { if (box.open) box.reload() } }
    function two(n) { return String(n).padStart(2, "0") }
    function time(s) { s = Math.floor(s); return s >= 3600 ? two(Math.floor(s / 3600)) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) : two(Math.floor(s / 60)) + ":" + two(s % 60) }
    function day(s) { const d = new Date(s * 1000); return s ? two(d.getMonth() + 1) + "-" + two(d.getDate()) + " " + two(d.getHours()) + ":" + two(d.getMinutes()) : "" }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
    Item {
        objectName: "dmListHead"
        width: parent.width; height: 44
        Label { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "弹幕列表"; px: 15; bold: true; color: Theme.text1 }
        Icon { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } size: 14; name: "right"; rotation: box.open ? -90 : 90; color: Theme.text3; Behavior on rotation { NumberAnimation { duration: 200 } } }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: box.open = !box.open }
    }
    Repeater {
        model: [["时间", "at", 16], ["弹幕内容", "text", 66], ["发送时间", "sent", 224]]
        Label {
            required property var modelData
            objectName: "dmSort-" + modelData[1]
            x: modelData[2]; y: 48; height: 20; text: modelData[0]; px: 12; color: box.by === modelData[1] ? Theme.text1 : Theme.text2
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: box.sort(parent.modelData[1]) }
        }
    }
    ListView {
        id: list
        objectName: "dmList"
        y: 74; width: parent.width; height: 302
        clip: true
        interactive: false
        boundsBehavior: Flickable.StopAtBounds
        model: box.rows.length
        reuseItems: true
        Wheel { view: list }
        delegate: Item {
            id: row
            required property int index
            readonly property var one: box.rows[index] ?? null
            width: list.width; height: 24
            Rectangle { anchors.fill: parent; color: over.hovered ? Qt.alpha(Theme.text1, .06) : "transparent" }
            Label { x: 16; anchors.verticalCenter: parent.verticalCenter; text: row.one ? box.time(row.one.at) : ""; px: 12; color: Theme.text2 }
            Label { x: 66; width: 150; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: row.one?.text ?? ""; px: 12; bold: true; color: Theme.text1 }
            Label { x: 224; anchors.verticalCenter: parent.verticalCenter; text: row.one ? box.day(row.one.sent) : ""; px: 12; color: Theme.text2 }
            HoverHandler { id: over }
            Tap { onDoubleTapped: box.jump(row.one.at) }
        }
        Label { visible: box.open && !box.rows.length; anchors.centerIn: parent; text: "弹幕列表填充中..."; px: 12; color: Theme.text3 }
    }
    Item {
        objectName: "dmHistory"
        y: 383; width: parent.width; height: 27
        Plate { anchors { fill: parent; leftMargin: 6; rightMargin: 6 } radius: 4; plain: true; color: more.hovered || calendar.open ? Theme.edge : Theme.page }
        Label { anchors.centerIn: parent; text: "查看历史弹幕"; px: 12; bold: true; color: Theme.text1 }
        HoverHandler { id: more; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: { if (!Account.signedIn) { box.login(); return } calendar.open = !calendar.open; if (calendar.open) calendar.turn(0) } }
    }
    // ---- 日历：有弹幕的日子才能点
    Item {
        id: calendar
        property bool open: false
        property date month: new Date()
        property var days: []
        readonly property int lead: new Date(month.getFullYear(), month.getMonth(), 1).getDay()
        readonly property int size: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
        readonly property string name: month.getFullYear() + "-" + box.two(month.getMonth() + 1)
        readonly property string today: { const d = new Date(); return d.getFullYear() + "-" + box.two(d.getMonth() + 1) + "-" + box.two(d.getDate()) }
        function turn(by) {
            month = new Date(month.getFullYear(), month.getMonth() + by, 1)
            days = []
            const now = name, id = box.cid
            Account.get("/x/v2/dm/history/index", { type: 1, oid: id, month: now }, (data, error) => { if (now !== calendar.name || id !== box.cid) return; if (error) box.say(error); else calendar.days = data ?? [] })
        }
        x: (parent.width - width) / 2; y: 376 - height
        width: 243.6; height: 213.6
        visible: opacity > 0
        enabled: open
        opacity: open && box.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 140 } }
        Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.bone; borderWidth: 1; borderColor: Theme.edge }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 7.2; height: 16; text: calendar.month.getFullYear() + "年 " + ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"][calendar.month.getMonth()] + "月"; px: 13; bold: true; color: Theme.text2 }
        component Turn: Item {
            id: turn
            property int way
            width: 16; height: 16; y: 7.8
            Icon { anchors.centerIn: parent; size: 14; name: "right"; rotation: turn.way < 0 ? 180 : 0; color: on.hovered ? "#00aeec" : Theme.text3 }
            HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: calendar.turn(turn.way) }
        }
        Turn { objectName: "monthBack"; x: 21.8; way: -1 }
        Turn { objectName: "monthNext"; x: 205.8; way: 1; visible: calendar.name < calendar.today.slice(0, 7) }
        Repeater { model: ["日", "一", "二", "三", "四", "五", "六"]; Label { required property int index; required property string modelData; x: 6.8 + index * 33.6; y: 32.6; width: 25.6; height: 25.6; horizontalAlignment: Text.AlignHCenter; text: modelData; px: 12; bold: true; color: Theme.text1 } }
        Repeater {
            model: calendar.size
            Item {
                id: day
                required property int index
                readonly property string date: calendar.name + "-" + box.two(index + 1)
                readonly property bool can: calendar.days.includes(date) || date === calendar.today
                readonly property bool now: box.rain ? (box.rain.day || calendar.today) === date : false
                objectName: "day-" + (index + 1)
                x: 6.8 + (calendar.lead + index) % 7 * 33.6; y: 57.2 + Math.floor((calendar.lead + index) / 7) * 24.6
                width: 25.6; height: 25.6
                Rectangle { visible: day.now || (day.can && over.hovered); anchors.fill: parent; radius: 4; antialiasing: true; color: "transparent"; border { width: 1; color: "#00aeec" } }
                Label { anchors.centerIn: parent; text: day.index + 1; px: 12; bold: day.can; color: day.now ? "#00aeec" : day.can ? Theme.text1 : Theme.text3; opacity: day.can ? 1 : .7 }
                HoverHandler { id: over; enabled: day.can; cursorShape: Qt.PointingHandCursor }
                Tap { enabled: day.can; onTapped: { calendar.open = false; box.rain.recall(day.date === calendar.today ? "" : day.date) } }
            }
        }
    }
}
