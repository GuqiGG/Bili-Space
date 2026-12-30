import QtQuick
import BiliSpace
import BiliSpace.Core

// 番剧、国创、电影、纪录片、综艺、电视剧的频道页。网页新版只有番剧和国创是这个样子，电影那几个还是老样式，
// 窄窗口里会被切掉一截，所以六个都用新样式
Item {
    id: page
    // name（anime guochuang movie documentary variety tv）、part（空是首页，index 索引，week 时间表），索引的筛选也放在这里
    property var what: ({})
    readonly property string name: what.name ?? "anime"
    readonly property string part: what.part ?? ""
    readonly property var kinds: [["home", "首页", "house"], ["anime", "番剧", "kindTv", 1], ["guochuang", "国创", "kindFruit", 4], ["movie", "电影", "kindFilm", 2], ["documentary", "纪录片", "kindLens", 3], ["variety", "综艺", "kindMic", 7], ["tv", "电视剧", "tvFull", 5]]
    readonly property var kind: kinds.find(k => k[0] === name) ?? kinds[1]
    readonly property bool drawn: name === "anime" || name === "guochuang"
    property var banner: []
    property var pills: []
    // [{ kind: "land" | "tall" | "rank" | "hot" | "wide" | "grid", title, cards, tabs, link }]
    property var blocks: []
    property var extra: null
    // 正在放预览的是哪几集，测试用
    property var teasing: []
    // 时间表：days 是前后各六天，week 是最近更新加这一周
    property var days: []
    property var week: []
    property var feed: []
    property int cursor: 0
    property bool busy: false
    property bool done: false
    property bool ready: false
    property string wrong: ""
    property bool shown: false
    property int turn: 0
    property real landing: 0
    // 这次打开以后追了、取消了哪些
    property var follows: ({})
    signal go(var next)
    signal play(var card)
    signal web(string url)
    signal say(string text)
    signal login
    signal home
    signal freed
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property bool slim: width < 1000
    readonly property real from: slim ? 84 : 172
    readonly property real inner: Math.min(1760, width - from - 28)

    // ---- 各处的接口写法不一样，统一成一种卡片
    function link(url) { return !url ? "" : url.startsWith("//") ? "https:" + url : url }
    function make(v) {
        const rating = String(v.rating ?? "").replace("分", ""), count = v.rating_count ?? 0
        return {
            sid: v.season_id ? String(v.season_id) : "", title: v.title || v.play_title || "", sub: v.sub_title || v.new_ep?.index_show || "", line: v.play_title || v.sub_title || "",
            cover: v.cover ?? "", big: v.big_cover || v.hover?.img || v.new_ep?.cover || v.cover || "", score: rating && rating !== "0" ? rating : "", voters: count ? Words.amount(count) : "",
            about: v.evaluate || v.brief || "", styles: Array.from(v.hover?.text ?? []), url: link(v.link || v.url), clip: v.inline?.ep_id ? { ep: String(v.inline.ep_id), from: v.inline.start_time || 0, to: v.inline.end_time || 0 } : null, badge: "", follow: !!v.user_status?.follow
        }
    }
    function episode(e, day) {
        const two = n => String(n).padStart(2, "0"), d = new Date((e.pub_ts ?? 0) * 1000)
        return { sid: String(e.season_id), title: e.title, sub: e.published ? "更新至" + e.pub_index : "即将更新 " + e.pub_index, late: e.delay ? (e.delay_index || "本周") + " " + (e.delay_reason || "停更") : "", cover: e.cover, square: e.square_cover || e.cover, big: e.ep_cover || e.cover, score: e.rating ?? "", fans: e.follows ?? "",
            clock: e.pub_time ?? "", time: "周" + "日一二三四五六"[d.getDay()] + " " + two(d.getHours()) + ":" + two(d.getMinutes()), out: !!e.published, url: "" }
    }
    // 点卡片：作品在软件里打开，活动页交给浏览器
    function enter(card) {
        if (!card) return
        const direct = card.url?.match(/bangumi\/play\/(ep|ss)(\d+)/)
        if (card.sid) play(Object.assign({ title: card.title, cover: card.cover }, direct?.[1] === "ep" ? { ep: direct[2] } : { ss: card.sid }))
        else if (card.url) web(card.url)
    }
    function follow(sid) {
        if (!Account.signedIn) return login()
        const on = !follows[sid]
        Account.post("/pgc/web/follow/" + (on ? "add" : "del"), { season_id: sid }, (data, error) => {
            if (error) return say(error)
            follows = Object.assign({}, follows, { [sid]: on })
            say(data?.toast || (on ? "追" + (drawn ? "番" : "剧") + "成功" : "已取消追" + (drawn ? "番" : "剧")))
        })
    }

    function open(next, y) {
        const before = name, same = shown && y !== undefined && JSON.stringify(next ?? {}) === JSON.stringify(what)
        if (same && ready) return
        const moved = !shown || (next?.name ?? "anime") !== before
        what = next ?? {}
        landing = y || 0
        shown = true
        if (part === "index") { ready = true; view.contentY = view.goal = 0; list.open(); return }
        if (moved || !banner.length && !blocks.length && !busy) load()
        else ready = true
        view.contentY = view.goal = landing
    }
    function reload() { if (part === "index") list.load(); else load(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function tag(cards) { for (const c of cards) if (c.follow && follows[c.sid] === undefined) follows = Object.assign({}, follows, { [c.sid]: true }); return cards }
    function load() {
        const now = ++turn, type = kind[3], title = kind[1]
        banner = []; pills = []; blocks = []; days = []; week = []; feed = []; cursor = 0; done = false; busy = true; ready = false; wrong = ""
        const path = drawn ? "/pgc/page/web/v3" : "/pgc/page/web/v2", ask = drawn ? { name: name, abtest_key: "ogv_channel_page_26_9", abtest_result: 1 } : { name: name }
        Account.get(path, ask, (data, error) => {
            if (now !== turn) return
            busy = false; ready = true
            const modules = Array.from(data?.modules ?? [])
            if (error || !modules.length) { wrong = error || "加载失败，请稍后重试"; return }
            const out = []
            for (const m of modules) {
                const items = Array.from(m.items ?? []), style = m.style ?? ""
                if (style.startsWith("web_banner")) banner = tag(items.map(make))
                else if (style.startsWith("web_index")) pills = chips(items)
                else if (style.startsWith("web_rank")) out.push(rank(items.map(make), drawn ? "热门排行榜" : m.title))
                else if (style.startsWith("web_hot")) out.push({ kind: drawn ? "hot" : "land", title: drawn ? m.title : "热门推荐", cards: tag(items.map(make)) })
                else if (style === "web_operation_v") out.push({ kind: "tall", title: m.title, cards: items.map(make) })
                else if (style === "web_archive") out.push({ kind: "land", title: "相关推荐", cards: items.map(v => Object.assign(make(v), { sub: v.upper?.up_name ?? "", sid: "" })) })
                else if (style === "web_column" || style === "web_producer" || style.startsWith("web_operation_h")) out.push({ kind: "wide", title: style === "web_producer" ? m.title : "", cards: items.map(make) })
                else if (style.startsWith("web_feed")) { const first = items[0]?.sub_items ? [].concat(...items.map(i => Array.from(i.sub_items))) : items; feed = unique(first.map(make)); cursor = 29; done = !drawn }
            }
            blocks = out
            soon.restart()
        })
        // 临时加的一栏，比如「限时免费」。平时是空的
        extra = null
        if (drawn && name !== "guochuang") Account.get("/pgc/page/web/special/supply", { name: name }, (data, error) => {
            const m = data?.modules?.[0], cards = Array.from(m?.items ?? []).map(make)
            if (now === turn && cards.length) extra = { kind: "land", title: m.title || "限时免费", cards: tag(cards) }
        })
        // 正在热播：排行榜接口里带横版封面的那份
        const top = (list, error) => {
            if (now !== turn || error) return
            const cards = Array.from(list ?? []).slice(0, 20).map(v => Object.assign(make(v), { cover: v.ss_horizontal_cover || v.new_ep?.cover || v.cover, score: "" }))
            if (cards.length) blocks = [{ kind: "land", title: "正在热播", cards: cards }].concat(blocks.filter(b => b.title !== "正在热播"))
            hotlist = cards
        }
        hotlist = []
        if (name === "anime") Account.get("/pgc/web/rank/list", { day: 3, season_type: 1 }, (data, error) => top(data?.list, error))
        else if (name === "guochuang") Account.get("/pgc/season/rank/web/list", { day: 3, season_type: 4 }, (data, error) => top(data?.list, error))
        if (drawn) Account.get("/pgc/web/timeline/v2", { season_type: type, before: 6, after: 6 }, (data, error) => {
            if (now !== turn || error) return
            const names = ["", "周一", "周二", "周三", "周四", "周五", "周六", "周日"]
            const line = Array.from(data?.timeline ?? []).map(d => ({ name: d.is_today ? "今天" : names[d.day_of_week], week: names[d.day_of_week], date: d.date, today: !!d.is_today, cards: tag(Array.from(d.episodes ?? []).map(episode)) }))
            days = line
            const today = Math.max(0, line.findIndex(d => d.today)), monday = today - names.indexOf(line[today]?.week ?? "周一") + 1
            week = [{ name: "最近更新", cards: Array.from(data?.latest ?? []).map(episode) }].concat(line.length > 8 ? line.slice(Math.max(0, monday), monday + 7) : line)
        })
    }
    property var hotlist: []
    onBlocksChanged: if (hotlist.length && blocks.length && blocks[0].title !== "正在热播") blocks = [{ kind: "land", title: "正在热播", cards: hotlist }].concat(blocks)
    function unique(cards) { const have = new Set(); return cards.filter(c => c.sid && !have.has(c.sid) && have.add(c.sid)) }
    // 排行榜按题材分几栏，最多的排前面
    function rank(cards, title) {
        const count = {}
        for (const c of cards) for (const s of c.styles) if (!/\d|话|集|期|分$|更新/.test(s)) count[s] = (count[s] ?? 0) + 1
        const names = Object.keys(count).filter(s => count[s] >= 4).sort((a, b) => count[b] - count[a]).slice(0, slim ? 5 : 9)
        return { kind: "rank", title: title, cards: cards, tabs: cards.length > 12 ? [kind[1]].concat(names) : [] }
    }
    // 索引那排圆角按钮：前面几种排序，后面是题材
    function chips(items) {
        const out = [{ name: "全部" + kind[1], to: {} }], short_ = { "追番人数": "最多追番", "更新时间": "最新更新", "播放数量": "最多播放", "最高评分": "最高评分", "上映时间": "最新上映" }
        for (const group of items) {
            const values = Array.from(group.values ?? [])
            if (!["order", "style_id"].includes(group.field)) continue
            for (const v of values) out.push({ name: group.field === "order" ? short_[v.name] ?? v.name : v.name, to: group.field === "order" ? { order: String((v.url?.match(/order=(\d+)/) ?? [])[1] ?? v.keyword) } : { style_id: String((v.url?.match(/style_id=(-?\d+)/) ?? [])[1] ?? v.keyword) } })
        }
        return out
    }
    function more() {
        if (busy || done || !drawn || part) return
        const now = turn
        busy = true
        Account.get("/pgc/page/web/v3/feed", { name: name, coursor: cursor }, (data, error) => {
            if (now !== turn) return
            busy = false
            if (error) { done = true; return }
            const items = Array.from(data?.items ?? []), next = [].concat(...items.map(i => i.sub_items ? Array.from(i.sub_items) : [i])).map(make), before = feed.length
            feed = unique(feed.concat(next))
            cursor = data?.coursor ?? 0
            done = !data?.has_next || feed.length === before
            soon.restart()
        })
    }
    function hungry() { if (shown && visible && !part && ready && view.contentHeight - view.contentY - view.height < 900) more() }
    Timer { id: soon; interval: 0; onTriggered: { if (page.landing) { page.scrollTo(page.landing); page.landing = 0 } page.hungry() } }
    Connections { target: Account; function onSwitched() { page.follows = ({}); page.shown = false; if (page.visible) page.open(page.what) } }

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "channelView"
        anchors.fill: parent
        contentHeight: Math.max(height, page.part === "index" ? 124 + list.height : page.part === "week" ? 124 + table.height : body.y + body.height + 80)
        onContentYChanged: Qt.callLater(page.hungry)
        ShowBanner { id: top; objectName: "channelBanner"; visible: !page.part && page.banner.length > 0; width: page.width; cards: page.part ? [] : page.banner; desk: page; from: page.from; to: page.from + page.inner }
        // ---- 首页
        Column {
            id: body
            visible: !page.part
            x: page.from; y: top.visible ? top.height + 4 : 40; width: page.inner; spacing: 32
            Flow {
                width: parent.width; height: 40; clip: true; spacing: 8
                visible: page.pills.length > 1
                Repeater {
                    model: page.drawn ? [{ name: "新番时间表", part: "week" }].concat(page.pills) : page.pills
                    Item {
                        id: pill
                        required property var modelData
                        objectName: "pill-" + modelData.name
                        width: word.implicitWidth + 32; height: 40
                        Plate { anchors.fill: parent; radius: 20; plain: true; color: Theme.dark ? (over.hovered ? "#29ffffff" : "#14ffffff") : (over.hovered ? "#1f000000" : "#0f000000"); Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
                        Label { id: word; anchors.centerIn: parent; text: pill.modelData.name; px: 14; bold: true; color: Theme.text1 }
                        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: page.go(pill.modelData.part ? { name: page.name, part: "week" } : Object.assign({ name: page.name, part: "index" }, pill.modelData.to)) }
                    }
                }
            }
            Repeater {
                model: { if (!page.ready) return []; const first = page.blocks.filter(b => b.title === "正在热播"), rest = page.blocks.filter(b => b.title !== "正在热播"); return first.concat(page.week.length ? [{ kind: "week", title: "新番时间表" }] : [], page.extra ? [page.extra] : [], rest) }
                Item {
                    id: block
                    required property var modelData
                    required property int index
                    property int tab: 0
                    readonly property var tabs: modelData.kind === "week" ? page.week.map(d => d.name) : modelData.tabs ?? []
                    readonly property var cards: modelData.kind === "rank" && tab > 0 ? modelData.cards.filter(c => c.styles.includes(tabs[tab])) : modelData.cards ?? []
                    objectName: "block-" + index
                    width: body.width; height: (title.visible ? 50 : 0) + inside.height
                    Row {
                        id: title
                        visible: !!block.modelData.title
                        height: 34; spacing: 26
                        Label { height: 34; raw: true; text: block.modelData.title; px: 20; bold: true; color: Theme.text1 }
                        Row {
                            spacing: 22; height: 34
                            Repeater {
                                model: block.tabs
                                Item {
                                    id: tag
                                    required property string modelData
                                    required property int index
                                    readonly property bool on: index === block.tab
                                    objectName: "tab-" + block.index + "-" + index
                                    width: word_.implicitWidth; height: 34
                                    Label { id: word_; height: 34; text: tag.modelData; px: 16; bold: tag.on; color: tag.on || near.hovered ? Theme.text1 : Theme.text3 }
                                    Rectangle { visible: tag.on; anchors.horizontalCenter: parent.horizontalCenter; y: 31; width: 14; height: 3; radius: 1.5; color: "#d44e7d" }
                                    HoverHandler { id: near; cursorShape: Qt.PointingHandCursor }
                                    Tap { onTapped: block.tab = tag.index }
                                }
                            }
                        }
                    }
                    Item {
                        visible: block.modelData.kind === "rank" || block.modelData.kind === "week"
                        objectName: "all-" + block.modelData.kind
                        anchors.right: parent.right; width: all.implicitWidth + 18; height: 34
                        Label { id: all; height: 34; text: "查看全部"; px: 14; color: whole.hovered ? "#00aeec" : Theme.text3 }
                        Icon { x: all.implicitWidth + 4; y: 11; size: 12; name: "right"; color: whole.hovered ? "#00aeec" : Theme.text3 }
                        HoverHandler { id: whole; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: page.go(block.modelData.kind === "week" ? { name: page.name, part: "week" } : { name: page.name, part: "index", order: "2" }) }
                    }
                    Loader {
                        id: inside
                        y: title.visible ? 50 : 0; width: parent.width
                        sourceComponent: ({ hot: hot, week: weekly, wide: wide })[block.modelData.kind] ?? rail
                        Component { id: rail; ShowRail { cards: block.cards; tall: block.modelData.kind === "tall" || block.modelData.kind === "rank"; ranked: block.modelData.kind === "rank"; desk: page.self; tag: "rail" + block.index } }
                        Component { id: hot; HotStage { cards: block.cards; desk: page.self } }
                        Component { id: weekly; WeekRail { days: page.week; day: block.tab; desk: page.self } }
                        Component { id: wide; Row {
                            spacing: 20
                            Repeater {
                                model: block.cards.slice(0, 4)
                                Item {
                                    id: strip
                                    required property var modelData
                                    readonly property int n: Math.min(4, block.cards.length)
                                    width: (body.width - 20 * (n - 1)) / n; height: 100
                                    Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#202023" : "#ffffff" }
                                    Picture { width: strip.modelData.title ? 100 : parent.width; height: 100; radius: 8; plain: true; address: strip.modelData.cover; zoom: touch.hovered ? 1.04 : 1 }
                                    Label { x: 114; y: 28; width: parent.width - 126; height: 22; elide: Text.ElideRight; raw: true; text: strip.modelData.title; px: 16; bold: true; color: Theme.text1 }
                                    Label { x: 114; y: 54; width: parent.width - 126; height: 18; elide: Text.ElideRight; text: strip.modelData.sub; px: 13; color: Theme.text3 }
                                    HoverHandler { id: touch; cursorShape: Qt.PointingHandCursor }
                                    Tap { onTapped: page.enter(strip.modelData) }
                                }
                            }
                        } }
                    }
                }
            }
            // ---- 猜你喜欢：一直往下加
            Item {
                id: likes
                visible: page.feed.length > 0
                readonly property int columns: Math.max(3, Math.round((width + 20) / 173))
                width: parent.width; height: 50 + grid.height
                Label { height: 34; text: page.drawn ? "猜你喜欢" : "更多推荐"; px: 20; bold: true; color: Theme.text1 }
                Endless {
                    id: grid
                    y: 50; width: parent.width; view: view; count: page.feed.length; columns: likes.columns; rowH: cellW * 4 / 3 + 84
                    cell: ShowTile { readonly property int at: parent?.at ?? 0; objectName: "feed-" + at; card: page.feed[at] ?? ({}); tall: true; desk: page.self }
                }
            }
            Label { visible: page.ready && page.feed.length > 0; width: parent.width; height: 24; horizontalAlignment: Text.AlignHCenter; text: page.done ? page.drawn ? "已经探索到底了～" : "想看更多，点上面的「全部" + page.kind[1] + "」" : "加载中..."; px: 14; color: Theme.text3 }
        }
        // ---- 时间表和索引共用的标题
        Row {
            visible: !!page.part
            x: page.from; y: 40; height: 40; spacing: 28
            Label { height: 40; text: page.kind[1]; px: 26; bold: true; color: Theme.text1 }
            Repeater {
                model: [["", "频道首页"]].concat(page.drawn ? [["week", "新番时间表"]] : [], [["index", "索引"]])
                Item {
                    id: way
                    required property var modelData
                    readonly property bool on: page.part === modelData[0]
                    objectName: "part-" + (modelData[0] || "home")
                    width: say_.implicitWidth; height: 40
                    Label { id: say_; y: 4; height: 34; text: way.modelData[1]; px: 16; bold: way.on; color: way.on || hint.hovered ? Theme.text1 : Theme.text3 }
                    Rectangle { visible: way.on; anchors.horizontalCenter: parent.horizontalCenter; y: 37; width: 16; height: 3; radius: 1.5; color: "#d44e7d" }
                    HoverHandler { id: hint; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: if (!way.on) page.go(Object.assign({ name: page.name }, way.modelData[0] ? { part: way.modelData[0] } : {})) }
                }
            }
        }
        IndexPart { id: list; visible: page.part === "index"; x: page.from; y: 108; width: page.inner; desk: page.self; kind: page.kind[3] ?? 1 }
        WeekPart { id: table; visible: page.part === "week"; x: page.from; y: 108; width: page.inner; desk: page.self; days: page.days; onDaysChanged: day = Math.max(0, days.findIndex(d => d.today)) }
        // ---- 加载中的骨架、出错
        Item {
            visible: !page.ready && !page.part
            anchors.fill: parent
            Rectangle { width: parent.width; height: top.height; color: Theme.bone; opacity: .5 }
            Repeater { model: 5; Plate { required property int index; x: page.from + index * (page.inner + 20) / 5; y: 420; width: (page.inner + 20) / 5 - 20; height: width * 105 / 188; radius: 8; plain: true; color: Theme.bone } }
        }
        Hollow { visible: page.ready && !!page.wrong && page.part !== "index"; x: page.from; y: 60; width: page.inner; empty: false; retry: true; text: page.wrong; desk: page.self; onAgain: page.reload() }
    }
    readonly property var self: page
    // ---- 左边的频道，不跟着滚
    Column {
        x: 12; y: 32; spacing: 14
        Repeater {
            model: page.kinds
            Item {
                id: entry
                required property var modelData
                readonly property bool on: page.name === modelData[0]
                objectName: "side-" + modelData[0]
                width: page.slim ? 48 : 116; height: 42
                Plate { anchors.fill: parent; radius: 21; plain: true; color: entry.on ? (Theme.dark ? "#1fffffff" : "#14000000") : touch.hovered ? (Theme.dark ? "#14ffffff" : "#0a000000") : "transparent"; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
                Icon { x: page.slim ? 14 : 22; y: 11; size: 20; name: entry.modelData[2]; color: entry.on ? Theme.text1 : Theme.text2 }
                Label { visible: !page.slim; x: 50; height: 42; text: entry.modelData[1]; px: 16; bold: entry.on; color: entry.on ? Theme.text1 : Theme.text2 }
                HoverHandler { id: touch; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: if (entry.modelData[0] === "home") page.home(); else if (!entry.on || page.part) page.go({ name: entry.modelData[0] }) }
            }
        }
    }
}
