import QtQuick
import BiliSpace
import BiliSpace.Core

// 专栏和图文动态。网页已经把专栏都搬到了 /opus/ 下面，老的 cv 编号先换成新的再打开
Item {
    id: page
    // { id } 是动态编号，{ cv } 是老的专栏编号；note 是要直接翻到的那条评论
    property var what: ({})
    property Item sheets
    property var item: null
    property bool busy: false
    property bool ready: false
    property bool shown: false
    property string wrong: ""
    property int turn: 0
    property real landing: 0
    readonly property alias booth: booth_
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal find(string term)
    signal say(string text)
    signal login
    signal look(var pictures, int at)
    signal save(string address)
    signal files
    signal freed
    readonly property var self: page
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    function part(name) { return Array.from(item?.modules ?? []).find(m => m[name])?.[name] ?? null }
    readonly property var author: part("module_author")
    readonly property var stat: part("module_stat")
    readonly property string id_: item?.id_str ? String(item.id_str) : ""
    readonly property string cv: item?.basic?.comment_type === 12 ? String(item.basic.comment_id_str) : ""
    readonly property string address: "https://www.bilibili.com/opus/" + id_
    readonly property string title: part("module_title")?.text ?? ""
    readonly property var paras: Array.from(part("module_content")?.paragraphs ?? [])
    readonly property var album: Array.from(part("module_top")?.display?.album?.pics ?? [])
    readonly property var pictures: album.concat(...paras.filter(p => p.para_type === 2).map(p => Array.from(p.pic?.pics ?? []))).map(p => ({ url: p.url, w: p.width, h: p.height }))
    readonly property var heads: paras.map((p, i) => ({ at: i, level: p.heading?.level ?? 0, text: Array.from(p.heading?.nodes ?? []).map(n => n.word?.words ?? n.rich?.text ?? "").join("") })).filter(h => h.level && h.text)
    // 点过的赞、投的币、收藏
    property var mine: ({ like: false, coin: false, favorite: false })
    property var count: ({ like: 0, coin: 0, favorite: 0, comment: 0, forward: 0 })
    property bool friend: false

    function open(next, y) {
        const same = shown && JSON.stringify(next ?? {}) === JSON.stringify(what)
        if (same && item && y !== undefined) return
        what = next ?? {}
        landing = y || 0
        shown = true
        load()
        view.contentY = view.goal = 0
    }
    function reload() { load(); view.contentY = view.goal = 0 }
    function high() { return view.contentHeight }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function load() {
        const now = ++turn
        item = null; busy = true; ready = false; wrong = ""; friend = false
        talk.clear()
        const fail = error => { busy = false; ready = true; wrong = error || "内容不见了，可能已经被删除" }
        if (what.id) return bring(now, String(what.id), fail)
        Account.get("/x/polymer/web-dynamic/v1/detail", { rid: String(what.cv), type: 64, features: "itemOpusStyle" }, (data, error) => { if (now !== turn) return; const id = data?.item?.id_str; if (error || !id) fail(error); else bring(now, String(id), fail) })
    }
    function bring(now, id, fail) {
        Account.get("/x/polymer/web-dynamic/v1/opus/detail", { id: id, timezone_offset: -480, features: "onlyfansVote,onlyfansAssetsV2,decorationCard,htmlNewStyle,ugcDelete,editable,opusPrivateVisible" }, (data, error) => {
            if (now !== turn) return
            if (error || !data?.item) return fail(error)
            busy = false; ready = true
            item = data.item
            const s = stat ?? {}
            count = { like: s.like?.count ?? 0, coin: s.coin?.count ?? 0, favorite: s.favorite?.count ?? 0, comment: s.comment?.count ?? 0, forward: s.forward?.count ?? 0 }
            mine = { like: !!s.like?.status, coin: !!s.coin?.status, favorite: !!s.favorite?.status }
            friend = !!author?.following
            talk.mark = what.note ? String(what.note) : ""
            talk.start(String(item.basic?.comment_id_str ?? id), String(author?.mid ?? ""))
            soon.restart()
        })
    }
    Timer { id: soon; interval: 0; onTriggered: if (page.landing) { page.scrollTo(page.landing); page.landing = 0 } }
    onVisibleChanged: if (!visible) booth_.shut()

    // ---- 正文里的字
    function safe(t) { return String(t ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/\n/g, "<br>") }
    function bulky(nodes) { return Array.from(nodes ?? []).some(n => n.rich?.emoji?.size === 2 || (n.word?.font_size ?? 17) > 20) }
    function html(nodes, grow, plain) {
        const link = (href, t) => "<a href=\"" + safe(href) + "\" style=\"color:" + (Theme.dark ? "#6ec1e4" : "#00699d") + ";text-decoration:none\">" + safe(t) + "</a>"
        return Array.from(nodes ?? []).map(n => {
            const w = n.word, r = n.rich
            if (w) {
                const s = w.style ?? {}, css = [], tint = Theme.dark ? w.dark_color : w.color?.startsWith("var") ? (w.color.match(/#[0-9a-fA-F]{6}/) ?? [""])[0] : w.color
                if (s.bold && !plain) css.push("font-weight:600")
                if (s.italic) css.push("font-style:italic")
                if (s.underline || s.strikethrough) css.push("text-decoration:" + (s.underline ? "underline " : "") + (s.strikethrough ? "line-through" : ""))
                if (/^#[0-9a-fA-F]{6}$/.test(tint ?? "")) css.push("color:" + tint)
                if (!plain && w.font_size && w.font_size !== 17) css.push("font-size:" + grow(Math.max(12, Math.min(28, w.font_size))) + "px")
                return css.length ? "<span style=\"" + css.join(";") + "\">" + safe(w.words) + "</span>" : safe(w.words)
            }
            if (r) {
                if (r.type === "RICH_TEXT_NODE_TYPE_EMOJI" && r.emoji?.icon_url) { const size = r.emoji.size === 2 ? 48 : 22; return "<img src=\"" + safe(Account.picture(r.emoji.icon_url)) + "\" width=\"" + grow(size) + "\" height=\"" + grow(size) + "\" align=\"middle\">" }
                if (r.type === "RICH_TEXT_NODE_TYPE_AT") return link("https://space.bilibili.com/" + r.rid, r.text)
                if (/_(BV|AV)$/.test(r.type) && /^BV/.test(r.rid ?? "")) return link("https://www.bilibili.com/video/" + r.rid, r.text)
                return r.jump_url ? link(r.jump_url, r.text) : safe(r.text)
            }
            return safe(n.formula?.latex_content ?? "")
        }).join("")
    }
    function follow(href) {
        if (!href) return
        const url = href.startsWith("//") ? "https:" + href : href, who = url.match(/space\.bilibili\.com\/(\d+)/), film = url.match(/bilibili\.com\/video\/(BV[0-9A-Za-z]{10})/)
        if (who) space(who[1]); else if (film) play({ bvid: film[1], title: "" }); else web(url)
    }
    function show(url) { const at = pictures.findIndex(p => p.url === url); look(pictures, Math.max(0, at)) }
    // 正文里插的卡片，各种类型的字段名不一样
    function linked(card) {
        if (!card) return null
        const kinds = [["ugc", c => ({ sub: c.desc_second || c.duration_text })], ["opus", c => ({ sub: c.author?.name || c.stat?.view })], ["common", c => ({ sub: c.desc1 || c.desc2, square: true })], ["live", c => ({ sub: c.desc_first })], ["reserve", c => ({ sub: c.desc1?.text })], ["vote", c => ({ title: c.desc, sub: "投票" })], ["goods", c => ({ title: c.items?.[0]?.name, sub: c.items?.[0]?.price, cover: c.items?.[0]?.cover, jump_url: c.items?.[0]?.jump_url, square: true })], ["music", c => ({ sub: c.label })]]
        for (const [name, more] of kinds) if (card[name]) { const c = card[name], extra = more(c); return { title: extra.title ?? c.title ?? c.head_text ?? "", sub: extra.sub ?? "", cover: extra.cover ?? c.cover ?? "", square: !!extra.square, url: extra.jump_url ?? c.jump_url ?? address } }
        return card.item_null || card.link_type ? { title: card.item_null?.text || "内容已失效", sub: "", cover: "", url: address } : null
    }

    // ---- 赞、收藏、投币、关注
    function deed(what_, on, path, body, json) {
        const back = Object.assign({}, mine), sum = Object.assign({}, count)
        mine = Object.assign({}, mine, { [what_]: on }); count = Object.assign({}, count, { [what_]: Math.max(0, count[what_] + (on ? 1 : -1)) })
        const done = (data, error) => { if (error) { mine = back; count = sum; say(error) } }
        if (json) Account.postJson(path, body, done); else Account.post(path, body, done)
    }
    function like() { if (!Account.signedIn) return login(); const on = !mine.like; deed("like", on, "/x/dynamic/feed/dyn/thumb", { dyn_id_str: id_, up: on ? 1 : 2, spmid: "333.1369.0.0" }, true) }
    function keep() { if (!Account.signedIn) return login(); if (!cv) return web(address); const on = !mine.favorite; deed("favorite", on, "/x/article/favorites/" + (on ? "add" : "del"), { id: cv }) }
    function toss() { if (!Account.signedIn) return login(); if (!cv) return web(address); if (mine.coin) return say("已经投过硬币了"); if (String(author?.mid) === String(Account.me.mid)) return say("不能给自己投币哦"); purse.ask(2) }
    function coins(n, liking) { Account.post("/x/web-interface/coin/add", { aid: cv, multiply: n, avtype: 2, upid: String(author?.mid ?? "") }, (data, error) => { if (error) return say(error); mine = Object.assign({}, mine, { coin: true }); count = Object.assign({}, count, { coin: count.coin + n }); say("投币成功"); if (liking && !mine.like) like() }) }
    function bond() { if (!Account.signedIn) return login(); const on = !friend; friend = on; Account.post("/x/relation/modify", { fid: String(author.mid), act: on ? 1 : 2, re_src: 11 }, (data, error) => { if (error) { friend = !on; say(error) } else say(on ? "关注成功" : "已取消关注") }) }
    CoinDialog { id: purse; parent: page.sheets; onClosed: booth_.calm(); onGive: (n, liking) => page.coins(n, liking) }
    Talk { id: talk; about: page.item?.basic?.title ?? ""; kind: page.item?.basic?.comment_type ?? 12; link: page.address; onSay: text => page.say(text); onLogin: page.login(); onOpen: href => page.follow(href) }

    readonly property real sheetW: Math.min(740, width - (width < 900 ? 24 : 180))
    readonly property real left_: (width - sheetW) / 2 - (width < 900 ? 0 : 20)
    readonly property real pad: width < 900 ? 28 : 56
    Rectangle { anchors.fill: parent; color: Theme.dark ? Theme.page : "#f1f2f3" }
    Smooth {
        id: view
        objectName: "opusView"
        anchors.fill: parent
        contentHeight: Math.max(height, sheet.y + sheet.height + 60)
        Plate { x: page.left_; y: sheet.y; width: page.sheetW; height: sheet.height; radius: 8; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff"; visible: !!page.item }
        Column {
            id: sheet
            visible: !!page.item
            x: page.left_; y: 16; width: page.sheetW
            Item {
                visible: page.album.length > 0
                width: parent.width; height: visible ? Math.min(560, width * Math.max(.4, Math.min(1.2, (page.album[0]?.height || 9) / (page.album[0]?.width || 16)))) : 0
                Picture { anchors.fill: parent; topLeft: 8; topRight: 8; plain: true; address: page.album[0]?.url ?? ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.show(page.album[0].url) } }
                Plate { visible: page.album.length > 1; anchors { right: parent.right; bottom: parent.bottom; margins: 14 } width: 64; height: 28; radius: 14; plain: true; color: "#99000000"; Label { anchors.centerIn: parent; text: "1 / " + page.album.length; px: 13; color: "white" } }
            }
            Item { width: 1; height: 34 }
            Label { visible: !!page.title; x: page.pad; width: parent.width - page.pad * 2; wrapMode: Text.Wrap; raw: true; text: page.title; px: 24; line: 36; bold: true; color: Theme.text1 }
            Item {
                width: parent.width; height: 76
                Picture { x: page.pad; y: 16; width: 46; height: 46; circle: true; radius: 23; address: page.author?.face ?? ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.space(String(page.author.mid)) } }
                Label { x: page.pad + 58; y: 17; height: 22; raw: true; text: page.author?.name ?? ""; px: 16; bold: true; color: page.author?.vip?.nickname_color ? "#fb7299" : Theme.text1; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.space(String(page.author.mid)) } }
                Label { x: page.pad + 58; y: 42; height: 18; text: [page.author?.pub_time, page.author?.pub_location_text].filter(t => t).join(" · "); px: 13; color: Theme.text3 }
                Item {
                    objectName: "opusBond"
                    visible: String(page.author?.mid ?? "") !== String(Account.me.mid ?? "-")
                    x: parent.width - page.pad - 84; y: 23; width: 84; height: 32
                    Plate { anchors.fill: parent; radius: 6; plain: true; color: page.friend ? Theme.bone : near.hovered ? "#1fb9f0" : "#00aeec" }
                    Label { anchors.centerIn: parent; text: page.friend ? "已关注" : "+ 关注"; px: 14; bold: true; color: page.friend ? Theme.text2 : "white" }
                    HoverHandler { id: near; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: page.bond() }
                }
            }
            Item {
                visible: !!page.part("module_topic")?.name
                width: parent.width; height: 34
                Label { x: page.pad; height: 24; text: "# " + (page.part("module_topic")?.name ?? ""); px: 16; color: Theme.dark ? "#6ec1e4" : "#00699d"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.web("https://www.bilibili.com/v/topic/detail/?topic_id=" + page.part("module_topic").id) } }
            }
            Item { width: 1; height: 10 }
            Column {
                id: text
                x: page.pad; width: parent.width - page.pad * 2
                spacing: 17
                Repeater {
                    id: parts
                    model: page.paras
                    OpusPart { required property var modelData; required property int index; objectName: "para-" + index; width: text.width; para: modelData; desk: page.self; close: sheet.y + text.y + y < view.contentY + view.height * 2.5 && sheet.y + text.y + y + height > view.contentY - view.height * 1.5 }
                }
            }
            Item {
                width: parent.width; height: 84
                Label { x: page.pad; y: 34; width: parent.width - page.pad * 2; height: 20; elide: Text.ElideRight; text: page.part("module_copyright")?.left_text ?? ""; px: 13; color: Theme.text3 }
                Label { visible: !!page.cv; anchors { right: parent.right; rightMargin: page.pad } y: 34; height: 20; text: "cv" + page.cv; px: 13; color: Theme.text3 }
            }
            Rectangle { width: parent.width; height: 8; color: Theme.dark ? Theme.page : "#f1f2f3" }
            TalkView { id: remarks; objectName: "opusRemarks"; x: page.pad - 20; y: 0; width: parent.width - (page.pad - 20) * 2; talk: talk; desk: booth_; view: view; base: sheet.y + y }
            Item { width: 1; height: 30 }
        }
        Column {
            visible: !page.ready
            x: page.left_ + page.pad; y: 60; spacing: 18
            Repeater { model: [.7, .3, 1, 1, .9, 1, .5]; Plate { required property real modelData; required property int index; width: (page.sheetW - page.pad * 2) * modelData; height: index ? 18 : 30; radius: 4; plain: true; color: Theme.bone } }
        }
        Hollow { visible: page.ready && !page.item; x: page.left_; y: 40; width: page.sheetW; empty: false; retry: true; address: page.what.id ? "https://www.bilibili.com/opus/" + page.what.id : "https://www.bilibili.com/read/cv" + page.what.cv; text: page.wrong; desk: page.self; onAgain: page.reload() }
    }
    // ---- 右边一列：赞、投币、收藏、分享、评论
    Column {
        visible: !!page.item && page.width >= 900
        x: page.left_ + page.sheetW + 14; y: 120
        Repeater {
            model: [["like", "thumb", "点赞"], ["coin", "coin", "投币"], ["favorite", "star", "收藏"], ["forward", "share", "分享"], ["comment", "chat", "评论"]]
            Item {
                id: tool
                required property var modelData
                required property int index
                readonly property bool on: page.mine[modelData[0]] === true
                objectName: "opus-" + modelData[0]
                visible: page.cv || index !== 1
                width: 58; height: 64
                Plate { anchors.fill: parent; topLeft: tool.index ? 0 : 8; topRight: tool.index ? 0 : 8; bottomLeft: tool.index === 4 ? 8 : 0; bottomRight: tool.index === 4 ? 8 : 0; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
                Rectangle { visible: tool.index === 1; anchors.centerIn: art; width: 21; height: 21; radius: 10.5; antialiasing: true; color: "transparent"; border { width: 1.8; color: art.color } }
                Icon { id: art; anchors.horizontalCenter: parent.horizontalCenter; y: 10; size: 24; name: tool.modelData[1]; color: tool.on || over.hovered ? "#00aeec" : Theme.text2 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 38; height: 16; text: page.count[tool.modelData[0]] ? Words.amount(page.count[tool.modelData[0]]) : tool.modelData[2]; px: 12; color: tool.on || over.hovered ? "#00aeec" : Theme.text3 }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { if (tool.index === 0) page.like(); else if (tool.index === 1) page.toss(); else if (tool.index === 2) page.keep(); else if (tool.index === 3) { App.copy(page.title ? page.title + " " + page.address : page.address); page.say("链接已复制") } else view.glide(remarks.y + sheet.y - 20, 420) } }
            }
        }
    }
    // ---- 左边的目录
    Column {
        visible: page.heads.length > 1 && page.left_ > 230
        x: page.left_ - 220; y: 16; width: 200
        Item { width: 200; height: 44; Plate { anchors.fill: parent; topLeft: 8; topRight: 8; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff" } Label { x: 16; height: 44; text: "目录"; px: 15; bold: true; color: Theme.text1 } }
        Repeater {
            model: page.heads.slice(0, 16)
            Item {
                id: head
                required property var modelData
                required property int index
                objectName: "head-" + index
                width: 200; height: 34
                Plate { anchors.fill: parent; bottomLeft: head.index === Math.min(16, page.heads.length) - 1 ? 8 : 0; bottomRight: bottomLeft; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
                Label { x: 16 + 10 * (head.modelData.level - 1); width: parent.width - x - 10; height: 34; elide: Text.ElideRight; text: head.modelData.text; px: 13; color: hot.hovered ? "#00aeec" : Theme.text2 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: view.glide(Math.min(view.contentHeight - view.height, sheet.y + text.y + (parts.itemAt(head.modelData.at)?.y ?? 0) - 20), 420) }
            }
        }
    }
    MomentDesk {
        id: booth_
        anchors.fill: parent
        sheets: page.sheets; view: view
        onPlay: card => page.play(card)
        onSpace: mid => page.space(mid)
        onWeb: url => page.web(url)
        onSay: text => page.say(text)
        onLogin: page.login()
        onLook: (pictures, at) => page.look(pictures, at)
        onSave: address => page.save(address)
        onFiles: page.files()
        onFreed: page.freed()
    }
}
