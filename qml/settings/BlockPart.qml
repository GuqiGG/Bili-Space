import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置 → 拉黑管理：一页二十位，点名字去主页，能取消拉黑
Column {
    id: part
    property real z1: Theme.zoom
    signal action(string id)
    property var list: []
    property int at: 1
    property int total: 0
    property bool busy: false
    property string note
    property var wait: ({})
    property int turn: 0
    spacing: 0
    Component.onCompleted: load(1)
    Connections { target: Account; function onMeChanged() { part.list = []; part.total = 0; part.load(1) } }
    function load(page) {
        if (!Account.signedIn) return
        const now = ++turn
        busy = true; note = "加载中…"
        Account.get("/x/relation/blacks", { pn: page, ps: 20, re_version: 0 }, (data, error) => {
            if (now !== part.turn) return
            busy = false
            if (error) { note = error; return }
            at = page; total = data?.total ?? 0; note = ""
            list = Array.from(data?.list ?? []).slice(0, 20).map(p => ({ mid: String(p.mid ?? ""), name: p.uname || String(p.mid), face: p.face ?? "" }))
        })
    }
    function free(one) {
        if (wait[one.mid]) return
        wait = Object.assign({}, wait, { [one.mid]: true })
        Account.post("/x/relation/modify", { fid: one.mid, act: 6, re_src: 11 }, (data, error) => {
            const left = Object.assign({}, part.wait); delete left[one.mid]; part.wait = left
            if (error) { part.note = error; return }
            part.list = part.list.filter(p => p.mid !== one.mid)
            part.total = Math.max(0, part.total - 1)
            part.note = "已取消拉黑 " + one.name
            if (!part.list.length && part.at > 1) part.load(part.at - 1)
        })
    }
    function state() { return { block: true, names: list.map(p => p.name), at: at, total: total, note: note } }
    component Status: Label { color: Theme.muted; px: 11 * part.z1; line: 18.7 * part.z1 }
    Row { height: 47 * part.z1; topPadding: 14 * part.z1; PillButton { objectName: "blockAgain"; z1: part.z1; text: "刷新"; enabled: !part.busy; onClicked: part.load(part.at) } }
    Status { topPadding: 14 * part.z1; text: part.note || "共 " + part.total + " 位UP主" }
    Repeater {
        model: part.list
        Item {
            id: row
            required property var modelData
            width: part.width; height: 58 * part.z1
            Picture { y: 12 * part.z1; width: 34 * part.z1; height: width; circle: true; address: row.modelData.face; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: part.action("space:" + row.modelData.mid) } }
            Label { x: 46 * part.z1; y: 11 * part.z1; width: parent.width - x - free.width - 12; elide: Text.ElideRight; raw: true; text: row.modelData.name; bold: true; px: 13 * part.z1; color: over.hovered ? Theme.accent : Theme.ink; HoverHandler { id: over; cursorShape: Qt.PointingHandCursor } Tap { onTapped: part.action("space:" + row.modelData.mid) } }
            Status { x: 46 * part.z1; y: 29 * part.z1; raw: true; text: "UID " + row.modelData.mid }
            PillButton { id: free; objectName: "unblock-" + row.modelData.mid; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: part.z1; enabled: !part.wait[row.modelData.mid]; text: enabled ? "取消拉黑" : "处理中…"; onClicked: part.free(row.modelData) }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
        }
    }
    Status { visible: !part.list.length && !part.busy && !part.note; topPadding: 12 * part.z1; text: "暂无拉黑的UP主" }
    Row {
        visible: part.total > 20 || part.at > 1
        topPadding: 14 * part.z1; spacing: 12 * part.z1
        PillButton { objectName: "blockPrev"; z1: part.z1; text: "上一页"; enabled: !part.busy && part.at > 1; onClicked: part.load(part.at - 1) }
        Status { height: 33 * part.z1; text: "第 " + part.at + " 页" }
        PillButton { objectName: "blockNext"; z1: part.z1; text: "下一页"; enabled: !part.busy && part.at * 20 < part.total; onClicked: part.load(part.at + 1) }
    }
}
