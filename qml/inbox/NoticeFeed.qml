import QtQuick
import BiliSpace
import BiliSpace.Core

// 回复我的、@我的、收到的赞，三种都是一条条往下排
Item {
    id: feed
    property var desk
    property Flickable view
    property string kind
    // 编号对应内容。点过赞、不再通知记在 moods 里
    property var facts: ({})
    property var moods: ({})
    property var next: ({})
    property real seen: 0
    // 在哪条后面画「上次看到这里」
    property string cut
    property bool searched: false
    property bool busy: false
    property bool done: false
    property bool ready: false
    property string wrong
    // 正在回复哪一条
    property string writing
    readonly property int count: rows.count + latest.count
    readonly property var ids: { const all = []; for (let i = 0; i < latest.count; i++) all.push(latest.get(i).key); for (let i = 0; i < rows.count; i++) all.push(rows.get(i).key); return all }
    width: parent ? parent.width : 0
    height: col.height
    Component.onCompleted: more()

    function make(raw) {
        const it = raw.item ?? {}, what = it.business ?? "", love = kind === "love", url = String(it.uri ?? "")
        const people = Array.from(love ? raw.users ?? [] : [raw.user ?? {}]).map(u => ({ mid: String(u.mid ?? ""), name: u.nickname ?? "", face: u.avatar ?? "", guest: !!u.guest }))
        let did = ""
        if (love) { did = what ? "赞了我的" + what : "赞了我"; if (raw.counts > 2) did = "等总计" + raw.counts + "人" + did }
        else if (kind === "at") did = what ? "在" + what + "中@了我" : "@了我"
        else if (!what || what === "评论") did = "回复了我的评论"
        else if (what === "弹幕") did = Number(it.target_id) > 0 ? "回复了我的弹幕" : "对我的弹幕发表了评论"
        else did = (raw.is_multi ? "等人" : "") + "对我的" + what + "发表了" + (raw.counts > 1 ? raw.counts + "条" : "") + "评论"
        const loose = it.type === "danmu", source = String(it.source_id ?? "")
        return {
            id: String(raw.id), people: people, did: did, text: love ? "" : it.source_content ?? "", names: Array.from(it.at_details ?? []).map(d => ({ name: d.nickname ?? d.name ?? "", mid: String(d.mid ?? "") })),
            quote: it.target_reply_content ? (Account.me.name ?? "") + " : " + it.target_reply_content : "", at: Number(raw.reply_time ?? raw.at_time ?? raw.like_time ?? 0),
            cover: it.image ?? "", label: it.image ? "" : it.title || it.desc || "",
            url: url ? love || url.includes("#") ? url : url + "#reply" + source : "",
            talk: love || it.hide_reply_button ? null : { type: loose ? 0 : Number(it.business_id), oid: String(it.subject_id), root: String(Number(it.root_id) ? it.root_id : it.source_id), parent: source, target: Number(it.target_id) ? people[0].name : "", aid: loose ? String(it.danmu?.aid ?? "") : "", progress: it.danmu?.progress ?? 0 },
            like: kind !== "reply" || it.hide_like_button ? null : { type: loose ? 0 : Number(it.business_id), oid: String(it.subject_id), rpid: source },
            liked: it.like_state === 1, muted: raw.notice_state === 1
        }
    }
    function put(list, model) {
        const got = {}
        for (const raw of list) { if (!raw.item) continue; const f = make(raw); if (facts[f.id] || got[f.id]) continue; got[f.id] = f }
        const keep = Object.assign({}, facts, got)
        facts = keep
        for (const raw of list) if (got[raw.id]) { model.append({ key: String(raw.id) }); delete got[raw.id] }
        // 第一条就看过，说明没有新的，不画
        if (!searched && seen) for (let i = 0; i < rows.count; i++) if (facts[rows.get(i).key].at <= seen) { searched = true; cut = i ? rows.get(i - 1).key : ""; break }
    }
    function more() {
        if (busy || done || wrong) return
        busy = true
        const time = { reply: "reply_time", at: "at_time", love: "like_time" }[kind], q = { platform: "web", build: 0, mobi_app: "web" }
        if (next.id) { q.id = next.id; q[time] = next.time }
        Account.get("/x/msgfeed/" + (kind === "love" ? "like" : kind), q, (data, error) => {
            if (!feed) return
            busy = false; ready = true
            if (error) { wrong = error; if (count) desk.say(error); return }
            const all = kind === "love" ? data?.total : data, cursor = all?.cursor
            if (!seen) seen = Number(data?.last_view_at ?? 0)
            if (kind === "love") put(Array.from(data?.latest?.items ?? []), latest)
            put(Array.from(all?.items ?? []), rows)
            next = { id: String(cursor?.id ?? ""), time: cursor?.time ?? 0 }
            done = !cursor || cursor.is_end === true || !all?.items?.length
            Account.markRead(kind)
            Qt.callLater(() => feed?.view?.near())
        })
    }
    function drop(id) { for (const m of [latest, rows]) for (let i = m.count - 1; i >= 0; i--) if (m.get(i).key === id) m.remove(i); if (cut === id) cut = "" }
    function mood(id, change) { moods = Object.assign({}, moods, { [id]: Object.assign({}, moods[id], change) }) }
    function liked(f) { return moods[f.id]?.liked ?? f.liked }
    function muted(f) { return moods[f.id]?.muted ?? f.muted }
    function act(f, name) {
        if (name === "open") return kind === "love" ? desk.go({ tab: "love", card: f.id }) : desk.follow(f.url)
        if (name === "reply") { writing = writing === f.id ? "" : f.id; return }
        if (name === "like") {
            const on = !liked(f), done_ = (data, error) => { if (error) desk.say(error); else feed?.mood(f.id, { liked: on }) }
            if (f.like.type) Account.post("/x/v2/reply/action", { oid: f.like.oid, type: f.like.type, rpid: f.like.rpid, action: on ? 1 : 0 }, done_)
            else Account.post("/x/v2/dm/thumbup/add", { oid: f.like.oid, dmid: f.like.rpid, op: on ? 1 : 2 }, done_)
        }
        if (name === "delete") desk.ask("删除", kind === "love" ? "该条通知删除后，当有新点赞时会重新出现在列表，是否继续？" : "删除该条通知后将无法恢复，是否继续？", () => Account.post("/x/msgfeed/del", { tp: kind === "love" ? 0 : kind === "reply" ? 1 : 2, id: f.id, build: 0, mobi_app: "web" }, (data, error) => { if (error) desk.say(error); else feed?.drop(f.id) }))
        if (name === "notice") {
            const mute = !muted(f), go = () => Account.post("/x/msgfeed/notice", { tp: 0, notice_state: mute ? 1 : 0, id: f.id, build: 0, mobi_app: "web", platform: "web" }, (data, error) => { if (error) desk.say(error); else feed?.mood(f.id, { muted: mute }) })
            if (mute) desk.ask("不再通知", "这条内容的点赞将不再通知，但仍可在列表内查看，是否继续？", go); else go()
        }
    }
    function send(f, text) {
        const t = f.talk, said = t.target ? "回复 @" + t.target + " :" + text : text, done_ = (data, error) => { desk.say(error || "评论成功"); if (!error && feed) feed.writing = "" }
        if (!t.type) return Account.post("/x/v2/dm/post", { msg: said, oid: t.oid, type: 1, aid: t.aid, progress: t.progress, rnd: Math.floor(Math.random() * 1e8), color: 16777215, fontsize: 25, pool: 0, mode: 1, plat: 1, build: 0, mobi_app: "web" }, done_)
        Account.post("/x/v2/reply/add", { oid: t.oid, type: t.type, message: said, scene: "msg", plat: 1, from: "im-reply", build: 0, mobi_app: "web", root: t.root, parent: t.parent || t.root }, done_)
    }
    ListModel { id: rows }
    ListModel { id: latest }
    component Block: Item {
        id: block
        property var owner
        property var list
        property string title
        width: parent.width; height: head.height + stack.height
        visible: list.count > 0
        Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
        Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
        Item {
            id: head
            width: parent.width; height: block.title ? 48 : 0; visible: !!block.title
            Label { x: 16; height: 47; raw: true; text: block.title; px: 14; color: Theme.text3 }
            Rectangle { y: 47; width: parent.width; height: 1; color: Theme.edge }
        }
        Column {
            id: stack
            y: head.height; width: parent.width
            Repeater {
                model: block.list
                Item {
                    id: cell
                    required property string key
                    required property int index
                    readonly property var fact: block.owner.facts[key]
                    readonly property bool cut: block.owner.cut === key
                    // 屏幕附近的才真的画出来。不能看自己多高，高度是画出来才知道的
                    readonly property real top_: block.y + stack.y + y
                    readonly property int band: Math.floor((block.owner.view?.contentY ?? 0) / 300)
                    readonly property bool near: top_ > band * 300 - 1200 && top_ < band * 300 + (block.owner.view?.height ?? 800) + 1200
                    property real kept: 123
                    width: stack.width; height: kept + (cut ? 18 : 0)
                    Loader {
                        active: cell.near && !!cell.fact
                        width: cell.width
                        sourceComponent: NoticeItem { owner: block.owner; fact: cell.fact; edge: cell.index < block.list.count - 1 && !cell.cut }
                        onHeightChanged: if (item) cell.kept = height
                    }
                    Item {
                        visible: cell.cut
                        y: cell.kept; x: 16; width: parent.width - 32; height: 18
                        Label { id: here; anchors.horizontalCenter: parent.horizontalCenter; height: 18; text: "上次看到这里"; px: 12; color: Theme.text3 }
                        Rectangle { y: 9; width: here.x - 26; height: 1; color: Theme.dark ? "#b0b0b8" : "#67676e" }
                        Rectangle { x: here.x + here.width + 26; y: 9; width: parent.width - x; height: 1; color: Theme.dark ? "#b0b0b8" : "#67676e" }
                    }
                }
            }
        }
    }
    Column {
        id: col
        width: parent.width; spacing: 10
        Block { owner: feed; list: latest; title: "最新" }
        Block { owner: feed; list: rows; title: feed.kind === "love" && latest.count ? "累计" : "" }
        InboxHollow { visible: feed.ready && !feed.count; width: parent.width; wrong: feed.wrong; onAgain: { feed.wrong = ""; feed.done = false; feed.more() } }
        Label { visible: feed.busy; width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; text: "加载中..."; px: 13; color: Theme.text3 }
        Item { visible: feed.done && feed.count > 0; width: 1; height: 6 }
    }
}
