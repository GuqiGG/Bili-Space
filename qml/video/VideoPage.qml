import QtQuick
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core
import "links.js" as Links

// 视频页。读信息、选清晰度和线路、交给 Stage 放；下面是标题、按钮、简介，右边是 UP 主和推荐
Item {
    id: page
    property bool active: false
    // 离开这一页，画中画还在放
    readonly property bool live: active || stage.floating
    // 「播放全部」带来的单子：title 和 items。放完一个接着放下一个
    property var queue: null
    function current() { return ep ? { ep: ep, title: heading, cover: cover } : { bvid: bvid, aid: aid, cid: cid, title: heading, cover: cover, queue: queue } }
    // 网页全屏和全屏时，播放器搬到这个盖住全窗口的地方
    required property Item overlay
    property string mode: "normal"
    property alias stage: stage
    property alias view: stage.view

    property string bvid
    property string aid
    property string cid
    property var info: null
    property var card: null
    property var related: []
    property var tags: []
    property var mine: ({ like: false, coin: 0, favorite: false, attention: false })
    property string online
    property string problem
    // ---- 番剧、电影这些。show 是这一部，ep 是正在看的那一集，ss 是这一季
    property var show: null
    property string ep
    property string ss
    readonly property bool cinema: !!ep || !!ss
    property var epInfo: null
    // 能给 UP 主充电的话：{ count url }，页面是 B站自己的，付不付由用户在那里决定
    property var elec: null
    // 每一段分成几页，B站给的，有的带篇名：段的编号对应 [标题…]
    property var arcs: ({})
    // 相关推荐
    property var kin: []
    // 看不了：area 地区不行，pay 要大会员或者要买，trial 试看完了
    property var limit: null
    property bool trial: false
    property string ending
    // 片头片尾在哪几秒
    property var clips: []
    // 追了没有：0 没追，1 想看，2 在看，3 看过
    property int chase: 0
    readonly property var stat: cinema ? epInfo?.stat ?? null : info?.stat ?? null
    readonly property Item popLayer: pops
    readonly property var self: page
    // 弹窗和大图放在这里，盖住整个窗口
    property Item sheets
    readonly property bool asking: coinBox.open || folders.open || reporter.open || sure.open
    // 右栏：0 简介，1 评论
    property int tab: 0
    readonly property bool sided: tab === 1 && Prefs.videoCommentsTabs
    property Talk talk: Talk { id: talk; about: page.heading; onSay: text => page.say(text); onLogin: page.login(); onSeek: at => { page.view.seek(at); page.view.paused = false; flick.glide(0) } onOpen: href => page.visit(href) }
    // 去哪儿由主窗口认：视频、搜索、主页、番剧这些都在软件里开，认不出的才用浏览器
    function visit(href) { page.web(href) }
    // 评论现在显示在哪几处，测试用
    function places() { return [talkMain.visible ? "main" : "", talkSide.visible ? "side" : ""].filter(p => p) }
    // 滚到评论区往下 by 的地方，测试用
    readonly property real offset: flick.contentY
    function scroll(by) { flick.goal = flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, main.y + below.y + talkMain.y + by)) }
    // ---- 评论区要用的：表情框、菜单、大图
    function place(box, from) {
        const at = from.mapToItem(float, 0, 0)
        box.x = Math.max(8, Math.min(float.width - box.width - 8, at.x))
        box.y = at.y + from.height + 6 + box.height > float.height ? Math.max(8, at.y - box.height - 6) : at.y + from.height + 6
    }
    function emotes(from, pick) { if (faces.open) { faces.open = false; return } faces.pick = pick; faces.load(); place(faces, from); faces.open = true }
    function menu(from, note, root) { noteMenu.note = note; noteMenu.root = root; place(noteMenu, from); noteMenu.x = from.mapToItem(float, from.width, 0).x - noteMenu.width; noteMenu.open = true }
    function photos(list, at) { photo.show(list, at) }
    signal save(string address)
    function calm() { faces.open = false; lookup.shut(); stage.forceActiveFocus() }
    // 打 @ 时找人；from 是光标，空的就是收起来
    function mention(from, word, pick) { if (!from) { lookup.shut(); return } lookup.ask(word, pick); lookup.from = from; settle() }
    function mentionKey(code) { return lookup.key(code) }
    function settle() { if (lookup.from) place(lookup, lookup.from) }
    // 选图片
    property var wanting: null
    signal files
    function choose(box) { wanting = box; files() }
    function takeFiles(list) { wanting?.addFiles(list); wanting?.focusIn() }
    property string cover
    property string heading
    property bool wordy: false
    Connections { target: Feed; function onBlocked(mid) { page.related = page.related.filter(r => String(r.owner?.mid ?? "") !== mid) } }
    function about() { return { rows: words.rows, more: more.visible, height: blurb.height, picked: words.picked, links: (words.html.match(/href="[^"]*"/g) ?? []).map(l => l.slice(6, -1)) } }
    // 换了视频，之前的请求回来就不要了
    property int turn: 0
    // 现在能放的画面和声音
    property var streams: []
    property var voices: []
    property var routes: []
    property int route: 0
    property int refetched: 0

    signal say(string text)
    readonly property alias notes: notes_
    // 换了视频、离开这一页：没存的笔记先存好
    onAidChanged: if (notes_.open && notes_.aid !== aid) notes_.close_()
    signal login
    signal home
    signal space(string mid)
    signal chat(string mid)
    signal web(string url)
    // 去番剧、国创、电影这些频道
    signal channel(string name)
    // 点了标签，去搜它
    signal tasks
    readonly property alias saver_: saving
    signal find(string term)
    signal full(bool on)
    // 要换一个视频：交给窗口去换，这样能后退
    signal go(var card)
    // 从画中画回到这一页
    signal back

    // 不看了：停掉，什么都不留
    function shut() {
        turn++
        next.stop(); stage.view.close(); stage.danmaku.clear(); talk.clear()
        show = null; info = null; card = null; queue = null; related = []; problem = ""; limit = null
        ep = ss = bvid = aid = cid = heading = cover = ""
    }
    function open(card_) {
        turn++
        leap = Number(card_.at) || 0
        talk.clear(); talk.mark = card_.note ? String(card_.note) : ""; talk.oid = ""; tab = 0; stage.notice = null; stage.shadeAddress = ""; next.stop()
        stage.view.close()
        stage.danmaku.clear()
        stage.captions.clear()
        // 没开「记住发弹幕的样式」，每个视频都从头来
        if (!Prefs.dmSendStyleOn) { Prefs.dmSendSize = 25; Prefs.dmSendMode = 1; Prefs.dmSendColor = "#FFFFFF" }
        show = null; epInfo = null; elec = null; arcs = ({}); kin = []; limit = null; trial = false; ending = ""; clips = []; chase = 0
        ep = card_.ep ? String(card_.ep) : ""; ss = card_.ss ? String(card_.ss) : ""
        bvid = card_.bvid ?? ""; aid = card_.aid ? String(card_.aid) : ""; cid = card_.cid ? String(card_.cid) : ""
        heading = card_.title ?? ""; cover = card_.cover ?? ""; queue = card_.queue ?? null
        info = null; card = null; related = []; tags = []; online = ""; problem = ""; wordy = false
        mine = { like: false, coin: 0, favorite: false, attention: false }
        formats = []; stage.quality = 0; stage.shots = null
        streams = []; voices = []; refetched = 0; beatAt = 0
        flick.contentY = 0
        stage.view.paused = !Prefs.playerAuto
        stage.wake()
        if (active) stage.forceActiveFocus()
        const now = turn
        if (cinema) return bring(now, card_)
        // 首页给了 cid 就先去要播放地址，不等视频信息
        if (cid) prepare(now)
        fetch("/x/web-interface/view/detail", { bvid: bvid }, (data, error) => {
            if (now !== page.turn) return
            if (error || !data?.View) { page.problem = error || "这个视频看不了"; return }
            // 其实是番剧或者电影，走另一套接口
            const real = data.View.redirect_url?.match(/\/ep(\d+)/)?.[1]
            if (real) return page.open(Object.assign({}, card_, { ep: real, bvid: "" }))
            page.info = data.View; page.card = data.Card; page.heading = data.View.title; page.cover = data.View.pic
            const boss = String(data.View.owner?.mid ?? "")
            if (boss && boss !== String(Account.me.mid ?? "")) Account.get("/x/web-interface/elec/show", { mid: boss, bvid: bvid }, (more, error) => { const one = more?.show_info; if (now === page.turn && !error && one?.show) page.elec = { count: more.total_count ?? 0, url: one.jump_url_web || one.jump_url } })
            talk.count = data.View.stat?.reply ?? 0; talk.upMid = String(data.View.owner?.mid ?? ""); talk.oid = String(data.View.aid)
            page.tags = (data.Tags ?? []).map(t => t.tag_name).filter(t => t)
            page.related = Array.from(Plugins.through("related", (data.Related ?? []).filter(v => v.bvid).slice(0, 40)) ?? [])
            page.aid = String(data.View.aid)
            if (!page.cid) { page.cid = String(data.View.cid); page.prepare(now) }
            page.extras(now)
        })
    }
    function leave() { if (!bvid && !cinema) return; beat(true); turn++; stage.view.close(); stage.danmaku.clear(); bvid = ep = ss = ""; show = null }

    // ---- 一部番剧
    function episodes() { return show ? [].concat(Array.from(show.episodes ?? []), ...Array.from(show.section ?? []).map(s => Array.from(s.episodes ?? []))) : [] }
    function bring(now, card_) {
        Account.get("/pgc/view/web/season", ep ? { ep_id: ep } : { season_id: ss }, (data, error) => {
            if (now !== page.turn) return
            if (error || !data) { page.problem = error || "这一部看不了"; return }
            show = data; ss = String(data.season_id)
            chase = data.user_status?.follow ? data.user_status.follow_status || 2 : 0
            const all = episodes(), seen = data.user_status?.progress?.last_ep_id
            const one = all.find(e => String(e.id) === ep) ?? (seen ? all.find(e => e.id === seen) : null) ?? all[0]
            const id = ss
            Account.get("/pgc/season/web/related/recommend", { season_id: id }, (more, bad) => { if (id === page.ss && !bad) page.kin = Array.from(more?.season ?? []) })
            Account.get("/pgc/view/web/ep/page", { season_id: id }, (more, bad) => {
                if (id !== page.ss || bad) return
                const got = {}
                for (const s of Array.from(more?.sections ?? [])) got[s.section_id] = Array.from(s.pages_meta ?? []).map(p => p.title)
                page.arcs = got
            })
            if (!one) { ep = ""; heading = data.title ?? ""; cover = data.cover ?? ""; page.problem = "还没有能看的，等上线吧"; return }
            step(one, card_?.note)
        })
    }
    // 换一集。这一部的信息都留着
    function step(e, note) {
        beat(true)
        turn++
        const now = turn
        talk.clear(); talk.mark = note ? String(note) : ""; talk.oid = ""; tab = 0; stage.notice = null; stage.shadeAddress = ""; next.stop()
        stage.view.close(); stage.danmaku.clear()
        epInfo = null; limit = null; trial = false; ending = ""; clips = []; problem = ""; online = ""; refetched = 0; beatAt = 0
        mine = { like: false, coin: 0, favorite: false, attention: false }
        formats = []; stage.quality = 0; stage.shots = null; streams = []; voices = []
        ep = String(e.id); bvid = e.bvid ?? ""; aid = String(e.aid); cid = String(e.cid)
        const name = e.show_title || [e.title, e.long_title].filter(t => t).join(" ")
        heading = (show.season_title || show.title) + (name && name !== "正片" ? " " + name : ""); cover = e.cover ?? show.cover ?? ""
        stage.view.paused = !Prefs.playerAuto
        if (active) stage.forceActiveFocus()
        talk.oid = aid
        prepare(now)
        extras(now)
        Account.get("/pgc/season/episode/web/info", { ep_id: ep }, (data, error) => {
            if (now !== page.turn || error || !data) return
            page.epInfo = data
            const u = data.user_community ?? {}
            page.mine = { like: u.like === 1, coin: u.coin_number || 0, favorite: u.favorite === 1, attention: false }
            talk.count = data.stat?.reply ?? talk.count; talk.upMid = String(data.related_up?.[0]?.mid ?? "")
        })
    }
    // 接着放这一个：同一部里换集，不用整页重来
    function turnTo(item) {
        const e = item.ep && show ? episodes().find(x => String(x.id) === String(item.ep)) : null
        if (e) step(e); else if (stage.floating && !active) open(item); else go(item)
    }
    // 看不了的时候说清楚为什么。地区限制是版权方定的，这里不绕
    function deny(now, why, error, code) {
        if (why === "AREA_LIMIT" || code === -10403) { limit = { kind: "area", title: "非常抱歉，根据版权方要求\n您所在的地区无法观看本片" }; return }
        if (!why && error) { problem = error; return }
        limit = { kind: "pay", title: "这一集要大会员或者购买以后才能看" }
        Account.get("/pgc/view/web/season/user/status", { season_id: ss, ep_id: ep }, (data, bad) => { if (now === page.turn && !bad && data?.dialog?.title) page.limit = { kind: "pay", title: data.dialog.title, sub: data.dialog.desc ?? "" } })
    }
    function follow_(on) {
        if (!Account.signedIn) return login()
        act("/pgc/web/follow/" + (on ? "add" : "del"), { season_id: ss }, data => { chase = on ? 2 : 0; say(data?.toast || (on ? "追" + chaseWord + "成功" : "已取消追" + chaseWord)) })
    }
    function mark(n) { act("/pgc/web/follow/status/update", { season_id: ss, status: n }, data => { chase = n; say(data?.toast || "操作成功") }) }
    readonly property string chaseWord: show?.type === 1 || show?.type === 4 ? "番" : "剧"


    // ---- 播放地址
    // 登录后会记得上次看到哪，等它最多 0.8 秒
    property var resume: null
    // 链接里写了从第几秒开始
    property real leap: 0
    function prepare(now) {
        resume = null
        const need = { play: null, seen: false }
        const go = () => { if (now !== page.turn || !need.play || !(need.seen || patience.done)) return; const d = need.play; need.play = null; page.start(d, page.leap || (page.resume ?? 0)); page.leap = 0 }
        patience.done = !Account.signedIn; patience.act = go; if (Account.signedIn) patience.restart()
        ask(now, 0, data => { need.play = data; go() })
        // 上次看到哪（登录才有）、防挡弹幕的遮罩
        Account.get("/x/player/wbi/v2", Object.assign({ bvid: bvid, cid: cid }, cinema ? { season_id: ss, ep_id: ep } : {}), (data, error) => {
            if (now !== page.turn) return
            const at = data?.last_play_cid == page.cid ? (data.last_play_time || 0) / 1000 : 0
            page.resume = Account.signedIn && at > 5 ? at : 0
            stage.shadeAddress = data?.dm_mask?.mask_url ?? ""
            stage.captions.aid = aid; stage.captions.cid = cid; stage.captions.take(data?.subtitle?.subtitles)
            need.seen = true
            go()
        })
        Account.get("/x/player/videoshot", { bvid: bvid, cid: cid, index: 1 }, (data, error) => { if (now === page.turn && data?.image?.length) stage.shots = data })
        look(now)
    }
    Timer { id: patience; property bool done: true; property var act: null; interval: 800; onTriggered: { done = true; act?.() } }
    function ask(now, again, done) {
        // 不报自己会解 DRM，B站就会给不加密的；只有加密的那种放不了
        if (cinema) return Account.get("/pgc/player/web/v2/playurl", { avid: aid, cid: cid, ep_id: ep, qn: Prefs.playerQuality, fnval: 4048, fnver: 0, fourk: 1, support_multi_audio: true, from_client: "BROWSER" }, (data, error, code) => {
            if (now !== page.turn) return
            const check = data?.play_check ?? {}, video = data?.video_info
            if (error || !video || check.play_detail === "PLAY_NONE") return page.deny(now, check.limit_play_reason, error, code)
            if (video.is_drm) { page.limit = { kind: "drm", title: "这一集加了版权保护，只能在浏览器里看" }; return }
            page.trial = check.play_detail === "PLAY_PREVIEW" || video.is_preview === 1
            page.ending = data.view_info?.end_page?.dialog?.title?.text ?? ""
            page.clips = Array.from(video.clip_info_list ?? []).filter(c => c.end > c.start)
            done(video)
        })
        fetch("/x/player/playurl", { bvid: bvid, cid: cid, qn: Prefs.playerQuality, fnval: 4048, fnver: 0, fourk: 1 }, (data, error) => {
            if (now !== page.turn) return
            if (error) { page.problem = error; return }
            done(data)
        })
    }
    // 首页预加载过的直接拿来用
    function fetch(path, query, done) {
        const hit = Ahead.take(path, query)
        if (hit) Qt.callLater(() => done(hit.data, "", 0)); else Account.get(path, query, done)
    }
    // 照现在的设置会放哪一路，预加载用
    function scout(data) {
        const one = sort_(data)
        if (!one.streams.length) return null
        const ids = [...new Set(one.streams.map(s => s.id))].sort((a, b) => b - a), id = ids.find(i => i <= Prefs.playerQuality) ?? ids[ids.length - 1]
        return { videos: best_(one.streams, id).urls, audios: one.voices[0] ?? [] }
    }
    // 接口给的 → 画面几路、声音几路
    function sort_(data) {
        const dash = data?.dash
        let streams = [], voices = []
        const base = v => [v.baseUrl || v.base_url].concat(v.backupUrl || v.backup_url || []).filter(u => u)
        // P2P 的线路不稳，排到后面
        const ranked = list => list.slice().sort((a, b) => /mcdn|szbdyd|:4483|:9102/.test(a) - /mcdn|szbdyd|:4483|:9102/.test(b))
        if (dash) {
            const kind = c => /^av01/.test(c) ? "av1" : /^(hev1|hvc1|dvh)/.test(c) ? "hevc" : "avc"
            streams = Array.from(dash.video ?? []).filter(v => Prefs.hdrVideo && Hdr.able || !hdrs.includes(v.id)).map(v => ({ id: v.id, kind: kind(v.codecs), urls: ranked(base(v)), rate: v.bandwidth }))
            const best = (dash.audio ?? []).slice().sort((a, b) => b.bandwidth - a.bandwidth)
            // 杜比全景声要在设置里打开；没有就用无损的，再没有就挑码率最高的
            voices = (Prefs.dolbyAudio ? Array.from(dash.dolby?.audio ?? []) : []).concat(dash.flac?.audio ? [dash.flac.audio] : [], best).map(a => ranked(base(a)))
        } else streams = Array.from(data?.durl ?? []).slice(0, 1).map(d => ({ id: data.quality, kind: "avc", urls: ranked([d.url].concat(d.backup_url ?? [])), rate: 0 })), voices = []
        return { streams: streams, voices: voices }
    }
    function start(data, at) {
        const got = sort_(data)
        streams = got.streams; voices = got.voices
        if (!streams.length) { problem = "加载失败，请稍后重试" ; return }
        formats = Array.from(data.support_formats ?? [])
        const have = new Set(streams.map(s => s.id))
        const ids = [...have].sort((a, b) => b - a)
        play(ids.find(i => i <= Prefs.playerQuality) ?? ids[ids.length - 1], at)
        if (trial) stage.tell("正在试看，开通大会员可以看完整版", "去开通", () => page.web("https://www.bilibili.com/bangumi/play/ep" + ep))
        else if (at > 0) stage.tell("已为您定位至" + stage.time(at), "从头播放", () => page.view.seek(0))
    }
    // ---- 清晰度菜单。HDR 那几档：视频本来就有、显示器也支持，才列出来
    readonly property var hdrs: [125, 126, 129]
    property var formats: []
    Binding {
        target: stage; property: "qualities"
        value: {
            const names = { 129: "HDR Vivid", 127: "8K 超高清", 126: "杜比视界", 125: "HDR 真彩", 120: "4K 超高清", 116: "1080P 60帧", 112: "1080P 高码率", 100: "智能修复", 80: "1080P 高清", 74: "720P 60帧", 64: "720P 准高清", 32: "480P 标清", 16: "360P 流畅" }
            const have = new Set(page.streams.map(s => s.id))
            return page.formats.filter(f => !page.hdrs.includes(f.quality) || Prefs.hdrVideo && Hdr.able).map(f => ({ id: f.quality, name: names[f.quality] || f.new_description, open: have.has(f.quality), note: have.has(f.quality) ? "" : f.need_vip ? "大会员" : Account.signedIn ? "" : "登录" }))
        }
    }
    // 选了 HDR，但是 Windows 里没打开：说一声怎么开，每次打开软件只说一回
    property bool told: false
    function glowTip() {
        if (told || !hdrs.includes(stage.quality) || Hdr.on) return
        told = true
        glowLater.restart()
    }
    Timer { id: glowLater; interval: 2500; onTriggered: if (!Hdr.on) stage.tell("现在按普通画面显示。在 Windows 显示设置里打开「使用 HDR」就能看到 HDR", App.testing ? "" : "去打开", () => App.openUrl("ms-settings:display")) }
    function best_(streams, id) {
        const can = view.codecs(), same = streams.filter(s => s.id === id)
        return ["av1", "hevc", "avc"].filter(k => can.includes(k)).map(k => same.find(s => s.kind === k)).find(s => s) ?? same[0]
    }
    // 显卡能解的里面，按 AV1、HEVC、AVC 的顺序挑，同样清晰度更省流量
    function play(id, at) {
        const one = best_(streams, id)
        stage.quality = id
        glowTip()
        routes = one.urls.map((u, i) => [u, voices.length ? voices[0][Math.min(i, voices[0].length - 1)] : ""])
        // 开着线程撕裂者就几个节点一起取；它不行再一条条地址试
        if (Prefs["pref-btr"] && !refetched && view.openWide(one.urls, voices.length ? voices[0] : [], at)) { route = -1; return }
        route = 0
        view.open(routes[0][0], routes[0][1], at)
    }
    property string shifted
    Connections { target: page.view; function onReadyChanged() { if (page.view.ready && page.shifted) { stage.tell("已经切换至" + page.shifted + "画质"); page.shifted = "" } } }
    function pick(id) {
        const target = stage.qualities.find(q => q.id === id)
        if (!target) return
        if (!target.open) { if (target.note === "登录") page.login(); else page.say("大会员清晰度专享"); return }
        Prefs.playerQuality = id
        if (id !== stage.quality) { play(id, view.position); stage.tell("正在为您切换到" + target.name + "，请稍候..."); shifted = target.name }
    }
    Connections {
        target: page.view
        // 一条线路断了换下一条；都不行就重新要一次地址（地址两小时过期）
        function onFailed(reason) {
            const at = page.view.position
            if (page.route + 1 < page.routes.length) { page.route++; page.view.open(page.routes[page.route][0], page.routes[page.route][1], at); return }
            if (page.refetched++ < 2) { const now = page.turn; page.ask(now, 1, data => page.start(data, at)); return }
            page.problem = "加载失败，请稍后重试"
        }
        function onEndedChanged() { if (page.view.ended) { page.beat(true); if (page.trial) { page.limit = { kind: "trial", title: page.ending || "试看已结束，本片是大会员专享内容" }; page.ask_("normal"); return } if (Prefs.playerNext && page.follow) { next.restart(); stage.tell("即将播放" + page.follow.title, "取消连播", () => next.stop()) } } }
        function onPausedChanged() { page.beat(true) }
    }
    // ---- 接下来放什么：先是分 P 和合集，再是推荐
    readonly property var list: {
        if (show) {
            const block = [show].concat(Array.from(show.section ?? [])).find(s => Array.from(s.episodes ?? []).some(e => String(e.id) === ep))
            const all = Array.from(block?.episodes ?? [])
            return all.length > 1 ? { title: show.title, at: all.findIndex(e => String(e.id) === ep), items: all.map(e => ({ ep: String(e.id), title: e.show_title || e.title, cover: e.cover })) } : null
        }
        const v = info
        const at = queue ? queue.items.findIndex(i => i.bvid === bvid) : -1
        if (at >= 0) return { title: queue.title, at: at, items: queue.items.map(i => Object.assign({}, i, { queue: queue })) }
        if (!v) return null
        if (v.ugc_season) {
            const all = [].concat(...v.ugc_season.sections.map(s => s.episodes))
            if (all.length > 1) return { title: v.ugc_season.title, at: all.findIndex(e => e.bvid === bvid), items: all.map(e => ({ title: e.title, length: e.arc?.duration ?? e.page?.duration, bvid: e.bvid, aid: e.aid, cid: e.cid, cover: e.arc?.pic })) }
        }
        if (v.pages?.length > 1) return { title: "视频选集", at: v.pages.findIndex(p => String(p.cid) === cid), items: v.pages.map(p => ({ title: "P" + p.page + " " + p.part, length: p.duration, bvid: bvid, aid: v.aid, cid: p.cid, cover: v.pic, part: true })) }
        return null
    }
    readonly property var follow: list && list.at >= 0 && list.at + 1 < list.items.length ? list.items[list.at + 1] : !show && related.length ? { bvid: related[0].bvid, aid: related[0].aid, cid: related[0].cid, title: related[0].title, cover: related[0].pic } : null
    Timer { id: next; interval: 3000; onTriggered: if (page.live && page.view.ended && page.follow) page.turnTo(page.follow) }

    // ---- 点赞这些的状态、在看人数、播放记录
    function extras(now) {
        look(now)
        stage.danmaku.load(aid, cid)
        if (Account.signedIn && !cinema) Account.get("/x/web-interface/archive/relation", { bvid: bvid }, (data, error) => { if (now === page.turn && data) page.mine = { like: data.like === true, coin: data.coin || 0, favorite: data.favorite === true, attention: data.attention === true } })
    }
    onCidChanged: { saving.open = false; if (cid && aid) stage.danmaku.load(aid, cid) }
    function look(now) { Account.get("/x/player/online/total", { bvid: bvid, cid: cid }, (data, error) => { if (now === page.turn && data) page.online = data.total }) }
    Timer { interval: 60000; repeat: true; running: page.live && !!page.cid; onTriggered: page.look(page.turn) }
    // 和网页一样每 15 秒记一次看到哪，手机上也能接着看。没登录不记
    property real beatAt: 0
    property real began: 0
    function beat(force) {
        if (!Account.signedIn || !aid || !cid || !view.ready || (!force && Date.now() - beatAt < 15000)) return
        if (!beatAt) began = Math.floor(Date.now() / 1000)
        beatAt = Date.now()
        Account.post("/x/click-interface/web/heartbeat", Object.assign({ aid: aid, cid: cid, bvid: bvid, mid: Account.me.mid, played_time: view.ended ? -1 : Math.floor(view.position), realtime: Math.floor(Date.now() / 1000) - began, start_ts: began, type: 3, dt: 2, play_type: 0 }, show ? { type: 4, sub_type: show.type, sid: ss, epid: ep } : {}))
    }
    Timer { interval: 5000; repeat: true; running: page.live && !page.view.paused && !page.view.ended; onTriggered: page.beat(false) }
    Connections {
        target: page.view
        function onPositionChanged() { if (page.bvid && page.view.position > Math.min(60, page.view.duration * .5) && page.seenId !== page.bvid) { page.seenId = page.bvid; Feed.saw(page.bvid) } }
    }
    property string seenId

    // 投币、点赞、三连时网页会一起告诉 B站：正在放还是暂停、真的看了多少秒。少了这些，投币会回「账号异常」
    property real lived: 0
    onBvidChanged: lived = 0
    Timer { interval: 1000; repeat: true; running: page.view.ready && !page.view.paused && !page.view.ended && !page.view.waiting; onTriggered: page.lived++ }
    function scene(more) { return Object.assign({ cross_domain: true, eab_x: view.paused ? 2 : 1, ramval: Math.round(lived), source: "web_normal", ga: 1 }, more) }
    function act(name, form, good) { Account.post(name, form, (data, error) => { if (error) page.say(error); else good(data) }) }
    function like() { const on = !mine.like; act("/x/web-interface/archive/like", scene({ aid: aid, like: on ? 1 : 2 }), () => { mine = Object.assign({}, mine, { like: on }) }) }
    // 原创能投两枚，转载一枚
    function askCoin() {
        if (!stat) return
        if (!Account.signedIn) { login(); return }
        const room = ((show ? epInfo.user_community?.is_original : info.copyright) === 1 ? 2 : 1) - mine.coin
        if (room <= 0) say("对本稿件的投币枚数已用完"); else coinBox.ask(room)
    }
    function coins(n, liking) { act("/x/web-interface/coin/add", scene({ aid: aid, multiply: n, select_like: liking ? 1 : 0 }), data => { mine = Object.assign({}, mine, { coin: mine.coin + n, like: mine.like || data?.like === true }); say("投币成功，感谢您的支持") }) }
    function askFolder() { if (!Account.signedIn) login(); else if (show) folders.ask(ep, 24); else if (aid) folders.ask(aid) }
    // 按住点赞（或者 Q）一秒半：一键三连。很快松开就是普通点赞
    property real charge: 0
    NumberAnimation { id: charging; target: page; property: "charge"; from: 0; to: 1; duration: 1500; onFinished: page.triple() }
    function hold(down) {
        if (down) { if (!Account.signedIn) { login(); return } charge = 0; charging.start(); return }
        if (!charging.running) return
        const quick = charge < .2
        charging.stop()
        charge = 0
        if (quick) like()
    }
    function triple() {
        charge = 0
        act(show ? "/pgc/season/episode/like/triple" : "/x/web-interface/archive/like/triple", show ? { ep_id: ep, is_follow: 0 } : scene({ aid: aid }), data => { mine = Object.assign({}, mine, { like: mine.like || data?.like === true, coin: data?.coin ? Math.max(mine.coin, data.multiply || 1) : mine.coin, favorite: mine.favorite || data?.fav === true }) })
    }
    // ---- 往下滚到播放器出了屏幕，画面缩到右下角；滚回来就回去。关掉以后，这次没滚回去之前不再出来
    property bool shooed: false
    // 播放器底边离屏幕顶还有多少
    readonly property real peek_: main.y + frame.y + frame.height - flick.contentY
    property bool away: false
    onPeek_Changed: { if (peek_ < 40) away = true; else if (peek_ > 90) { away = false; shooed = false } }
    readonly property var miniBox: mini ? [Math.round(stage.x), Math.round(stage.y), Math.round(stage.width), Math.round(stage.height)] : []
    readonly property bool mini: Prefs.miniPlayer && active && away && !shooed && mode === "normal" && !stage.floating && view.ready && !view.ended
    onMiniChanged: if (mini && !Theme.still) arrive.restart()
    // 在输入框外面点了一下：键盘还给播放器，快捷键马上能用
    function aside(at, item) {
        if (asking || photo.open || faces.open || noteMenu.open || lookup.visible) return
        for (let up = item; up; up = up.parent) if (up.nest === true) { const p = up.mapFromItem(null, at.x, at.y); if (p.x >= 0 && p.y >= 0 && p.x <= up.width && p.y <= up.height) return; break }
        calm()
    }
    function deed(what) { if (what === "like") { if (Account.signedIn) like(); else login() } else if (what === "coin") askCoin(); else askFolder() }
    function followUp() { const on = !mine.attention; act("/x/relation/modify", { fid: info.owner.mid, act: on ? 1 : 2, re_src: 14 }, () => { mine = Object.assign({}, mine, { attention: on }); say(on ? "关注成功" : "已取消关注") }) }
    function shoot(text) {
        act("/x/v2/dm/post", { type: 1, oid: cid, msg: text, bvid: bvid, progress: Math.floor(view.position * 1000), color: parseInt(Prefs.dmSendColor.slice(1), 16), fontsize: Prefs.dmSendSize, pool: 0, mode: Prefs.dmSendMode, rnd: Date.now() * 1000 }, () => { stage.danmaku.add(text, Prefs.dmSendMode, Prefs.dmSendSize, Prefs.dmSendColor); page.sent(true) })
    }
    signal sent(bool good)

    // ---- 稍后再看：点一下加进去，再点一下拿出来
    property var laters: ({})
    readonly property bool queued: laters[aid] === true
    function keep() {
        if (!Account.signedIn) return login()
        if (!aid) return
        const id = aid, on = !queued
        Account.post(on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", { aid: id }, (data, error, code) => {
            if (error) return say(code === 90001 ? "稍后再看满了，先清理一些" : error)
            laters = Object.assign({}, laters, { [id]: on })
            say(on ? "已添加至稍后再看" : "已从稍后再看列表中移除")
        })
    }

    // ---- 按 C：平时滚到评论，再按一次滚回来；网页全屏和全屏时从右边推出来，画面让开
    property bool beside: false
    readonly property real drawerW: Math.max(320, Math.min(460, overlay.width * .32))
    property real room: beside ? drawerW : 0
    Behavior on room { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } }
    function chatter() {
        if (talk.shut && !talk.all.length) return stage.hint("评论功能已关闭")
        if (mode === "web" || mode === "full") { beside = !beside; return }
        if (mini || away) { flick.glide(0); return }
        if (Prefs.videoCommentsTabs) { tab = tab === 1 ? 0 : 1; if (narrow) flick.glide(tab ? side.y : 0); return }
        flick.glide(main.y + below.y + talkMain.y - 16)
    }
    onModeChanged: if (mode !== "web" && mode !== "full") beside = false

    function amount(n) { return n >= 1e8 ? (Math.floor(n / 1e7) / 10) + "亿" : n >= 1e4 ? (Math.floor(n / 1e3) / 10) + "万" : String(n ?? 0) }
    function stamp(s) { return s ? new Date(s * 1000).toLocaleString(Qt.locale("zh_CN"), "yyyy-MM-dd HH:mm:ss") : "" }

    onActiveChanged: { if (!active && notes_.open) notes_.close_(); if (!active) { if (!stage.floating) view.paused = true; ask_("normal") } else if (bvid) stage.forceActiveFocus() }
    // 主窗口里那个放大动画
    property var launcher: null
    // 打开下载菜单
    function fetchFilm(from) {
        if (saving.open) { saving.open = false; return }
        if (!cid || !bvid) return say("视频信息还没加载好")
        const part = Array.from(info?.pages ?? []).find(p => String(p.cid) === cid)
        saving.bvid = bvid; saving.cid = cid; saving.aid = aid; saving.ep = ep; saving.heading = heading
        saving.seconds = part?.duration || view.duration
        saving.part = part?.page ?? 1
        place(saving, from)
        saving.begin()
    }
    function ask_(want) {
        const before = mode
        if (before === want) return
        const act = () => {
            mode = want
            if ((before === "full") !== (want === "full")) page.full(want === "full")
            if (active) stage.forceActiveFocus()
        }
        if (active && launcher && !stage.floating && bvid + ep + ss) launcher.go(stage, before, want, act); else act()
    }

    // ==== 界面
    Rectangle { anchors.fill: parent; color: Theme.page }
    readonly property bool narrow: width < 980
    // 番剧页两边宽一点，右栏也宽一点
    readonly property real pad: cinema ? Math.min(40, width * .034) : Math.min(32, width * .02)
    readonly property real wide: Math.min(1800, width) - pad * 2
    readonly property real gap: cinema ? 30 : 24
    readonly property real edge: (width - wide) / 2
    readonly property real sideW: narrow ? wide : cinema ? 350 : 320
    readonly property real mainW: narrow ? wide : wide - gap - sideW
    readonly property bool roomy: width >= 1681
    readonly property real sendH: roomy ? 56 : 46
    // 宽屏时画面占满两栏，再高也不超过窗口
    readonly property real boxW: mode !== "wide" || narrow ? mainW : Math.min(wide, Math.max(mainW, (height - sendH - 74) * 16 / 9))
    readonly property real boxH: mode === "wide" || cinema ? boxW * 9 / 16 : mainW * 9 / 16 - sendH

    // 两栏里矮的那栏滚到底以后停在屏幕里，不跟着滚走
    function stick(mine, other) { return mine >= other ? 16 : Math.min(16 + other - mine, Math.max(16, flick.contentY + Math.min(16, flick.height - mine - 16))) }
    Smooth {
        id: flick
        onContentYChanged: { faces.open = false; noteMenu.open = false; lookup.shut() }
        objectName: "videoScroll"
        anchors.fill: parent
        // 两栏停在屏幕里时 y 跟着滚动变，这里不能用它们的 y
        readonly property real tall: 40 + (page.narrow || page.mode === "wide" ? Math.max(main.y + main.height, side.y + side.height) : 16 + Math.max(main.height, side.height))
        // 评论边画边长高，等这一轮都算完再改，不然会来回牵着
        function fit() { contentHeight = tall }
        onTallChanged: Qt.callLater(fit)
        Component.onCompleted: fit()
        // 小菜单都弹到这一层，见 StageMenu
        Item { id: pops; z: 5; width: flick.width; height: flick.contentHeight }
        Item {
            id: main
            y: page.narrow || page.mode === "wide" ? 16 : page.stick(height, side.height)
            x: page.edge
            width: page.mainW
            height: below.y + below.height

            Row {
                visible: !page.cinema
                spacing: 8
                component Tab: Bounce {
                    id: tab
                    property string icon
                    property string text
                    width: Math.max(64.6, 40.8 + tabText.implicitWidth); height: 29.6
                    grow: 1.08
                    tip: text
                    Shade { corner: 10.5; blur: 14; offset: Qt.vector2d(0, 4); color: Theme.dark ? "#52000000" : "#14000000" }
                    Plate { anchors.fill: parent; radius: 10.5; color: Theme.dark ? "#25252a" : "#ffffff" }
                    Icon { x: 9.8; anchors.verticalCenter: parent.verticalCenter; size: 15; name: tab.icon; color: tab.hovered ? Theme.accent : Theme.text2 }
                    Icon { visible: tab.icon === "spaceTv"; x: 9.8; anchors.verticalCenter: parent.verticalCenter; size: 15; name: "spaceEyes"; color: "white" }
                    Label { id: tabText; x: 30.8; anchors.verticalCenter: parent.verticalCenter; text: tab.text; px: 12; color: tab.hovered ? Theme.accent : Theme.text2 }
                }
                Tab { objectName: "videoHome"; icon: "spaceTv"; text: "首页"; onClicked: page.home() }
                Tab {
                    id: saver
                    readonly property var job: Downloads.items.find(i => i.bvid === page.bvid && i.cid === page.cid && ["pending", "resolving", "downloading", "merging", "paused"].includes(i.state)) ?? null
                    objectName: "videoSave"
                    visible: Prefs.downloader && !page.cinema
                    icon: "download"
                    text: !job ? "下载" : job.state === "paused" ? "暂停" : job.state === "merging" ? "合并" : job.percent > 0 ? Math.floor(job.percent) + "%" : "排队"
                    onClicked: {
                        page.fetchFilm(saver)
                    }
                }
            }
            Label { id: title; visible: !page.cinema; y: 47.6; width: parent.width; text: page.heading; px: page.roomy ? 22 : 20; line: page.roomy ? 34 : 28; bold: true; color: Theme.text1; elide: Text.ElideRight }
            Row {
                y: title.y + title.height + 8
                height: 20
                spacing: 12
                visible: !!page.info
                component Fact: Row {
                    property string icon
                    property string text
                    property color ink: Theme.text3
                    spacing: 4
                    Icon { anchors.verticalCenter: parent.verticalCenter; visible: !!parent.icon; size: parent.icon === "copyright" ? 16 : 20; name: parent.icon; color: parent.ink }
                    Label { height: 20; text: parent.text; px: 13; color: Theme.text3 }
                }
                Fact { icon: "viewsRow"; text: page.amount(page.info?.stat.view) }
                Fact { icon: "danmakuRow"; text: page.amount(page.info?.stat.danmaku) }
                Fact { text: page.stamp(page.info?.pubdate) }
                Fact { visible: page.info?.rights?.no_reprint === 1; icon: "copyright"; ink: "#fd676f"; text: "未经作者授权，禁止转载" }
                Fact { visible: !!page.info?.argue_info?.argue_msg; icon: "warn"; text: page.info?.argue_info?.argue_msg ?? "" }
            }
            Item { id: frame; y: page.cinema ? 15 : title.y + title.height + 30; width: page.boxW; height: page.boxH }
            SendBar {
                id: sender
                anchors.top: frame.bottom
                width: page.boxW
                height: page.sendH
                online: page.online
                shadeable: !!stage.shadeAddress
                thrill: stage.thrill
                onLogin: page.login()
                onList: { page.tab = 0; spoken.open = !spoken.open }
                onSay: text => page.say(text)
                onCalm: page.calm()
                onSend: text => page.shoot(text)
                Connections { target: page; function onSent(good) { sender.done(good) } function onSay() { sender.sending = false } }
            }
            Column {
                id: below
                y: sender.y + sender.height
                width: page.mainW
                Item {
                    width: parent.width; height: page.roomy ? 66.8 : 56.8
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: .8; color: Theme.edge }
                    Row {
                        y: 16; spacing: 8
                        component Deed: Item {
                            id: deed
                            property string icon
                            property string text
                            property bool lit: false
                            property bool ring: false
                            property Item menu: null
                            property string tip
                            // 能按住的（点赞）
                            property bool holds: false
                            signal clicked
                            readonly property bool hovered: over.hovered || (menu?.hovered ?? false)
                            readonly property color ink: lit || hovered ? "#00aeec" : Theme.text2
                            width: page.roomy ? 102 : 92; height: 28
                            onHoveredChanged: if (menu) { if (hovered) { shut.stop(); menu.open = true } else shut.restart() }
                            Timer { id: shut; interval: 200; onTriggered: if (deed.menu) deed.menu.open = false }
                            Item {
                                width: 28; height: 28
                                scale: press.pressed ? .86 : over.hovered && Theme.bounce ? 1.12 : 1
                                Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 500; easing: Curves.spring } }
                                Rectangle { visible: deed.ring; anchors.centerIn: parent; width: 23.4; height: 23.4; radius: 11.7; color: deed.ink; antialiasing: true }
                                Icon { anchors.fill: parent; size: 28; name: deed.icon; color: deed.ring ? Theme.page : deed.ink }
                            }
                            Label { x: 36; height: 28; text: deed.text; px: 13; bold: true; color: deed.ink }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            Tap { id: press; onTapped: if (!deed.holds) deed.clicked(); onPressedChanged: if (deed.holds) page.hold(pressed) }
                            // 三连的进度圈
                            Shape {
                                visible: page.charge > .15 && !deed.menu
                                x: -4; y: -4; width: 36; height: 36
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath { strokeColor: "#fb7299"; strokeWidth: 2.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 18; centerY: 18; radiusX: 16.5; radiusY: 16.5; startAngle: -90; sweepAngle: 360 * page.charge } }
                            }
                            Timer { id: late; property bool done: false; interval: 500; running: over.hovered && !!deed.tip; onTriggered: done = true; onRunningChanged: if (!over.hovered) done = false }
                            Rectangle { visible: late.done && over.hovered && page.charge === 0; y: 34; width: tipped.implicitWidth + 16; height: 30; radius: 2; color: "black"; Label { id: tipped; anchors.centerIn: parent; text: deed.tip; px: 12; color: "white" } }
                            Accessible.role: Accessible.Button
                            Accessible.name: icon + " " + text
                        }
                        Deed { objectName: "like"; icon: "like"; lit: page.mine.like; tip: "点赞（Q）"; holds: true; text: page.stat ? page.amount(page.stat.like + (page.mine.like && !page.show ? 1 : 0)) : "点赞" }
                        Deed { objectName: "coin"; icon: "coin"; ring: true; tip: "投币（W）"; lit: page.mine.coin > 0; text: page.stat ? page.amount(page.stat.coin + (page.show ? 0 : page.mine.coin)) : "投币"; onClicked: page.askCoin() }
                        Deed { objectName: "favorite"; icon: "star"; tip: "收藏（E）"; lit: page.mine.favorite; text: page.stat ? page.amount(page.stat.favorite) : "收藏"; onClicked: page.askFolder() }
                        Deed {
                            id: spreadIt
                            objectName: "share"
                            icon: "share"
                            text: hovered ? "点击复制" : page.stat ? page.amount(page.stat.share) : "分享"
                            menu: SharePanel { button: spreadIt; bvid: page.bvid; ep: page.ep; title: page.heading; cover: page.cover; at: page.view.position; onSay: text => page.say(text) }
                            onClicked: menu.copy()
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        y: 16; height: 28; spacing: 18
                        component Aside: Item {
                            id: aside
                            property string icon
                            property string text
                            signal clicked
                            width: words.implicitWidth + 26; height: 28
                            Icon { anchors.verticalCenter: parent.verticalCenter; size: 20; name: aside.icon; color: over_.hovered ? "#00aeec" : Theme.text2 }
                            Label { id: words; x: 26; anchors.verticalCenter: parent.verticalCenter; text: aside.text; px: 13; color: over_.hovered ? "#00aeec" : Theme.text2 }
                            HoverHandler { id: over_; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: aside.clicked() }
                        }
                        Aside { id: saver2; visible: page.cinema && Prefs.downloader; icon: "download"; text: "下载"; objectName: "showSave"; onClicked: page.fetchFilm(saver2) }
                        Aside { visible: !page.cinema; icon: page.queued ? "check" : "clock"; text: page.queued ? "已加稍后再看" : "稍后再看"; objectName: "videoLater"; onClicked: page.keep() }
                        Aside { visible: !page.cinema; icon: "warn"; text: "稿件举报"; onClicked: App.openUrl("https://www.bilibili.com/appeal/?avid=" + page.aid + "&bvid=" + page.bvid) }
                        Aside { visible: !page.cinema; icon: "note"; text: "记笔记"; objectName: "videoNote"; onClicked: page.notes.toggle(page.aid) }
                    }
                }
                ShowInfo { visible: !!page.show; width: parent.width; page: page.self }
                Item {
                    id: blurb
                    visible: !!page.info?.desc
                    width: parent.width
                    height: visible ? (page.wordy ? words.rows : Math.min(4, words.rows)) * 24 + (more.visible ? 42 : 32) : 0
                    // 网址、BV 号、@ 的人都能点。没展开时只露四行
                    Item {
                        y: 16; width: parent.width; clip: true
                        height: (page.wordy ? words.rows : Math.min(4, words.rows)) * 24
                        RichLabel { id: words; objectName: "description"; width: parent.width; px: 15; line: 24; html: Links.describe(page.info, Theme.blue); onLink: href => page.web(href) }
                    }
                    Label { id: more; objectName: "descMore"; visible: words.rows > 4; y: parent.height - 22; text: page.wordy ? "收起" : "展开更多"; px: 13; color: tapMore.hovered ? "#00aeec" : Theme.text2; HoverHandler { id: tapMore; cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.wordy = !page.wordy } }
                }
                Item { visible: !page.cinema; width: 1; height: blurb.visible ? 0 : 16 }
                Flow {
                    visible: !page.cinema
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: page.tags
                        Item {
                            id: chip
                            required property string modelData
                            required property int index
                            objectName: "videoTag-" + index
                            width: tagged.implicitWidth + 24; height: 28
                            Plate { anchors.fill: parent; radius: 14; plain: true; color: Theme.bone }
                            Label { id: tagged; anchors.centerIn: parent; text: chip.modelData; px: 13; color: overTag.hovered ? "#00aeec" : Theme.text2 }
                            HoverHandler { id: overTag; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: page.find(chip.modelData) }
                        }
                    }
                }
                Item { visible: !page.cinema; width: parent.width; height: 14; Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: .8; color: Theme.edge } }
                // 评论在下面还是在右栏，由设置「视频右栏显示评论标签」二选一：开了右栏，下面就整个没有
                Item { visible: talkMain.visible; width: 1; height: 24 }
                TalkView { id: talkMain; objectName: "talkMain"; visible: !Prefs.videoCommentsTabs; width: parent.width; talk: page.talk; desk: page; view: flick; base: main.y + below.y + y }
            }
        }
        Column {
            id: side
            x: page.narrow ? page.edge : page.edge + page.mainW + 24
            y: page.narrow ? main.y + main.height + 24 : page.mode === "wide" ? below.y + 16 + 16 : page.stick(height, main.height)
            width: page.sideW
            spacing: 0
            Item {
                visible: Prefs.videoCommentsTabs
                width: parent.width; height: 48
                Row {
                    spacing: 16
                    Repeater {
                        model: ["简介", "评论"]
                        Item {
                            id: tab
                            required property string modelData
                            required property int index
                            readonly property bool now: page.tab === index
                            objectName: "sideTab-" + index
                            width: 48; height: 35.6
                            Label { anchors.centerIn: parent; text: tab.modelData; px: 12; bold: tab.now; color: Theme.text1 }
                            Rectangle { visible: tab.now; anchors.bottom: parent.bottom; width: parent.width; height: 1.6; color: Theme.accent }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: page.tab = tab.index }
                        }
                    }
                }
                Rectangle { y: 35.6; width: parent.width; height: .8; color: Theme.edge }
            }
            TalkView { id: talkSide; objectName: "talkSide"; side: true; visible: page.sided; width: parent.width; talk: page.talk; desk: page; view: flick; base: side.y + y }
            Item { visible: page.cinema && !page.narrow; width: 1; height: 15 }
            UpPanel { visible: !page.sided && !page.cinema; width: parent.width; charge: page.elec; onPower: page.web(page.elec.url); card: page.card?.card ?? null; fans: page.card?.follower ?? 0; following: page.mine.attention; own: String(page.info?.owner.mid) === String(Account.me.mid ?? ""); mid: String(page.info?.owner.mid ?? ""); onFollow: page.info ? Account.signedIn ? page.followUp() : page.login() : undefined; onSpace: page.space(String(page.info.owner.mid)); onTalk: page.chat(String(page.info.owner.mid)) }
            DanmakuList { id: spoken; cid: page.cid; onSay: text => page.say(text); onLogin: page.login(); visible: !page.sided; width: parent.width; rain: stage.danmaku; view: page.view; onJump: at => page.view.seek(at) }
            Item { width: 1; height: page.show && !page.sided ? 14 : page.list && !page.sided ? 16 : 0 }
            ShowPanel { visible: !!page.show && !page.sided && list.length > 0; width: parent.width; page: page.self }
            Item { visible: !!page.show && !page.sided && bonus.visible; width: 1; height: 14 }
            ShowPanel { id: bonus; visible: !!page.show && !page.sided && list.length > 0; extra: true; width: parent.width; page: page.self }
            ShowKin { visible: !!page.show && !page.sided && page.kin.length > 0; width: parent.width; page: page.self }
            EpisodeList { visible: !page.show && !!page.list && !page.sided; width: parent.width; list: page.list; onPicked: item => { if (item.part) { page.beat(true); page.turn++; page.stage.view.close(); page.cid = String(item.cid); page.refetched = 0; page.prepare(page.turn) } else page.go(item) } }
            Item { visible: !page.sided; width: 1; height: 35 }
            Item {
                visible: page.related.length > 0 && !page.sided
                width: parent.width; height: 34
                Label { text: "接下来播放"; px: 15; bold: true; color: Theme.text1; height: 22 }
                Label { anchors { right: auto.left; rightMargin: 4 } text: "自动连播"; px: 13; color: Theme.text2; height: 22 }
                Switch { id: auto; anchors.right: parent.right; y: 1; tint: "#00aeec"; name: "自动连播"; checked: Prefs.playerNext; onToggled: on => Prefs.playerNext = on }
            }
            Repeater {
                model: page.sided ? [] : page.related
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    objectName: "related-" + index
                    width: side.width; height: index === 0 ? 111 : 92
                    Plate { width: 141; height: 80; radius: 6; plain: true; color: Theme.bone }
                    Picture { id: pic; width: 141; height: 80; radius: 6; plain: true; address: row.modelData.pic; zoom: over.hovered ? 1.04 : 1 }
                    Item { x: 135 - width; y: 54; width: long_.implicitWidth + 8; height: 20; Rectangle { anchors.fill: parent; radius: 2; color: "#66000000" } Label { id: long_; anchors.centerIn: parent; text: stage.time(row.modelData.duration); color: "white"; px: 13; bold: true } }
                    Label { id: name; x: 151; width: parent.width - x; text: row.modelData.title; px: 15; line: 19; bold: true; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; color: over.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } }
                    Row { x: 151; y: 40; spacing: 4; Glyph { name: "up_"; size: 18; color: Theme.text3 } Label { height: 18; width: Math.min(implicitWidth, side.width - 151 - (Prefs.blacklistButtons ? 66 : 24)); elide: Text.ElideRight; text: row.modelData.owner?.name ?? ""; px: 13; color: Theme.text3 } KnockMark { objectName: "relatedBlock-" + row.index; mid: String(row.modelData.owner?.mid ?? ""); name: row.modelData.owner?.name ?? "" } }
                    Row { x: 151; y: 62; spacing: 4; Glyph { name: "views"; size: 18; color: Theme.text3 } Label { height: 18; text: page.amount(row.modelData.stat?.view); px: 13; color: Theme.text3; Item { width: 1 } } Glyph { name: "danmaku"; size: 18; color: Theme.text3 } Label { height: 18; text: page.amount(row.modelData.stat?.danmaku); px: 13; color: Theme.text3 } }
                    Rectangle { visible: row.index === 0; y: 95; width: parent.width; height: .8; color: Theme.edge }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: page.go({ bvid: row.modelData.bvid, aid: row.modelData.aid, cid: row.modelData.cid, title: row.modelData.title, cover: row.modelData.pic }) }
                }
            }
        }
    }

    // ---- 播放器本体：平时待在页面里，网页全屏和全屏时盖住窗口
    Stage {
        id: stage
        objectName: "stage"
        pending: page.live && !!(page.bvid || page.ep || page.ss) && !page.view.ready && !page.problem && !page.limit
        readonly property bool covering: page.mode === "web" || page.mode === "full"
        tiny: page.mini
        parent: covering ? page.overlay : tiny ? corner : main
        readonly property point spot: covering ? Qt.point(0, 0) : tiny ? Qt.point(corner.width - corner.gapX - width, corner.height - corner.gapY - height) : Qt.point(frame.x, frame.y)
        x: spot.x
        y: spot.y
        width: covering ? parent.width - page.room : tiny ? corner.wide : frame.width
        height: covering ? parent.height : tiny ? Math.round(corner.wide * 9 / 16) : frame.height
        mode: page.mode
        title: page.heading
        online: page.online
        chatting: page.beside
        onChat: page.chatter()
        // 番剧、国创，或者动画区、标签里写着动画的，超分用动画模型
        anime: page.cinema ? [1, 4].includes(page.show?.type) : [1, 24, 25, 27, 47, 253, 13, 33, 32, 51, 152, 167, 153, 168, 169, 195, 170].some(z => z === page.info?.tid || z === page.info?.tid_v2) || /动画|番剧|国创|动漫|MAD|AMV|MMD|手书|虚拟UP|VUP|二次元/i.test((page.info?.tname ?? "") + " " + (page.info?.tname_v2 ?? "") + " " + page.tags.join(" "))
        // 只有分 P 和合集才有「下一个」按钮，和旧版一样
        hasNext: !!page.list && page.list.at + 1 < page.list.items.length
        onAsk: want => page.ask_(want)
        onPickQuality: id => page.pick(id)
        hasPrev: !!page.list && page.list.at > 0
        onNext: if (page.follow) page.turnTo(page.follow)
        onPrev: if (hasPrev) page.turnTo(page.list.items[page.list.at - 1])
        onHome: page.back()
        onSay: text => page.say(text)
        onSend: text => { if (Account.signedIn) page.shoot(text); else page.login() }
        onDeed: what => page.deed(what)
        onHolding: down => page.hold(down)
        onVisit: url => page.web(url)
        onType: sender.focusIn()
        onCopyAt: { App.copy((page.ep ? "https://www.bilibili.com/bangumi/play/ep" + page.ep + "?t=" : "https://www.bilibili.com/video/" + page.bvid + "/?t=") + (Math.floor(page.view.position * 10) / 10)); page.say("已复制到剪贴板") }
        SkipPill { objectName: "skipPill"; anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 84 } view: page.view; bvid: page.bvid; cid: page.cid; wanted: !page.cinema }
        ClipPill { anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 84 } view: page.view; clips: page.clips }
        LimitCard { anchors.fill: parent; visible: !!page.limit; limit: page.limit; onWeb: page.web("https://www.bilibili.com/bangumi/play/ep" + page.ep); onLogin: page.login(); onAgain: { page.limit = null; page.view.seek(0); page.view.paused = false } }
        // 画面出来之前先放封面
        Picture { anchors.fill: parent; address: page.cover; opacity: page.view.ready || page.problem ? 0 : .5; visible: opacity > 0; z: -1 }
        Column {
            visible: !!page.problem
            anchors.centerIn: parent
            spacing: 16
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: page.problem; color: "white"; px: 14 }
            PillButton { objectName: "videoRetry"; anchors.horizontalCenter: parent.horizontalCenter; primary: true; text: "再试一次"; onClicked: { const again = page.ep || page.ss ? { ep: page.ep, ss: page.ep ? "" : page.ss } : { bvid: page.bvid, aid: page.aid, cid: page.cid, title: page.heading, cover: page.cover }; page.open(again) } }
        }
    }

    // ---- 往下看评论时，底下跟着一个输入框
    Rectangle {
        id: dock
        readonly property bool up: talkMain.visible && talkMain.sunk && !talk.shut && page.mode !== "web" && page.mode !== "full"
        x: main.x; width: main.width; height: 30.8 + dockBox.implicitHeight
        y: page.height - (up || (dockBox.active && talkMain.visible) ? height : 0)
        visible: y < page.height
        Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        color: Theme.page
        Rectangle { width: parent.width; height: .8; color: Theme.dark ? "#333338" : "#e3e5e7" }
        RemarkBox { id: dockBox; objectName: "dockBox"; y: 15.8; width: parent.width; height: implicitHeight; talk: page.talk; desk: page; onSent: page.calm() }
    }
    Item {
        id: float
        anchors.fill: parent
        MouseArea { anchors.fill: parent; visible: faces.open || noteMenu.open || saving.open; acceptedButtons: Qt.AllButtons; onPressed: { faces.open = false; noteMenu.open = false; saving.open = false } }
        SaveMenu { id: saving; onSay: text => page.say(text); onTasks: page.tasks(); onOpenChanged: if (!open) stage.forceActiveFocus() }
        NotePanel {
            id: notes_
            anchors { right: parent.right; rightMargin: 16 }
            y: 16; height: Math.min(660, parent.height - 32)
            page: page.self
            onRead: cv => page.web("https://www.bilibili.com/read/cv" + cv)
            onSay: text => page.say(text)
            onLogin: page.login()
            onOpenChanged: if (!open) stage.forceActiveFocus()
        }
        EmotePanel { id: faces }
        MentionPanel { id: lookup; property Item from: null; onHeightChanged: page.settle() }
        NoteMenu {
            id: noteMenu
            talk: page.talk
            onAct: what => {
                const note = noteMenu.note, root = noteMenu.root
                if (what === "copy") { App.copy((page.ep ? "https://www.bilibili.com/bangumi/play/ep" + page.ep : "https://www.bilibili.com/video/" + page.bvid + "/") + "#reply" + note.id); page.say("链接复制成功") }
                else if (what === "report") { if (Account.signedIn) reporter.ask(note); else page.login() }
                else if (what === "block") sure.ask("加入黑名单后，将自动解除关注关系和对该用户的合集订阅关系，禁止该用户与我互动或查看我的空间", () => page.talk.block(note))
                else sure.ask("删除评论后，评论下所有回复都会被删除,是否继续?", () => page.talk.remove(note, root))
            }
        }
    }
    // ---- 右下角小窗待的地方
    Item {
        id: corner
        anchors.fill: parent
        readonly property real wide: Math.max(240, Math.min(720, Math.min(width * .6, Prefs.miniWide)))
        // 拖出去了也要留在页面里
        readonly property real gapX: Math.max(8, Math.min(width - wide - 8, Prefs.miniRight))
        readonly property real gapY: Math.max(8, Math.min(height - wide * 9 / 16 - 8, Prefs.miniBottom))
        Item {
            id: nook
            visible: page.mini
            x: stage.tiny ? stage.x : 0; y: stage.tiny ? stage.y : 0; width: corner.wide; height: Math.round(corner.wide * 9 / 16)
            Shade { corner: 6; blur: 28; offset: Qt.vector2d(0, 8); color: "#66000000" }
        }
        MiniCover {
            objectName: "mini"
            z: 1
            visible: page.mini
            x: nook.x; y: nook.y; width: nook.width; height: nook.height
            stage: stage
            onMoved: (right, bottom) => { Prefs.miniRight = Math.round(Math.max(8, Math.min(corner.width - corner.wide - 8, right))); Prefs.miniBottom = Math.round(Math.max(8, Math.min(corner.height - nook.height - 8, bottom))) }
            onSized: width => Prefs.miniWide = Math.round(Math.max(240, Math.min(720, corner.width * .6, width)))
            onBack: { flick.glide(0); stage.forceActiveFocus() }
            onShut: { page.shooed = true; view.paused = true }
        }
    }
    Loader {
        id: drawer_
        // 第一次打开才建，之后留着
        property bool wanted: false
        active: wanted
        parent: page.overlay
        anchors.fill: parent
        z: 1
        visible: page.room > 1
        Connections { target: page; function onBesideChanged() { if (page.beside) drawer_.wanted = true; else stage.rest() } }
        sourceComponent: TalkDrawer { host: page; room: page.room; wide: page.drawerW }
    }
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: stage; property: "opacity"; from: 0; to: 1; duration: 220; easing: Curves.ease }
        NumberAnimation { target: stage; property: "scale"; from: .92; to: 1; duration: 260; easing: Curves.ease }
        onStopped: { stage.opacity = 1; stage.scale = 1 }
    }
    CoinDialog { id: coinBox; parent: page.sheets; onClosed: page.calm(); onGive: (count, liking) => page.coins(count, liking) }
    FolderDialog { id: folders; parent: page.sheets; onClosed: page.calm(); onSay: text => page.say(text); onChanged: on => page.mine = Object.assign({}, page.mine, { favorite: on }) }
    ReportDialog { id: reporter; parent: page.sheets; talk: page.talk; onSay: text => page.say(text); onClosed: page.calm() }
    AskDialog { id: sure; parent: page.sheets; onClosed: page.calm() }
    PhotoView { id: photo; parent: page.sheets; onClosed: page.calm(); onSave: address => page.save(address); onCopy: address => App.copyImage(Account.picture(address)) }
    // 点过评论以后，空格这些快捷键照样管播放器
    Keys.forwardTo: [stage]
}
