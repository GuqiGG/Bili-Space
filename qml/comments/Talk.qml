import QtQuick
import BiliSpace
import BiliSpace.Core

// 一个视频的评论区：取数据、发、赞、删。界面可以有好几份（视频下面一份、右栏一份），数据只有这一份
QtObject {
    id: talk
    property string oid
    // 评论区的类型：1 视频，11 图文动态，17 文字和转发，12 专栏
    property int kind: 1
    property string upMid
    // 复制评论链接用的网址
    property string link
    // 在哪发的：视频标题、专栏标题。记「我的评论」用
    property string about
    readonly property string place: link || (kind === 1 ? "https://www.bilibili.com/video/av" + oid : kind === 12 ? "https://www.bilibili.com/read/cv" + oid : "")
    // 3 最热，2 最新
    property int mode: 3
    property int count: 0
    property bool busy: false
    property bool done: false
    property bool shut: false
    property string problem
    property string hint
    property string childHint
    property var all: []
    property string offset
    property int turn: 0
    property ListModel rows: ListModel {}
    property Component maker: Component { Remark {} }
    signal say(string text)
    signal login
    // 从消息点进来要找的那一条，第一批里会带上
    property string mark
    signal seek(real at)
    signal open(string href)

    function make(raw, top) { return maker.createObject(talk, { raw: raw, top: top === true, owner: talk }) }
    function drop(note) { for (const kid of note.kids) kid.destroy(); note.destroy() }
    // 设置里的「屏蔽评论」：名单里的人，或者带屏蔽词的
    function wanted(raw) {
        if (!Prefs.commentBlock) return true
        if (Prefs.commentBlockUsers.includes(raw.member.uname)) return false
        const text = raw.content.message.toLowerCase()
        return !Prefs.commentBlockWords.some(w => w.trim() && text.includes(w.trim().toLowerCase()))
    }
    function start(id, up) { upMid = up; oid = id; load() }
    function clear() {
        turn++
        const old = all
        rows.clear()
        all = []
        for (const note of old) drop(note)
        busy = done = shut = false
        problem = offset = ""
        count = 0
    }
    function load() { clear(); more() }
    function flip(to) { if (mode === to) return; mode = to; const n = count; load(); count = n }
    function more() {
        if (busy || done || shut || !oid) return
        busy = true
        problem = ""
        const now = turn, first = !offset
        Account.get("/x/v2/reply/wbi/main", { oid: oid, type: kind, mode: mode, pagination_str: JSON.stringify({ offset: offset }), plat: 1, seek_rpid: first ? mark : "", web_location: 1315875 }, (data, error, code) => {
            if (now !== talk.turn) return
            talk.busy = false
            if (error) {
                // 评论区关了，或者 UP 主关了评论
                if (code === 12002 || code === 12061) { talk.shut = true; return }
                talk.problem = error
                return
            }
            talk.hint = data.control?.root_input_text ?? ""
            talk.childHint = data.control?.child_input_text ?? ""
            talk.count = data.cursor?.all_count ?? talk.count
            const have = new Set(talk.all.map(n => n.id)), next = []
            const top = first ? (data.top_replies ?? []).concat(data.top?.upper ? [data.top.upper] : []) : []
            for (const [list, pinned] of [[top, true], [data.replies ?? [], false]])
                for (const raw of list) {
                    if (!raw?.content || have.has(raw.rpid_str) || !talk.wanted(raw)) continue
                    have.add(raw.rpid_str)
                    const note = talk.make(raw, pinned)
                    note.kids = talk.family(note, raw.replies ?? [])
                    next.push(note)
                }
            const from = talk.all.length, kept = talk.bend(next)
            talk.all = talk.all.concat(kept)
            for (let i = 0; i < kept.length; i++) talk.rows.append({ n: from + i })
            talk.offset = data.cursor?.pagination_reply?.next_offset ?? ""
            talk.done = data.cursor?.is_end === true || !talk.offset
        })
    }
    // 插件想改评论：给它看内容，回来的按编号对上，没回来的就不显示
    function bend(notes) {
        if (!notes.length || !Plugins.wrapped("comments")) return notes
        const plain = notes.map((n, i) => ({ n: i, id: n.id, text: n.raw.content.message, user: n.raw.member?.uname ?? "", mid: String(n.raw.mid), level: n.raw.member?.level_info?.current_level ?? 0, likes: n.raw.like ?? 0 }))
        return Array.from(Plugins.through("comments", plain) ?? []).filter(o => notes[o.n]).map(o => { const note = notes[o.n]; if (typeof o.text === "string") note.raw.content.message = o.text; return note })
    }
    // ---- 楼中楼
    // 按 parent 排成树：每条放到它回复的那条下面，最多缩 commentTreeDepth - 1 级，再算出左边的连线
    function family(root, raws) {
        const list = raws.filter(r => r?.content && wanted(r)).map(r => make(r))
        if (!Prefs.commentTree) return list
        const byId = new Map(list.map(n => [n.id, n])), under = new Map()
        const tops = []
        for (const n of list) {
            const parent = String(n.raw.parent_str || n.raw.parent)
            if (parent !== root.id && byId.has(parent) && parent !== n.id) under.set(parent, (under.get(parent) ?? []).concat([n])); else tops.push(n)
        }
        const out = [], most = Math.max(0, Prefs.commentTreeDepth - 1), seen = new Set()
        // open 是还有兄弟在下面的那几级
        const walk = (n, depth, open, last) => {
            if (seen.has(n.id)) return
            seen.add(n.id)
            n.depth = Math.min(depth, most)
            n.rails = depth <= most ? open.concat([{ at: depth, elbow: true, on: !last }]) : open
            out.push(n)
            const kids = under.get(n.id) ?? []
            // 自己头像下面引出一条线，接到第一个孩子
            if (kids.length && depth < most) n.rails = n.rails.concat([{ at: depth + 1, elbow: false, on: true, from: 36 }])
            kids.forEach((k, i) => walk(k, depth + 1, depth <= most && !last ? open.concat([{ at: depth, elbow: false, on: true }]) : open, i === kids.length - 1))
        }
        // 最外层后面总还有一行「共 N 条回复」，线要一直通到那里
        const tail = root.total > list.length
        tops.forEach((n, i) => walk(n, 0, [], i === tops.length - 1 && !tail))
        for (const n of list) if (!seen.has(n.id)) out.push(n)
        return out
    }
    function expand(note, page) {
        if (note.loading) return
        note.loading = true
        const now = turn
        Account.get("/x/v2/reply/reply", { oid: oid, type: kind, root: note.id, ps: 10, pn: page }, (data, error) => {
            if (now !== talk.turn) return
            note.loading = false
            if (error) { talk.say(error); return }
            note.total = data.page?.count ?? note.total
            note.page = page
            const old = note.kids
            note.kids = talk.family(note, data.replies ?? [])
            for (const kid of old) kid.destroy()
        })
    }
    function fold(note) {
        const old = note.kids
        note.page = 0
        note.kids = family(note, note.raw.replies ?? [])
        for (const kid of old) kid.destroy()
    }
    // ---- 操作
    function able() { if (Account.signedIn) return true; login(); return false }
    function like(note) {
        if (!able()) return
        const on = note.mood !== 1, was = note.mood
        note.mood = on ? 1 : 0
        note.likes += on ? 1 : -1
        Account.post("/x/v2/reply/action", { oid: oid, type: kind, rpid: note.id, action: on ? 1 : 0 }, (data, error) => { if (error) { note.mood = was; note.likes += on ? -1 : 1; talk.say(error) } })
    }
    function hate(note) {
        if (!able()) return
        const on = note.mood !== 2, was = note.mood
        if (was === 1) note.likes--
        note.mood = on ? 2 : 0
        Account.post("/x/v2/reply/hate", { oid: oid, type: kind, rpid: note.id, action: on ? 1 : 0 }, (data, error) => { if (error) { note.mood = was; if (was === 1) note.likes++; talk.say(error) } })
    }
    // root 是楼主那条，parent 是正在回复的那条；都没有就是新评论
    // more：{ names 名字到编号, pictures 传好的图, share 转发到动态 }
    function send(text, root, parent, more, done) {
        if (!able()) { done(false); return }
        const now = turn
        const about_ = about, place_ = place
        const form = { oid: oid, type: kind, message: text, plat: 1, root: root ? root.id : 0, parent: parent ? parent.id : 0, at_name_to_mid: JSON.stringify(more?.names ?? {}) }
        if (more?.pictures?.length) form.pictures = JSON.stringify(more.pictures)
        if (more?.share) form.sync_to_dynamic = 1
        Account.post("/x/v2/reply/add", form, (data, error) => {
            done(!error)
            // 换了页面也要记下来
            if (!error && data?.reply?.rpid_str) Memo.keep(String(Account.me.mid), [{ id: data.reply.rpid_str, text: data.reply.content?.message || text, at: data.reply.ctime, title: about_, url: place_ ? place_ + "#reply" + data.reply.rpid_str : "", sent: true }])
            if (now !== talk.turn) return
            if (error) { talk.say(error); return }
            talk.say(data.success_toast || "发布成功")
            if (!data.reply) return
            talk.count++
            if (root) {
                const mine = talk.make(data.reply)
                mine.rails = Prefs.commentTree ? [{ at: 0, elbow: true, on: root.total > root.kids.length }] : []
                for (const kid of root.kids) if (Prefs.commentTree && kid.rails.length && kid.rails[0].at === 0) kid.rails = [Object.assign({}, kid.rails[0], { on: true })].concat(kid.rails.slice(1))
                root.kids = root.kids.concat([mine])
                root.total++
            } else {
                const mine = talk.make(data.reply), at = talk.all.filter(n => n.pinned).length
                talk.all = talk.all.slice(0, at).concat([mine], talk.all.slice(at))
                for (let i = at; i < talk.rows.count; i++) talk.rows.setProperty(i, "n", i + 1)
                talk.rows.insert(at, { n: at })
            }
        })
    }
    function remove(note, root) {
        const now = turn
        Account.post("/x/v2/reply/del", { oid: oid, type: kind, rpid: note.id }, (data, error) => {
            if (now !== talk.turn) return
            if (error) { talk.say(error); return }
            talk.say("删除成功")
            Memo.drop(String(Account.me.mid), String(note.id))
            talk.count = Math.max(0, talk.count - 1)
            if (root) { root.kids = root.kids.filter(k => k !== note); root.total = Math.max(0, root.total - 1); note.destroy(); return }
            talk.hide(n => n === note)
        })
    }
    function report(note, reason, words, blocking, done) {
        const mid = note.mid
        Account.post("/x/v2/reply/report", { type: kind, oid: oid, rpid: note.id, reason: reason, content: words, add_blacklist: blocking, "delete": false, ordering: mode === 3 ? "heat" : "time", gaia_source: "main_web" }, (data, error) => {
            done(!error)
            if (error) { talk.say(error); return }
            talk.say(data?.toast || "举报成功")
            if (blocking) talk.forget(mid)
        })
    }
    // 把一个人的评论都收起来
    function forget(mid) {
        hide(n => n.mid === mid)
        for (const n of all) n.kids = n.kids.filter(k => k.mid !== mid)
    }
    function block(note) {
        if (!able()) return
        Account.post("/x/relation/modify", { fid: note.mid, act: 5, re_src: 11 }, (data, error) => {
            if (error) { talk.say(error); return }
            talk.say("拉黑成功")
            talk.forget(note.mid)
        })
    }
    function hide(test) {
        const left = all.filter(n => !test(n)), gone = all.filter(test)
        for (let i = all.length - 1; i >= 0; i--) if (test(all[i])) rows.remove(i)
        all = left
        for (let i = 0; i < rows.count; i++) rows.setProperty(i, "n", i)
        for (const n of gone) drop(n)
    }
    // ---- 文字
    function amount(n) { return n >= 1e8 ? (Math.floor(n / 1e7) / 10) + "亿" : n >= 1e4 ? (Math.floor(n / 1e3) / 10) + "万" : String(n) }
    function stamp(s) {
        const now = new Date(), then = new Date(s * 1000), gap = (now - then) / 1000, two = n => String(n).padStart(2, "0")
        if (gap < 60) return "刚刚"
        if (gap < 3600) return Math.floor(gap / 60) + "分钟前"
        if (now.toDateString() === then.toDateString()) return Math.floor(gap / 3600) + "小时前"
        return then.getFullYear() + "-" + two(then.getMonth() + 1) + "-" + two(then.getDate()) + " " + two(then.getHours()) + ":" + two(then.getMinutes())
    }
    function safe(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;") }
    // 有没有大号表情（50 像素的）
    function bulky(content) { return Object.values(content.emote ?? {}).some(e => e.meta?.size === 2) }
    // 表情、@、视频时间、网址、站内给的跳转词都换成能点的
    function html(content, blue) {
        const link = (href, inside) => '<a href="' + safe(href) + '" style="color:' + blue + ';text-decoration:none">' + inside + "</a>"
        const image = (url, size) => '<img src="' + safe(Account.thumb(url, size * 2, size * 2)) + '" width="' + size * 8 + '" height="' + size * 8 + '" style="vertical-align:middle">'
        const emotes = content.emote ?? {}, jumps = content.jump_url ?? {}, people = content.at_name_to_mid ?? {}
        const quote = s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
        const words = Object.keys(jumps).filter(k => k).sort((a, b) => b.length - a.length).map(quote)
        const names = Object.keys(people).sort((a, b) => b.length - a.length).map(n => "@" + quote(n))
        const finder = new RegExp([].concat(words, names, ["\\[[^\\[\\]\\n]{1,40}\\]", "https?://[\\w\\-./?%&=#:~+,;!*'()]+", "\\b(?:\\d{1,2}:)?\\d{1,3}[:：][0-5]\\d\\b", "\\bBV1[0-9A-Za-z]{9}\\b"]).join("|"), "g")
        let out = "", at = 0
        // Qt 的 JS 没有 matchAll
        for (let m; (m = finder.exec(content.message)) !== null;) {
            const t = m[0]
            if (!t) { finder.lastIndex++; continue }
            let piece = null
            if (jumps[t]) {
                const j = jumps[t], icon = j.prefix_icon ? image(j.prefix_icon, 18) : ""
                piece = link(j.pc_url || (/^https?:/.test(t) ? t : "https://search.bilibili.com/all?keyword=" + encodeURIComponent(t)), icon + safe(j.title || t))
            } else if (t[0] === "@") piece = link("mid:" + people[t.slice(1)], safe(t))
            else if (t[0] === "[") { const e = emotes[t]; if (e) piece = image(e.gif_url || e.url, e.meta?.size === 2 ? 50 : 21) }
            else if (/^https?:/.test(t)) piece = link(t, safe(t))
            else if (/^BV/.test(t)) piece = link("https://www.bilibili.com/video/" + t, safe(t))
            else piece = link("seek:" + t.replace("：", ":").split(":").reduce((s, n) => s * 60 + Number(n), 0), safe(t))
            if (piece === null) continue
            out += safe(content.message.slice(at, m.index)) + piece
            at = m.index + t.length
        }
        return (out + safe(content.message.slice(at))).replace(/\n/g, "<br>")
    }
    function follow(href) {
        if (href.startsWith("seek:")) seek(Number(href.slice(5)))
        else if (href.startsWith("mid:")) open("https://space.bilibili.com/" + href.slice(4))
        else open(href.startsWith("//") ? "https:" + href : href)
    }
}
