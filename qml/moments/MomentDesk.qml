import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态要用的浮层和动作：表情、@、话题、三个点菜单、举报、投票。动态页和个人主页各放一个，盖在页面上
Item {
    id: booth
    // 弹窗放在哪、外面滚动的那一层
    property Item sheets
    property Flickable view
    // 这几套表情里有的才当表情发出去
    readonly property var smiles: { const all = {}; for (const p of faces.packs) for (const e of p.emote) all[e.text] = true; return all }
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login
    signal look(var pictures, int at)
    signal save(string address)
    signal files
    signal freed
    // 删掉了、新发了、取消关注了，列表自己处理
    signal gone(string id)
    signal posted(string id)
    signal bond(string mid, bool on)
    function amount(n) { return Words.amount(n ?? 0) }
    function able() { if (Account.signedIn) return true; login(); return false }
    // 点过稍后再看的
    property var laters: ({})
    function keep(aid) {
        if (!able() || !aid) return
        const id = String(aid), on = !laters[id]
        Account.post(on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", { aid: id }, (data, error, code) => {
            if (error) return say(code === 90001 ? "稍后再看满了，先清理一些" : error)
            laters = Object.assign({}, laters, { [id]: on })
            say(on ? "已添加至稍后再看" : "已从稍后再看列表中移除")
        })
    }

    // ---- 浮层放在触发它的东西下面，下面放不下就放上面
    function place(box, from, dx) {
        const at = from.mapToItem(booth, 0, 0)
        box.x = Math.max(8, Math.min(booth.width - box.width - 8, at.x + (dx ?? 0)))
        box.y = at.y + from.height + 6 + box.height > booth.height ? Math.max(8, at.y - box.height - 6) : at.y + from.height + 6
    }
    function shut() { faces.open = false; noteMenu.open = false; dotsMenu.open = false; topicBox.open = false; rangeMenu.open = false; addMenu.open = false }
    function calm() { shut(); lookup.shut(); freed() }
    function emotes(from, pick) { const was = faces.open; shut(); if (was) return; faces.pick = pick; faces.load(); place(faces, from); faces.open = true }
    function photos(list, at) { look(list, at) }
    function menu(from, note, root) { shut(); noteMenu.note = note; noteMenu.root = root; noteMenu.talk = note.owner; place(noteMenu, from); noteMenu.x = from.mapToItem(booth, from.width, 0).x - noteMenu.width; noteMenu.open = true }
    function mention(from, word, pick) { if (!from) { lookup.shut(); return } lookup.ask(word, pick); lookup.from = from; settle() }
    function mentionKey(code) { return lookup.key(code) }
    function settle() { if (lookup.from) place(lookup, lookup.from) }
    function topics(from, pick) { const was = topicBox.open; shut(); if (was) return; topicBox.pick = pick; const at = from.mapToItem(booth, 0, 0); topicBox.x = Math.min(at.x, booth.width - topicBox.width - 8); topicBox.y = Math.min(at.y, booth.height - topicBox.height - 8); topicBox.start() }
    function range(from, box) { const was = rangeMenu.open; shut(); if (was) return; rangeMenu.box = box; place(rangeMenu, from, 3); rangeMenu.open = true }
    function extra(from, box) { const was = addMenu.open; shut(); if (was) return; addMenu.box = box; place(addMenu, from, -10); addMenu.open = true }
    property var wanting: null
    function choose(box) { wanting = box; files() }
    function takeFiles(list) { wanting?.addFiles(list); wanting?.focusIn() }
    // 点了输入框外面：框自己那一块里的不算
    function aside(at, item) {
        if (!item.visible) return
        for (let up = item; up; up = up.parent) if (up.nest === true) { const p = up.mapFromItem(null, at.x, at.y); if (p.x >= 0 && p.y >= 0 && p.x <= up.width && p.y <= up.height) return; break }
        for (const box of [faces, lookup, topicBox, rangeMenu, addMenu]) if (box.visible) { const p = box.mapFromItem(null, at.x, at.y); if (p.x >= 0 && p.y >= 0 && p.x <= box.width && p.y <= box.height) return }
        // 菜单不在这里关：可能就是这一下点开的
        lookup.shut(); freed()
    }

    // ---- 三个点
    readonly property var known: ["THREE_POINT_FOLLOWING", "THREE_POINT_REPORT", "THREE_POINT_TOP", "THREE_POINT_DELETE"]
    function choices(raw) { return (raw?.modules?.module_more?.three_point_items ?? []).filter(i => known.includes(i.type) || i.jump_url) }
    function dots(from, moment) { const was = dotsMenu.open && dotsMenu.moment === moment; shut(); if (was) return; dotsMenu.moment = moment; dotsMenu.items = choices(moment.raw); place(dotsMenu, from); dotsMenu.x = from.mapToItem(booth, from.width, 0).x - dotsMenu.width; dotsMenu.open = true }
    function act(item, moment) {
        const id = moment.raw.id_str, who = moment.who
        if (item.jump_url) return web(item.jump_url.startsWith("//") ? "https:" + item.jump_url : item.jump_url)
        if (!able()) return
        if (item.type === "THREE_POINT_REPORT") return reporter2.ask(id, String(who.mid))
        if (item.type === "THREE_POINT_FOLLOWING") return follow(String(who.mid), moment.followed)
        if (item.type === "THREE_POINT_TOP") {
            const on = item.params?.status !== true
            return Account.postJson(on ? "/x/dynamic/feed/space/set_top" : "/x/dynamic/feed/space/rm_top", { dyn_str: id }, (data, error) => { say(error || (on ? "置顶成功" : "取消置顶成功")); if (!error) posted(id) })
        }
        const p = item.params ?? {}, m = item.modal ?? {}
        sure.ask(m.content ? (m.title ? m.title + "\n" : "") + m.content : "要删除动态吗？\n动态删除后将无法恢复，请谨慎操作", () => Account.postJson("/x/dynamic/feed/operate/remove", { dyn_id_str: p.dyn_id_str ?? id, dyn_type: p.dyn_type, rid_str: p.rid_str }, (data, error) => { if (error) return say(error); say("删除成功"); gone(id) }), m.confirm || "确认删除")
    }
    function follow(mid, was) {
        if (!able()) return
        Account.post("/x/relation/modify", { fid: mid, act: was ? 2 : 1, re_src: 11 }, (data, error) => { if (error) return say(error); say(was ? "取消关注成功(ง •̀_•́)ง" : "关注成功(ง •̀_•́)ง"); bond(mid, !was) })
    }

    // ---- 发动态。文字里的 @ 和表情要拆开单独标
    function contents(text, names) {
        const quote = s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), people = Object.keys(names ?? {}).sort((a, b) => b.length - a.length).map(n => "@" + quote(n))
        const finder = new RegExp(people.concat(["\\[[^\\[\\]\\n]{1,40}\\]"]).join("|"), "g"), out = []
        let at = 0
        const plain = t => { if (t) out.push({ raw_text: t, type: 1, biz_id: "" }) }
        for (let m; (m = finder.exec(text)) !== null;) {
            const mid = m[0][0] === "@" ? names[m[0].slice(1)] : ""
            if (!mid && !smiles[m[0]]) continue
            plain(text.slice(at, m.index))
            out.push(mid ? { raw_text: m[0], type: 2, biz_id: String(mid) } : { raw_text: m[0], type: 9, biz_id: "" })
            at = m.index + m[0].length
        }
        plain(text.slice(at))
        return out
    }
    // what：text names title pics topic secret extras at（定时，秒） from（转发哪一条）
    function publish(what, done) {
        const words = contents(what.text ?? "", what.names), req = { content: { contents: words }, scene: what.from ? 4 : what.pics?.length || what.title ? 2 : 1, attach_card: null, upload_id: Account.me.mid + "_" + Math.floor(Date.now() / 1000) + "_" + Math.floor(1000 + Math.random() * 9000), meta: { app_meta: { from: "create.dynamic.web", mobi_app: "web" } }, option: { aigc: 2 } }
        if (what.title) req.content.title = what.title
        if (what.pics?.length) { req.pics = what.pics; if (!words.length) words.push({ raw_text: "分享图片", type: 1, biz_id: "" }) }
        if (what.from && !words.length) words.push({ raw_text: "转发动态", type: 1, biz_id: "" })
        // 投票和抽奖是文字里的一段，预约是挂在下面的卡片
        for (const e of what.extras ?? []) {
            if (e.kind === "vote") words.push({ raw_text: e.title, type: 4, biz_id: e.id })
            else if (e.kind === "lottery") words.unshift({ raw_text: e.title, type: 3, biz_id: e.id }, { raw_text: " ", type: 1, biz_id: "" })
            else req.attach_card = { common_card: { type: 14, biz_id: Number(e.id), reserve_source: 0, reserve_lottery: 0 } }
        }
        if (!words.length) words.push({ raw_text: "分享动态", type: 1, biz_id: "" })
        if (what.secret) req.option.private_pub = 1
        if (what.at) req.option.timer_pub_time = what.at
        if (what.topic) req.topic = { id: what.topic.id, name: what.topic.name, from_source: "dyn.web.list", from_topic_id: 0 }
        const body = { dyn_req: req }
        if (what.from) body.web_repost_src = { dyn_id_str: what.from }
        const send = () => Account.postJson("/x/dynamic/feed/create/dyn", body, (data, error) => { done(!error); if (error) return say(error); say(what.from ? "转发成功" : what.at ? "定时发布成功" : "发布成功"); if (!what.from && !what.at) posted(data?.dyn_id_str ?? "") })
        if (Prefs.momentRules) return send()
        rules.ask(() => { Prefs.set("momentRules", true); send() }, () => done(false))
    }
    function vote(id, moment) { if (able()) ballot.ask(id, moment) }
    function when(at, done) { clock.ask(at, done) }

    MouseArea { anchors.fill: parent; visible: faces.open || noteMenu.open || dotsMenu.open || topicBox.open || rangeMenu.open || addMenu.open; acceptedButtons: Qt.AllButtons; onPressed: booth.shut(); onWheel: wheel => { booth.shut(); wheel.accepted = false } }
    Connections { target: booth.view; function onContentYChanged() { if (lookup.open) booth.settle() } }
    EmotePanel { id: faces }
    MentionPanel { id: lookup; property Item from: null; onHeightChanged: booth.settle() }
    NoteMenu {
        id: noteMenu
        onAct: what => {
            const note = noteMenu.note, root = noteMenu.root, talk = noteMenu.talk
            if (what === "copy") { App.copy(talk.link + "#reply" + note.id); booth.say("链接复制成功") }
            else if (what === "report") { if (booth.able()) { reporter.talk = talk; reporter.ask(note) } }
            else if (what === "block") sure.ask("加入黑名单后，将自动解除关注关系和对该用户的合集订阅关系，禁止该用户与我互动或查看我的空间", () => talk.block(note))
            else sure.ask("删除评论后，评论下所有回复都会被删除,是否继续?", () => talk.remove(note, root))
        }
    }
    DotsMenu { id: dotsMenu; onAct: (item, moment) => booth.act(item, moment) }
    TopicBox { id: topicBox; onSay: text => booth.say(text); onShut: booth.freed() }
    RangeMenu { id: rangeMenu }
    AddMenu { id: addMenu; onPick: kind => { if (booth.able()) adder.ask(kind, made => addMenu.box?.attach(made)) } }
    ReportDialog { id: reporter; parent: booth.sheets; onSay: text => booth.say(text); onClosed: booth.freed() }
    MomentReport { id: reporter2; parent: booth.sheets; onSay: text => booth.say(text); onClosed: booth.freed() }
    VoteDialog { id: ballot; parent: booth.sheets; onSay: text => booth.say(text); onClosed: booth.freed() }
    TimeDialog { id: clock; parent: booth.sheets; onSay: text => booth.say(text); onClosed: booth.freed() }
    AddDialog { id: adder; parent: booth.sheets; onSay: text => booth.say(text); onWeb: url => booth.web(url); onClosed: booth.freed() }
    RulesDialog { id: rules; parent: booth.sheets; onWeb: url => booth.web(url); onClosed: booth.freed() }
    AskDialog { id: sure; parent: booth.sheets; onClosed: booth.freed() }
}
