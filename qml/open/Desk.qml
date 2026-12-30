import QtQuick
import BiliSpace
import BiliSpace.Core

// 开放接口的命令都在这张表里。每条：会不会改变什么、一句说明、怎么做。
// 插件（api.js）和本机接口（door.cpp）用的是同一张
Item {
    id: desk
    required property var main
    required property var video
    readonly property var view: video.view
    visible: false

    // 说明会原样给到 /v1，改了命令记得一起改
    readonly property var table: ({
        "app.commands": [false, "有哪些命令", () => Object.keys(table).filter(n => !n.startsWith("bili.")).map(n => ({ name: n, method: table[n][0] ? "POST" : "GET", about: table[n][1] }))],
        "app.info": [false, "软件的名字和版本", () => ({ name: "Bili-Space", version: App.version, api: 1 })],
        "app.state": [false, "现在在哪一页", () => state()],
        "app.toast": [true, "{ text } 在软件里提示一句话", a => { main.hintOf(word(a.text, "text").slice(0, 200)) }],
        "app.open": [true, "{ url } 或 { bvid } { ep } { ss }，打开视频、番剧、主页、专栏、直播间", a => { open(a) }],
        "app.search": [true, "{ text, tab } 搜索。tab：all video bangumi pgc live article user", a => { main.searchIn(word(a.text, "text"), ["all", "video", "bangumi", "pgc", "live", "article", "user"].includes(a.tab) ? a.tab : "all") }],
        "app.go": [true, "{ page } 去某一页：home swipe dynamic history watchlater live settings", a => { go(a.page) }],
        "app.back": [true, "后退", () => { main.step(false) }],
        "app.forward": [true, "前进", () => { main.step(true) }],
        "window.minimize": [true, "最小化", () => { main.showMinimized() }],
        "window.maximize": [true, "最大化，已经最大化就还原", () => { main.toggleMaximized() }],
        "window.fullscreen": [true, "{ on } 视频全屏", a => { playing(); if ((a.on ?? video.mode !== "full") !== (video.mode === "full")) video.ask_("full") }],
        "window.pip": [true, "{ on } 画中画", a => { playing(); video.stage.floating = a.on ?? !video.stage.floating }],
        "window.close": [true, "关掉软件", () => { Qt.callLater(() => main.close()) }],
        "player.state": [false, "播放到哪了，没有视频时是 null", () => player()],
        "player.play": [true, "播放", () => { playing().paused = false }],
        "player.pause": [true, "暂停", () => { playing().paused = true }],
        "player.toggle": [true, "播放或暂停", () => { playing(); video.stage.toggle() }],
        "player.seek": [true, "{ to } 跳到第几秒，或 { by } 往前往后几秒", a => { const v = playing(); v.seek(Math.max(0, Math.min(v.duration, a.by === undefined ? number(a.to, "to") : v.position + number(a.by, "by")))) }],
        "player.rate": [true, "{ value } 倍速，0.25 到 4", a => { playing(); video.stage.setSpeed(Math.max(.25, Math.min(4, number(a.value, "value")))) }],
        "player.volume": [true, "{ value } 音量，0 到 2，超过 1 是放大", a => { playing(); video.stage.setLoud(Math.max(0, Math.min(200, number(a.value, "value") * 100))) }],
        "player.mute": [true, "{ on } 静音", a => { const v = playing(); v.muted = a.on ?? !v.muted }],
        "player.next": [true, "下一个", () => { playing(); video.stage.next() }],
        "player.previous": [true, "上一个", () => { playing(); video.stage.prev() }],
        "player.danmaku": [true, "{ on } 开关弹幕", a => { Prefs.dmOn = a.on ?? !Prefs.dmOn }],
        "player.quality": [true, "{ id } 换清晰度，编号见 player.state 的 qualities", a => { playing(); if (!video.stage.qualities.some(q => q.id === Number(a.id))) throw new Error("没有这个清晰度"); video.pick(Number(a.id)) }],
        "video.info": [false, "正在看的视频，没有时是 null", () => film()],
        "video.danmaku": [false, "已经加载的弹幕：第几秒、内容", () => { playing(); return video.stage.danmaku.list().map(d => ({ time: d.at, text: d.text })) }],
        "video.subtitles": [false, "字幕，没有就是空的", (a, ticket) => { playing(); return subtitles(ticket) }],
        "prefs.get": [false, "全部设置", () => { const out = {}; for (const key of Prefs.keys()) if (!secret.includes(key)) out[key] = Prefs[key]; return out }],
        "prefs.set": [true, "{ 设置名: 值 } 改设置，回来的是改完以后的值", a => change(a)],
        "bili.get": [false, "用登录的账号读 B站（只给插件）", (a, ticket) => bili(a, ticket)]
    })
    // 接口自己的开关不能从接口里改
    readonly property var secret: ["openApi", "openApiPort", "devMode"]
    readonly property var later: ({})

    function take(name, text, ticket) {
        try {
            const one = table[name], args = JSON.parse(text), reading = args.__read
            delete args.__read
            if (!one) throw new Error("没有这个命令")
            if (reading && one[0]) throw new Error("这个命令要用 POST：" + name)
            const data = one[2](args, ticket)
            return data === later ? '{"later":true}' : JSON.stringify({ data: data ?? null })
        } catch (e) { return JSON.stringify({ error: String(e.message ?? e) }) }
    }
    function word(value, name) { if (typeof value !== "string" || !value.trim()) throw new Error("缺少 " + name); return value.trim() }
    function number(value, name) { const n = Number(value); if (value === undefined || value === null || !isFinite(n)) throw new Error(name + " 要是数字"); return n }
    function playing() { if (!view.ready) throw new Error("没有正在放的视频"); return view }

    function state() {
        const id = video.ep ? "bangumi/play/ep" + video.ep : "video/" + video.bvid
        return { page: main.route, url: main.route === "video" ? "https://www.bilibili.com/" + id : "", fullscreen: main.visibility === Window.FullScreen, maximized: main.maximized, signedIn: Account.signedIn }
    }
    function player() {
        if (!view.ready) return null
        const f = view.facts
        return { time: view.position, duration: view.duration, paused: view.paused, ended: view.ended, rate: view.speed, volume: view.volume / 100, muted: view.muted, width: f.width ?? 0, height: f.height ?? 0, danmaku: Prefs.dmOn, quality: video.stage.quality, qualities: Array.from(video.stage.qualities).map(q => ({ id: q.id, name: q.name ?? q.text ?? "" })), pip: video.stage.floating }
    }
    function film() {
        if (!video.bvid && !video.ep) return null
        const i = video.info ?? {}
        return { bvid: video.bvid, aid: String(video.aid || i.aid || ""), cid: String(video.cid), ep: video.ep, ss: video.ss, title: i.title || video.heading, desc: i.desc ?? "", duration: view.duration, cover: i.pic || video.cover, owner: i.owner ? { mid: String(i.owner.mid), name: i.owner.name } : null, url: state().url || "https://www.bilibili.com/video/" + video.bvid }
    }
    function open(a) {
        if (a.bvid) { if (!/^BV1\w{9}$/.test(a.bvid)) throw new Error("bvid 不对"); return main.outside("https://www.bilibili.com/video/" + a.bvid) }
        if (a.ep || a.ss) return main.outside("https://www.bilibili.com/bangumi/play/" + (a.ep ? "ep" + Number(a.ep) : "ss" + Number(a.ss)))
        const url = word(a.url, "url")
        // 别的程序不能借它打开乱七八糟的地址
        if (!/^(https?:)?\/\/([\w-]+\.)*(bilibili\.com|b23\.tv)(\/|\?|$)/.test(url)) throw new Error("只能打开 B站的地址")
        main.outside(url)
    }
    function go(page) {
        if (page === "settings") return main.openSettings("appearance")
        if (!["home", "swipe", "dynamic", "history", "watchlater", "live"].includes(page)) throw new Error("没有这一页")
        main.closeSettings()
        main.travel({ route: page })
    }
    function change(patch) {
        const out = {}
        for (const key in patch) {
            if (secret.includes(key) || Prefs[key] === undefined) throw new Error("没有这个设置：" + key)
            Prefs.set(key, patch[key])
            out[key] = Prefs[key]
        }
        return out
    }
    function bili(a, ticket) {
        const path = word(a.path, "path").replace(/^https:\/\/api\.bilibili\.com/, "")
        if (!/^\/(x|pgc)\/[\w\-\/.]+$/.test(path) || path.includes("..")) throw new Error("只能读 api.bilibili.com 上 /x/ 和 /pgc/ 的接口")
        Account.get(path, a.query ?? {}, (data, error) => Open.finish(ticket, data ?? null, error || ""))
        return later
    }
    function subtitles(ticket) {
        Account.get("/x/player/wbi/v2", { bvid: video.bvid, cid: String(video.cid) }, (data, error) => {
            const found = Array.from(data?.subtitle?.subtitles ?? []).filter(s => s.subtitle_url)
            if (error || !found.length) return Open.finish(ticket, [], error || "")
            const out = []
            let left = found.length
            found.forEach((one, i) => {
                const ask = new XMLHttpRequest
                ask.onreadystatechange = () => {
                    if (ask.readyState !== XMLHttpRequest.DONE) return
                    try { out[i] = { lang: one.lan, name: one.lan_doc, lines: JSON.parse(ask.responseText).body.map(l => ({ from: l.from, to: l.to, text: l.content })) } } catch (e) { out[i] = null }
                    if (!--left) Open.finish(ticket, out.filter(o => o), "")
                }
                ask.open("GET", one.subtitle_url.startsWith("//") ? "https:" + one.subtitle_url : one.subtitle_url)
                ask.send()
            })
        })
        return later
    }

    // ---- 发生了什么，告诉插件和连着的程序
    Component.onCompleted: { Open.desk = desk; Plugins.load() }
    function tellPlayer() { Open.tell("player", player()) }
    Connections { target: desk.main; function onRouteChanged() { Qt.callLater(() => Open.tell("route", desk.state())) } }
    Connections {
        target: desk.view
        function onReadyChanged() { if (desk.view.ready) Open.tell("video", desk.film()); Qt.callLater(desk.tellPlayer) }
        function onPausedChanged() { Qt.callLater(desk.tellPlayer) }
        function onEndedChanged() { Qt.callLater(desk.tellPlayer) }
        function onSpeedChanged() { Qt.callLater(desk.tellPlayer) }
        function onVolumeChanged() { Qt.callLater(desk.tellPlayer) }
        function onMutedChanged() { Qt.callLater(desk.tellPlayer) }
    }

    // ---- 插件绑的快捷键。正在打字时不算
    Instantiator {
        model: Plugins.hotkeys
        Shortcut {
            required property var modelData
            sequence: modelData.keys ?? ""
            enabled: desk.main.activeFocusItem?.cursorDelegate === undefined
            onActivated: Plugins.press(modelData.plugin, modelData.call)
        }
    }
}
