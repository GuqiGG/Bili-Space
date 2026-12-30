import QtQuick
import BiliSpace
import BiliSpace.Core

// 系统通知。第一次同时要两份（统一的和发给个人的），后面按 cursor 接着要
Item {
    id: feed
    property var desk
    property var notes: []
    property string cursor
    property bool busy: false
    property bool done: false
    property string wrong
    readonly property int count: notes.length
    width: parent ? parent.width : 0
    height: col.height
    Component.onCompleted: more()

    function make(raw) { return { id: String(raw.id), cursor: String(raw.cursor), title: raw.title ?? "", at: raw.time_at ? Math.floor(new Date(String(raw.time_at).replace(" ", "T")).getTime() / 1000) : 0, html: nodes(raw.content ?? "") } }
    // 链接有两种写法：#{字}{"地址"}，或者正文里直接是网址
    function nodes(text) {
        let whole = String(text), json = null
        try { json = JSON.parse(whole) } catch (e) { }
        if (json?.web) whole = json.web
        const finder = /#\{([^{}]+?)\}\{"?(.+?)"?\}|https?:\/\/(?:[\w\-]+\.)*(?:bilibili|biligame|acg|b23|hdslb)\.(?:com|tv)[\w\-./?%&=#:~+,;!@$*]*/g
        let out = "", at = 0
        for (let m; (m = finder.exec(whole)) !== null;) { out += desk.safe(whole.slice(at, m.index)) + (m[1] ? desk.anchor(m[2], desk.safe(m[1])) : desk.anchor(m[0], "网页链接")); at = m.index + m[0].length }
        return out + desk.safe(whole.slice(at))
    }
    // 编号有十九位，只能当字比
    function later(a, b) { return a.length - b.length || (a > b ? 1 : a < b ? -1 : 0) }
    function put(list) { const have = new Set(notes.map(n => n.id)), got = []; for (const raw of list) if (!have.has(String(raw.id))) { have.add(String(raw.id)); got.push(make(raw)) } return got }
    function more() {
        if (busy || done || wrong) return
        busy = true
        if (cursor) return Account.get("/x/sys-msg/query_notify_list", { cursor: cursor, data_type: 1, build: 0, mobi_app: "web" }, (data, error) => {
            if (!feed) return
            busy = false
            const got = error ? [] : put(Array.from(data ?? []))
            if (error) desk.say(error)
            if (!got.length) { done = true; return }
            notes = notes.concat(got); cursor = notes[notes.length - 1].cursor
        })
        let left = 2, all = [], bad = ""
        const land = (data, error) => {
            if (!feed) return
            if (error) bad = error; else all = all.concat(Array.from(data?.system_notify_list ?? []))
            if (--left) return
            busy = false
            const got = put(all).sort((a, b) => later(b.cursor, a.cursor))
            if (!got.length) { if (bad) wrong = bad; done = true; return }
            notes = got; cursor = got[got.length - 1].cursor
            Account.markRead("system")
            Account.get("/x/sys-msg/update_cursor", { cursor: got[0].cursor, has_up: 0, build: 0, mobi_app: "web" }, () => { })
        }
        Account.get("/x/sys-msg/query_unified_notify", { page_size: 10, build: 0, mobi_app: "web" }, land)
        Account.get("/x/sys-msg/query_user_notify", { page_size: 20, build: 0, mobi_app: "web" }, land)
    }
    Column {
        id: col
        width: parent.width; spacing: 16
        Repeater {
            model: feed.notes
            Item {
                id: one
                required property var modelData
                required property int index
                objectName: "system-" + index
                width: col.width; height: 72 + words.height
                Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
                Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
                Label { id: head; x: 16; y: 24; width: Math.min(implicitWidth, parent.width - 200); height: 24; elide: Text.ElideRight; raw: true; text: one.modelData.title; px: 12; bold: true; color: Theme.text1 }
                Label { x: head.x + head.width + 10; y: 24; height: 24; text: one.modelData.at ? feed.desk.stamp(one.modelData.at) : ""; px: 12; color: Theme.text3 }
                RichLabel { id: words; x: 16; y: 48; width: parent.width - 32; html: one.modelData.html; px: 12; line: 24; color: Theme.text2; onLink: href => feed.desk.follow(href) }
            }
        }
        InboxHollow { visible: !feed.busy && !feed.count; width: parent.width; wrong: feed.wrong; onAgain: { feed.wrong = ""; feed.done = false; feed.more() } }
        Label { visible: feed.busy; width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; text: "加载中..."; px: 13; color: Theme.text3 }
    }
}
