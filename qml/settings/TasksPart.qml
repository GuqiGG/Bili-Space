import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置 → 下载任务：贴一个链接，挑分 P 或者整个合集，排队下
Column {
    id: tasks
    property real z1: 1
    property var list: []
    property var chosen: ({})
    property bool busy: false
    property string wrong
    readonly property int picked: list.filter((v, i) => chosen[i]).length
    readonly property var items: Downloads.items
    readonly property int running: items.filter(i => ["downloading", "resolving", "pending", "merging"].includes(i.state)).length
    readonly property int resting: items.filter(i => i.state === "paused").length
    signal action(string id)
    spacing: 14 * z1

    function fail(text) { busy = false; wrong = text }
    function look(kind) {
        const code = link.text.match(/BV[0-9A-Za-z]{10}/)?.[0], old = link.text.match(/(?:^|\/)av(\d+)/i)?.[1]
        if (!code && !old) return fail("请输入 BV 号，或者视频链接")
        busy = true; wrong = ""; list = []; chosen = ({})
        Account.get("/x/web-interface/view", code ? { bvid: code } : { aid: old }, (data, error) => {
            if (error || !data) return fail(error || "视频信息获取失败")
            const pages = Array.from(data.pages ?? [])
            let found = []
            if (kind === "season") for (const section of data.ugc_season?.sections ?? []) for (const ep of section.episodes ?? []) found.push({ bvid: ep.bvid, cid: String(ep.cid), p: 1, title: ep.title || ep.arc?.title || ep.bvid })
            else found = pages.map(p => ({ bvid: data.bvid, cid: String(p.cid), p: p.page, title: data.title, side: pages.length > 1 ? "P" + p.page + " " + (p.part ?? "") : "" }))
            busy = false
            if (!found.length) return fail(kind === "season" ? "这个视频没有合集" : "没有可用的分P")
            list = found.slice(0, 200)
            if (list.length === 1) chosen = { 0: true }
        })
    }
    function mark(all) { const next = {}; if (all) list.forEach((v, i) => next[i] = true); chosen = next }
    function flip(i) { chosen = Object.assign({}, chosen, { [i]: !chosen[i] }) }
    function send() {
        const n = Downloads.add(list.filter((v, i) => chosen[i]))
        if (n || !Downloads.folder) { list = []; chosen = ({}); link.text = "" } else wrong = "选的这些已经在下面了"
    }
    readonly property var words: ({ pending: "排队中", resolving: "解析中", downloading: "下载中", merging: "合并中", paused: "已暂停", failed: "失败", completed: "已完成", cancelled: "已取消" })
    function rest(s) { return s < 60 ? s + " 秒" : s < 3600 ? Math.round(s / 60) + " 分钟" : (s / 3600).toFixed(1) + " 小时" }
    component Status: Label { color: Theme.muted; px: 11 * tasks.z1; line: 18.7 * tasks.z1; width: tasks.width; wrapMode: Text.Wrap }

    Item {
        width: parent.width; height: 35.6 * tasks.z1
        Plate { anchors.fill: parent; radius: 10.5 * tasks.z1; color: Theme.field; borderColor: link.editing ? Theme.accent : Theme.line; borderWidth: 1 }
        TextLine { id: link; name: "taskLink"; anchors { fill: parent; leftMargin: 9.8 * tasks.z1; rightMargin: 9.8 * tasks.z1 } px: 12 * tasks.z1; maximumLength: 512; hint: "BV号或视频链接"; onAccepted: tasks.look("parts") }
    }
    Row {
        spacing: 12 * tasks.z1
        PillButton { objectName: "taskParts"; z1: tasks.z1; enabled: !tasks.busy; text: tasks.busy ? "加载中…" : "选择分P"; onClicked: tasks.look("parts") }
        PillButton { objectName: "taskSeason"; z1: tasks.z1; enabled: !tasks.busy; text: "选择合集"; onClicked: tasks.look("season") }
    }
    Status { visible: !!text; text: tasks.wrong; color: "#f0525a" }

    // ---- 挑哪几个
    Column {
        visible: tasks.list.length > 0
        width: parent.width
        spacing: 10 * tasks.z1
        Row {
            spacing: 14 * tasks.z1
            Link { objectName: "taskAll"; anchors.verticalCenter: parent.verticalCenter; z1: tasks.z1; text: tasks.picked === tasks.list.length ? "取消选择" : "全选"; onClicked: tasks.mark(tasks.picked !== tasks.list.length) }
            PillButton { objectName: "taskAdd"; z1: tasks.z1; primary: true; enabled: tasks.picked > 0; text: "添加所选（" + tasks.picked + "）"; onClicked: tasks.send() }
        }
        Item {
            width: parent.width; height: Math.min(pick.contentHeight, 220 * tasks.z1) + 12 * tasks.z1
            Plate { anchors.fill: parent; radius: 14 * tasks.z1; color: Theme.card }
            ListView {
                id: pick
                anchors { fill: parent; margins: 6 * tasks.z1 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: tasks.list
                Wheel { view: pick }
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool on: tasks.chosen[index] === true
                    objectName: "taskPick-" + index
                    width: ListView.view.width; height: 34 * tasks.z1
                    Plate { anchors.fill: parent; radius: 10 * tasks.z1; color: over.hovered ? Qt.alpha(Theme.ink, .07) : "transparent" }
                    Rectangle { x: 10 * tasks.z1; anchors.verticalCenter: parent.verticalCenter; width: 17 * tasks.z1; height: width; radius: 5 * tasks.z1; antialiasing: true; color: row.on ? Theme.accent : "transparent"; border { width: row.on ? 0 : 1.5; color: Theme.muted } Icon { anchors.centerIn: parent; visible: row.on; size: 13 * tasks.z1; name: "check"; color: "white" } }
                    Label { anchors { left: parent.left; leftMargin: 38 * tasks.z1; right: parent.right; rightMargin: 10 * tasks.z1; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: row.modelData.side || row.modelData.title; px: 12.5 * tasks.z1 }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: tasks.flip(row.index) }
                }
            }
        }
    }

    // ---- 队列
    Row {
        spacing: 14 * tasks.z1
        Label { width: Math.min(implicitWidth, tasks.width - 230 * tasks.z1); elide: Text.ElideMiddle; text: Downloads.folder ? "存到 " + Downloads.folder.replace(/\//g, "\\") : "第一次下载时选放在哪儿"; px: 11.5 * tasks.z1; color: Theme.muted }
        Link { objectName: "taskFolder"; z1: tasks.z1; text: Downloads.folder ? "换一个" : "现在选"; onClicked: tasks.action("download-folder") }
        Link { objectName: "taskPauseAll"; visible: tasks.running > 0; z1: tasks.z1; text: "全部暂停"; onClicked: Downloads.pauseAll() }
        Link { objectName: "taskResumeAll"; visible: tasks.resting > 0 && !tasks.running; z1: tasks.z1; text: "全部继续"; onClicked: Downloads.resumeAll() }
    }
    Status { visible: !tasks.items.length; text: "暂无下载任务" }
    Column {
        width: parent.width
        spacing: 10 * tasks.z1
        Repeater {
            model: tasks.items
            Item {
                id: task
                required property var modelData
                required property int index
                readonly property string now: modelData.state
                width: tasks.width; height: words_.height + 24 * tasks.z1
                Shade { corner: 16 * tasks.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
                Plate { anchors.fill: parent; radius: 16 * tasks.z1; color: Theme.card }
                Column {
                    id: words_
                    x: 15 * tasks.z1; y: 12 * tasks.z1
                    width: parent.width - 2 * x
                    spacing: 6 * tasks.z1
                    Item {
                        width: parent.width; height: 18 * tasks.z1
                        Label { width: parent.width - deeds.width - 14 * tasks.z1; elide: Text.ElideRight; text: task.modelData.title + (task.modelData.p > 1 ? " P" + task.modelData.p : ""); bold: true; px: 13 * tasks.z1 }
                        Row {
                            id: deeds
                            anchors.right: parent.right
                            spacing: 13 * tasks.z1
                            Link { objectName: "taskPause-" + task.index; visible: ["downloading", "resolving", "pending"].includes(task.now); z1: tasks.z1; text: "暂停"; onClicked: Downloads.pause(task.modelData.id) }
                            Link { objectName: "taskResume-" + task.index; visible: ["paused", "cancelled", "failed"].includes(task.now); z1: tasks.z1; text: task.now === "failed" ? "重试" : "继续"; onClicked: Downloads.resume(task.modelData.id) }
                            Link { objectName: "taskCancel-" + task.index; visible: ["downloading", "resolving", "pending", "paused"].includes(task.now); z1: tasks.z1; text: "取消"; onClicked: Downloads.cancel(task.modelData.id) }
                            Link { objectName: "taskShow-" + task.index; visible: task.now === "completed"; z1: tasks.z1; text: "打开文件夹"; onClicked: Downloads.show(task.modelData.id) }
                            Link { objectName: "taskRemove-" + task.index; visible: ["completed", "failed", "cancelled", "paused"].includes(task.now); z1: tasks.z1; text: "移除"; onClicked: Downloads.remove(task.modelData.id) }
                        }
                    }
                    Rectangle {
                        visible: task.modelData.percent >= 0 && task.now !== "completed"
                        width: parent.width; height: 4 * tasks.z1; radius: 2 * tasks.z1; color: Theme.field
                        Rectangle { width: parent.width * Math.max(0, Math.min(100, task.modelData.percent)) / 100; height: parent.height; radius: parent.radius; color: task.now === "failed" ? "#f0525a" : task.now === "paused" ? Theme.muted : Theme.accent; Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 380 } } }
                    }
                    Label {
                        width: parent.width; elide: Text.ElideRight; px: 11.5 * tasks.z1; color: task.now === "failed" ? "#f0525a" : Theme.muted
                        text: (tasks.words[task.now] ?? "") + (task.modelData.message && !["downloading", "pending"].includes(task.now) ? " · " + task.modelData.message : "") + (task.modelData.percent >= 0 && task.now !== "completed" ? " · " + Math.floor(task.modelData.percent) + "%" : "") + (task.modelData.speed > 0 ? " · " + (task.modelData.speed / 1048576).toFixed(1) + " MB/s" : "") + (task.modelData.eta >= 0 ? " · 剩余 " + tasks.rest(task.modelData.eta) : "")
                    }
                }
            }
        }
    }
}
