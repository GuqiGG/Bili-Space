import QtQuick
import QtQuick.Dialogs
import QtQuick.Dialogs as System
import BiliSpace
import BiliSpace.Core

FrameWindow {
    id: window
    title: App.testing ? "Bili-Space [test]" : "Bili-Space"
    width: 1280
    height: 820
    minimumWidth: 760
    minimumHeight: 520
    // 由 main.cpp 在全部建好以后显示。在这里写 visible: true 的话，上次的大小刚摆好又会被上面的数盖掉
    // 四个角要透出后面，所以窗口自己是透明的，底色在 stage 里铺
    color: clear ? "transparent" : Theme.page
    veilable: !Hdr.live
    // 启动画面。自动测试时不放，免得每次都多等
    property bool splashed: !App.testing
    // 整个界面都放在这一层里。用 HDR 输出时，先画进 16 位的一张，再换成屏幕要的亮度（shaders/glow.frag）
    Item {
        id: skin
        anchors.fill: parent
        opacity: window.hollow ? 0 : 1
        layer.enabled: Hdr.live
        layer.format: ShaderEffectSource.RGBA16F
        // 一个点对一个点，不能插值，不然字会糊
        layer.smooth: false
        layer.textureSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
        layer.effect: ShaderEffect {
            readonly property real white: Hdr.white
            readonly property real test: Hdr.test
            fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/glow.frag.qsb"
        }
    }
    Loader { parent: skin; z: 9e6; anchors.fill: parent; active: window.splashed; sourceComponent: Splash { ready: !Feed.loading && Feed.cards().length > 0 || !!Feed.problem; onVisibleChanged: if (!visible && gone) Qt.callLater(() => window.splashed = false) } }
    CornerCut { parent: skin; z: 1e7; anchors.fill: parent; radius: window.rounded ? 32 : 0 }
    // 用键盘走过来的才画焦点框，鼠标点的不画
    property bool keyboardUsed: false
    property string route: "home"

    onWidthChanged: { Theme.windowWidth = width; resizing() }
    onHeightChanged: resizing()
    function resizing() { if (!shown_) return; if (dragging) { Theme.holding = true; rest.restart() } Theme.sizing = true; calm.restart() }
    property bool shown_: false
    // 页面多大。藏着的页面拖窗口时先不跟着排，停下来或者露面时再排
    component Seat: Item {
        id: seat
        property Item page
        property real w
        property real h
        readonly property bool awake: page.visible || !Theme.sizing
        Binding { target: seat; property: "w"; value: stage.width; when: seat.awake; restoreMode: Binding.RestoreNone }
        Binding { target: seat; property: "h"; value: stage.height - header.height; when: seat.awake; restoreMode: Binding.RestoreNone }
    }
    Timer { id: rest; interval: 140; onTriggered: Theme.holding = false }
    onDraggingChanged: if (!dragging) Theme.holding = false
    Timer { interval: 1500; running: true; onTriggered: window.shown_ = true }
    Timer { id: calm; interval: 260; onTriggered: if (launcher.on) restart(); else Theme.sizing = false }
    Connections { target: Shell; function onZoomChanged() { window.resizing(); if (window.shown_) { Theme.holding = true; rest.restart() } } }
    Component.onCompleted: Theme.windowWidth = width

    // 顶栏上的按钮现在在哪儿。从它往上每一层的位置都看一遍，哪一层动了都会重新算
    function follow(item) {
        let seen = 0
        for (let i = item; i && i !== stage; i = i.parent) seen += i.x + i.y + i.width
        const c = item.mapToItem(stage, item.width / 2, item.height / 2)
        // 按中心算：悬停放大的时候中心不动
        return seen === seen ? Qt.point(c.x - item.width / 2, c.y - item.height / 2) : Qt.point(0, 0)
    }

    // ---- 给自动测试用的入口
    function openSettings(page) { settings.show(page); return settings.page }
    function closeSettings() { settings.open = false }
    function setPref(pair) { Prefs.set(pair[0], pair[1]); return Prefs[pair[0]] }
    function go(name) { travel({ route: name }) }
    // ---- 去哪里、从哪里来。past 和 ahead 是后退和前进要去的地方
    property var past: []
    property var ahead: []
    property var here: ({ route: "home" })
    // 分 P 的视频编号一样，cid 不一样
    function playing(card) { if (card.ep) return String(card.ep) === video.ep; if (card.ss) return String(card.ss) === video.ss && !!video.show; return !video.cinema && card.bvid === video.bvid && (!card.cid || String(card.cid) === String(video.cid)) }
    // 这几页第一次进去才建，不占启动的时间和内存
    // 组件里写 sheets: sheets 会指到自己身上，换个名字
    readonly property Item boxes: sheets
    readonly property Item rocket: launcher
    readonly property var aisle: aisle_.item
    readonly property var region: region_.item
    readonly property var paper: paper_.item
    readonly property var theater: theater_.item
    readonly property var harbor: harbor_.item
    readonly property var shelf: shelf_.item
    // 这几样也是用到才建。没建以前由替身顶着，谁真的要用（打开、弹出）才把真的叫起来
    readonly property var video: videoBox.item ?? noVideo
    readonly property var settings: settingsBox.item ?? noSettings
    readonly property var login: loginBox.item ?? noLogin
    readonly property var tour: tourBox.item ?? noTour
    readonly property var tongues: tonguesBox.item ?? noTongues
    readonly property var opinion: opinionBox.item ?? noOpinion
    function wake(box) { box.asynchronous = false; box.active = true; return box.item }
    QtObject {
        id: noVideo
        readonly property QtObject view: QtObject { property bool paused: true; readonly property bool ready: false; readonly property bool ended: false; readonly property bool waiting: false; readonly property real position: 0; readonly property real duration: 0; readonly property real buffered: 0; readonly property real speed: 1; readonly property real volume: 1; readonly property bool muted: false; readonly property var facts: ({}); function clock() { return 0 } function seek() {} function open(a, b, at) { return window.wake(videoBox).view.open(a, b, at) } }
        readonly property QtObject stage: QtObject { property bool floating: false; function ask() {} }
        readonly property QtObject talk: QtObject { readonly property string mark: "" }
        property var queue: null
        property bool floating: false
        readonly property string mode: "normal"
        readonly property string bvid: ""
        readonly property string cid: ""
        readonly property string ep: ""
        readonly property string ss: ""
        readonly property string heading: ""
        readonly property string cover: ""
        readonly property bool cinema: false
        readonly property bool asking: false
        readonly property var show: null
        readonly property var info: null
        readonly property var related: []
        function current() { return ({}) }
        function shut() {}
        function ask_(want) { window.wake(videoBox).ask_(want) }
    }
    QtObject {
        id: noSettings
        property bool open: false
        property string page: "appearance"
        function show(id) { window.wake(settingsBox).show(id) }
        function reveal(id, key) { window.wake(settingsBox).reveal(id, key) }
    }
    QtObject {
        id: noLogin
        property bool open: false
        readonly property bool checking: false
        function begin(adding) { window.wake(loginBox).begin(adding) }
        function state() { return window.wake(loginBox).state() }
        function run(script) { return window.wake(loginBox).run(script) }
        function photo(file) { return window.wake(loginBox).photo(file) }
    }
    QtObject { id: noTour; property bool open: false; readonly property int step: 0; readonly property var pages: [{ brow: "" }] }
    QtObject { id: noTongues; property bool open: false }
    QtObject { id: noOpinion; property bool open: false; function ask(where) { return window.wake(opinionBox).ask(where) } function state() { return window.wake(opinionBox).state() } }
    readonly property var trace: traceBox.item
    readonly property var queue_: queueBox.item
    readonly property var mailbox: mailboxBox.item
    readonly property var yard: yardBox.item
    readonly property var den: denBox.item
    readonly property var finder: finderBox.item
    readonly property var reels: reels_.item
    readonly property var desks: ({ channel: aisle, zone: region, opus: paper, live: theater, swipe: reels, site: harbor, read: shelf })
    function build(name) { if (name === "video") return wake(videoBox)
        const one = ({ channel: aisle_, zone: region_, opus: paper_, live: theater_, swipe: reels_, site: harbor_, read: shelf_, history: traceBox, watchlater: queueBox, inbox: mailboxBox, dynamic: yardBox, space: denBox, search: finderBox })[name]; if (one) one.active = true }
    // 记下离开的地方，看到第几 P 也要记
    function left_() { const desk = desks[here.route]; return desk ? { route: here.route, what: desk.what, y: desk.offset } : here.route === "video" ? { route: "video", card: video.current() } : here.route === "search" ? { route: "search", what: finder.what, y: finder.offset } : here.route === "space" ? { route: "space", what: den.what, y: den.offset } : here.route === "dynamic" ? { route: "dynamic", what: yard.what, y: yard.offset } : here.route === "history" ? { route: "history", what: trace.what, y: trace.offset } : here.route === "watchlater" ? { route: "watchlater", what: queue_.what, y: queue_.offset } : here.route === "inbox" ? { route: "inbox", what: mailbox.what, y: mailbox.offset } : here }
    function show(place) {
        build(place.route)
        const card = cardOf(place)
        if (card) sit(card); else remark()
        here = place
        route = place.route
        if (place.route === "search") { header.search.text = place.what.term; finder.open(place.what, place.y) }
        if (place.route === "space") den.open(place.what, place.y)
        if (place.route === "dynamic") yard.open(place.what ?? {}, place.y)
        if (place.route === "history") trace.open(place.what ?? {}, place.y)
        if (place.route === "watchlater") queue_.open(place.what ?? {}, place.y)
        if (place.route === "inbox") mailbox.open(place.what ?? {}, place.y)
        if (desks[place.route]) desks[place.route].open(place.what ?? {}, place.y)
        if (place.route !== "video") return
        if (!playing(place.card)) video.open(place.card); else { video.queue = place.card.queue ?? null; video.view.paused = false }
    }
    function travel(place) {
        // 又搜了一遍同样的：重新要一次，不多记一步
        if (place.route === "search" && here.route === "search" && JSON.stringify(place.what) === JSON.stringify(finder.what)) return finder.reload()
        if (place.route === "space" && here.route === "space" && JSON.stringify(place.what) === JSON.stringify(den.what)) return
        const desk = desks[place.route]
        if (desk && place.route === here.route) { if (JSON.stringify(place.what ?? {}) === JSON.stringify(desk.what)) return } else if (place.route === here.route && place.route !== "search" && place.route !== "space" && !(place.route === "dynamic" && JSON.stringify(place.what ?? {}) !== JSON.stringify(yard.what)) && !(place.route === "history" && JSON.stringify(place.what ?? {}) !== JSON.stringify(trace.what)) && !(place.route === "watchlater" && JSON.stringify(place.what ?? {}) !== JSON.stringify(queue_.what)) && !(place.route === "inbox" && JSON.stringify(place.what ?? {}) !== JSON.stringify(mailbox.what)) && (place.route !== "video" || playing(place.card))) return
        past = past.concat([left_()]).slice(-50)
        ahead = []
        show(place)
    }
    // ---- 打开过的视频和直播间，按打开的先后，视频坞和 Ctrl+1 到 9 用。在视频页里点开的下一个占原来那个的位置
    // 每一个记着编号 no、card（直播间是 room）、看到哪 at、上次看是什么时候 used
    property var films: []
    property var seat: null
    property int filmNo: 0
    readonly property bool filming: route === "video" || route === "live" && !!theater?.number
    // 这一步是不是视频或者直播间，是就给出它的 card
    function cardOf(place) { return place.route === "video" ? place.card : place.route === "live" && place.what?.room ? { room: String(place.what.room), title: "", cover: "" } : null }
    function placeOf(one) { return one.card.room ? { route: "live", what: { room: one.card.room } } : { route: "video", card: Object.assign({}, one.card, { at: one.at }) } }
    function alike(a, b) { return a.room || b.room ? a.room === b.room : a.ep || b.ep ? String(a.ep) === String(b.ep) : a.ss || b.ss ? String(a.ss) === String(b.ss) : a.bvid === b.bvid }
    // 把正在看的记新一点：标题、封面、看到哪了
    function remark() {
        if (!seat) return
        if (seat.card.room) {
            const r = theater?.room
            if (r?.info && r.number === seat.card.room) seat.card = { room: seat.card.room, title: r.info.title ?? "", cover: r.info.user_cover || r.info.keyframe || "" }
            return
        }
        if (!(video.bvid || video.ep)) return
        const at = video.view.position
        seat.card = video.current()
        seat.at = at > 5 && at < video.view.duration - 5 ? at : 0
    }
    function sit(card) {
        remark()
        let one = films.find(f => alike(f.card, card))
        if (one) { if (!card.room && !playing(card)) one.card = Object.assign({}, card, { title: card.title || one.card.title, cover: card.cover || one.card.cover }) }
        else if (here.route === "video" && seat && !seat.card.room && !card.room) { one = seat; one.card = card; one.at = 0 }
        else {
            one = { no: ++filmNo, card: card, at: 0, used: 0 }
            // 最多记九个，再多就忘掉最久没看的
            const old = films.length < (Prefs.memorySaver ? 3 : 9) ? null : films.reduce((a, b) => b.used < a.used ? b : a)
            films = films.filter(f => f !== old).concat([one])
            if (App.testing === false && Prefs.videoDock) hinting.restart()
        }
        one.used = Date.now()
        seat = one
    }
    Component.onDestruction: Ahead.page = null
    Timer { id: hinting; interval: 1400; onTriggered: dockTip.offer() }
    // 坞里显示的单子。seat 里面的东西变了不会自己通知，所以有变化就重新列一遍
    property var docked: []
    function relist() { remark(); docked = Prefs.videoDock ? films.map(f => ({ no: f.no, title: f.card.title || (f.card.room ? "直播间" : ""), cover: f.card.cover || "", active: filming && f === seat })) : [] }
    readonly property var dockFacts: [films, seat, filming, Prefs.videoDock, video.heading, video.cover, theater?.room.info]
    onDockFactsChanged: Qt.callLater(relist)
    function filmBy(no) { return films.find(f => f.no === no) }
    function goFilm(one) { if (!one || filming && one === seat) return; remark(); travel(placeOf(one)) }
    function filmAt(n) { const one = films[n - 1]; if (one) goFilm(one); else toast.show("还没有打开第 " + n + " 个视频") }
    function lastPage() { let n = past.length - 1; while (n >= 0 && cardOf(past[n])) n--; return n }
    // 后退前进里只留还开着的视频，去掉以后挨着的两步一样就并成一步
    function tidy(list) { return list.filter(p => { const c = cardOf(p); return !c || films.some(f => alike(f.card, c)) }).filter((p, i, all) => !i || JSON.stringify(p) !== JSON.stringify(all[i - 1])) }
    // 关掉一个。关的是正在看的，就换到上一个看的；没有了就回到打开它之前的那一页
    function closeFilm(one) {
        if (!one) return
        remark()
        const now = filming && one === seat, loaded = one === seat && !one.card.room || alike(one.card, video.current())
        films = films.filter(f => f !== one)
        if (one === seat) seat = null
        past = tidy(past)
        ahead = tidy(ahead)
        if (loaded) video.stage.floating = false
        let next = null
        if (now && films.length) { next = placeOf(films.reduce((a, b) => b.used > a.used ? b : a)); show(next) }
        else if (now) { const n = lastPage(), to = past[n] ?? { route: "home" }; past = past.slice(0, Math.max(0, n)); show(to) }
        if (loaded && next?.route !== "video") video.shut()
    }
    // 从视频回到之前在看的那一页
    function toPage() { travel(past[lastPage()] ?? { route: "home" }) }
    function refresh() { if (route === "home") home.roll(); else if (route === "search") finder.reload(); else if (route === "space") den.reload(); else if (route === "dynamic") yard.reload(); else if (route === "history") trace.reload(); else if (route === "watchlater") queue_.reload(); else if (route === "inbox") mailbox.reload(); else desks[route]?.reload() }
    function pressedKey(what, n) {
        // 必须更新的时候只能关窗口
        if (sheet.open && sheet.locked) { if (what === "close") close(); return }
        if (what === "back") step(false)
        if (what === "forward") step(true)
        if (what === "refresh") refresh()
        if (what === "settings") settingsFor()
        if (what === "feedback") act("feedback-open")
        if (what === "panels" && Prefs.clickGui && activeFocusItem?.cursorDelegate === undefined) { if (float.open) float.hide(); else { settings.open = false; float.show() } }
        if (what === "film") filmAt(n)
        if (what === "close") { if (filming && seat) closeFilm(seat); else close() }
        if (what !== "home") return
        if (route === "home") toast.show("你已经在主页啦！")
        else if (filming) toPage()
        else travel({ route: "home" })
    }
    onClosing: event => { if (!Update.required && Shell.stays()) { event.accepted = false; Shell.tuck() } }
    // 缩进托盘之前都停下来
    function quietDown() { video.stage.floating = false; video.view.paused = true; if (theater) { theater.room.floating = false; theater.room.screen.view.paused = true } if (reels) reels.now.view.paused = true }
    Connections {
        target: Shell
        function onPressed(what, n) { window.pressedKey(what, n) }
        function onHiding() { window.quietDown() }
        function onSay(text) { toast.show(text) }
    }
    function homeScroll(y) { home.scrollBy(y); return true }
    function barState() { return home.channels.state() }
    function whoState() { return { who: String(Account.signedIn ? Account.me.mid : ""), name: String(Account.me.name ?? ""), saved: Account.saved, theme: Prefs.theme } }
    function extraState() {
        const s = video.stage, c = s.captions, t = s.thrill
        return { extra: true, mini: video.miniBox, paused: video.view.paused, typing: !video.stage.activeFocus, tracks: c.tracks.map(t => t.name), lan: c.lan, line: c.at >= 0 ? c.lines[c.at].text : "", points: t.points, warning: t.next, barUp: s.barUp, shown: s.shown, hint: s.said, balance: s.view.facts.balance ?? 0, position: s.view.position,
            style: [Prefs.dmSendSize, Prefs.dmSendMode, Prefs.dmSendColor], beside: video.beside, room: video.room, wide: s.width, queued: video.queued, online: s.online, scroll: video.offset, remarks: video.talk.rows.count }
    }
    function stillNow(n) { const r = video.stage.danmaku, was = r.showing(); for (let i = 0; i < n; i++) r.pop("固定弹幕 " + i, 5, 25, "white", ({})); return r.showing() - was }
    function sayTalk(text) { video.talk.send(text, null, null, null, () => {}); return true }
    function mailTo(text) { wake(opinionBox).mailbox = text; return true }
    function feedbackTest(text) { opinion.ask(route); opinion.wording = text; return true }
    function feedbackState() { return opinion.state() }
    function personalState() { const find = item => { if (item.objectName === "personal" && item.item) return item.item; for (const kid of item.children ?? []) { const hit = find(kid); if (hit) return hit } return null }; return find(settings)?.state() ?? { none: true } }
    function codeState() { return video.stage.code.state() }
    function dockState() { return videoDock.state() }
    function dockPhoto(file) { return videoDock.photo(file) }
    function dockPut(what) { videoDock.force = what; return true }
    function dockPoint(at) { videoDock.pointer = at ? Qt.point(at[0], at[1]) : null; return true }
    function dockHint() { dockTip.offer(); return true }
    function closeNow() { close(); return true }
    function bossNow() { Shell.boss(); return true }
    function filmState() { return { films: films.map(f => f.card.room ? "live" + f.card.room : f.card.ep ? "ep" + f.card.ep : f.card.bvid), at: films.map(f => Math.round(f.at)), now: seat ? films.indexOf(seat) + 1 : 0, route: route, bvid: video.bvid, position: video.view.position, ready: video.view.ready, paused: video.view.paused, past: past.map(p => p.route), shown: visible, tucked: Shell.tucked, zoom: Shell.zoom, want: Prefs.zoom, width: width, height: height, dpr: stage.Screen.devicePixelRatio, toast: toast.text ?? "", settings: settings.open } }
    function step(forward) {
        const from = forward ? ahead : past
        if (!from.length) return
        const place = from[from.length - 1]
        if (forward) { ahead = from.slice(0, -1); past = past.concat([left_()]) } else { past = from.slice(0, -1); ahead = ahead.concat([left_()]) }
        show(place)
    }
    // 自己点开一个视频，画面就回到页面里
    function keep(address) { if (App.testing) { asked_ = address; return } keeper.address = address; keeper.currentFile = "file:///" + address.split("/").pop().split("@")[0]; keeper.open() }
    // ---- 图片上点右键：从最上面往下找，找到的第一张图就是它。被面板盖住的不算
    function dig(item, x, y) {
        const kids = Array.from(item.children).map((k, i) => ({ k: k, i: i })).sort((a, b) => b.k.z - a.k.z || b.i - a.i)
        for (const { k } of kids) {
            if (!k.visible || k.opacity < .05) continue
            const p = k.mapFromItem(null, x, y), inside = p.x >= 0 && p.y >= 0 && p.x <= k.width && p.y <= k.height
            if (k.clip && !inside) continue
            const found = dig(k, x, y)
            if (found !== null) return found
            if (!inside) continue
            if (k.artwork && k.width >= 36 && k.height >= 36) return k
            if (k.wall === true || k.enabled && k.containsMouse !== undefined && k.acceptedButtons & Qt.RightButton) return false
        }
        return null
    }
    function artAt(x, y) {
        const found = dig(contentItem, x, y)
        if (!found) return
        // 设置里开了「评论图片右键保存」，直接存
        if (found.quick === true) return keep(found.artwork)
        imageMenu.ask(found.artwork, x, y, found.objectName === "photo")
    }
    // 链接里的视频。正在放的就是它，只跳时间
    function film(bvid, aid, url, part, at, note) {
        if (bvid && part < 2 && route === "video" && !video.cinema && video.bvid === bvid && !note) { if (at) { video.view.seek(at); video.view.paused = false } return }
        const card = { bvid: bvid, title: "", at: at, note: note }
        if (bvid && part < 2) return watch(card)
        // av 号和第几 P 要先问一下
        Account.get("/x/web-interface/view", bvid ? { bvid: bvid } : { aid: aid }, (data, error) => {
            if (error || !data?.bvid) return App.openUrl(url)
            const page = Array.from(data.pages ?? []).find(p => p.page === part)
            watch(Object.assign(card, { bvid: data.bvid, title: data.title ?? "", cid: part > 1 && page ? page.cid : "" }))
        })
    }
    // 要用浏览器打开的地址。其中能在这里打开的就不出去
    function outside(url) {
        url = Plugins.through("open", url)
        if (!url) return
        if (url.startsWith("//")) url = "https:" + url
        // 分享出来的短链接：编号直接写在里面的当场认，其余问一下它指向哪
        const brief = url.match(/^https?:\/\/(?:www\.)?(?:b23\.tv|bili2233\.cn)\/(\w+)/)
        if (brief) {
            const n = brief[1], tail = url.match(/\?.*/)?.[0] ?? ""
            if (/^(BV1\w{9}|av\d+)$/i.test(n)) return outside("https://www.bilibili.com/video/" + n + tail)
            if (/^(ep|ss)\d+$/.test(n)) return outside("https://www.bilibili.com/bangumi/play/" + n)
            if (/^cv\d+$/.test(n)) return outside("https://www.bilibili.com/read/" + n)
            return App.unfold(url)
        }
        const ask = name => { const m = url.match(new RegExp("[?&]" + name + "=([^&#]*)")); if (!m) return ""; try { return decodeURIComponent(m[1].replace(/\+/g, " ")) } catch (e) { return "" } }
        const said = url.match(/#reply(\d+)/)?.[1] ?? ""
        // 评论里带放大镜的蓝字：在软件里搜
        const hunt = url.match(/^(?:https?:\/\/search\.bilibili\.com\/(\w*)|https?:\/\/m\.bilibili\.com\/search|bilibili:\/\/search)/)
        if (hunt && ask("keyword").trim()) return searchIn(ask("keyword"), ({ video: "video", bangumi: "bangumi", pgc: "pgc", live: "live", article: "article", upuser: "user" })[hunt[1]])
        // 视频：BV 号、av 号，带第几 P、第几秒、哪条评论
        const code = url.match(/bilibili\.com\/(?:s\/|mobile\/)?(?:video\/)?(BV1\w{9})/)?.[1] ?? (/bilibili\.com\/(?:festival|list|medialist)\//.test(url) && /^BV1\w{9}$/.test(ask("bvid")) ? ask("bvid") : ""), av = url.match(/(?:bilibili\.com\/video\/av|bilibili:\/\/video\/)(\d+)/i)?.[1]
        if (code || av) return film(code, av, url, Number(ask("p")) || 1, Number(ask("t")) || Number(ask("start_progress")) / 1000 || 0, said)
        const person = url.match(/^https?:\/\/(?:space\.bilibili\.com|m\.bilibili\.com\/space)\/(\d+)\/?(?:[?#].*)?$/)
        if (person) return visitSpace(person[1])
        const talk = url.match(/message\.bilibili\.com\/#\/whisper\/mid(\d+)/)
        if (talk) return chat(talk[1])
        const series = url.match(/bilibili\.com\/bangumi\/play\/(ep|ss)(\d+)/)
        const media = url.match(/bilibili\.com\/bangumi\/media\/md(\d+)/)
        if (media) return Account.get("/pgc/review/user", { media_id: media[1] }, (data, error) => { const id = data?.media?.season_id; if (error || !id) App.openUrl(url); else window.watch({ ss: String(id) }) })
        const tune = url.match(/bilibili\.com\/audio\/(?:mobile\/)?au(\d+)/)
        if (tune) return Tunes.open(tune[1])
        const booth = url.match(/live\.bilibili\.com\/(?:h5\/|blanc\/)?(\d+)/)
        if (booth) return travel({ route: "live", what: { room: booth[1] } })
        const text = url.match(/bilibili\.com\/opus\/(\d+)/), old = url.match(/bilibili\.com\/read\/(?:mobile\/|mobile\?id=)?(?:cv)?(\d+)/), note = url.match(/#reply(\d+)/)?.[1]
        if (text || old) return travel({ route: "opus", what: Object.assign(text ? { id: text[1] } : { cv: old[1] }, note ? { note: note } : {}) })
        if (series) return watch({ [series[1]]: series[2], note: url.match(/#reply(\d+)/)?.[1] ?? "" })
        if (/^https?:\/\/(?:www\.)?bilibili\.com\/?(?:[?#].*)?$/.test(url)) return travel({ route: "home" })
        if (/bilibili\.com\/read\/home/.test(url)) return travel({ route: "read", what: {} })
        // B站自己的网页，在软件里开。别的系统还没有这个，交给浏览器
        if (Qt.platform.os === "windows" && /^https?:\/\/(?:[\w-]+\.)*bilibili\.com(?::\d+)?(?:[\/?#]|$)/.test(url)) return travel({ route: "site", what: { url: url } })
        App.openUrl(url)
    }
    // 顶栏的分区
    readonly property var aisles: ({ "番剧": "anime", "国创": "guochuang", "电影": "movie", "纪录片": "documentary", "综艺": "variety", "电视剧": "tv" })
    function category(name) {
        if (aisles[name]) return travel({ route: "channel", what: { name: aisles[name] } })
        const zone = { "动画": 1005, "游戏": 1008, "音乐": 1003, "舞蹈": 1004, "鬼畜": 1007, "知识": 1010, "科技": 1012, "美食": 1020, "生活": 1030, "影视": 1001 }[name]
        if (zone) return travel({ route: "zone", what: { id: zone } })
        if (name === "直播") return travel({ route: "live", what: {} })
        outside(({ "漫画": "https://manga.bilibili.com/", "专栏": "https://www.bilibili.com/read/home" })[name] ?? "https://www.bilibili.com/")
    }
    function chat(mid) { if (Account.signedIn) travel({ route: "inbox", what: { tab: "whisper", mid: String(mid) } }); else needLogin() }
    function watch(card) { card = Plugins.through("play", card); if (!card) return false; video.stage.floating = false; if (theater?.room.floating) theater.room.close(); travel({ route: "video", card: card }); return true }
    function setFull(on) { fill(on) }
    function openFile(pair) { route = "video"; return video.view.open(pair[0], pair[1], 0) }
    function askMode(want) { video.ask_(want); return video.mode }
    function videoPick(id) { video.pick(id); return id }
    function videoSeek(to) { video.view.seek(to); return to }
    function aboutState() { return Object.assign({ about: true, route: route, bvid: video.bvid }, video.about()) }
    function videoState() { const v = video.view; return { position: v.position, duration: v.duration, buffered: v.buffered, ready: v.ready, waiting: v.waiting, ended: v.ended, paused: v.paused, speed: v.speed, volume: v.volume, clock: v.clock(), facts: v.facts, bvid: video.bvid, cid: video.cid, title: video.heading, mode: video.mode, floating: video.stage.floating, keys: video.stage.keysOpen, stats: video.stage.statsOpen, writing: !!window.activeFocusItem && window.activeFocusItem.cursorDelegate !== undefined && !window.activeFocusItem.readOnly, shaded: video.stage.shade.ready, day: video.stage.danmaku.day, loud: video.stage.loud, notice: video.stage.notice?.text ?? "", quality: video.stage.quality, qualities: video.stage.qualities.length, danmaku: video.stage.danmaku.count, showing: video.stage.danmaku.showing(), problem: video.problem, mine: video.mine, related: video.related.length, episodes: video.list?.items.length ?? 0, shown: video.stage.shown, full: visibility === Window.FullScreen, muted: v.muted } }
    function talkState() { const t = video.talk; return { count: t.count, rows: t.rows.count, hint: t.hint, shut: t.shut, problem: t.problem, done: t.done, tab: video.tab, places: video.places(), all: t.all.map(n => ({ id: n.id, mid: n.mid, likes: n.likes, mood: n.mood, total: n.total, page: n.page, kids: n.kids.map(k => ({ id: k.id, depth: k.depth, mid: k.mid })), text: n.raw.content.message })) } }
    function videoScroll(to) { video.scroll(to) }
    // 点了输入框外面就不再写了。等鼠标松开才算：按下就收，下面的东西会往上挪，这一下就点空了。
    // 松开时键盘已经去了别处（比如点开了转发框），也不用管
    function pressedAt(at, item) {
        if (window.activeFocusItem !== item) return
        const page = route === "video" ? video : route === "dynamic" ? yard.booth : route === "space" ? den.booth : route === "inbox" ? mailbox : route === "opus" ? paper.booth : route === "swipe" ? reels.booth : null
        if (!page || !item || settings.open || login.open || item.cursorDelegate === undefined || item.readOnly) return
        if (header.contains(header.mapFromItem(null, at.x, at.y))) return
        const p = item.mapFromItem(null, at.x, at.y)
        if (p.x < 0 || p.y < 0 || p.x > item.width || p.y > item.height) page.aside(at, item)
    }
    // 小窗上点「回到播放页」
    function fromPip() {
        if (!App.testing) { if (visibility === Window.Minimized) showNormal(); raise(); requestActivate() }
        const paused = video.view.paused
        travel({ route: "video", card: video.current() })
        video.view.paused = paused
    }
    function searchState() { const f = finder ?? { what: {}, shown: [], cards: [], got: {} }; return { term: f.what.term, tab: f.tab, page: f.turn, pages: f.pages, order: f.what.order || "", days: f.what.days || 0, duration: f.what.duration || 0, zone: f.what.zone || 0, kind: f.what.kind || "", loading: f.loading, gate: f.gate, problem: f.problem, empty: f.empty, rows: f.shown.length, first: f.cards[0]?.title ?? f.cards[0]?.name ?? "", user: f.got.user?.name ?? "", media: (f.got.media ?? []).length, events: (f.got.cards ?? []).length, people: (f.got.people ?? []).length, counts: f.counts, follows: f.follows, laters: f.laters, y: f.offset, box: header.search.text, history: Search.history, hints: Search.hints, note: Search.hintNote, at: searchPanel.at, panel: searchPanel.open, route: window.route } }
    function spaceState() { const d = den, p = d.part; return { mid: d.mid, tab: d.tab, shown: d.shown, what: d.what, mine: d.mine, name: d.info?.name ?? "", problem: d.problem, tabs: d.tabs.map(t => t[1] + ":" + t[4]), bond: d.bond, blocked: d.blocked, fame: d.fame, y: d.offset, tall: p?.height ?? 0, films: (p?.films ?? []).length, first: p?.films?.[0]?.title ?? "", lists: (p?.lists ?? p?.all ?? []).length, folders: (p?.folders ?? []).length, shows: (p?.shows ?? []).length, list: (p?.flow?.count ?? p?.list?.length ?? p?.cards?.length ?? 0), gate: p?.gate ?? false, wrong: p?.wrong ?? "", total: p?.total ?? 0, folder: p?.folder ?? "", bonds: d.bonds, laters: d.laters, privacy: d.setup.privacy ?? null, route: window.route, queue: video.queue?.items.length ?? 0, video: video.bvid } }
    function flowState(list) { const f = list.flow, one = i => { const m = f.item(i); return m ? { id: m.raw.id_str, name: m.who.name, x: Math.round(m.parent.parent.x), y: Math.round(m.parent.parent.y), tall: Math.round(m.parent.parent.height), need: Math.round(m.natural), liked: m.liked, likes: m.likes, shares: m.shares, followed: m.followed, panel: m.panel } : null }; return { count: f.all.length, shown: list.count, columns: f.columns, live: Array.from({ length: list.count }, (v, i) => f.item(i) ? 1 : 0).reduce((s, v) => s + v, 0), ids: f.all.map(i => i.id_str), rows: [0, 1, 2, 3, 4, 5].map(one), done: list.done, wrong: list.wrong, gate: list.gate } }
    function historyState() { const t = trace; return { past: true, what: t.what, route: window.route, y: t.offset, groups: t.groups.map(g => g.length), first: t.all[0] ?? null, columns: t.columns, listed: t.listed, recording: t.recording, managing: t.managing, picked: t.picked, guest: t.guest, wrong: t.wrong, done: t.done, sifting: t.sifting, video: video.bvid, cid: video.cid } }
    function laterState() { const q = queue_; return { later: true, what: q.what, route: window.route, y: q.offset, count: q.count, cards: q.cards.length, first: q.cards[0] ?? null, columns: q.columns, listed: q.listed, managing: q.managing, picked: q.picked, guest: q.guest, wrong: q.wrong, done: q.done, video: video.bvid, queue: video.queue?.items.length ?? 0 } }
    function showState() { const v = video, s = v.show; return { show: true, route: window.route, ep: v.ep, ss: v.ss, heading: v.heading, title: s?.title ?? "", limit: v.limit, trial: v.trial, problem: v.problem, chase: v.chase, mine: v.mine, position: v.view.position, ready: v.view.ready, ended: v.view.ended, kin: v.kin.length, arcs: v.arcs, clips: v.clips.length, list: v.list ? [v.list.at, v.list.items.length] : null, talk: v.talk.oid, count: v.talk.count, card: v.current() } }
    // 只在能打扰的时候问：全屏看视频时先等着，退出全屏再说
    property bool asked: false
    property bool forced: false
    onVisibilityChanged: askUpdate()
    // ---- 观看周报：真的在放的时候一秒记一次。直播、精选、小窗都算
    Timer {
        interval: 1000; repeat: true; running: true
        property double was: 0
        onTriggered: {
            const now = Date.now(), gap = (now - was) / 1000; was = now
            const on = v => !!v && v.ready && !v.paused && !v.ended && !v.waiting
            if (on(video.view) || on(theater?.room.screen.view) || on(reels?.visible ? reels.now.view : null)) Memo.watched(gap)
        }
    }

    // ---- 第一次打开：先选语言，再走一遍引导，都看过了才提一句插件市场
    function greet() {
        if (tongues.open || tour.open) return
        if (!Prefs.languageChosen) wake(tonguesBox).open = true
        else if (!Prefs.onboardingSeen) wake(tourBox).open = true
    }
    onSplashedChanged: if (!splashed && !App.testing) { greet(); hello.restart() }
    Timer {
        id: hello
        interval: 6000; repeat: true
        onTriggered: {
            if (Prefs.marketGuideSeen) return stop()
            if (!Prefs.languageChosen || !Prefs.onboardingSeen || window.route !== "home" || !gear.visible || !window.active || sheet.open || settings.open || login.open || filter.open) return
            stop(); marketTip.open = true
        }
    }
    function greetNow() { greet(); return true }
    function tipNow() { marketTip.open = true; return true }
    function weekState() { return { greet: true, week: Memo.week() } }
    function greetState() { return { greet: true, lang: tongues.open, tour: tour.open, step: tour.step, pages: tour.pages.length, brow: tour.pages[tour.step].brow, tip: marketTip.open, seen: [Prefs.languageChosen, Prefs.onboardingSeen, Prefs.marketGuideSeen], language: Tongue.language, settings: settings.open, page: settings.page, sheet: sheet.open ? sheet.title : "", full: video.mode, bar: fullBar.shown, related: video.related.map(r => String(r.owner?.mid ?? "")), film: video.bvid } }

    // ---- 公告：没有别的弹窗、也不在全屏的时候弹。关掉一条再弹下一条
    function tellNews() {
        // 抄一份：直接拿着它，标记看过以后它会自己变成下一条
        const one = Object.assign({}, News.next)
        if (!one.id) return
        if (splashed || tongues.open || tour.open || !visible || sheet.open || settings.open || float.open || login.open || imageMenu.open || launcher.on || visibility === Window.FullScreen || visibility === Window.Minimized || Update.required || Update.asking) return newsLater.restart()
        News.saw(one.id)
        showNews(one, () => newsLater.restart())
    }
    function showNews(one, then) {
        sheet.ask({ brow: "Bili-Space 公告", title: one.title, text: one.text, raw: true, gone: then, buttons: (one.link ? [{ text: one.label, act: () => { outside(one.link); then?.() } }] : []).concat([{ text: "知道了", primary: true, act: then }]) })
    }
    // 设置里点「查看公告」：现在有效的一条条看，看过的也算
    function allNews(at) {
        const one = at < News.items.length ? Object.assign({}, News.items[at]) : null
        if (!one) { if (!at) toast.show("现在没有公告"); return }
        News.saw(one.id)
        showNews(one, at + 1 < News.items.length ? () => Qt.callLater(allNews, at + 1) : null)
    }
    property bool newsAsked: false
    Timer { id: newsLater; interval: App.testing ? 300 : 1500; onTriggered: window.tellNews() }
    Connections {
        target: News
        function onChanged() { newsLater.restart() }
        function onFetched(good) { if (!window.newsAsked) return; window.newsAsked = false; if (good) window.allNews(0); else toast.show("公告没有加载出来，检查一下网络再试") }
    }
    function askUpdate() {
        if (Update.required) {
            forced = true
            const ready = Update.ready, busy = ["checking", "downloading", "verifying", "installing"].includes(Update.stage)
            return sheet.ask({ title: "更新后，继续你的 Space。", text: Update.message + (Update.version ? "\nBili-Space " + Update.version : ""), lines: Update.notes, locked: true,
                buttons: [{ text: "退出客户端", act: () => Qt.quit() }].concat(busy ? [] : ready ? [{ text: "安装并重启", primary: true, act: () => window.renew() }] : [{ text: "重新检查", act: () => Update.check() }, { text: "下载更新", primary: true, act: () => Update.download() }]) })
        }
        if (forced) { forced = false; sheet.locked = false; sheet.open = false }
        if (!Update.asking) { asked = false; return }
        if (asked || visibility === Window.FullScreen || sheet.open || login.open) return
        asked = true
        sheet.ask({ title: "新版本已下载好", text: "Bili-Space " + Update.version, lines: Update.notes, gone: () => Update.later(),
            buttons: [{ text: "忽略此版本", act: () => Update.ignore() }, { text: "稍后", act: () => Update.later() }, { text: "现在重启更新", primary: true, act: () => window.renew() }] })
    }
    // 正在下视频就先不装更新，不然断在半路
    function renew() { if (Downloads.busy) toast.show("视频正在下载，请等待完成或取消下载后再安装更新"); else Update.install() }
    function hintOf(text) { toast.show(text) }
    // 插件要的权限先给用户看，点了才开
    function permit(id, name, grants) { sheet.ask({ title: "让「" + name + "」运行吗？", text: "这个插件要：", lines: Array.from(grants), buttons: [{ text: "不要" }, { text: "允许", primary: true, act: () => Plugins.allow(id) }] }) }
    function takePlugin(url) {
        const got = Plugins.take(url)
        if (got.error) toast.show(got.error); else if (got.grants.length) permit(got.id, got.name, got.grants); else toast.show("已导入「" + got.name + "」")
        return got
    }
    function marketState() { return { market: true, items: Market.items, error: Market.error, loaded: Market.loaded, ready: Market.ready, mine: Object.keys(Market.mine), updates: Market.updates, more: Market.more, toast: toast.text, sheet: sheet.open ? sheet.title : "", plugins: Array.from(Plugins.list).map(p => p.id + ":" + p.version + ":" + p.on + ":" + p.market) } }
    function pluginList() { return { plugins: Plugins.list } }
    // 测试用：按插件的快捷键、和外面的测试程序对时间
    function pressHotkey(keys) { for (const k of Plugins.hotkeys) if (k.keys === keys) Plugins.press(k.plugin, k.call); return true }
    function actNow(id) { act(id); return true }
    function markFile(name) { return App.testFile(name, true) }
    function fileThere(name) { return { there: App.testFile(name, false) } }
    function pluginOff(id) { Plugins.setOn(id, false); return true }
    function graftCount() { return { grafts: grafts.made.length } }
    function pluginLog(id) { return { log: Plugins.log(id) } }
    function pluginSide() { return aside_.state() }
    function doorState() { return { door: true, open: Door.open, address: Door.address, trouble: Door.trouble, key: App.testing ? Door.key() : "" } }
    function saveState() { return video.saver_.state() }
    function taskState() { return { tasks: true, busy: Downloads.busy, folder: Downloads.folder, asked: folderAsked, first: Downloads.items[0]?.state ?? "", states: Downloads.items.map(i => i.state).join(), items: Downloads.items } }
    function taskAdd(list) { return Downloads.add(list) }
    function taskFolder(url) { folderAsked = false; Downloads.setFolder(url); return true }
    function spreadState(urls) { return { spread: true, urls: Nodes.spread(urls) } }
    function settingsTo(key) { settings.reveal(settings.page, key); return true }
    function nodeState() { return { nodes: true, testing: Nodes.testing, verdict: Nodes.verdict, list: Nodes.list } }
    function sheetState() { return sheet.state() }
    function updateState() { return { update: true, stage: Update.stage, message: Update.message, version: Update.version, notes: Update.notes.length, ready: Update.ready, asking: Update.asking, required: Update.required } }
    function updateDo(what) { Update[what](); return Update.stage }
    function loginState() { return login.state() }
    function loginRun(script) { return login.run(script) }
    function readState() { const r = shelf; return r ? { read: true, route: route, what: r.what, kinds: r.kinds.map(k => k.name + k.sub.length), titles: r.list.map(a => a.title), big: r.big?.name ?? "", done: r.done, wrong: r.wrong, y: r.offset } : { read: true, route: route } }
    function mineState() { const d = den, p = d.part; return { own: true, tab: d.tab, sign: d.info?.sign ?? "", notice: d.notice, top: d.topFilm?.title ?? "", bests: Array.from(d.bests ?? []), groups: Array.from(p?.groups ?? []).map(g => g.tagid + ":" + g.name), picking: p?.picking === true, chosen: Array.from(p?.chosen ?? []).length, toast: toast.text } }
    // 测试时不弹系统的保存框，记下要存哪张
    property string asked_
    function keepTo(file) { App.keep(Account.picture(asked_), file); return asked_ }
    function artState() { return Object.assign(gallery.state(), { menu: imageMenu.open, address: imageMenu.address, looking: imageMenu.looking, asked: asked_, toast: toast.text }) }
    function noteState() { return video.notes.state() }
    function siteState() { return harbor ? Object.assign(harbor.state(), { route: route }) : { site: true, route: route } }
    function placeState() { return { place: true, x: x, y: y, width: width, height: height, maximized: maximized, full: visibility === Window.FullScreen } }
    function placeTo(to) { x = to[0]; y = to[1]; width = to[2]; height = to[3]; return true }
    function placeBig() { toggleMaximized(); return true }
    function launchPace(n) { launcher.pace = n; return n }
    function rainList() { return { rain: true, all: Array.from(video.stage.danmaku.list()).filter(c => c.mode === 7 || c.at < 3) } }
    function rushState() { const s = video.stage, v = s.view; return { rush: true, on: s.rateHint.visible, rate: s.rateHint.rate, speed: v.speed, paused: v.paused, at: v.position } }
    function hdrState() { const s = video.stage, v = s.view, p = s.mapToItem(null, 0, 0); return { hdr: true, qualities: Array.from(s.qualities).map(q => q.id), quality: s.quality, live: Hdr.live, able: Hdr.able, on: Hdr.on, white: Hdr.white, peak: Hdr.peak, deep: v.facts.deep === true, gamma: v.facts["video-params/gamma"] ?? "", boosted: !!v.facts.enhance, note: JSON.stringify(v.facts.enhance ?? {}).slice(0, 400), box: [p.x, p.y, s.width, s.height] } }
    function newsState() { return { news: true, items: News.items, next: News.next.id ?? "", seen: Array.from(Prefs.newsSeen), brow: sheet.brow, title: sheet.title, text: sheet.text, open: sheet.open, buttons: Array.from(sheet.buttons).map(b => b.text), toast: toast.text } }
    function siteRun(script) { return harbor.run(script) }
    function sitePhoto(file) { return harbor.photo(file) }
    function sitePress(script) { return harbor.press(script) }
    function siteTo(url) { outside(url); return true }
    function loginPhoto(file) { return login.photo(file) }
    property double marked: 0
    function markTime() { marked = Date.now(); return true }
    function tookTime() { return Date.now() - marked }
    function whereNow() { return { where: true, route: route, here: here.what ?? (here.card ? { bvid: video.bvid, cid: video.cid, ep: video.ep, ss: video.ss } : {}), at: Math.round(video.view.position), steps: past.length } }
    function talkFollow(href) { video.talk.follow(href); return true }
    function talkHtml(content) { return { html: video.talk.html(content, "#00aeec") } }
    function outsideTo(url) { outside(url); return true }
    function channelState() { const c = aisle; return { channel: true, route: window.route, what: c.what, ready: c.ready, wrong: c.wrong, banner: c.banner.length, pills: c.pills.map(p => p.name), extra: c.extra?.title ?? "", teasing: c.teasing, blocks: c.blocks.map(b => ({ kind: b.kind, title: b.title, n: b.cards.length, tabs: b.tabs ?? [] })), days: c.days.map(d => d.name + d.cards.length), feed: c.feed.length, done: c.done, y: c.offset, follows: c.follows } }
    function channelTo(what) { travel({ route: "channel", what: what }); return true }
    function channelScroll(y) { aisle.scrollTo(y); return true }
    function zoneState() { const z = region; return { zone: true, route: window.route, what: z.what, title: z.title, films: z.films.length, first: z.films[0]?.title ?? "", banner: z.banner.length, ready: z.ready, done: z.done, wrong: z.wrong, y: z.offset, laters: z.laters } }
    function zoneTo(what) { travel({ route: "zone", what: what }); return true }
    function zoneScroll(y) { region.scrollTo(y); return true }
    function categoryTo(name) { category(name); return true }
    function opusState() { const o = paper; return { opus: true, route: window.route, what: o.what, id: o.id_, cv: o.cv, title: o.title, author: o.author?.name ?? "", paras: o.paras.map(p => p.para_type), heads: o.heads.map(h => h.text), pictures: o.pictures.length, ready: o.ready, wrong: o.wrong, mine: o.mine, count: o.count, friend: o.friend, y: o.offset, high: o.high() } }
    function opusTo(what) { travel({ route: "opus", what: what }); return true }
    function opusScroll(y) { paper.scrollTo(y); return true }
    function liveState() { const l = theater, r = l.room, v = r.screen.view; return { live: true, typing: r.chat.typing, foot: r.chat.foot, heat: r.head.heat, words: Object.keys(r.emoteWords).length, route: window.route, what: l.what, area: l.lobby.area, cards: l.lobby.cards.length, areas: l.lobby.areas.length, done: l.lobby.done, wrong: r.wrong || l.lobby.wrong, room: r.number, title: r.info?.title ?? "", host: r.host?.info?.uname ?? "", living: r.living, ready: v.ready, position: v.position, quality: r.quality, lines: r.lines.length, line: r.line, crowd: r.crowd, watched: r.watched, mode: r.mode, friend: r.friend, chat: Array.from({ length: r.chat.rows.count }, (_, i) => { const c = r.chat.rows.get(i); return c.kind + "|" + c.name + "|" + c.text }), showing: r.screen.rain.showing() } }
    function giftState() { const r = theater.room, c = r.chat; return Object.assign({ giftbar: true, emotes: c.emotes.packs.map(p => p.name + p.list.length), medals: r.head.medals.list.map(m => m.name + m.level + (m.on ? "*" : "")), crowd: c.crowdList.list.map(p => p.name), floating: r.floating, total: r.total, route: route, room: r.number, ready: r.screen.view.ready, sheet: sheet.open ? sheet.title : "", fx: r.fx.showing, fxQueue: r.fx.queue.length, fxPlayed: r.fx.played, notes: c.notes.notes.map(n => n.name + "|" + n.price + "|" + n.text), noteShown: c.notes.shown?.text ?? "", tiers: r.superb.state() }, r.goods.state()) }
    function liveTo(what) { travel({ route: "live", what: what }); return true }
    function liveAsk(mode) { theater.ask(mode); return true }
    property bool peek: false
    readonly property bool tucked: (reels?.tucked ?? false) && !peek
    onRouteChanged: { peek = route === "swipe"; if (peek) hush.restart() }
    function reelFocus() { reels.forceActiveFocus(); return true }
    function reelReload() { reels.reload(); return true }
    function reelList() { return reels.list.map(c => ({ name: c.name, title: c.title })) }
    function minimizeNow(on) { if (on) showMinimized(); else showNormal(); return true }
    function reelState() { const r = reels, v = r.now.view, b = r.bumps, s = r.stat; return { reel: true, speed: v.speed, typing: r.typing, full: visibility === Window.FullScreen, stat: { like: (s.like ?? 0) + (b.like ?? 0), coin: (s.coin ?? 0) + (b.coin ?? 0), favorite: (s.favorite ?? 0) + (b.favorite ?? 0) }, route: window.route, at: r.at, n: r.list.length, title: r.card?.title ?? "", bvid: r.card?.bvid ?? "", ready: v.ready, paused: v.paused, position: v.position, waiting: r.wait.card?.bvid ?? "", waitReady: r.wait.view.ready, waitPaused: r.wait.view.paused, mine: r.mine, talking: r.talking, rows: r.talking, clean: r.clean, wide: r.wide, desc: r.more_.desc ?? "", wrong: r.wrong || r.now.wrong, tucked: window.tucked, headerY: header.y, showing: r.now.rain.showing() } }
    function headerLine() { return { off: header.lineOff(), route: window.route } }
    function headerState() { return header.shownRoutes.map(r => r.text) }
    function inboxState() { const m = mailbox, p = m.part, f = p?.facts, one = id => { const x = f?.[id]; return x ? { id: x.id, did: x.did, text: x.text, quote: x.quote, url: x.url, liked: p.liked(x), muted: p.muted(x) } : null }; return { inbox: true, route: window.route, what: m.what, tab: m.tab, y: m.offset, guest: m.guest, count: p?.count ?? 0, wrong: p?.wrong ?? "", done: p?.done ?? false, cut: p?.cut ?? "", writing: p?.writing ?? "", first: one(p?.ids?.[0]), last: one(p?.ids?.[p?.ids.length - 1]), notes: (p?.notes ?? []).slice(0, 3), people: p?.people?.length ?? 0, talks: p?.listed?.() ?? [], who: p?.who ?? "", limit: p?.limit ?? "", chat: (p?.chatted?.() ?? []).map(c => ({ key: c.key, kind: c.kind, mine: c.mine, text: c.kind === "tip" ? c.html : c.text, state: c.state })), rules: m.rules, badges: Account.inbox, letters: Account.letters, video: video.bvid, mark: video.talk.mark, focus: window.activeFocusItem?.objectName ?? "" } }
    function inboxTo(what) { travel({ route: "inbox", what: what ?? {} }); return true }
    function inboxScroll(y) { mailbox.scrollTo(y); return true }
    function shelfTo(pair) { travel({ route: pair[0], what: pair[1] ?? {} }); return true }
    function shelfScroll(y) { (route === "history" ? trace : queue_).scrollTo(y); return true }
    function momentsState() { const y = yard; return Object.assign(flowState(y.list), { what: y.what, route: window.route, y: y.offset, me: y.me?.name ?? "", lives: y.lives.length, ups: y.ups.map(u => u.uname), fresh: y.fresh, cards: y.cards, third: y.third, bonds: y.list.flow.bonds, video: video.bvid, focus: window.activeFocusItem?.objectName ?? "" }) }
    function momentsShow(n) { yard.scrollTo(yard.list.base + yard.list.flow.spotOf(n) - 40); return true }
    function momentsDots(n) { const m = yard.list.flow.item(n); if (!m) return false; yard.booth.dots(m, m); return true }
    function momentsTo(what) { travel({ route: "dynamic", what: what }); return true }
    function momentsScroll(y) { yard.scrollTo(y); return true }
    function spaceSub(name) { den.visit("video", { sub: name }); return true }
    function spaceTo(pair) { return visitSpace(pair[0], pair[1]) }
    function spaceScroll(y) { den.scrollTo(y); return true }
    function searchFor(term) { runSearch(term); return true }
    function searchScroll(y) { finder.scrollTo(y); return true }
    function homeCards() { return Feed.cards().map(c => ({ kind: c.kind, id: c.id, type: c.type, title: c.title, later: !!c.later, disliked: c.disliked, seen: !!c.seen, empty: !!c.empty, reason: c.reason, date: c.date })) }
    function setWallpaper(file) { return App.setWallpaper(file) }
    function splashNow() { splashed = false; splashed = true; return true }
    function splashState() { return { splash: true, on: splashed } }
    function loadState() { const l = video.stage.loader; return { load: true, shown: l.shown, face: l.face, on: l.on } }
    function stripState() { return header.stripState() }
    function stripTo(on) { header.setCategories(on); return true }
    function report() { return { route: route, categories: header.categories, page: settings.page, settings: settings.open, ui: Theme.ui, width: width, height: height, maximized: visibility === Window.Maximized, search: Prefs.searchWidth, signedIn: Account.signedIn, name: Account.me.name ?? "", unread: Account.unread, stage: Account.stage, saved: Account.saved.length, loginOpen: login.open, cardOpen: person.open, favorites: favorites.videos.length, folders: favorites.folders.length, note: favorites.note, toast: toast.text, focus: String(activeFocusItem), scroll: Math.round(home.offset), cards: Feed.count, columns: Feed.columns, drifting: drift.active, settingsAt: settings.offset, problem: Feed.problem, busy: Feed.busy } }

    Launch { id: launcher; parent: skin; anchors.fill: parent; root: stage; host: window }
    Item {
        id: stage
        parent: skin
        anchors.fill: parent
        // 进出全屏的时候整个界面先藏起来，由放大动画来画
        opacity: launcher.on && launcher.whole ? 0 : 1
        focus: true
        Rectangle { anchors.fill: parent; color: Theme.page }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) window.keyboardUsed = true
        }

        HomePage {
            id: home
            objectName: "home"
            y: header.height; width: homeSeat.w; height: homeSeat.h
            Seat { id: homeSeat; page: home }
            visible: window.route === "home"
            onPlay: card => { if (card.kind === "video") window.watch(card); else if (card.url) window.outside(card.url) }
            onSpace: card => window.visitSpace(card.mid)
            onGo: (route, what) => window.travel({ route: route, what: what })
            onWeb: url => window.outside(url)
        }
        // 视频页最重。鼠标第一次碰到视频卡片时在后台建，没碰过就点开的当场建完
        Loader {
            id: videoBox
            active: false; asynchronous: true
            y: header.height; width: videoSeat.w; height: videoSeat.h
            Seat { id: videoSeat; page: videoBox }
            visible: window.route === "video"
            onLoaded: Ahead.page = item
            sourceComponent: VideoPage {
                anchors.fill: parent
                onTasks: window.openSettings("downloads")
                active: window.route === "video"
                overlay: theatre
                launcher: window.rocket
                sheets: window.boxes
                onFiles: if (!App.testing) chooser.open()
                onSave: address => window.keep(address)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onHome: window.travel({ route: "home" })
                onChat: mid => window.chat(mid)
                onWeb: url => window.outside(url)
                onFind: term => window.runSearch(term)
                onChannel: name => window.travel({ route: "channel", what: { name: name } })
                onGo: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onFull: on => window.setFull(on)
                onBack: window.fromPip()
            }
        }
        Connections { target: Ahead; enabled: !videoBox.active; function onNear() { warm.start() } }
        Timer { id: warm; interval: 40; onTriggered: videoBox.active = true }
        Placeholder { anchors { fill: parent; topMargin: header.height } visible: window.route !== "home" && window.route !== "video" && window.route !== "search" && window.route !== "space" && window.route !== "dynamic" && window.route !== "history" && window.route !== "watchlater" && window.route !== "inbox" && !window.desks[window.route]; route: window.route; clip: true }
        Loader {
            id: aisle_
            anchors.fill: parent
            active: false
            sourceComponent: ChannelPage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "channel"
                clip: true
                onGo: next => window.travel({ route: "channel", what: next })
                onPlay: card => window.watch(card)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onHome: window.travel({ route: "home" })
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: region_
            anchors.fill: parent
            active: false
            sourceComponent: ZonePage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "zone"
                clip: true
                onGo: next => window.travel({ route: "zone", what: next })
                onPlay: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
            }
        }
        Loader {
            id: paper_
            anchors.fill: parent
            active: false
            sourceComponent: OpusPage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "opus"
                clip: true
                sheets: window.boxes
                onGo: next => window.travel({ route: "opus", what: next })
                onPlay: card => window.watch({ bvid: card.bvid, aid: card.aid, cid: card.cid || "", title: card.title, cover: card.cover })
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onFind: word => window.runSearch(word)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onLook: (pictures, at) => gallery.show(pictures, at)
                onSave: address => window.keep(address)
                onFiles: if (!App.testing) chooser.open()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: shelf_
            anchors.fill: parent
            active: false
            sourceComponent: ReadPage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "read"
                clip: true
                onGo: next => window.travel({ route: "read", what: next })
                onRead: cv => window.travel({ route: "opus", what: { cv: cv } })
                onSpace: mid => window.visitSpace(mid)
            }
        }
        Loader {
            id: harbor_
            anchors.fill: parent
            active: false
            sourceComponent: SitePage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "site"
                onWeb: url => window.outside(url)
                onFull: on => { if (on !== (window.visibility === Window.FullScreen)) window.setFull(on) }
            }
        }
        Loader {
            id: theater_
            anchors.fill: parent
            active: false
            sourceComponent: LivePage {
                anchors { fill: parent; topMargin: header.height }
                visible: window.route === "live"
                clip: true
                overlay: theatre
                launcher: window.rocket
                sheets: window.boxes
                onSite: url => { if (Qt.platform.os === "windows") window.travel({ route: "site", what: { url: url } }); else App.openUrl(url) }
                onGo: next => window.travel({ route: "live", what: next })
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onFull: on => window.setFull(on)
                onSure: (title, text, word, act) => sheet.ask({ title: title, text: text, buttons: [{ text: "取消" }, { text: word, primary: true, act: act }] })
                onBack: { if (!App.testing) { if (window.visibility === Window.Minimized) window.showNormal(); window.raise(); window.requestActivate() } window.travel({ route: "live", what: { room: room.number } }) }
            }
        }
        Loader {
            id: reels_
            anchors.fill: parent
            active: false
            sourceComponent: ReelPage {
                anchors { fill: parent; topMargin: tucked ? 0 : header.height }
                visible: window.route === "swipe"
                clip: true
                sheets: window.boxes
                onPlay: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onLook: (pictures, at) => gallery.show(pictures, at)
                onSave: address => window.keep(address)
                onFiles: if (!App.testing) chooser.open()
                onHome: window.travel({ route: "home" })
                onFull: window.setFull(window.visibility !== Window.FullScreen)
            }
        }
        Loader {
            id: traceBox
            active: false
            y: header.height; width: traceSeat.w; height: traceSeat.h
            Seat { id: traceSeat; page: traceBox }
            visible: window.route === "history"
            sourceComponent: HistoryPage {
                anchors.fill: parent
                clip: true
                sheets: window.boxes
                onGo: next => window.travel({ route: "history", what: next })
                onPlay: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: queueBox
            active: false
            y: header.height; width: queue_Seat.w; height: queue_Seat.h
            Seat { id: queue_Seat; page: queueBox }
            visible: window.route === "watchlater"
            sourceComponent: LaterPage {
                anchors.fill: parent
                clip: true
                sheets: window.boxes
                onGo: next => window.travel({ route: "watchlater", what: next })
                onPlay: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: mailboxBox
            active: false
            y: header.height; width: mailboxSeat.w; height: mailboxSeat.h
            Seat { id: mailboxSeat; page: mailboxBox }
            visible: window.route === "inbox"
            sourceComponent: InboxPage {
                anchors.fill: parent
                clip: true
                sheets: window.boxes
                onGo: next => window.travel({ route: "inbox", what: next })
                onPlay: card => window.watch(card)
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onLook: (pictures, at) => gallery.show(pictures, at)
                onSave: address => window.keep(address)
                onFiles: if (!App.testing) chooser.open()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: yardBox
            active: false
            y: header.height; width: yardSeat.w; height: yardSeat.h
            Seat { id: yardSeat; page: yardBox }
            visible: window.route === "dynamic"
            sourceComponent: MomentsPage {
                anchors.fill: parent
                clip: true
                sheets: window.boxes
                onGo: next => window.travel({ route: "dynamic", what: next })
                onPlay: card => window.watch({ bvid: card.bvid, aid: card.aid, cid: card.cid || "", title: card.title, cover: card.cover })
                onSpace: mid => window.visitSpace(mid)
                onVisit: tab => window.visitSpace(Account.me.mid, tab)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onSearch: word => window.runSearch(word)
                onLook: (pictures, at) => gallery.show(pictures, at)
                onSave: address => window.keep(address)
                onFiles: if (!App.testing) chooser.open()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: denBox
            active: false
            y: header.height; width: denSeat.w; height: denSeat.h
            Seat { id: denSeat; page: denBox }
            visible: window.route === "space"
            sourceComponent: SpacePage {
                onPickBanner: if (!App.testing) bannerPick.open()
                anchors.fill: parent
                clip: true
                onGo: next => window.travel({ route: "space", what: next })
                onPlay: card => window.watch({ bvid: card.bvid, aid: card.aid, cid: card.cid || "", title: card.title, cover: card.cover, queue: card.queue ?? null })
                onSpace: mid => window.visitSpace(mid)
                onLater: window.travel({ route: "watchlater" })
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
                onLook: (pictures, at) => gallery.show(pictures, at)
                sheets: window.boxes
                onSave: address => window.keep(address)
                onFiles: if (!App.testing) chooser.open()
                onFreed: stage.forceActiveFocus()
            }
        }
        Loader {
            id: finderBox
            active: false
            y: header.height; width: finderSeat.w; height: finderSeat.h
            Seat { id: finderSeat; page: finderBox }
            visible: window.route === "search"
            sourceComponent: SearchPage {
                anchors.fill: parent
                clip: true
                onGo: next => window.travel({ route: "search", what: next })
                onPlay: card => window.watch({ bvid: card.bvid, aid: card.aid, title: card.title, cover: card.cover })
                onSpace: mid => window.visitSpace(mid)
                onWeb: url => window.outside(url)
                onSay: text => toast.show(text)
                onLogin: window.needLogin()
            }
        }

        TuneBar { id: tuneBar; onSay: text => toast.show(text) }
        // 听歌和看视频、看直播只响一个
        Connections { target: video.view; function onPausedChanged() { if (!video.view.paused) Tunes.playing = false } function onReadyChanged() { if (video.view.ready && !video.view.paused) Tunes.playing = false } }
        Connections { target: Tunes; function onPlayingChanged() { if (Tunes.playing) { video.view.paused = true; if (theater) theater.room.screen.view.paused = true } } }
        CornerButton { x: 20; y: parent.height - 178; objectName: "upload"; visible: Prefs.headerUpload && window.route === "home"; icon: "plus"; ink: Theme.accent; tip: "投稿"; near: filterButton.hovered; onClicked: App.openUrl("https://member.bilibili.com/platform/upload/video/frame") }
        CornerButton { id: filterButton; x: 20; y: parent.height - 122; objectName: "filter"; visible: window.route === "home"; icon: "filter"; iconSize: 22; tip: "首页过滤"; awake: filter.open; ink: filter.open ? Theme.accent : Theme.ink; near: gear.hovered; onClicked: filter.open = !filter.open }
        CornerButton { id: gear; x: 20; y: parent.height - 66; objectName: "gear"; visible: window.route !== "site" && window.route !== "video" && window.route !== "swipe" && !(theater?.room.big ?? false); icon: "gear"; tip: "设置"; near: filterButton.hovered; onClicked: window.settingsFor() }
        RollButton { anchors { right: parent.right; rightMargin: 18; bottom: parent.bottom; bottomMargin: 80 } objectName: "roll"; visible: window.route === "home"; onClicked: home.roll() }
        TopButton { anchors { right: parent.right; rightMargin: 18; bottom: parent.bottom; bottomMargin: 22 } objectName: "toTop"; shown: (window.route === "home" && home.scrolled) || (window.route === "search" && finder?.scrolled === true) || (window.route === "space" && den?.scrolled === true) || (window.route === "dynamic" && yard?.scrolled === true) || (window.route === "history" && trace?.scrolled === true) || (window.route === "watchlater" && queue_?.scrolled === true); onClicked: window.route === "history" ? trace.toTop() : window.route === "watchlater" ? queue_.toTop() : window.route === "dynamic" ? yard.toTop() : window.route === "search" ? finder.toTop() : window.route === "space" ? den.toTop() : home.toTop() }

        // 点面板外面就关掉。这一下照样算点到下面的东西，和网页一样；点在面板上的不算，见 src/tap.h
        Item {
            anchors.fill: parent
            enabled: filter.open || favorites.open || searchPanel.open || login.open
            Tap { onPressedChanged: if (pressed) { filter.open = false; if (!login.checking) login.open = false; header.favoritesOpen = false; if (searchPanel.open) { searchPanel.open = false; header.search.leave() } } }
        }

        Header {
            id: header
            width: parent.width
            // 看精选时收到窗口上边外面，鼠标碰到最上沿再滑下来
            y: window.tucked ? -height : 0
            Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } }
            HoverHandler { id: onHeader }
            route: window.route
            maximized: window.maximized
            onGo: name => { window.travel({ route: name }); setCategories(false) }
            canBack: window.past.length > 0
            canForth: window.ahead.length > 0
            onBack_: window.step(false)
            onForth: window.step(true)
            onRefresh: window.refresh()
            onStartMove: window.startSystemMove()
            onMinimize: window.showMinimized()
            onToggleMaximize: window.toggleMaximized()
            onClose: window.close()
            onWatchLater: window.travel({ route: "watchlater" })
            onInbox: { messages.open = false; window.travel({ route: "inbox", what: { tab: "reply" } }) }
            onLogin: window.needLogin()
            onProfile: { person.open = false; window.visitSpace(Account.me.mid, Prefs.avatarFollowList ? "follow" : "home") }
            onOpenCategory: name => window.category(name)
            onOpenSettings: page => window.settingsFor(page)
            link: window.linkOf()
            onCopyLink: timed => window.copyLink(timed)
        }

        // ---- 精选里收起来的顶栏：碰到最上沿就下来，离开、也没有开着的菜单时再收回去
        Item {
            visible: reels?.tucked ?? false
            width: parent.width; height: 8; z: 5
            HoverHandler { id: brow; onHoveredChanged: if (hovered) { window.peek = true; hush.stop() } else hush.restart() }
            Rectangle { visible: window.tucked && (reels?.awake ?? false); anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 56; height: 4; radius: 2; color: "#66ffffff"; antialiasing: true }
        }
        Timer { id: hush; interval: 420; onTriggered: if (onHeader.hovered || brow.hovered || messages.open || person.open || favorites.open || searchPanel.open || filter.open || header.search.editing) restart(); else window.peek = false }
        // 网页全屏和全屏时播放器搬到这里，盖住页面；全屏时连顶栏一起盖
        Item { id: theatre; anchors { fill: parent; topMargin: video.mode === "full" || theater?.room.mode === "full" ? 0 : header.height } visible: video.mode === "web" || video.mode === "full" || (theater?.room.big ?? false) }

        FullBar {
            id: fullBar
            width: parent.width
            on: video.mode === "full" || theater?.room.mode === "full"
            function leave() { if (video.mode === "full") video.stage.ask("normal"); else theater.room.screen.ask("normal") }
            onExit: leave()
            onShut: { leave(); if (window.filming && window.seat) window.closeFilm(window.seat); else window.toPage() }
        }
        MessagesMenu {
            id: messages; objectName: "messagesMenu"
            parent: skin; behind: stage
            x: Math.round(Math.max(12, Math.min(parent.width - width - 12, window.follow(header.messagesButton).x + header.messagesButton.width / 2 - width / 2)))
            y: header.height - 1.3 * Theme.ui
            readonly property bool wanted: header.messagesButton.hovered || hovered
            onWantedChanged: { arrive.stop(); depart.stop(); if (wanted) arrive.start(); else depart.start() }
            onPicked: name => { open = false; window.travel({ route: "inbox", what: { tab: { "回复我的": "reply", "@我的": "at", "收到的赞": "love", "系统消息": "system", "我的消息": "whisper" }[name] } }) }
            Timer { id: arrive; interval: 90; onTriggered: messages.open = true }
            Timer { id: depart; interval: 200; onTriggered: messages.open = false }
        }
        FavoritesPanel {
            id: favorites
            // 从收藏夹按钮下面长出来；窗口窄的时候贴右边
            readonly property real center: window.follow(header.favoritesButton).x + header.favoritesButton.width / 2
            readonly property bool narrow: parent.width <= 800
            x: narrow ? parent.width - width - 12 : Math.max(12, Math.min(parent.width - width - 12, center + 62 * Theme.ui - width))
            y: narrow ? header.height + 8 : (header.height - 1) / 2 + 34 * Theme.ui
            originX: center - x
            originY: 0
            open: header.favoritesOpen
            onOpenChanged: if (!open) header.favoritesOpen = false
            onLogin: { header.favoritesOpen = false; window.needLogin() }
            onPlay: bvid => { header.favoritesOpen = false; window.watch({ bvid: bvid }) }
            onAll: { header.favoritesOpen = false; if (Account.signedIn) window.visitSpace(Account.me.mid, "fav"); else window.needLogin() }
        }
        AccountCard {
            id: person
            readonly property Item button: header.accountButton
            readonly property bool wanted: Account.signedIn && (button.hovered || hovered)
            x: window.follow(button).x + button.width - 4 * Theme.ui - width
            y: header.height / 2 + 27.5 * Theme.ui
            onWantedChanged: { come.stop(); go.stop(); if (wanted) come.start(); else go.start() }
            onLogin: adding => { open = false; window.needLogin(adding) }
            onHome: tab => { open = false; window.visitSpace(Account.me.mid, tab) }
            Timer { id: come; interval: 150; onTriggered: { header.favoritesOpen = false; messages.open = false; if (!login.open) person.open = true } }
            Timer { id: go; interval: 160; onTriggered: person.open = false }
        }
        Loader {
            id: loginBox
            active: false
            x: Math.max(16, parent.width - width - 24); y: header.height + 10
            sourceComponent: LoginPanel { space: Qt.size(loginBox.parent.width, loginBox.parent.height - loginBox.y) }
        }
        Connections {
            target: Account
            function onSay(text) { toast.show(text) }
        }
        Connections {
            target: Feed
            function onSay(text) { toast.show(text) }
        }
        SearchPanel {
            id: searchPanel
            readonly property point spot: window.follow(header.search)
            x: spot.x
            y: spot.y + header.search.height + 4 * Theme.ui
            width: header.search.width
            typing: header.search.text.length > 0
            onChosen: term => { header.search.text = term; window.runSearch(term) }
        }
        Binding { target: header.search; property: "busy"; value: finder?.loading === true && window.route === "search" }
        Connections {
            target: header.search
            function onOpened() { header.favoritesOpen = false; Search.suggest(header.search.text); searchPanel.open = true }
            function onMoveChoice(by) { searchPanel.open = true; searchPanel.move(by) }
            function onEscaped() { searchPanel.open = false; header.search.leave() }
            function onSubmitted(text) { window.runSearch(searchPanel.open && searchPanel.at >= 0 ? searchPanel.list[searchPanel.at] : text) }
        }
        FilterPanel {
            id: filter
            x: 76
            y: parent.height - height - 22
            onMore: { open = false; settings.show("clean") }
            onTweaked: again.restart()
            Timer { id: again; interval: 350; onTriggered: home.roll() }
        }
        Loader {
            id: settingsBox
            active: false; anchors.fill: parent
            sourceComponent: SettingsDialog {
                objectName: "settings"
                anchors.fill: parent
                focus: open
                onOpenChanged: if (!open) stage.forceActiveFocus()
                readonly property var boost: window.video.view.facts.enhance ?? null
                values: ({ "app-version": App.version, "app-author": "GuqiGG", "client-update-status": Update.message, "cdn-status": Nodes.verdict, "open-status": Door.trouble || (Door.open ? "已打开：" + Door.address : "没有打开"), "检查更新": Update.ready ? "安装并重启" : Update.stage === "ignored" || Update.stage === "skipped" ? "下载更新" : "检查更新", "gpu-status": boost?.gpu ?? "放视频时才知道", "fi-status": boost?.fill || (Prefs.fiMode === "off" ? "补帧未开启" : "补帧已开启，放视频时生效"), "pip-action-hint": boost?.super || (Prefs.srMode === "off" ? "超分未开启" : "超分已开启，放视频时生效") })
                onLogin: window.needLogin()
                onAction: id => window.act(id)
            }
        }
        // 鼠标侧键
        MouseArea { anchors.fill: parent; cursorShape: undefined; acceptedButtons: Qt.BackButton | Qt.ForwardButton; onClicked: mouse => window.step(mouse.button === Qt.ForwardButton) }
        Drift { id: drift; anchors.fill: parent; inside: stage }
        // 全屏、网页全屏、看精选、必须更新的时候不要视频坞
        VideoDock {
            id: videoDock
            anchors.fill: parent
            main: window
            list: window.docked
            filming: window.filming
            off: !window.visible || window.visibility === Window.Minimized || window.visibility === Window.FullScreen || window.splashed || window.route === "site" || window.route === "swipe" || window.route === "video" && video.mode !== "normal" || (theater?.room.big ?? false) || gallery.visible || sheet.open && sheet.locked
            onHome: window.toPage()
            onPick: no => window.goFilm(window.filmBy(no))
            onDrop: no => window.closeFilm(window.filmBy(no))
        }
        ClipCard { id: clipCard; parent: skin; behind: stage; anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 24 } onGo: url => window.outside(url) }
        UpNotice { id: upNotice; hold: window.visibility === Window.FullScreen; onGo: bvid => { Shell.bring(); window.watch({ bvid: bvid, title: "" }) } }
        FloatPanels { id: float; onClassic: settings.show(); onClosed: stage.forceActiveFocus(); onChanging: (row, value) => { Prefs[row.key] = value; window.act(row.key) } }
        DockTip { id: dockTip; x: parent.width - width - 18; y: 78 }
        // 弹窗和大图，盖住顶栏
        Item { id: sheets; anchors.fill: parent }
        // 确认框关掉以后，下面要是还有写醒目留言的框，键盘还给它
        SheetDialog { id: sheet; onClosed: if (theater?.room.superb.open) theater.room.superb.wake(); else stage.forceActiveFocus() }
        Loader { id: tonguesBox; active: false; anchors.fill: parent; sourceComponent: LangPick { names: [["zh-CN", "简体中文"], ["zh-TW", "繁體中文（台灣）"], ["zh-HK", "繁體中文（香港）"], ["yue", "粵語"], ["en", "English"], ["ja", "日本語"], ["ko", "한국어"], ["es", "Español"], ["fr", "Français"], ["de", "Deutsch"], ["ru", "Русский"], ["pt-BR", "Português (Brasil)"], ["lolcat", "萌猫语 喵"]]; onClosed: { stage.forceActiveFocus(); Qt.callLater(window.greet) } } }
        Loader { id: tourBox; active: false; anchors.fill: parent; sourceComponent: Welcome { onClosed: stage.forceActiveFocus(); onMore: window.settings.show() } }
        MarketTip { id: marketTip; x: gear.x + gear.width + 14; y: gear.y + gear.height - height; onLook: { settings.show("plugins"); Qt.callLater(() => settings.shop()) } }
        Loader { id: opinionBox; active: false; anchors.fill: parent; sourceComponent: FeedbackDialog { onClosed: stage.forceActiveFocus(); onSay: text => toast.show(text) } }
        // 开放接口：命令表、插件的面板和弹窗
        Desk { id: desk_; main: window; video: window.video }
        // 插件自己写的组件长在这里
        Item { id: grafts; objectName: "grafts"; anchors.fill: parent; property var made: [] }
        PluginSide { id: aside_; y: header.height + 16; height: parent.height - y - 16; onGo: url => window.outside(url) }
        Connections {
            target: Plugins
            function onSay(text) { toast.show(text) }
            function onPanel(plugin, what) { aside_.show(plugin, what) }
            function onPanelClosed(plugin) { aside_.hide(plugin) }
            function onComponent(plugin, source) {
                try { const piece = Qt.createQmlObject(source, grafts, plugin + ".qml"); grafts.made = grafts.made.concat([{ plugin: plugin, piece: piece }]) }
                catch (e) { Plugins.broke(plugin, e.qmlErrors ? e.qmlErrors.map(q => "第 " + q.lineNumber + " 行：" + q.message).join("；") : String(e)) }
            }
            function onStopped(plugin) { for (const g of grafts.made) if (g.plugin === plugin) g.piece.destroy(); grafts.made = grafts.made.filter(g => g.plugin !== plugin) }
            function onDialog(plugin, what) {
                if (!plugin) return window.permit(what.plugin, what.name, what.grants)
                sheet.ask({ title: what.title ?? "", text: what.text ?? "", lines: what.lines ?? [], buttons: Array.from(what.buttons ?? [{ text: "知道了", primary: true }]).map(b => ({ text: String(b.text ?? b.label ?? "好"), primary: b.primary === true, act: () => { if (b.call) Plugins.press(plugin, b.call) } })) })
            }
        }
        Connections { target: Downloads; function onSay(text) { toast.show(text) } function onFolderNeeded() { if (App.testing) folderAsked = true; else shelfPick.open() } }
        Connections { target: Nodes; function onSay(text) { toast.show(text) } }
        Connections { target: Market; function onSay(text) { toast.show(text) } function onInstalled(id, name, grants) { window.permit(id, name, grants) } function onUploaded(id, why) { if (!why) toast.show("已上架") } }
        // 大更新下好了问一声；停用的版本不更新就不能用
        Connections { target: App; function onUnfolded(url, to) { if (to && to !== url) window.outside(to); else App.openUrl(url) } }
        Connections { target: Update; function onChanged() { window.askUpdate() } function onSay(text) { toast.show(text) } }
        PhotoView { id: gallery; onClosed: stage.forceActiveFocus(); onSave: address => window.keep(address); onCopy: address => App.copyImage(Account.picture(address)) }
        ImageMenu { id: imageMenu; onLook: gallery.show([address], 0); onSave: window.keep(address); onCopy: App.copyImage(Account.picture(address)) }
        // 正在搜：顶栏底边有一条线在走
        Rectangle {
            id: running
            visible: finder?.loading === true && window.route === "search"
            y: header.height - 1; width: parent.width; height: 2; color: Theme.accent
            property real part: .1
            opacity: part > .85 ? 1 - (part - .85) / .15 * .65 : 1
            transform: Scale { xScale: running.part }
            SequentialAnimation on part {
                running: running.visible; loops: Animation.Infinite
                NumberAnimation { from: .1; to: .85; duration: 840; easing.type: Easing.InOutQuad }
                NumberAnimation { from: .85; to: 1; duration: 360; easing.type: Easing.InOutQuad }
            }
        }
        // 只看不拦：点到输入框外面时，把键盘还给播放器
        Item { anchors.fill: parent; PointHandler { acceptedButtons: Qt.RightButton; onActiveChanged: if (active) { const p = point.scenePosition; Qt.callLater(() => window.artAt(p.x, p.y)) } } }
        Item { anchors.fill: parent; PointHandler { acceptedButtons: Qt.LeftButton; property var where; property var item; onActiveChanged: if (active) { where = Qt.point(point.scenePosition.x, point.scenePosition.y); item = window.activeFocusItem } else if (item) { Qt.callLater(window.pressedAt, where, item); item = null } } }
        Toast { id: toast; high: video.asking }
        HoverHandler { onPointChanged: if (window.keyboardUsed) window.keyboardUsed = false }
    }

    function needLogin(adding) { settings.open = false; header.favoritesOpen = false; filter.open = false; person.open = false; login.begin(adding === true) }
    // 去谁的主页。tab：home dynamic video lists fav shows follow fans setting
    function visitSpace(mid, tab) { if (/^\d+$/.test(String(mid ?? "")) && String(mid) !== "0") travel({ route: "space", what: { mid: String(mid), tab: tab || "home" } }); return true }
    function runSearch(text) { searchIn(text, "all") }
    function searchIn(text, tab) {
        const term = String(Plugins.through("search", text.trim()) ?? "").trim()
        searchPanel.open = false
        header.search.leave()
        if (!term) return
        Search.add(term)
        header.search.text = term
        travel({ route: "search", what: { term: term.replace(/\s+/g, " "), tab: tab || "all" } })
    }
    property int taps: 0
    property double tapped: 0
    System.FolderDialog { id: shelfPick; title: "下载的视频放在哪儿"; currentFolder: Downloads.shelf(); onAccepted: Downloads.setFolder(selectedFolder) }
    property bool folderAsked: false
    FileDialog { id: plugged; title: "选择插件"; nameFilters: ["插件 (*.js plugin.json)"]; onAccepted: window.takePlugin(selectedFile) }
    FileDialog { id: bannerPick; title: "选一张头图"; nameFilters: ["图片 (*.png *.jpg *.jpeg *.webp)"]; onAccepted: den.skin.take(selectedFile) }
    function giveBanner(file) { den.skin.take("file:///" + file); return true }
    function skinState() { return den.skin.state() }
    function tuneState() { return tuneBar.state() }
    FileDialog {
        id: chooser
        title: "选择图片"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["图片 (*.png *.jpg *.jpeg *.gif)"]
        onAccepted: window.giveFiles(selectedFiles)
    }
    // 选好的图给正在写的那一页
    function giveFiles(list) { (route === "dynamic" ? yard.booth : route === "space" ? den.booth : route === "inbox" ? mailbox : route === "opus" ? paper.booth : route === "swipe" ? reels.booth : video).takeFiles(list) }
    FileDialog {
        id: keeper
        property string address
        title: "保存图片"
        fileMode: FileDialog.SaveFile
        onAccepted: App.keep(Account.picture(address), selectedFile)
    }
    Connections { target: App; function onKept(good) { toast.show(good ? "图片已保存" : "图片没有保存成功") } function onCopied(good) { toast.show(good ? "图片已复制" : "图片没有复制成功") } }
    FileDialog {
        id: pictures
        title: "选一张壁纸"
        nameFilters: ["图片 (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: toast.show(App.setWallpaper(selectedFile) ? "壁纸已换好" : "这张图片打不开，换一张试试")
    }
    // 打开设置。开着「悬浮设置面板」、又没指定哪一页时，打开的是那个
    function settingsFor(page) { if (Prefs.clickGui && !page) float.show(); else settings.show(page) }
    function linkOf() {
        if (video.ep) return "https://www.bilibili.com/bangumi/play/ep" + video.ep
        if (!video.bvid) return ""
        const part = Array.from(video.info?.pages ?? []).find(p => String(p.cid) === String(video.cid))?.page ?? 1
        return "https://www.bilibili.com/video/" + video.bvid + (part > 1 ? "?p=" + part : "")
    }
    function copyLink(timed) {
        const url = linkOf()
        if (!url) return
        if (timed && !video.view.ready) return toast.show("当前视频时间尚未就绪")
        App.copy(timed ? url + (url.includes("?") ? "&" : "?") + "t=" + Math.floor(video.view.position) : url)
        header.linkCopied(timed)
    }
    // 回到窗口时看一眼剪贴板
    onActiveChanged: if (active && !App.testing) clipLate.restart()
    Timer { id: clipLate; interval: 250; onTriggered: if (window.active && Prefs.clipboardAutoOpen) clipCard.offer(App.clip()) }
    function clipTo(text) { clipCard.offer(text); return true }
    function upCheck() { upNotice.check(); return true }
    function upPhoto(file) { return upNotice.photo(file) }
    function sayAll(list) { return { said: list.map(t => Tongue.say(t)), language: Tongue.language } }
    function frameState() {
        const p = header.link ? header : null
        return { frame: true, clip: clipCard.open ? clipCard.url : "", panels: float.open, spots: Prefs.panelSpots, copied: header.copied, link: header.link, zoom: Shell.zoom, maximized: maximized, width: width, sheet: sheet.open ? sheet.title : "", up: upNotice.state(), clock: header.clockText, corner: gear.opacity, motion: Prefs.fullscreenMotion, flying: launcher.on, lift: Math.round(launcher.k * 100) / 100, box: launcher.box(), stage: [video.stage.x, video.stage.y, video.stage.width, video.stage.height], ahead: Ahead.stage, aheadOf: Ahead.bvid }
    }
    function tuckNow(on) { if (on) Shell.tuck(); else Shell.bring(); return true }
    function maximizeNow(on) { if (on) showMaximized(); else showNormal(); return true }
    function act(id) {
        if (id === "wallpaper-pick") { pictures.open(); return }
        if (id === "wallpaper-clear") { App.clearWallpaper(); toast.show("已恢复默认背景"); return }
        if (id === "pip-action") { if (video.bvid || video.cinema) { settings.open = false; video.floating = true } else toast.show("先打开一个视频"); return }
        if (id === "reset") return sheet.ask({ title: "恢复默认设置？", text: "将重置主题、布局与播放偏好。", buttons: [{ text: "取消" }, { text: "恢复默认", primary: true, act: () => { Prefs.resetAll(); Prefs.languageChosen = Prefs.onboardingSeen = Prefs.marketGuideSeen = true; toast.show("已恢复默认设置") } }] })
        if (id === "header-reset") {
            for (const page of App.pages) if (page.id === "header") for (const row of page.groups[0].rows) if (row.key) Prefs.set(row.key, Prefs.fallback(row.key))
            Prefs.searchWidth = 0
            toast.show("顶栏已恢复默认")
            return
        }
        if (id === "category-default") { Prefs.categorySelection = Prefs.fallback("categorySelection"); return }
        if (id === "category-all") { Prefs.categorySelection = Array.from({ length: 18 }, (_, i) => i); return }
        if (id === "category-none") { Prefs.categorySelection = []; return }
        if (id === "检查更新") { if (Update.ready) renew(); else if (Update.stage === "ignored" || Update.stage === "skipped") Update.download(); else Update.check(); return }
        if (id === "查看检查日志") { const log = Update.log(); sheet.ask({ title: "检查日志", text: log || "还没有记录", mono: !!log }); return }
        if (id === "share-open") { App.copy("推荐一个 B 站电脑客户端 Bili-Space：界面更清爽，还有无边框画中画、200% 音量和一大堆自定义。免费下载：https://bili.gvqi.top"); toast.show("分享的话已复制，去粘贴给朋友吧"); return }
        if (id === "feedback-open") { settings.open = false; return opinion.ask(route) }
        // 设置里的几页点出去：主页、网址
        if (id.startsWith("space:")) { settings.open = false; return visitSpace(id.slice(6)) }
        if (id.startsWith("visit:")) { settings.open = false; return outside(id.slice(6)) }
        if (id === "news-open") { newsAsked = true; return News.fetch() }
        if (id === "whats-new-open") { const news = Update.news(); sheet.ask({ title: "这次更新了什么", text: "Bili-Space " + (news.version ?? App.version), lines: news.notes ?? [] }); return }
        if (id === "download-folder") { shelfPick.open(); return }
        if (id === "cdn-test") { Nodes.test(); return }
        if (id === "plugin-import") { plugged.open(); return }
        if (id === "plugin-guide") return sheet.ask({ title: "插件市场怎么用", lines: ["点「安装」就装好并打开。要权限的插件会先告诉你它能做什么，点了允许才运行", "装好的在「已安装」里开关、调设置、删除。有新版本时那里会出现「更新到…」", "觉得插件有问题就点「举报」，会有人看", "自己写的插件先导入、试好，再到「上传」页传上来。写法见「接口说明」", "旧版（网页版）的插件这里装不了，两边是分开的"], buttons: [{ text: "知道了", primary: true }] })
        if (id === "plugin-folder") { App.openFolder(Plugins.folder()); return }
        if (id === "plugin-reload") { Plugins.load(); toast.show("插件已重新加载"); return }
        if (id.startsWith("plugin-log:")) { const log = Plugins.log(id.slice(11)); sheet.ask({ title: "插件日志", text: log || "还没有记录", mono: !!log }); return }
        if (id.startsWith("plugin-remove:")) { const one = Array.from(Plugins.list).find(p => p.id === id.slice(14)); if (one) sheet.ask({ title: "删除「" + one.name + "」吗？", text: "它的设置和存的东西也会一起删掉，不能恢复", buttons: [{ text: "取消" }, { text: "删除", primary: true, act: () => Plugins.remove(one.id) }] }); return }
        if (id === "open-key") { App.copy(Door.key()); toast.show("钥匙已复制，只给你信任的程序"); return }
        if (id === "open-renew") { Door.renew(); toast.show("换好了，原来的钥匙不能用了"); return }
        if (id === "open-help") { const all = JSON.parse(desk_.take("app.commands", "{}", 0)).data; sheet.ask({ title: "接口说明", mono: true, text: "地址  " + (Door.address || "http://127.0.0.1:" + Prefs.openApiPort + "/v1") + "\n每次都带上  Authorization: Bearer 钥匙\nGET 是看，POST 是做，参数写成 JSON。GET /v1/events 一直连着，有动静就告诉你\n\n" + all.map(c => c.method + "  /v1/" + c.name + "  " + c.about).join("\n") }); return }
        if (id === "打开数据文件夹") { App.openDataFolder(); return }
        if (id === "app-version") {
            const now = Date.now()
            taps = now - tapped < 700 ? taps + 1 : 1
            tapped = now
            if (Prefs.devMode) { if (taps === 1) toast.show("开发者模式已经开着，在「开发者」页里"); return }
            if (taps >= 3 && taps < 7) toast.show("再点 " + (7 - taps) + " 下打开开发者模式")
            if (taps >= 7) { taps = 0; Prefs.devMode = true; toast.show("已打开开发者模式"); settings.page = "developer" }
            return
        }
        for (const page of App.pages) for (const group of page.groups || [{ rows: page.rows || [] }]) for (const row of group.rows) if (row.key === id) return
        toast.show("这个功能还没搬过来")
    }
}
