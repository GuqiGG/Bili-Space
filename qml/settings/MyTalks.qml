import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置 → 我的评论。B站没有「我发过的评论」列表：在这里发的当场记下，以前的从收到的赞和回复里找回来
Column {
    id: part
    property real z1: Theme.zoom
    signal action(string id)
    readonly property string mid: String(Account.me.mid ?? "")
    property var all: []
    property int most: 60
    property bool busy: false
    property string note
    property int turn: 0
    spacing: 0
    Component.onCompleted: { load(); sync() }
    Component.onDestruction: turn++
    onMidChanged: { turn++; busy = false; load(); sync() }
    Connections { target: Memo; function onChanged() { part.load() } }
    function load() { all = mid ? Memo.list(mid, find.text) : [] }
    // 通知里的条目：收到的赞直接带着评论原文；回复我的里，target 是我被回复的那条（空的话就是我的楼主评论）
    function pick(kind, data) {
        const link = (item, id) => { const u = String(item.uri ?? ""); return /^https:/.test(u) ? u.split("#")[0] + "#reply" + id : "" }
        if (kind === "like") return Array.from(data?.total?.items ?? []).filter(x => x.item?.type === "reply").map(x => ({ id: String(x.item.item_id), text: x.item.title || x.item.desc || "", at: Number(x.item.ctime) || 0, title: x.item.detail_name || "", url: link(x.item, x.item.item_id) }))
        return Array.from(data?.items ?? []).filter(x => x.item?.type === "reply").map(x => {
            const i = x.item, own = i.target_reply_content && Number(i.target_id) ? [i.target_id, i.target_reply_content] : [i.root_id || i.target_id, i.root_reply_content || i.title]
            return { id: String(own[0]), text: String(own[1] ?? ""), at: 0, title: i.root_reply_content && i.title !== own[1] ? i.title || "" : "", url: link(i, own[0]) }
        })
    }
    function sync() {
        if (!mid || busy) return
        const now = ++turn, done = Memo.whole(mid), who = mid
        let found = 0, whole = true
        busy = true
        note = "正在从通知里找…"
        const over = () => { busy = false; if (whole) Memo.setWhole(who); load(); note = whole ? "" : "部分通知没读完，稍后再打开会接着找" }
        const step = (kinds, cursor, page) => {
            const kind = kinds[0], query = { platform: "web", build: 0, mobi_app: "web" }
            if (cursor) { query.id = cursor.id; query[kind + "_time"] = cursor.time }
            const next_ = () => { if (kinds.length > 1) step(kinds.slice(1), null, 0); else over() }
            Account.get("/x/msgfeed/" + kind, query, (data, error) => {
                if (now !== part.turn) return
                if (error) { whole = false; return next_() }
                const rows = part.pick(kind, data), fresh = Memo.keep(who, rows)
                found += fresh
                note = found ? "正在从通知里找，新找到 " + found + " 条…" : "正在从通知里找…"
                const next = kind === "like" ? data?.total?.cursor : data?.cursor
                // 以前翻完过的，碰到一页全是认得的就不用再往下翻
                if (!next || next.is_end || !next.id || done && rows.length && !fresh) return next_()
                if (page >= 79) { whole = false; return next_() }
                wait.act = () => step(kinds, next, page + 1)
                wait.restart()
            })
        }
        step(["like", "reply"], null, 0)
    }
    Timer { id: wait; property var act: null; property int mine: 0; interval: App.testing ? 20 : 260; onTriggered: { const a = act; act = null; a?.() } }
    function state() { return { mine: true, texts: all.map(c => c.text), titles: all.map(c => c.title), urls: all.map(c => c.url), note: note, busy: busy } }
    function day(at) { return at ? new Date(at * 1000).toLocaleDateString(Qt.locale("zh_CN"), "yyyy/M/d") : "" }

    Label { width: part.width; wrapMode: Text.Wrap; color: Theme.muted; px: 11 * part.z1; line: 18.7 * part.z1; text: "B站没有「我发过的评论」列表。这里会记下你在客户端里发的，再从收到的赞和回复里找回以前的；从来没人互动过的旧评论找不回来。记录只存在这台设备上。" }
    Item {
        width: part.width; height: 64 * part.z1
        Item {
            id: box
            y: 14 * part.z1; width: parent.width - said.width - 12 * part.z1; height: 36 * part.z1
            Rectangle { anchors.fill: parent; radius: 9 * part.z1; antialiasing: true; color: Theme.bg; border { width: 1; color: find.editing ? Theme.accent : over.hovered ? Qt.alpha(Theme.accent, .5) : Theme.edge } Behavior on border.color { ColorAnimation { duration: 200 } } }
            HoverHandler { id: over }
            TextLine { id: find; name: "talkFind"; anchors { fill: parent; leftMargin: 12 * part.z1; rightMargin: 12 * part.z1 } px: 13 * part.z1; hint: "搜评论内容或视频标题"; onEdited: seek.restart(); onEscaped: { text = ""; part.load() } }
            Timer { id: seek; interval: 120; onTriggered: { part.most = 60; part.load() } }
        }
        Label { id: said; anchors.right: parent.right; y: 14 * part.z1; height: 36 * part.z1; color: Theme.muted; px: 12 * part.z1; text: part.busy ? part.note : "共 " + part.all.length + " 条" + (part.note ? "，" + part.note : "") }
    }
    Repeater {
        model: part.all.slice(0, part.most)
        Item {
            id: row
            required property var modelData
            required property int index
            objectName: "talk-" + index
            width: part.width; height: words.implicitHeight + 46 * part.z1
            Rectangle { anchors.fill: parent; radius: 9 * part.z1; color: hot.hovered ? Qt.alpha(Theme.ink, .05) : "transparent"; Behavior on color { ColorAnimation { duration: 150 } } }
            Label { id: words; x: 10 * part.z1; y: 12 * part.z1; width: parent.width - 20 * part.z1; wrapMode: Text.Wrap; lines: 4; elide: Text.ElideRight; raw: true; text: row.modelData.text; px: 14 * part.z1; line: 21.7 * part.z1 }
            Label { x: 10 * part.z1; anchors { bottom: parent.bottom; bottomMargin: 12 * part.z1 } width: parent.width - 20 * part.z1; elide: Text.ElideRight; raw: true; text: [part.day(row.modelData.at), row.modelData.title].filter(t => t).join(" · ") || "打开看看"; color: Theme.muted; px: 12 * part.z1 }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
            HoverHandler { id: hot; cursorShape: row.modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor }
            Tap { enabled: !!row.modelData.url; onTapped: { const to = row.modelData.url, page = part; find.text = ""; page.load(); page.action("visit:" + to) } }
        }
    }
    Link { visible: part.all.length > part.most; z1: part.z1; text: "再显示一些（还有 " + (part.all.length - part.most) + " 条）"; onClicked: part.most += 100 }
    Label { visible: !part.all.length; width: part.width; topPadding: 40 * part.z1; bottomPadding: 40 * part.z1; horizontalAlignment: Text.AlignHCenter; color: Theme.muted; px: 13 * part.z1; text: find.text ? "没有找到" : part.busy ? "正在从通知里找…" : "还没有记录" }
}
