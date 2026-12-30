import QtQuick
import BiliSpace
import BiliSpace.Core

// 房间观众：在线榜，前三名有颜色
Item {
    id: crowd
    property var room
    property var list: []
    property bool busy: false
    // 展开着
    property bool wide: false
    onWideChanged: if (wide) load()
    function clear() { list = [] }
    function load() {
        if (!room.info || busy) return
        const now = room.turn
        busy = true
        Account.get("/xlive/general-interface/v1/rank/queryContributionRank", { ruid: String(room.info.uid), room_id: room.real_, page: 1, page_size: 100, type: "online_rank", switch: "contribution_rank", platform: "web" }, (data, error) => {
            busy = false
            if (now !== room.turn || error) return
            list = Array.from(data?.item ?? []).map(p => ({ mid: String(p.uid ?? ""), name: p.name ?? "", face: p.face ?? "", rank: p.rank ?? 0, score: p.score ?? 0, medal: p.medal_info?.medal_name ?? "", level: p.medal_info?.level ?? 0, captain: p.guard_level ?? 0 }))
        })
    }
    Timer { interval: crowd.wide ? 30000 : 60000; repeat: true; running: crowd.room.active && !!crowd.room.info; onTriggered: crowd.load() }
    Smooth {
        anchors.fill: parent; contentHeight: column.height
        Column {
            id: column
            width: parent.width
            Repeater {
                model: crowd.visible ? crowd.list : []
                Item {
                    id: row
                    required property var modelData
                    width: column.width; height: 44
                    Rectangle { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; radius: 8; color: hot.hovered ? Theme.bone : "transparent" }
                    Label { x: 6; width: 30; height: 44; horizontalAlignment: Text.AlignHCenter; raw: true; text: row.modelData.rank; px: 13; bold: true; color: ["#ffb21a", "#8fa9c4", "#c98b5d"][row.modelData.rank - 1] ?? Theme.text3 }
                    Picture { x: 40; y: 7; width: 30; height: 30; circle: true; address: row.modelData.face }
                    Label { x: 80; width: parent.width - 160; height: 44; elide: Text.ElideRight; raw: true; text: row.modelData.name; px: 13; color: row.modelData.captain ? "#fb7299" : Theme.text1 }
                    Label { anchors { right: parent.right; rightMargin: 14 } height: 44; raw: true; text: row.modelData.score; px: 12; color: Theme.text3 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: crowd.room.desk.space(row.modelData.mid) }
                }
            }
        }
    }
    Label { visible: !crowd.list.length; anchors.centerIn: parent; text: crowd.busy ? "加载中" : "还没有人上榜"; px: 13; color: Theme.text3 }
}
