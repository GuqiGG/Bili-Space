import QtQuick
import BiliSpace
import BiliSpace.Core

// 私信：左边是和谁聊过，右边是聊天。左边的一行叫 talk，右边的一条叫 letter
Item {
    id: pane
    property var desk
    readonly property string mid: desk.what.mid ?? ""
    // 0 最近消息，2 没关注的人，3 应援团，5 被拦下的
    readonly property int box: desk.what.box ?? 0
    // 这个人是应援团，不是一个人
    readonly property bool crowd: desk.what.crowd === true
    readonly property string active: mid ? (crowd ? "2_" : "1_") + mid : ""
    property var talks: ({})
    property var faces: ({})
    property int turn: 0
    property real end: 0
    property real newest: 0
    property bool busy: false
    property bool done: false
    property string wrong
    readonly property int count: rows.count
    // 做成函数：挪了位置、换了编号，绑定是不知道的
    function listed() { const all = []; for (let i = 0; i < rows.count; i++) all.push(rows.get(i).key); return all }
    function chatted() { const all = []; for (let i = 0; i < lines.count; i++) all.push(mails[lines.get(i).key]); return all }
    readonly property var now: talks[active] ?? null
    readonly property string who: now?.name || faces[mid]?.name || ""
    // 收不收起没关注的人要看账号的设置，先等设置回来
    readonly property bool ruled: desk.ruled
    Component.onCompleted: if (ruled) load()
    onRuledChanged: if (ruled) load()
    // 等这一轮绑定都算完再换，不然换到一半又读自己
    property bool again: false
    onBoxChanged: { again = true; soon.restart() }
    onActiveChanged: soon.restart()
    Timer { id: soon; interval: 0; onTriggered: { if (!pane.ruled) return; const whole = pane.again; pane.again = false; if (whole) pane.load(); else pane.visit() } }

    // ---- 左边
    function common(more) { return Object.assign({ build: 0, mobi_app: "web" }, more) }
    function load() {
        turn++; rows.clear(); talks = {}; end = newest = 0; done = busy = false; wrong = ""
        more()
        if (!box) for (const n of [3, 2, 5]) fold(n)
        visit()
    }
    function more() {
        if (busy || done) return
        busy = true
        const now_ = turn, q = common({ session_type: box || 1, group_fold: 1, unfollow_fold: desk.rules.show_unfollowed_msg ? 1 : 0, sort_rule: 2 })
        if (end) q.end_ts = end
        Account.get("/session_svr/v1/session_svr/get_sessions", q, (data, error) => {
            if (!pane || now_ !== turn) return
            busy = false
            if (error) { wrong = error; done = true; return }
            const list = Array.from(data?.session_list ?? [])
            merge(list)
            if (list.length) end = Number(list[list.length - 1].session_ts)
            done = !data?.has_more || !list.length
        })
    }
    // 折起来的几类各占一行，点进去才看得到
    function fold(n) {
        const now_ = turn
        Account.get("/session_svr/v1/session_svr/get_sessions", common({ session_type: n, size: 1, group_fold: 1, unfollow_fold: 1, sort_rule: 1 }), (data, error) => {
            const raw = data?.session_list?.[0]
            if (!pane || error || !raw || now_ !== turn) return
            if (n === 2 && !desk.rules.show_unfollowed_msg || n === 3 && !desk.rules.is_group_fold || n === 5 && !desk.rules.ai_intercept) return
            const lost = Account.letters.dustbin
            keep({ key: "box" + n, box: n, name: { 2: "未关注人消息", 3: "我的应援团", 5: "疑似不良消息" }[n], said: n === 5 ? (lost ? "有" : "暂无") + "新的被拦截的消息" : preview(raw.last_msg), who: String(raw.talker_id), ts: Number(raw.session_ts), pinned: 0, unread: n === 2 ? Account.letters.stranger : n === 5 ? lost : 0, muted: false, seq: 0 })
            if (n === 2) meet([String(raw.talker_id)])
        })
    }
    function merge(list) {
        const need = []
        for (const raw of list) {
            const id = String(raw.talker_id), type = Number(raw.session_type) || 1, key = type + "_" + id, card = raw.account_info ?? {}
            if (type === 1 && !card.name && !faces[id]) need.push(id)
            keep({ key: key, id: id, type: type, box: 0, name: type === 2 ? raw.group_name || "应援团" : card.name ?? "", face: type === 2 ? raw.group_cover : card.pic_url ?? "", said: preview(raw.last_msg), who: "", ts: Number(raw.session_ts), pinned: Number(raw.top_ts), unread: key === active ? 0 : Number(raw.unread_count) + Number(raw.biz_msg_unread_count ?? 0), muted: raw.is_dnd === 1, seq: Number(raw.max_seqno) })
            newest = Math.max(newest, Number(raw.session_ts))
        }
        meet(need)
    }
    // 新来的这个该不该出现在现在这一列
    function fits(raw) {
        const key = (Number(raw.session_type) || 1) + "_" + raw.talker_id
        if (talks[key]) return true
        const stranger = Number(raw.session_type) === 1 && !raw.is_follow && !raw.account_info?.name && String(raw.last_msg?.sender_uid) !== String(Account.me.mid)
        if (box === 3) return Number(raw.session_type) === 2
        if (box === 2) return stranger
        if (box === 5) return false
        return !(stranger && desk.rules.show_unfollowed_msg) && !(Number(raw.session_type) === 2 && desk.rules.is_group_fold)
    }
    function keep(talk) { talks = Object.assign({}, talks, { [talk.key]: talk }); settle() }
    function change(key, what) { if (talks[key]) keep(Object.assign({}, talks[key], what)) }
    function settle() {
        const want = Object.values(talks).sort((a, b) => (b.pinned > 0) - (a.pinned > 0) || b.ts - a.ts).map(t => t.key)
        for (let i = 0; i < want.length; i++) {
            let at = -1
            for (let j = i; j < rows.count; j++) if (rows.get(j).key === want[i]) { at = j; break }
            if (at < 0) rows.insert(i, { key: want[i] }); else if (at !== i) rows.move(at, i, 1)
        }
        if (rows.count > want.length) rows.remove(want.length, rows.count - want.length)
    }
    // 会话里只有编号，名字和头像另外要
    function meet(ids) {
        const need = [...new Set(ids)].filter(id => id && id !== "0" && !faces[id])
        if (!need.length) return
        Account.get("/x/polymer/pc-electron/v1/user/cards", { uids: need.join(","), build: 0, mobi_app: "web" }, (data, error) => {
            if (!pane || error || !data) return
            const got = {}
            for (const id of need) if (data[id]) got[id] = { name: data[id].name ?? "", face: data[id].face ?? "" }
            faces = Object.assign({}, faces, got)
        })
    }
    function named(talk) { return talk.name || faces[talk.id]?.name || talk.id || "" }
    function faced(talk) { return talk.face || faces[talk.id]?.face || "" }
    function parse(text) { try { return JSON.parse(text) } catch (e) { return {} } }
    function preview(raw) {
        if (!raw) return ""
        const c = parse(raw.content), mine = String(raw.sender_uid) === String(Account.me.mid)
        if (raw.msg_status === 1) return (mine ? "你" : "对方") + "撤回了一条消息"
        const said = { 1: c.content, 2: "[图片]", 5: (mine ? "你" : "对方") + "撤回了一条消息", 6: "[自定义表情]", 7: (c.headline ? "[转发]" : "[分享]") + (c.title ?? ""), 9: "[小程序]", 10: c.title, 11: "[视频]" + (c.title ?? ""), 12: "[文章]" + (c.title ?? ""), 13: c.title, 14: "[分享]" + (c.title ?? ""), 16: c.reply_content, 17: "[视频]", 18: "" }[raw.msg_type]
        return String((raw.msg_source >= 8 && raw.msg_source <= 11 ? "[自动回复]" : "") + (said ?? (typeof c.content === "string" ? c.content : "不支持的消息类型"))).replace(/\s+/g, " ").trim()
    }
    function pick(talk) { faces_.shut(); desk.go(talk.box ? { tab: "whisper", box: talk.box } : Object.assign({ tab: "whisper", mid: talk.id }, box ? { box: box } : {}, talk.type === 2 ? { crowd: true } : {})) }
    function forget(talk) {
        const left = Object.assign({}, talks); delete left[talk.key]; talks = left; settle()
        Account.post("/session_svr/v1/session_svr/remove_session", common({ talker_id: talk.id, session_type: talk.type }), (data, error) => { if (error) desk.say(error) })
        if (talk.key === active) desk.go(box ? { tab: "whisper", box: box } : { tab: "whisper" })
    }

    // ---- 右边
    property var mails: ({})
    property int round: 0
    property real first: 0
    property real last: 0
    property bool older: false
    property bool fetching: false
    property string trouble
    // 对方被封了，或者被我拉黑了
    property string limit
    property bool pushing: false
    property bool pushed: true
    property var smiles: ({})
    function visit() {
        round++
        lines.clear(); mails = {}; first = last = 0; older = false; fetching = false; trouble = limit = ""; pushing = false; pushed = true
        paper.holding = false; paper.stick = true
        if (!mid) return
        meet([mid])
        fetch("end")
        const now_ = round
        if (crowd) return
        Account.get("/link_setting/v1/link_setting/is_limit", common({ uid: mid, type: 1 }), (data, error) => { if (!pane || error || now_ !== round) return; if (data?.is_limit) limit = data.limit_msg || "该用户已被封禁～" })
        Account.get("/link_setting/v1/link_setting/get_session_ss", common({ talker_uid: mid }), (data, error) => {
            if (!pane || error || now_ !== round) return
            if (data?.follow_status === 128 && !limit) limit = "(>﹏< )该用户已经被你加入黑名单"
            pushing = data?.show_push_setting === 1; pushed = data?.push_setting !== 1
        })
    }
    // end 是最新的一批，old 是往前翻，new 是刚收到的
    function fetch(way) {
        if (fetching) return
        fetching = true; trouble = ""
        const now_ = round, q = common({ size: 20, session_type: crowd ? 2 : 1, talker_id: mid, sender_device_id: 1, begin_seqno: way === "new" ? last : "", end_seqno: way === "old" ? first : "" })
        Account.get("/svr_sync/v1/svr_sync/fetch_session_msgs", q, (data, error) => {
            if (!pane || now_ !== round) return
            fetching = false
            if (error) { trouble = error; return }
            const add = {}
            for (const e of Array.from(data?.e_infos ?? [])) add[e.text] = { url: e.gif_url || e.url || e.uri, big: e.size === 2 }
            if (Object.keys(add).length) smiles = Object.assign({}, smiles, add)
            const list = Array.from(data?.messages ?? []).sort((a, b) => Number(a.msg_seqno) - Number(b.msg_seqno)), got = [], all = Object.assign({}, mails)
            for (const raw of list) { const f = letter(raw); if (raw.msg_type === 5) { const it = all[f.over]; if (it) all[f.over] = Object.assign({}, it, { kind: "tip", html: (it.mine ? "你" : "对方") + "撤回了一条消息" }); continue } if (all[f.key] || Prefs.lettersGone.includes(f.key)) continue; all[f.key] = f; got.push(f.key) }
            mails = all
            if (crowd) meet(list.map(m => String(m.sender_uid)))
            if (way === "old") { paper.hold(); for (let i = got.length - 1; i >= 0; i--) lines.insert(0, { key: got[i] }) } else for (const k of got) lines.append({ key: k })
            const seqs = list.map(m => Number(m.msg_seqno))
            if (seqs.length) { first = first ? Math.min(first, seqs[0]) : seqs[0]; last = Math.max(last, seqs[seqs.length - 1]) }
            if (way !== "new") older = data?.has_more === 1 && seqs.length > 0
            if (way !== "old") read()
        })
    }
    // 告诉 B站看到哪了
    function read() {
        if (!last || !(now?.unread > 0 || now?.fresh)) { if (now?.unread) change(active, { unread: 0 }); return }
        Account.post("/session_svr/v1/session_svr/update_ack", common({ talker_id: mid, session_type: crowd ? 2 : 1, ack_seqno: last }), (data, error) => { if (!error) Account.refreshUnread(0) })
        change(active, { unread: 0, fresh: false })
    }
    function rich(text, mine) {
        const finder = /\[[^\[\]\n]{1,40}\]|(?:https?:\/\/)?(?:[a-z0-9A-Z-]{1,15}\.)?(?:bilibili\.(?:com|tv|cn)|biligame\.(?:com|cn|net)|b23\.tv|bili2233\.cn)(?:[\w./?%&=#:~+,;!@$*-]*)|\bBV1[0-9A-Za-z]{9}\b/g, blue = mine ? "#ffffff" : Theme.dark ? "#58b1d4" : "#008ac5"
        let out = "", at = 0
        for (let m; (m = finder.exec(text)) !== null;) {
            const t = m[0], e = t[0] === "[" ? smiles[t] : null
            if (t[0] === "[" && !e?.url) continue
            const size = e?.big ? 60 : 20
            out += desk.safe(text.slice(at, m.index)) + (e ? '<img src="' + desk.safe(Account.thumb(e.url, size * 2, size * 2)) + '" width="' + size * 8 + '" height="' + size * 8 + '" style="vertical-align:middle">' : /^BV/.test(t) ? desk.anchor("https://www.bilibili.com/video/" + t, t, blue) : desk.anchor(/^https?:/.test(t) ? t : "https://" + t, "网页链接", blue))
            at = m.index + t.length
        }
        return out + desk.safe(text.slice(at))
    }
    function letter(raw) {
        const c = parse(raw.content), mine = String(raw.sender_uid) === String(Account.me.mid)
        const f = { key: String(raw.msg_key), seq: Number(raw.msg_seqno), at: Number(raw.timestamp), mine: mine, who: String(raw.sender_uid), type: raw.msg_type, kind: "odd", clock: true, auto: raw.msg_source >= 8 && raw.msg_source <= 11, state: "", text: "", html: "", over: "" }
        const tip = html => { f.kind = "tip"; f.html = html }
        if (raw.msg_type === 5) { f.over = String(raw.content).replace(/[^0-9]/g, ""); return f }
        if (raw.msg_status === 1) { tip((mine ? "你" : "对方") + "撤回了一条消息"); return f }
        switch (raw.msg_type) {
        case 1: f.kind = "text"; f.text = String(c.content ?? ""); break
        case 2: case 6: f.kind = "picture"; f.url = c.url ?? ""; f.w = Number(c.width) || 150; f.h = Number(c.height) || 150; break
        case 7: { const film = c.source === 5
            f.kind = film ? "film" : "card"; f.title = c.title ?? ""; f.cover = c.thumb ?? ""; f.by = c.author ?? ""; f.headline = c.headline ?? ""; f.sort = { 1: "小视频", 2: "相簿", 3: "纯文字", 4: "直播", 5: "投稿视频", 6: "投稿专栏", 7: "番剧", 8: "音乐", 9: "国产动画", 10: "图片", 11: "动态", 16: "番剧" }[c.source] ?? "分享"
            f.url = film ? "https://www.bilibili.com/video/" + (c.bvid || "av" + c.id) : c.source === 6 ? "https://www.bilibili.com/read/cv" + c.id : c.source === 11 || c.source === 2 ? "https://t.bilibili.com/" + c.id : c.source === 4 ? "https://live.bilibili.com/" + c.id : c.url ?? ""; break }
        case 10: f.kind = "notice"; f.title = c.title ?? ""; f.text = c.text ?? ""; f.modules = Array.from(c.modules ?? []).map(m => ({ title: m.title ?? "", detail: m.detail ?? "" })); f.jumps = [[c.jump_text, c.jump_uri], [c.jump_text_2, c.jump_uri_2], [c.jump_text_3, c.jump_uri_3]].filter(j => j[0] && j[1]).map(j => ({ text: j[0], url: j[1] })); break
        case 11: f.kind = "post"; f.title = c.title ?? ""; f.cover = c.cover ?? ""; f.date = Number(c.pub_date) || 0; f.length = Number(c.times) || 0; f.views = Number(c.view) || 0; f.words = Number(c.danmaku) || 0; f.note = c.attach_msg?.content ?? ""; f.url = "https://www.bilibili.com/video/" + (c.bvid || "av" + c.rid); break
        case 12: f.kind = "post"; f.title = c.title ?? ""; f.cover = (c.image_urls ?? [])[0] ?? ""; f.date = Number(c.pub_date) || 0; f.length = 0; f.views = Number(c.view) || 0; f.words = 0; f.reply = Number(c.reply) || 0; f.note = c.attach_msg?.content ?? ""; f.url = "https://www.bilibili.com/read/cv" + c.rid; break
        case 13: f.kind = "banner"; f.url = c.jump_url ?? ""; f.cover = c.pic_url ?? ""; break
        case 14: f.kind = "card"; f.title = c.title ?? ""; f.cover = c.cover ?? ""; f.by = c.author ?? ""; f.headline = c.desc ?? ""; f.sort = c.source_desc ?? "分享"; f.url = c.jump_url ?? c.url ?? ""; break
        case 18: { const parts = parse(c.content); f.clock = false; tip(Array.isArray(parts) ? parts.map(p => p.jump_url ? desk.anchor(p.jump_url, desk.safe(p.text), Theme.dark ? "#58b1d4" : "#008ac5") : desk.safe(p.text ?? "")).join("") : ""); break }
        default:
            if (Number(raw.sender_uid) === 0 || raw.msg_type >= 300) tip(desk.safe(c.content ?? ""))
            else f.text = "不支持的消息类型，请使用最新版客户端查看"
        }
        return f
    }
    // 隔了五分钟以上才再写一次时间
    function clocked(i) { const f = mails[lines.get(i)?.key], was = mails[lines.get(i - 1)?.key]; return !!f && f.clock && (!was || f.at - was.at > 300) }
    function device() { if (!Prefs.letterDevice) Prefs.set("letterDevice", "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => { const r = Math.floor(Math.random() * 16); return (c === "x" ? r : r & 3 | 8).toString(16).toUpperCase() })); return Prefs.letterDevice }
    property int serial: 0
    function write(type, content, look, again) {
        const key = again ?? "draft" + (++serial), now_ = round, to = mid, talk = active, me = String(Account.me.mid), stamp = Math.floor(Date.now() / 1000)
        const f = Object.assign({ key: key, seq: 0, at: stamp, mine: true, who: me, type: type, kind: "text", clock: true, auto: false, text: "", html: "", over: "" }, look, { state: "sending", raw: { type: type, content: content, look: look } })
        mails = Object.assign({}, mails, { [key]: f })
        if (!again) { paper.stick = true; lines.append({ key: key }) }
        const dev = device(), msg = { sender_uid: me, receiver_id: to, receiver_type: crowd ? 2 : 1, msg_type: type, msg_status: 0, content: JSON.stringify(content), new_face_version: 0, canal_token: "", dev_id: dev, timestamp: stamp }, form = { from_firework: 0, build: 0, mobi_app: "web" }
        for (const k in msg) form["msg[" + k + "]"] = msg[k]
        Account.postSigned("/web_im/v1/web_im/send_msg", { w_sender_uid: me, w_receiver_id: to, w_dev_id: dev }, form, (data, error) => {
            if (!pane) return
            if (error) desk.say(error)
            else change(talk, { said: preview({ content: JSON.stringify(content), msg_type: type, sender_uid: me }), ts: stamp * 1e6 })
            if (now_ !== round || !mails[key]) return
            const real = error ? key : String(data?.msg_key ?? key), all = Object.assign({}, mails); delete all[key]
            all[real] = Object.assign({}, f, { key: real, state: error ? "error" : "" })
            mails = all
            for (let i = lines.count - 1; i >= 0; i--) if (lines.get(i).key === key) lines.setProperty(i, "key", real)
        })
    }
    function retry(f) { write(f.raw.type, f.raw.content, f.raw.look, f.key) }
    function takeFiles(list) {
        const now_ = round
        for (const file of Array.from(list)) Account.upload(file, (data, error) => {
            if (!pane || now_ !== round) return
            if (error || !data?.image_url) return desk.say(error || "上传失败")
            const kind = String(data.image_url).split(".").pop().toLowerCase()
            write(2, { url: data.image_url, width: data.image_width, height: data.image_height, imageType: kind === "jpg" ? "jpeg" : kind, size: data.img_size, original: 1 }, { kind: "picture", url: data.image_url, w: data.image_width, h: data.image_height })
        }, "im")
    }
    function act(name, f) {
        if (name === "recall") {
            if (Date.now() / 1000 - f.at > 120) return desk.say("发送时间超过2分钟不能撤回")
            const now_ = round, me = String(Account.me.mid), dev = device(), msg = { sender_uid: me, receiver_id: mid, receiver_type: crowd ? 2 : 1, msg_type: 5, msg_status: 0, content: f.key, new_face_version: 0, canal_token: "", dev_id: dev, timestamp: Math.floor(Date.now() / 1000) }, form = { from_firework: 0, build: 0, mobi_app: "web" }
            for (const k in msg) form["msg[" + k + "]"] = msg[k]
            Account.postSigned("/web_im/v1/web_im/send_msg", { w_sender_uid: me, w_receiver_id: mid, w_dev_id: dev }, form, (data, error) => { if (error) return desk.say(error); desk.say("撤回成功"); if (pane && now_ === round) mails = Object.assign({}, mails, { [f.key]: Object.assign({}, f, { kind: "tip", html: "你撤回了一条消息" }) }) })
        }
        // B站没有删单条的接口，网页也是只在自己这里不显示
        if (name === "delete") desk.ask("提示", "消息删除后不再显示在聊天记录里，确认删除吗？", () => { Prefs.set("lettersGone", Array.from(Prefs.lettersGone).concat([f.key]).slice(-500)); for (let i = lines.count - 1; i >= 0; i--) if (lines.get(i).key === f.key) lines.remove(i) }, "确认")
        if (name === "report") report.ask(mid, who, crowd, [f.key])
        if (name === "save") desk.save(f.url)
        if (name === "copy") { App.copy(f.text); desk.say("已复制") }
    }
    function choose(name) {
        const talk = now
        if (name === "top") Account.post("/session_svr/v1/session_svr/set_top", common({ talker_id: mid, session_type: crowd ? 2 : 1, op_type: talk?.pinned > 0 ? 1 : 0 }), (data, error) => { if (error) desk.say(error); else pane?.change(talk.key, { pinned: talk.pinned > 0 ? 0 : Date.now() * 1000 }) })
        if (name === "quiet") { const on = !talk?.muted; Account.post("/link_setting/v1/link_setting/set_msg_dnd", common({ uid: Account.me.mid, [crowd ? "dnd_group_id" : "dnd_uid"]: mid, setting: on ? 1 : 0 }), (data, error) => { if (error) desk.say(error); else pane?.change(talk.key, { muted: on }) }) }
        if (name === "block") desk.ask("加入黑名单", "加入黑名单后，将自动解除关注关系和对该用户的合集订阅关系，禁止该用户与我互动或查看我的空间", () => Account.post("/x/relation/modify", { fid: mid, act: 5, re_src: 118 }, (data, error) => { if (error) return desk.say("添加黑名单失败：" + error); desk.say("添加黑名单成功！"); if (pane) limit = "(>﹏< )该用户已经被你加入黑名单" }))
        if (name === "report") report.ask(mid, who, crowd, chatted().slice(-10).map(m => m.key))
        if (name === "push") { const off = pushed, go = () => Account.post("/link_setting/v1/link_setting/set_push_ss", common({ talker_uid: mid, setting: off ? 1 : 0 }), (data, error) => { if (error) desk.say(error); else if (pane) { pushed = !off; desk.say(off ? "你已设置不接受该账号的内容推送" : "你已设置接受该账号的内容推送") } }); if (off) desk.ask("确认关闭内容推送吗？", "关闭后，你将不再收到该账号的内容推送，但通知类消息不受影响", go); else go() }
    }
    // 网页靠长连接知道来了新消息，这里隔几秒问一次，窗口不在前面就不问
    Timer {
        interval: App.testing ? 1200 : 8000; repeat: true
        running: pane.visible && pane.desk.visible && Account.signedIn && pane.newest > 0 && (Application.active || App.testing)
        onTriggered: Account.get("/session_svr/v1/session_svr/new_sessions", pane.common({ begin_ts: pane.newest }), (data, error) => {
            if (!pane || error) return
            const list = Array.from(data?.session_list ?? []).filter(s => pane.fits(s))
            if (!list.length) return
            pane.merge(list)
            const mine = list.find(s => (Number(s.session_type) || 1) + "_" + s.talker_id === pane.active)
            if (mine && Number(mine.max_seqno) > pane.last && pane.last) { pane.change(pane.active, { fresh: true }); pane.fetch("new") }
            Account.refreshUnread(0)
        })
    }
    QtObject { id: faces_; function shut() { if (pane.desk.picking) pane.desk.emotes(pane, null) } }

    Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
    Plate { width: 240; height: parent.height; plain: true; topLeft: 4; bottomLeft: 4; color: Theme.dark ? Theme.page : "#fafafa" }
    Plate { x: 240; width: parent.width - 240; height: parent.height; plain: true; topRight: 4; bottomRight: 4; color: Theme.dark ? "#202023" : "#f1f2f3" }
    ListModel { id: rows }
    ListModel { id: lines }

    // ---- 左边
    Item {
        width: 240; height: parent.height; clip: true
        Item {
            objectName: "letterBack"
            x: 24; width: tags.width; height: 36
            Row {
                id: tags
                height: 35; spacing: 4
                Label { height: 35; text: "最近消息"; px: 12; color: pane.box && home.hovered ? Theme.blue : Theme.text2 }
                Label { visible: pane.box > 0; height: 35; text: "> " + ({ 2: "未关注的人", 3: "我的应援团", 5: "疑似不良消息" }[pane.box] ?? ""); px: 12; color: Theme.text2 }
            }
            HoverHandler { id: home; enabled: pane.box > 0; cursorShape: Qt.PointingHandCursor }
            Tap { enabled: pane.box > 0; onTapped: pane.desk.go({ tab: "whisper" }) }
        }
        Rectangle { y: 35; width: 240; height: 1; color: Theme.edge }
        ListView {
            id: list
            y: 36; width: 239; height: parent.height - 36
            clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 400
            model: rows
            function near() { if (count && contentHeight - contentY - height < 500) pane.more() }
            onContentYChanged: near()
            onContentHeightChanged: near()
            Wheel { view: list }
            move: Transition { NumberAnimation { property: "y"; duration: Theme.still ? 0 : 220; easing.type: Easing.OutCubic } }
            moveDisplaced: Transition { NumberAnimation { property: "y"; duration: Theme.still ? 0 : 220; easing.type: Easing.OutCubic } }
            delegate: LetterRow { required property string key; pane: list.owner; talk: list.owner.talks[key] ?? null; width: list.width }
            readonly property var owner: pane
        }
        Label { visible: !rows.count && !pane.busy; y: 56; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pane.wrong || "暂无会话哦～"; px: 14; color: Theme.text3 }
        Label { visible: !rows.count && pane.busy; y: 56; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "加载中..."; px: 14; color: Theme.text3 }
        Rectangle { x: 239; width: 1; height: parent.height; color: Theme.edge }
    }

    // ---- 右边
    Item {
        id: room
        visible: !!pane.mid
        x: 240; width: parent.width - 240; height: parent.height
        Label { anchors.horizontalCenter: parent.horizontalCenter; height: 35; text: pane.who; px: 14; color: Theme.text1; HoverHandler { enabled: !pane.crowd; cursorShape: Qt.PointingHandCursor } Tap { enabled: !pane.crowd; onTapped: pane.desk.space(pane.mid) } }
        Rectangle { y: 35; width: parent.width; height: 1; color: Theme.edge }
        Item { id: dots; objectName: "letterDots"; x: parent.width - 24; y: 5.6; width: 24; height: 24; Glyph { size: 24; name: "dots"; color: dot.hovered ? Theme.blue : Theme.text3 } HoverHandler { id: dot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: menu.open = !menu.open } }
        Rectangle { id: bar; visible: !!pane.limit; y: 36; width: parent.width; height: visible ? 32 : 0; color: Theme.page; Label { x: 17; height: 32; text: pane.limit; px: 12; color: Theme.dark ? "#d44e7d" : "#ff6699" } }
        Smooth {
            id: paper
            y: 36 + bar.height; width: parent.width; height: parent.height - y - 162.8
            contentHeight: Math.max(height, stack.height)
            // stick 是贴着底，来新消息跟着往下走。
            // holding 是上面正在补旧消息：多出来多高就往下挪多少，滚到一半的也接着滚，看着就没动
            property bool stick: true
            property bool holding: false
            property real known: 0
            function hold() { known = contentHeight; holding = true; stick = false; calm.restart() }
            Timer { id: calm; interval: 500; onTriggered: paper.holding = false }
            function pin() {
                if (stick) { contentY = goal = Math.max(0, contentHeight - height); return }
                const more = contentHeight - known
                known = contentHeight
                if (!holding || !more) return
                const to = goal + more
                contentY += more
                glide(to, 260)
            }
            onContentHeightChanged: pin()
            onHeightChanged: if (stick) pin()
            onContentYChanged: { if (contentY < 240 && pane.older && !pane.fetching && lines.count) pane.fetch("old") }
            onGoalChanged: stick = goal >= contentHeight - height - 4
            Column {
                id: stack
                width: parent.width
                Item {
                    width: parent.width; height: lines.count < 10 && !pane.older ? 16 : 54
                    Label { visible: lines.count >= 10 || pane.older; width: parent.width; height: 54; horizontalAlignment: Text.AlignHCenter; text: pane.older || pane.fetching ? "加载中..." : "没有更多消息了"; px: 12; color: Theme.text2 }
                }
                Repeater {
                    model: lines
                    LetterBubble { required property string key; required property int index; pane: stack.owner; fact: stack.owner.mails[key] ?? null; clock: { stack.owner.mails; return stack.owner.clocked(index) } width: stack.width }
                }
                readonly property var owner: pane
            }
        }
        Label { visible: !lines.count && !pane.fetching; y: 100; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pane.trouble ? "消息加载失败，" + pane.trouble : "暂无消息"; px: 12; color: Theme.text2 }
        WebButton { visible: !lines.count && !!pane.trouble; anchors.horizontalCenter: parent.horizontalCenter; y: 128; width: 88; height: 30; text: "重新加载"; px: 13; onClicked: pane.fetch("end") }
        Rectangle { y: parent.height - 162.8; width: parent.width; height: 1; color: Theme.edge }
        LetterBox { id: pen; y: parent.height - 162; width: parent.width; height: 162; desk: pane.desk; pane: room.owner; onReturned: text => pane.write(1, { content: text }, { kind: "text", text: text }) }
        readonly property var owner: pane
        // 点别处就收起来
        MouseArea { visible: menu.open || tools.open; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: { menu.open = false; tools.open = false } }
        LetterMenu {
            id: menu
            x: parent.width - width - 4; y: 36; originX: width - 8; width: 120
            items: [{ id: "top", text: pane.now?.pinned > 0 ? "取消置顶" : "置顶聊天" }, { id: "quiet", text: pane.now?.muted ? "取消免打扰" : "开启免打扰" }].concat(pane.crowd ? [{ id: "report", text: "举报该应援团" }] : [{ id: "block", text: "加入黑名单" }, { id: "report", text: "举报该用户" }]).concat(pane.pushing ? [{ id: "push", text: pane.pushed ? "不接收推送" : "开启推送" }] : [])
            onPicked: id => pane.choose(id)
        }
        LetterMenu { id: tools; property var fact: null; width: 120; originX: 0; originY: 0; onPicked: id => pane.act(id, fact) }
    }
    // 在一条消息上点右键
    function context(from, f, at) {
        if (f.state === "sending" || f.kind === "tip") return
        const list = [["notice", "post"].includes(f.kind) ? null : f.mine ? { id: "recall", text: "撤回" } : { id: "report", text: "举报" }, f.text && f.kind === "text" ? { id: "copy", text: "复制" } : null, { id: "delete", text: "删除" }, f.kind === "picture" ? { id: "save", text: "保存图片" } : null].filter(i => i && !(f.state === "error" && i.id === "recall"))
        const p = from.mapToItem(room, at.x, at.y)
        tools.fact = f; tools.items = list
        tools.x = Math.min(p.x, room.width - tools.width - 8); tools.y = Math.min(p.y, room.height - tools.height - 8)
        tools.open = true
    }
    Item {
        visible: !pane.mid
        x: 240; width: parent.width - 240; height: parent.height
        Column {
            anchors.centerIn: parent; spacing: 32
            Image { width: 402; height: 204; asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit; source: parent.parent.visible ? Account.picture("https://s1.hdslb.com/bfs/seed/jinkela/short/message/img/gochat.png") : "" }
            Label { anchors.horizontalCenter: parent.horizontalCenter; height: 21; text: "快找小伙伴聊天吧 ( ゜- ゜)つロ"; px: 14; color: Theme.dark ? "#8d9bb8" : "#8492af" }
        }
    }
    LetterReport { id: report; parent: pane.desk.sheets; onSay: text => pane.desk.say(text); onClosed: pane.desk.freed() }
}
