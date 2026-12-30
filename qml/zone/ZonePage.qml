import QtQuick
import BiliSpace
import BiliSpace.Core

// 分区页：上面各个分区，下面一张轮播大图和这个分区的推荐，一直往下加
Item {
    id: page
    // { id }，id 是分区编号；hot 是热门，rank 是排行榜
    property var what: ({})
    readonly property var zones: [["热门", "hot"], ["排行榜", "rank"], ["动画", 1005], ["游戏", 1008], ["鬼畜", 1007], ["音乐", 1003], ["舞蹈", 1004], ["影视", 1001], ["娱乐", 1002], ["知识", 1010], ["科技数码", 1012], ["资讯", 1009], ["美食", 1020], ["小剧场", 1021], ["汽车", 1013], ["时尚美妆", 1014], ["体育运动", 1018], ["动物", 1024], ["vlog", 1029], ["绘画", 1006], ["人工智能", 1011], ["家装房产", 1015], ["户外潮流", 1016], ["健身", 1017], ["手工", 1019], ["旅游出行", 1022], ["三农", 1023], ["亲子", 1025], ["健康", 1026], ["情感", 1027], ["生活兴趣", 1030], ["生活经验", 1031]]
    readonly property var id_: what.id ?? 1005
    readonly property string title: zones.find(z => z[1] === id_)?.[0] ?? "分区"
    readonly property bool special: id_ === "hot" || id_ === "rank"
    property var films: []
    property var banner: []
    property int next: 1
    property bool busy: false
    property bool done: false
    property bool ready: false
    property bool shown: false
    property string wrong: ""
    property string rule: ""
    property int turn: 0
    property real landing: 0
    property var laters: ({})
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal channel(string name)
    signal say(string text)
    signal login
    readonly property var self: page
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property real edge: Math.max(20, Math.min(48, width * .03)) + (width >= 1560 ? 140 : width >= 1140 ? 60 : 0)
    readonly property real inner: width - edge * 2
    Steady { id: count_; fair: page.width <= 800 ? 2 : page.width <= 1100 ? 3 : Math.max(4, Math.min(8, Math.floor(page.width / 280))) }
    readonly property int columns: count_.value
    readonly property real cell: (inner - (columns - 1) * 16) / columns
    readonly property real rowH: cell * 9 / 16 + 94
    // 大图占两格宽、一行高，前几张卡片排在它右边
    readonly property bool wide: banner.length > 0 && columns >= 3 && (films.length > 0 || !ready)
    readonly property int beside: wide ? columns - 2 : 0

    function open(next_, y) {
        const same = shown && JSON.stringify(next_ ?? {}) === JSON.stringify(what)
        if (same && (films.length || busy) && y !== undefined) return
        what = next_ ?? {}
        landing = y || 0
        shown = true
        load()
        view.contentY = view.goal = 0
    }
    function reload() { load(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function load() {
        const now = ++turn
        films = []; banner = []; next = 1; busy = done = ready = false; wrong = rule = ""
        if (!special) Account.get("/x/web-show/region/banner", { region_id: id_ }, (data, error) => { if (now === turn && !error) banner = Array.from(data?.region_banner_list ?? []).map(b => ({ title: b.title, sub: b.sub_title ?? "", cover: b.image, url: b.url })) })
        more()
    }
    function make(v) { const card = Words.film(Object.assign({}, v, { owner: v.owner ?? v.author, pic: v.pic ?? v.cover })); if (card.bvid) card.reason = v.rcmd_reason?.content || v.rec_reason || ""; return card }
    function more() {
        if (busy || done) return
        const now = turn, path = id_ === "hot" ? "/x/web-interface/popular" : id_ === "rank" ? "/x/web-interface/ranking/v2" : "/x/web-interface/region/feed/rcmd"
        const ask = id_ === "hot" ? { ps: 20, pn: next } : id_ === "rank" ? { rid: 0, type: "all" } : { display_id: next, request_cnt: 15, from_region: id_, device: "web", plat: 30, web_location: "333.40138" }
        busy = true
        Account.get(path, ask, (data, error) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { wrong = error; done = true; return }
            const have = new Set(films.map(f => f.bvid)), got = Array.from(data?.archives ?? data?.list ?? []).map(make).filter(c => c.bvid && !have.has(c.bvid) && have.add(c.bvid))
            films = films.concat(got)
            next++
            rule = data?.note ?? ""
            // 排行榜一次给全；分区连着两次没有新的就算到底了
            done = id_ === "rank" || data?.no_more === true || !got.length
            soon.restart()
        })
    }
    function keep(card) {
        if (!Account.signedIn) return login()
        const on = !laters[card.bvid]
        Account.post(on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", { aid: card.aid }, (data, error) => { if (error) return say(error); laters = Object.assign({}, laters, { [card.bvid]: on }); say(on ? "已添加至稍后再看" : "已从稍后再看列表中移除") })
    }
    function hungry() { if (shown && visible && ready && !busy && !done && view.contentHeight - view.contentY - view.height < Math.max(700, height * 1.4)) more() }
    Timer { id: soon; interval: 0; onTriggered: { if (page.landing) { page.scrollTo(page.landing); if (view.contentY >= page.landing - 1 || page.done) page.landing = 0; else return page.more() } page.hungry() } }
    onVisibleChanged: Qt.callLater(hungry)

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "zoneView"
        anchors.fill: parent
        contentHeight: Math.max(height, wall.y + wall.height + 90)
        onContentYChanged: Qt.callLater(page.hungry)
        Flow {
            id: tabs
            x: page.edge; y: 24; width: page.inner; spacing: 8
            Repeater {
                model: page.zones
                Item {
                    id: tab
                    required property var modelData
                    readonly property bool on: page.id_ === modelData[1]
                    objectName: "zone-" + modelData[1]
                    width: Math.max(76, word.implicitWidth + 24); height: 32
                    Plate { anchors.fill: parent; radius: 6; plain: true; color: tab.on ? (Theme.dark ? "#2900aeec" : "#1f00aeec") : hot.hovered ? Theme.edge : Theme.bone; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
                    Label { id: word; anchors.centerIn: parent; text: tab.modelData[0]; px: 14; color: tab.on ? "#00aeec" : Theme.text2 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: if (!tab.on) page.go({ id: tab.modelData[1] }) }
                }
            }
        }
        Label { id: caption; x: page.edge; y: tabs.y + tabs.height + 26; height: 36; text: page.title; px: 26; bold: true; color: Theme.text1 }
        Label { visible: !!page.rule; x: page.edge + caption.implicitWidth + 16; y: caption.y + 6; height: 28; text: page.rule; px: 13; color: Theme.text3 }
        // ---- 轮播大图
        Item {
            id: show
            property int at: 0
            readonly property var card: page.banner[at % Math.max(1, page.banner.length)] ?? null
            objectName: "zoneBanner"
            visible: page.wide
            x: page.edge; y: caption.y + 56; width: page.cell * 2 + 16; height: page.rowH - 24
            Plate { anchors.fill: parent; radius: 8; plain: true; color: "#2f3134" }
            Repeater {
                model: page.banner
                Picture { required property var modelData; required property int index; width: show.width; height: show.height; radius: 8; plain: true; address: modelData.cover; opacity: index === show.at ? 1 : 0; visible: opacity > 0; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 420 } } }
            }
            Plate { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 90; topLeft: 0; topRight: 0; bottomLeft: 8; bottomRight: 8; plain: true; fading: true; color: "#b3000000" }
            Label { x: 18; anchors { bottom: parent.bottom; bottomMargin: 34 } width: parent.width - 130; height: 26; elide: Text.ElideRight; raw: true; text: show.card?.title ?? ""; px: 17; bold: true; color: "white" }
            Row { x: 18; anchors { bottom: parent.bottom; bottomMargin: 16 } spacing: 8; Repeater { model: page.banner.length; Rectangle { required property int index; width: index === show.at ? 14 : 8; height: 8; radius: 4; color: index === show.at ? "white" : "#66ffffff"; antialiasing: true; Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 200 } } } } }
            HoverHandler { id: still; cursorShape: Qt.PointingHandCursor }
            Timer { interval: 5000; repeat: true; running: page.visible && page.wide && page.banner.length > 1 && !still.hovered; onTriggered: show.at = (show.at + 1) % page.banner.length }
            Tap { onTapped: if (!keys.hovered) page.web(show.card.url) }
            Row {
                id: keys
                readonly property bool hovered: pad.hovered
                visible: page.banner.length > 1
                anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 18 } spacing: 10
                HoverHandler { id: pad }
                Repeater {
                    model: [-1, 1]
                    Item { id: key; required property int modelData; objectName: "zoneTurn" + (modelData > 0 ? "Next" : "Prev"); width: 32; height: 32; Plate { anchors.fill: parent; radius: 8; plain: true; color: over.hovered ? "#4dffffff" : "#26ffffff" } Icon { anchors.centerIn: parent; size: 16; name: "right"; rotation: key.modelData > 0 ? 0 : 180; color: "white" } HoverHandler { id: over } Tap { onTapped: show.at = (show.at + key.modelData + page.banner.length) % page.banner.length } }
                }
            }
        }
        // 大图右边的几张
        Repeater {
            model: page.films.slice(0, page.beside)
            FilmCard {
                required property var modelData
                required property int index
                readonly property int n: page.columns - 2
                objectName: "film-" + index
                x: page.edge + (2 + index % n) * (page.cell + 16); y: caption.y + 56 + Math.floor(index / n) * page.rowH; width: page.cell
                card: modelData; named: true; note: modelData.date; later: !!page.laters[modelData.bvid]
                onPlay: page.play(modelData)
                onOwner: page.space(modelData.mid)
                onKeep: page.keep(modelData)
            }
        }
        Endless {
            id: wall
            x: page.edge; y: caption.y + 56 + (page.wide ? page.rowH : 0); width: page.inner
            view: view; gap: 16; columns: page.columns; rowH: page.rowH
            count: Math.max(0, page.films.length - page.beside)
            cell: FilmCard {
                readonly property int at: (parent?.at ?? 0) + page.beside
                objectName: "film-" + at
                card: page.films[at] ?? ({}); named: true; note: card.date ?? ""; later: !!page.laters[card.bvid]
                onPlay: page.play(card)
                onOwner: page.space(card.mid)
                onKeep: page.keep(card)
                Label { visible: page.id_ === "rank"; x: 8; y: 4; text: parent.at + 1; px: 30; bold: true; italic: true; shadow: true; color: parent.at < 3 ? "#ff6699" : "white" }
            }
        }
        // ---- 骨架、出错、到底
        Repeater { model: page.ready ? 0 : page.columns * 3; Item { required property int index; x: page.edge + index % page.columns * (page.cell + 16); y: caption.y + 56 + Math.floor(index / page.columns) * page.rowH; width: page.cell; Plate { width: parent.width; height: width * 9 / 16; radius: 6; plain: true; color: Theme.bone } Plate { y: parent.width * 9 / 16 + 10; width: parent.width * .9; height: 18; radius: 4; plain: true; color: Theme.bone } } }
        Hollow { visible: page.ready && !page.films.length; x: page.edge; y: caption.y + 40; width: page.inner; empty: !page.wrong; retry: !!page.wrong; text: page.wrong || "这里还什么都没有呢～"; desk: page.self; onAgain: page.reload() }
        Label { visible: page.films.length > 0; anchors.horizontalCenter: parent.horizontalCenter; y: wall.y + wall.height + 20; height: 24; text: page.wrong || (page.done ? "已经探索到底了～" : "加载中..."); px: 14; color: Theme.text3 }
    }
}
