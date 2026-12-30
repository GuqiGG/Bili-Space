import QtQuick
import BiliSpace
import BiliSpace.Core

// 精选里的一条：画面、弹幕，自己去要播放地址。front 是正在看的那条，不是的先停着等
Item {
    id: reel
    property var card: null
    property bool front: false
    property var desk
    property string wrong: ""
    property int turn: 0
    property int tries: 0
    property var routes: []
    property int route: 0
    property var qualities: []
    property int quality: 0
    property var streams: []
    property var voices: []
    readonly property alias view: view
    readonly property alias rain: rain
    // 看过的再滑回来，接着上次的地方
    property real resume: 0
    signal over

    function load(card_, at) {
        turn++; card = card_; resume = at || 0; wrong = ""; tries = 0; routes = []; qualities = []; quality = 0; streams = []; voices = []
        view.close(); rain.clear()
        if (!card) return
        view.paused = !front
        ask(resume)
    }
    function drop() { turn++; card = null; view.close(); rain.clear() }
    function ask(at) {
        const now = turn
        Account.get("/x/player/playurl", { bvid: card.bvid, cid: card.cid, qn: Prefs.playerQuality, fnval: 4048, fnver: 0, fourk: 1 }, (data, error) => {
            if (now !== turn) return
            if (error || !data) { wrong = error || "加载失败，请稍后重试"; return }
            const base = v => [v.baseUrl || v.base_url].concat(v.backupUrl || v.backup_url || []).filter(u => u), poor = u => /mcdn|szbdyd|:4483|:9102/.test(u), ranked = l => l.slice().sort((a, b) => poor(a) - poor(b))
            const kind = c => /^av01/.test(c) ? "av1" : /^(hev1|hvc1|dvh)/.test(c) ? "hevc" : "avc", dash = data.dash
            if (dash) {
                streams = Array.from(dash.video ?? []).filter(v => ![125, 126, 129].includes(v.id)).map(v => ({ id: v.id, kind: kind(v.codecs), urls: ranked(base(v)) }))
                voices = Array.from(dash.audio ?? []).sort((a, b) => b.bandwidth - a.bandwidth).map(a => ranked(base(a)))
            } else streams = Array.from(data.durl ?? []).slice(0, 1).map(d => ({ id: data.quality, kind: "avc", urls: ranked([d.url].concat(d.backup_url ?? [])) }))
            if (!streams.length) { wrong = "加载失败，请稍后重试"; return }
            const have = new Set(streams.map(s => s.id)), names = { 127: "8K", 120: "4K", 116: "1080P60", 112: "1080P+", 100: "智能修复", 80: "1080P", 74: "720P60", 64: "720P", 32: "480P", 16: "360P" }
            const ids = Array.from(have).sort((a, b) => b - a)
            qualities = ids.map(i => ({ id: i, name: names[i] ?? String(i) }))
            play(ids.find(i => i <= Prefs.playerQuality) ?? ids[ids.length - 1], at)
        })
    }
    function play(id, at) {
        const can = view.codecs(), same = streams.filter(s => s.id === id), one = ["av1", "hevc", "avc"].filter(k => can.includes(k)).map(k => same.find(s => s.kind === k)).find(s => s) ?? same[0]
        quality = id
        routes = one.urls.map((u, i) => [u, voices.length ? voices[0][Math.min(i, voices[0].length - 1)] : ""]); route = Prefs["pref-btr"] && !tries && view.openWide(one.urls, voices.length ? voices[0] : [], at || 0) ? -1 : 0
        if (route === 0) view.open(routes[0][0], routes[0][1], at || 0)
        rain.load(String(card.aid), String(card.cid))
    }
    function pick(id) { Prefs.playerQuality = id; play(id, view.position) }
    Rectangle { anchors.fill: parent; color: "black" }
    Picture { anchors.fill: parent; visible: !view.ready && !!reel.card; plain: true; address: reel.card?.cover ?? ""; opacity: .55; fade: 0 }
    Rectangle { anchors.fill: parent; visible: !view.ready; color: "#40000000" }
    VideoView {
        id: view
        anchors.fill: parent
        speed: reel.front && reel.desk?.rushing ? Prefs.holdSpeed / 100 : Prefs.fixedPlaybackSpeed ? 2 : 1
        volume: Prefs.playerVolume * Prefs.volumeBoost / 100
        muted: Prefs.playerMuted
        balanced: Prefs.soundBalance
        readonly property string way: Prefs.srMode === "off" || Prefs.srScale < 2 || !reel.front ? "off" : (Prefs.srMode === "auto" ? rtx() : Prefs.srMode === "nvidia") ? "rtx" : "general"
        // 等着的那条不用算
        enhance: ({ sr: way, fine: Prefs.srMode === "quality", scale: way === "rtx" ? 4 : Prefs.srScale, fi: reel.front ? Prefs.fiMode : "off", fps: Prefs.fiFps, split: 0 })
        onFailed: {
            const at = view.position
            if (reel.route + 1 < reel.routes.length) { reel.route++; view.open(reel.routes[reel.route][0], reel.routes[reel.route][1], at) }
            else if (reel.tries++ < 1) reel.ask(at)
            else reel.wrong = "加载失败，请稍后重试"
        }
        onEndedChanged: if (ended && reel.front) reel.over()
    }
    Captions { id: captions; view: view; visible: reel.front && !(reel.desk?.clean ?? false); lift: 60; onSay: text => reel.desk?.say(text) }
    // 字幕要用到时才问有没有
    readonly property string captioned: front && card && view.ready && (Prefs.accessibleCc || Prefs.subtitleOn) ? card.bvid + "|" + card.cid : ""
    onCaptionedChanged: {
        captions.clear()
        if (!captioned) return
        const mine = captioned
        captions.aid = String(card.aid); captions.cid = String(card.cid)
        Account.get("/x/player/wbi/v2", { bvid: card.bvid, cid: card.cid }, (data, error) => { if (mine === reel.captioned && !error) captions.take(data?.subtitle?.subtitles) })
    }
    LoadMark { anchors.centerIn: parent; on: reel.front && !!reel.card && !reel.wrong && (!view.ready || view.waiting) }
    DanmakuLayer { id: rain; anchors.fill: parent; video: view; on: Prefs.dmOn && reel.front; opacity: Prefs.dmOpacity / 100; size: Prefs.dmSize / 100; area: Prefs.dmArea / 100; pace: Prefs.dmPace / 100; density: Prefs.dmDensity; edge: Prefs.dmEdge; hidden: Prefs.dmHidden; words: Prefs.dmWords; face: Prefs.dmFont; heavy: Prefs.dmBold; fitted: Prefs.dmFit; spared: Prefs.dmSpare; synced: Prefs.dmSync }
}
