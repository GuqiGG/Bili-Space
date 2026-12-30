import QtQuick
import BiliSpace
import BiliSpace.Core

// 稍后再看
Item {
    id: page
    // unseen（只看没看完的）、word、day、from、to、length、early（最早添加的在前）
    property var what: ({})
    property Item sheets
    property var cards: []
    property int count: 0
    property int next: 1
    property bool busy: false
    property bool done: false
    property bool ready: false
    property bool guest: false
    property string wrong: ""
    property bool managing: false
    property var chosen: ({})
    property bool shown: false
    property real landing: 0
    property int turn: 0
    property bool sifting: false
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login
    signal freed

    readonly property bool listed: Prefs.laterRows === true
    readonly property int picked: Object.keys(chosen).length
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property int columns: width >= 1920 ? 5 : width < 860 ? 3 : 4
    readonly property real edge: width < 1100 ? 40 : 100
    readonly property real inner: Math.min(listed ? width >= 1280 ? 890 : 790 : width >= 1920 ? 1360 : 1080, width - edge * 2)
    readonly property real left_: (width - inner) / 2
    readonly property real navH: 74 + (sifting && !managing ? 92 : 0)
    readonly property real top_: 80 + navH + 10

    function open(next_, y) {
        if (shown && y !== undefined && JSON.stringify(next_ ?? {}) === JSON.stringify(what) && (cards.length || busy)) return
        const same = shown
        what = next_ ?? {}
        landing = y || 0
        if (what.day || what.length) sifting = true
        shown = true
        load()
        view.contentY = view.goal = same && !landing ? Math.min(view.contentY, 80) : 0
    }
    function reload() { load(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function load() { turn++; cards = []; next = 1; done = false; busy = false; ready = false; guest = false; wrong = ""; quit(); more() }
    function quit() { managing = false; chosen = ({}) }
    function change(more_) { const to = Object.assign({}, what, more_); for (const k of Object.keys(to)) if (!to[k]) delete to[k]; go(to) }
    function midnight(back) { const d = new Date(); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - back); return Math.floor(d.getTime() / 1000) }
    function asked() {
        const q = { viewed: what.unseen ? 2 : 0, key: what.word || "", asc: what.early ? 1 : 0, need_split: 1, web_location: "333.881" }, now = Math.floor(Date.now() / 1000)
        if (what.day === 1) { q.add_time_start = midnight(0); q.add_time_end = q.add_time_start + 86400 }
        if (what.day === 2) { q.add_time_start = midnight(1); q.add_time_end = q.add_time_start + 86400 }
        if (what.day === 3) { q.add_time_start = now - 604800; q.add_time_end = now }
        if (what.day === 9) { q.add_time_start = what.from; q.add_time_end = what.to }
        if (what.length === 1) { q.arc_min_duration = 0; q.arc_max_duration = 600 }
        if (what.length === 2) { q.arc_min_duration = 600; q.arc_max_duration = 1800 }
        if (what.length === 3) { q.arc_min_duration = 1800; q.arc_max_duration = 3600 }
        if (what.length === 4) q.arc_min_duration = 3600
        return q
    }
    function more() {
        if (busy || done) return
        if (!Account.signedIn) { guest = true; done = true; ready = true; return }
        const now = turn
        busy = true
        Account.get("/x/v2/history/toview/web", Object.assign(asked(), { pn: next, ps: 20 }), (data, error, code) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { if (code === -101) guest = true; else wrong = error; done = true; return }
            const got = Array.from(data?.list ?? []), have = new Set(cards.map(c => c.key))
            const fresh = got.map(make).filter(c => !have.has(c.key))
            next++; count = data?.count ?? 0
            cards = cards.concat(fresh)
            done = !fresh.length || cards.length >= count
            soon.restart()
        })
    }
    function make(v) {
        const d = new Date((v.pubdate ?? 0) * 1000), two = n => String(n).padStart(2, "0"), day = two(d.getMonth() + 1) + "-" + two(d.getDate()), at = v.progress ?? 0
        return {
            key: String(v.aid), aid: String(v.aid), bvid: v.bvid ?? "", cid: String(v.cid ?? ""), title: Words.plain(v.title ?? ""), cover: v.pic ?? "", gone: v.state < 0, seconds: v.duration ?? 0,
            left: Words.amount(v.stat?.view ?? 0), said: Words.amount(v.stat?.danmaku ?? 0), right: at === -1 ? "已看完" : at > 0 ? Words.clock(at) + "/" + Words.clock(v.duration ?? 0) : Words.clock(v.duration ?? 0),
            part: at === -1 ? 1 : v.duration ? at / v.duration : 0, name: v.owner?.name ?? "", mid: String(v.owner?.mid ?? ""), person: true,
            date: d.getFullYear() === new Date().getFullYear() ? day : d.getFullYear() + "-" + day, badge: v.is_pgc ? v.pgc_label || "番剧" : "", url: v.is_pgc ? v.uri ?? "" : ""
        }
    }
    // 播放：带着整个列表，右边能接着点。设置里也能改成打开普通视频页
    function start(card, whole) {
        if (card.url) return web(card.url.startsWith("//") ? "https:" + card.url : card.url)
        if (card.gone) return
        const brief = c => ({ title: c.title, length: c.seconds, bvid: c.bvid, aid: c.aid, cid: c.cid, cover: c.cover }), put = list => play(Object.assign(brief(card), { queue: whole || Prefs.watchlaterOpen !== "video" ? { title: "稍后再看", items: list.filter(c => c.bvid && !c.gone && !c.url).map(brief) } : null }))
        // 没筛过、又没加载全的，先把整份要来
        if (done || Object.keys(what).some(k => k !== "early") || (!whole && Prefs.watchlaterOpen === "video")) return put(cards)
        const now = turn
        Account.get("/x/v2/history/toview/web", { web_location: "333.881" }, (data, error) => { if (now !== turn) return; const every = Array.from(data?.list ?? []).map(make); if (what.early) every.reverse(); put(!error && every.length > cards.length ? every : cards) })
    }
    function away(keys, said) { const gone = new Set(keys), whole = keys.length === cards.length; quit(); if (whole && !done) return load(); cards = cards.filter(c => !gone.has(c.key)); count = Math.max(0, count - keys.length); say(said); soon.restart() }
    function remove(keys) { Account.post("/x/v2/history/toview/v2/dels", { resources: keys.join(",") }, (data, error) => { if (error) return say(error); away(keys, "已删除视频") }) }
    function send(keys, folder, moving) { Account.post("/x/v2/history/toview/" + (moving ? "move" : "copy"), { resources: keys.join(","), tar_media_id: folder }, (data, error) => { if (error) return say(error); if (moving) away(keys, "已移动视频"); else { quit(); say("已复制视频") } }) }
    function wipe() { Account.post("/x/v2/history/toview/clear", { clean_type: 2 }, (data, error) => { if (error) return say(error); say("已清除视频"); load() }) }
    function hungry() { if (!busy && !done && shown && visible && view.contentHeight - view.contentY - view.height < 700) more() }
    function toggle(key) { const c = Object.assign({}, chosen); if (c[key]) delete c[key]; else c[key] = true; chosen = c }
    Timer { id: soon; interval: 0; onTriggered: { if (page.landing) { page.scrollTo(page.landing); if (view.contentY >= page.landing - 1 || page.done) page.landing = 0; else page.more() } page.hungry() } }
    Connections { target: Account; function onSwitched() { page.shown = false; if (page.visible) page.open(page.what) } }
    onVisibleChanged: if (!visible) order.open = false

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "laterView"
        anchors.fill: parent
        contentHeight: Math.max(height, page.top_ + grid.height + 110)
        onContentYChanged: Qt.callLater(page.hungry)
        ShelfGrid { id: grid; x: page.left_; y: page.top_; width: page.inner; cards: page.cards; columns: page.columns; listed: page.listed; gapY: page.listed ? 16 : 50; view: view; base: page.top_; managing: page.managing; chosen: page.chosen; tone: "#ff6699"; prefix: "later-"; onOpen: card => page.start(card, false); onOwner: card => page.space(card.mid); onDrop: card => page.remove([card.key]); onChoose: card => page.toggle(card.key) }
        Label { visible: page.cards.length > 0; anchors.horizontalCenter: parent.horizontalCenter; y: page.top_ + grid.height + 44; height: 20; text: page.wrong ? page.wrong : page.done ? "已经探索到底了～" : "加载中..."; px: 14; color: Theme.text3 }
        Hollow { visible: page.ready && !page.cards.length && !page.guest; x: page.left_; y: page.top_; width: page.inner; empty: !page.wrong; retry: !!page.wrong; text: page.wrong || "这里还什么都没有呢～"; desk: page; onAgain: page.reload() }
        Item { visible: page.guest; x: page.left_; y: page.top_ + 90; width: page.inner; height: 120; Label { width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: "登录发现更多精彩"; px: 16; color: Theme.text2 } WebButton { objectName: "laterLogin"; anchors.horizontalCenter: parent.horizontalCenter; y: 40; width: 120; height: 36; px: 14; text: "立即登录"; onClicked: page.login() } }
        // ---- 标题
        Item {
            z: 2
            x: page.left_; y: 30; width: page.inner; height: 40
            Icon { y: 4; size: 32; name: "watchNext"; color: Theme.text1 }
            Label { id: named; x: 40; height: 40; text: "稍后再看"; px: 28; bold: true; color: Theme.text1 }
            Label { visible: page.count > 0; x: named.x + named.implicitWidth + 4; height: 40; text: "· " + page.count; px: 19; bold: true; color: Theme.text2 }
            Row {
                anchors.right: parent.right; y: 3; height: 34
                GreyButton { objectName: "laterOrder"; space: 4; framed: false; text: page.what.early ? "最早添加" : "最近添加"; arrow: order.open ? -90 : 90; onClicked: order.open = !order.open }
                Item { width: 33; height: 34; Rectangle { x: 16; y: 11; width: .8; height: 12; color: Theme.dark ? "#303034" : "#e3e5e7" } }
                Item { objectName: "laterMode"; width: 32; height: 34; Icon { y: 5; size: 24; name: page.listed ? "tiles" : "rows"; color: mode.hovered ? "#00aeec" : "#9499a0" } HoverHandler { id: mode; cursorShape: Qt.PointingHandCursor } Tap { onTapped: { Prefs.set("laterRows", !page.listed); soon.restart() } } }
            }
            MouseArea { parent: page; z: 3; anchors.fill: parent; visible: order.open; onPressed: order.open = false }
            PopCard {
                id: order
                parent: page; z: 4
                x: page.left_ + page.inner - 165; y: 77 - view.contentY; width: 100; height: 88
                corner: 12; plain: true; small: .96; originY: 0; color: Theme.dark ? "#202023" : "#ffffff"; outline: Theme.dark ? "#36363b" : "#e3e5e7"; shadeBlur: 30; shadeY: 4; shadeColor: "#40000000"
                Repeater { model: [["最近添加", false], ["最早添加", true]]; Item { id: way; required property var modelData; required property int index; objectName: "laterOrder-" + index; y: 4 + index * 40; width: 100; height: 40; Label { anchors.centerIn: parent; text: way.modelData[0]; px: 14; color: hot.hovered ? "#00aeec" : Theme.text2 } HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: { order.open = false; if ((page.what.early === true) !== way.modelData[1]) page.change({ early: way.modelData[1] }) } } } }
            }
        }
    }
    Item {
        id: nav
        readonly property bool stuck: view.contentY > 80
        y: Math.max(0, 80 - view.contentY); width: parent.width; height: page.navH
        Shade { visible: nav.stuck; blur: 12; offset: Qt.vector2d(0, 3); color: "#30000000" }
        Rectangle { visible: nav.stuck; anchors.fill: parent; color: Theme.page }
        MouseArea { anchors.fill: parent; visible: nav.stuck; acceptedButtons: Qt.LeftButton }
        Item {
            visible: !page.managing
            x: page.left_; y: 20; width: page.inner; height: 34
            PickRow { prefix: "laterSeen-"; at: page.what.unseen === true; cell: 100; gap: 8; px: 15; choices: [["全部进度", false], ["未看完", true]]; onPicked: v => page.change({ unseen: v }) }
            Rectangle { x: 232; y: 11; width: .8; height: 12; color: Theme.dark ? "#303034" : "#e3e5e7" }
            GreyButton { objectName: "laterSift"; x: 256; space: 4; least: 101.6; text: "更多筛选"; arrow: page.sifting ? -90 : 90; onClicked: { page.sifting = !page.sifting; if (!page.sifting && (page.what.length || page.what.day)) page.change({ length: 0, day: 0, from: 0, to: 0 }) } }
            Row {
                anchors.right: parent.right; spacing: 12
                SeekBox { id: seek; name: "laterWord"; hint: "搜索稍后再看"; always: page.inner >= 1040; word: page.what.word ?? ""; onSeek: word => page.change({ word: word }) }
                GreyButton { objectName: "laterWipe"; space: 4; icon: "brush"; text: "清除已看完"; slim: seek.wide && !seek.always; onClicked: if (page.cards.length) sure.ask("一键清除已看完视频", "视频清除后将不出现在稍后再看中", () => page.wipe(), "确定") }
                GreyButton { objectName: "laterManage"; space: 4; icon: "checks"; text: "批量管理"; slim: seek.wide && !seek.always; onClicked: if (page.cards.length) page.managing = true }
                GreyButton { objectName: "laterPlay"; space: 4; icon: "playFull"; text: "播放全部"; slim: seek.wide && !seek.always; onClicked: { const first = page.cards.find(c => c.bvid && !c.gone && !c.url); if (first) page.start(first, true) } }
            }
        }
        Item {
            visible: page.managing
            x: page.left_; y: 20; width: page.inner; height: 34
            Tick { objectName: "laterAll"; x: 14; y: 7; text: "全选"; px: 14; gap: 8; ink: Theme.text1; rim: Theme.dark ? "#46464b" : "#c9ccd0"; checked: page.picked > 0 && page.picked === page.cards.length; onToggled: on => { const c = {}; if (on) for (const card of page.cards) c[card.key] = true; page.chosen = c } }
            Label { x: 80; height: 34; text: "已选择" + page.picked + "个视频"; px: 14; color: Theme.text2 }
            Rectangle { x: 190; y: 8; width: 1; height: 18; color: Theme.dark ? "#303034" : "#e3e5e7" }
            Row {
                x: 211; spacing: 8
                opacity: page.picked ? 1 : .5
                GreyButton { objectName: "laterCopy"; space: 4; icon: "copyTo"; text: "复制到"; onClicked: if (page.picked) into.ask("将" + page.picked + "个视频复制至", id => page.send(Object.keys(page.chosen), id, false)); else page.say("请先选择视频") }
                GreyButton { objectName: "laterMove"; space: 4; icon: "folder"; text: "移动到"; onClicked: if (page.picked) into.ask("将" + page.picked + "个视频移动至", id => page.send(Object.keys(page.chosen), id, true)); else page.say("请先选择视频") }
                GreyButton { objectName: "laterDrop"; space: 4; icon: "trash"; text: "删除"; onClicked: if (page.picked) sure.ask("删除选中的视频", "视频删除后将不出现在稍后再看中", () => page.remove(Object.keys(page.chosen)), "确定"); else page.say("请先选择视频") }
            }
            GreyButton { objectName: "laterQuit"; anchors.right: parent.right; text: "退出管理"; onClicked: page.quit() }
        }
        Column {
            visible: page.sifting && !page.managing
            x: page.left_; y: 66; spacing: 12
            PickRow { z: 2; width: page.inner; prefix: "laterDay-"; cell: 100; gap: 8; px: 15; at: page.what.day || 0; choices: [["全部添加", 0], ["今天", 1], ["昨天", 2], ["近一周", 3]]; onPicked: v => page.change({ day: v, from: 0, to: 0 }); DayRange { from: page.what.day === 9 ? page.what.from : 0; to: page.what.day === 9 ? page.what.to : 0; onPicked: (from, to) => page.change({ day: 9, from: from, to: to }) } }
            PickRow { width: page.inner; prefix: "laterLength-"; cell: 100; gap: 8; px: 15; at: page.what.length || 0; choices: [["全部时长", 0], ["10分钟以下", 1], ["10-30分钟", 2], ["30-60分钟", 3], ["60分钟以上", 4]]; onPicked: v => page.change({ length: v }) }
        }
    }
    SureDialog { id: sure; parent: page.sheets; onClosed: page.freed() }
    FolderPick { id: into; parent: page.sheets; onSay: text => page.say(text); onClosed: page.freed() }
}
