import QtQuick
import BiliSpace
import BiliSpace.Core

// 粉丝牌：戴哪一个、不戴
Item {
    id: panel
    property var room
    property var list: []
    property bool open: false
    property bool busy: false
    // 正戴着的那个
    readonly property var worn: list.find(m => m.on) ?? null
    opacity: open ? 1 : 0; visible: opacity > 0; scale: open ? 1 : .92; transformOrigin: Item.TopLeft
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 180 } }
    Behavior on scale { NumberAnimation { duration: Theme.still ? 1 : 200; easing: Curves.ease } }
    width: 320; height: 300
    function flip() { if (!Account.signedIn) return room.desk.login(); open = !open; if (open) load() }
    function clear() { list = []; open = false }
    function hue(v) { return "#" + Number(v ?? 0).toString(16).padStart(6, "0") }
    function load() {
        const now = room.turn
        busy = true
        Account.get("/xlive/app-ucenter/v1/fansMedal/panel", { page: 1, page_size: 50, target_id: String(room.info?.uid ?? 0) }, (data, error) => {
            if (now !== room.turn) return
            busy = false
            if (error) { if (open) room.desk.say(error); return }
            const seen = new Set()
            list = Array.from(data?.special_list ?? []).concat(Array.from(data?.list ?? [])).map(i => ({ id: i.medal?.medal_id, name: i.medal?.medal_name ?? "", level: i.medal?.level ?? 0, color: hue(i.medal?.medal_color_start), on: i.medal?.wearing_status === 1, now: i.medal?.intimacy ?? 0, next: i.medal?.next_intimacy ?? 0, host: i.anchor_info?.nick_name ?? "", target: String(i.medal?.target_id ?? ""), lit: (i.medal?.is_lighted ?? 1) !== 0 })).filter(m => m.id && !seen.has(m.id) && seen.add(m.id))
        })
    }
    function wear(m) {
        busy = true
        Account.post("/xlive/web-room/v1/fansMedal/" + (m.on ? "take_off" : "wear"), m.on ? {} : { medal_id: m.id }, (data, error) => { busy = false; if (error) return room.desk.say(error); room.desk.say(m.on ? "已取消佩戴" : "已佩戴「" + m.name + "」"); load() })
    }
    Shade { corner: 10; blur: 30; offset: Qt.vector2d(0, 8); color: "#60000000" }
    Plate { anchors.fill: parent; radius: 10; plain: true; color: Theme.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    Label { x: 14; height: 40; text: "粉丝牌"; px: 14; bold: true; color: Theme.text1 }
    Smooth {
        y: 40; width: parent.width; height: parent.height - 48; contentHeight: column.height
        Column {
            id: column
            width: parent.width
            Repeater {
                model: panel.open ? panel.list : []
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: column.width; height: 50
                    Rectangle { anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; radius: 8; color: hot.hovered ? Theme.field : "transparent" }
                    Plate { x: 16; y: 9; width: tag.implicitWidth + 12; height: 18; radius: 3; plain: true; color: row.modelData.color; Label { id: tag; anchors.centerIn: parent; raw: true; text: row.modelData.name + " " + row.modelData.level; px: 11; color: "white" } }
                    Label { x: 16; y: 29; height: 16; raw: true; text: row.modelData.host + "　" + row.modelData.now + " / " + row.modelData.next; px: 11; color: Theme.text3 }
                    Item { objectName: "medal-" + row.index; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } width: 60; height: 26; Plate { anchors.fill: parent; radius: 13; plain: true; color: row.modelData.on ? Theme.bone : "#fb7299" } Label { anchors.centerIn: parent; text: row.modelData.on ? "取下" : "佩戴"; px: 12; color: row.modelData.on ? Theme.text2 : "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: if (!panel.busy) panel.wear(row.modelData) } }
                    HoverHandler { id: hot }
                }
            }
        }
    }
    Label { visible: !panel.busy && !panel.list.length; anchors.centerIn: parent; text: "还没有粉丝牌"; px: 13; color: Theme.text3 }
}
