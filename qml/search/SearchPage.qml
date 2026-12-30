import QtQuick
import BiliSpace
import BiliSpace.Core

// 搜索结果。排版、文案照 search.bilibili.com；广告不要，也不给它留空位
Item {
    id: page
    // 现在搜的是什么：term、tab、order、duration、days、from、to、zone、kind、page、step
    property var what: ({ term: "", tab: "all" })
    property var got: ({})
    // 各标签有多少条。只有综合接口会给，同一个词一直留着
    property var counts: ({})
    property string counted
    property bool loading: false
    property bool slow: false
    property string problem: ""
    property bool gate: false
    property int ticket: 0
    property real landing: 0
    property var follows: ({})
    property var laters: ({})
    readonly property string tab: what.tab || "all"
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    // 换一种条件：主窗口记一步历史再叫 open
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login

    readonly property real pad: (width < 1100 ? 56 : width < 1700 ? 64 : 96) + Math.max(0, (width - 2200) / 2)
    readonly property real inner: width - pad * 2
    readonly property int columns: width < 1100 ? 4 : width < 1700 ? 5 : width < 2200 ? 6 : 7
    readonly property real cell: (inner - (columns - 1) * 16) / columns
    // 用户、主播：宽窗口三列
    readonly property int peopleColumns: width < 1700 ? 2 : 3
    readonly property var cards: got.list ?? []
    readonly property bool films: tab === "all" || tab === "video"
    readonly property bool grid: films || tab === "live"
    // 每页只留六行，藏掉的归下一页，和网页一样
    readonly property int step: grid ? what.step || Math.min(columns * 6, Math.max(1, cards.length)) : tab === "article" ? 20 : tab === "user" ? 36 : 12
    readonly property var shown: grid ? cards.slice(0, step) : cards
    readonly property int turn: what.page || 1
    readonly property int pages: Math.min(Math.ceil((got.total ?? 0) / Math.max(1, step)), grid ? 50 : got.pages ?? 1)
    readonly property bool empty: !loading && !problem && !gate && !cards.length && !(got.people ?? []).length && !(got.media ?? []).length && !(got.cards ?? []).length && !got.user

    function change(more) {
        const next = Object.assign({}, what, more)
        if (!("page" in more)) { delete next.page; delete next.step }
        go(next)
    }
    function visit(name) { if (name !== tab || turn > 1 || sorted) go({ term: what.term, tab: name }) }
    readonly property bool sorted: !!(what.order || what.duration || what.days || what.zone || what.kind)
    function open(next, y) {
        // 从视频退回来，东西还在，不用重新来
        if (!loading && !problem && !gate && got.total !== undefined && JSON.stringify(next) === JSON.stringify(what)) return
        const fresh = next.term !== what.term
        if (fresh || (next.tab || "all") !== tab) more.open = !!(next.duration || next.days || next.zone)
        what = next
        landing = y || 0
        if (counted !== next.term) { counts = ({}); counted = next.term }
        reload()
    }
    function reload() {
        days.shut()
        loading = true; slow = false; problem = ""; gate = false
        got = ({})
        view.contentY = 0; view.goal = 0
        waiting.restart()
        ticket = Search.look(Object.assign({ offset: (turn - 1) * (what.step || 0) }, what, { order: what.order || (tab === "live" ? "online" : "") }))
    }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function toTop() { view.glide(0, 420) }
    // 结果来得快就不闪骨架
    Timer { id: waiting; interval: 120; onTriggered: page.slow = page.loading }
    Connections {
        target: Search
        function onFound(ticket, data, problem) {
            if (ticket !== page.ticket) return
            waiting.stop()
            page.loading = false; page.slow = false
            page.gate = data.gate === true
            page.problem = problem
            if (problem || page.gate) return
            page.got = data
            if (data.counts) page.counts = data.counts
            page.askFollows()
            if (page.landing) Qt.callLater(() => { view.fit(); view.contentY = view.goal = Math.min(page.landing, Math.max(0, view.contentHeight - view.height)); page.landing = 0 })
        }
    }
    Connections { target: Account; function onSwitched() { page.follows = ({}); page.laters = ({}); if (page.visible && page.what.term) page.reload() } }

    // ---- 关注、稍后再看
    function people() { return [got.user].concat(got.people ?? [], tab === "user" ? cards : []).filter(p => p).map(p => p.mid) }
    function askFollows() {
        const mids = people().filter(mid => !(mid in follows))
        if (!Account.signedIn || !mids.length) return
        Account.get("/x/relation/relations", { fids: mids.join(",") }, (found, error) => {
            if (error) return
            const next = Object.assign({}, follows)
            for (const mid of mids) { const n = found?.[mid]?.attribute ?? 0; next[mid] = n > 0 && n < 128 }
            follows = next
        })
    }
    function follow(mid) {
        if (!Account.signedIn) return login()
        const on = !follows[mid]
        Account.post("/x/relation/modify", { fid: mid, act: on ? 1 : 2, re_src: 120 }, (done, error) => {
            if (error) return say(error)
            follows = Object.assign({}, follows, { [mid]: on })
            say(on ? "关注成功" : "已取消关注")
        })
    }
    function keep(card) {
        if (!Account.signedIn) return login()
        const on = !laters[card.bvid]
        Account.post(on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", { aid: card.aid }, (done, error, code) => {
            if (error) return say(code === 90001 ? "稍后再看满了，先清理一些" : error)
            laters = Object.assign({}, laters, { [card.bvid]: on })
        })
    }

    // ---- 各标签能选的条件
    readonly property var tabs: [["综合", "all"], ["视频", "video"], ["番剧", "bangumi"], ["影视", "pgc"], ["直播", "live"], ["专栏", "article"], ["用户", "user"]]
    readonly property var orders: films ? [["综合排序", ""], ["最多播放", "click"], ["最新发布", "pubdate"], ["最多弹幕", "dm"], ["最多收藏", "stow"]]
        : tab === "article" ? [["综合排序", ""], ["最新发布", "pubdate"], ["最多点击", "click"], ["最多喜欢", "attention"], ["最多评论", "scores"]]
        : tab === "user" ? [["默认排序", ""], ["粉丝数由高到低", "fans"], ["粉丝数由低到高", "fans-up"], ["Lv等级由高到低", "level"], ["Lv等级由低到高", "level-up"]] : []
    readonly property var zones: tab === "article" ? [["全部分区", 0], ["动画", 2], ["游戏", 1], ["影视", 28], ["生活", 3], ["兴趣", 29], ["轻小说", 16], ["科技", 17], ["笔记", 41]]
        : tab === "user" ? [["全部用户", 0], ["UP主用户", 1], ["普通用户", 2], ["认证用户", 3]] : []
    // 最近 n 天，今天算一天
    function since(n) {
        if (!n) return change({ days: 0, from: 0, to: 0 })
        const now = new Date(), end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime() / 1000 - 1
        change({ days: n, from: new Date(now.getFullYear(), now.getMonth(), now.getDate() - n + 1).getTime() / 1000, to: end })
    }

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "searchView"
        anchors.fill: parent
        function fit() { contentHeight = body.height }
        Column {
            id: body
            width: view.width
            onHeightChanged: Qt.callLater(view.fit)

            // 旧版标签紧贴着顶栏，用户说太近难受，让开一点
            Item { id: gap; width: 1; height: 16 }
            // ---- 标签
            Item {
                id: bar
                width: parent.width; height: 47.8
                Row {
                    id: names
                    x: page.pad
                    Repeater {
                        id: links
                        model: page.tabs
                        Item {
                            id: link
                            required property var modelData
                            required property int index
                            readonly property bool on: page.tab === modelData[1]
                            readonly property var amount: page.counts[modelData[1]]
                            readonly property real from: x + (index ? 20 : 0)
                            readonly property real wide: name.implicitWidth
                            objectName: "find-" + modelData[1]
                            width: (index ? 20 : 0) + name.implicitWidth + 4 + (many.visible ? many.width : 0) + 20; height: 40
                            Label { id: name; x: link.index ? 20 : 0; height: 40; text: link.modelData[0]; px: 16; bold: true; color: link.on || over.hovered ? "#00aeec" : Theme.text2; Behavior on color { ColorAnimation { duration: 200 } } }
                            Item {
                                id: many
                                visible: link.index > 0 && link.amount !== undefined
                                x: name.x + name.implicitWidth + 4; y: 11.5; width: digits.implicitWidth + 12; height: 17
                                Rectangle { anchors.fill: parent; radius: 8.5; color: Theme.bone; antialiasing: true }
                                Label { id: digits; anchors.centerIn: parent; text: link.amount > 99 ? "99+" : link.amount ?? ""; px: 12; color: Theme.text2 }
                            }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: page.visit(link.modelData[1]) }
                        }
                    }
                }
                Rectangle {
                    readonly property Item to: { names.width; return links.count ? links.itemAt(page.tabs.findIndex(t => t[1] === page.tab)) : null }
                    x: page.pad + (to?.from ?? 0); y: 40; width: to?.wide ?? 32; height: 4; radius: 2; antialiasing: true; color: "#00aeec"
                    Behavior on x { enabled: !Theme.still && page.visible; NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }
                    Behavior on width { enabled: !Theme.still && page.visible; NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }
                }
                Rectangle { y: 47; width: parent.width; height: .8; color: Theme.dark ? "#27272c" : "#f1f2f3" }
            }

            // ---- 排序和筛选
            Item {
                id: sorts
                visible: page.orders.length > 0
                width: parent.width; height: 20 + 34 + more.height
                z: 2
                Row {
                    x: page.pad; y: 21; spacing: 10
                    Repeater { model: page.orders; SortChip { required property var modelData; objectName: "order-" + modelData[1]; text: modelData[0]; on: (page.what.order || "") === modelData[1]; onClicked: if (!on) page.change({ order: modelData[1] }) } }
                }
                SortChip {
                    objectName: "moreFilter"
                    x: parent.width - page.pad - 100; y: 20; width: 100; height: 34; kind: "frame"; text: "更多筛选"; tail: 17
                    onClicked: more.open = !more.open
                    Nib { x: 73; anchors.verticalCenter: parent.verticalCenter;  color: parent.ink; rotation: more.open ? -90 : 90; Behavior on rotation { NumberAnimation { duration: Theme.still ? 0 : 200 } } }
                }
                Item {
                    id: more
                    property bool open: false
                    x: page.pad; y: 54; width: page.inner
                    height: open ? (page.films ? 128 : 42) : 0
                    visible: height > 0
                    // 月历要露出来，收放时才裁
                    clip: slide.running
                    Behavior on height { enabled: !Theme.still && page.visible; NumberAnimation { id: slide; duration: 200; easing.type: Easing.InOutQuad } }
                    Row {
                        visible: page.films
                        // 月历盖在下面那排按钮上
                        z: 1
                        y: 11; spacing: 10
                        Repeater { model: [["全部日期", 0], ["最近一天", 1], ["最近一周", 7], ["最近半年", 180]]; SortChip { required property var modelData; objectName: "days-" + modelData[1]; text: modelData[0]; on: (page.what.days || 0) === modelData[1]; onClicked: if (!on) page.since(modelData[1]) } }
                        DayRange { id: days; y: -1; from: page.what.days === -1 ? page.what.from : 0; to: page.what.days === -1 ? page.what.to : 0; onPicked: (from, to) => page.change({ days: -1, from: from, to: to }) }
                    }
                    Row {
                        visible: page.films
                        y: 54; spacing: 10
                        Repeater { model: [["全部时长", 0], ["10分钟以下", 1], ["10-30分钟", 2], ["30-60分钟", 3], ["60分钟以上", 4]]; SortChip { required property var modelData; objectName: "long-" + modelData[1]; text: modelData[0]; on: (page.what.duration || 0) === modelData[1]; onClicked: if (!on) page.change({ duration: modelData[1] }) } }
                    }
                    Label { visible: page.films; x: 10; y: 101; height: 20; text: "分区筛选维护升级中，敬请期待"; px: 14; color: Theme.text3; z: -1 }
                    Row {
                        visible: !page.films
                        y: 10; spacing: 10
                        Repeater { model: page.zones; SortChip { required property var modelData; objectName: "zone-" + modelData[1]; text: modelData[0]; on: (page.what.zone || 0) === modelData[1]; onClicked: if (!on) page.change({ zone: modelData[1] }) } }
                    }
                }
            }
            Item {
                visible: page.tab === "live"
                width: parent.width; height: 62
                Row {
                    x: page.pad; y: 30; spacing: 10
                    Repeater { model: [["全部", ""], ["主播", "host"], ["直播间", "room"]]; SortChip { required property var modelData; objectName: "live-" + modelData[1]; text: modelData[0]; on: (page.what.kind || "") === modelData[1]; onClicked: if (!on) page.change({ kind: modelData[1] }) } }
                }
            }

            // ---- 还没来：骨架
            Item {
                visible: page.slow
                width: parent.width; height: visible ? page.height : 0
                Repeater {
                    model: page.slow ? page.columns * 4 : 0
                    Item {
                        required property int index
                        x: page.pad + index % page.columns * (page.cell + 16); y: 30 + Math.floor(index / page.columns) * (page.cell * 9 / 16 + 112)
                        width: page.cell
                        Plate { width: parent.width; height: width * 9 / 16; radius: 6; plain: true; color: Theme.bone }
                        Plate { y: parent.width * 9 / 16 + 8; width: parent.width * .94; height: 18; radius: 4; plain: true; color: Theme.bone }
                        Plate { y: parent.width * 9 / 16 + 30; width: parent.width * .72; height: 18; radius: 4; plain: true; color: Theme.bone }
                        Plate { y: parent.width * 9 / 16 + 56; width: parent.width * .5; height: 16; radius: 4; plain: true; color: Theme.bone }
                    }
                }
            }

            // ---- 没有结果、出错、要验证
            Item {
                visible: page.empty || !!page.problem || page.gate
                width: parent.width; height: visible ? Math.max(400, page.height - gap.height - bar.height - (sorts.visible ? sorts.height : 0) - 60) : 0
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 58; spacing: 20
                    Image { visible: page.empty; anchors.horizontalCenter: parent.horizontalCenter; width: 320; height: 180.6; mipmap: true; asynchronous: true; fillMode: Image.PreserveAspectFit; source: page.empty ? Account.picture("https://i0.hdslb.com/bfs/static/laputa-search/assets/nodata.67f7a1c9.png") : "" }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: page.gate ? "B站要先验证一下是不是真人，这里还弹不出那个验证" : page.problem || "今天真是寂寞如雪啊~"; px: 14; color: Theme.text3 }
                    Row {
                        visible: !page.empty
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 12
                        PillButton { objectName: "searchRetry"; primary: true; text: "再试一次"; onClicked: page.reload() }
                        PillButton { objectName: "searchLogin"; visible: page.gate && !Account.signedIn; text: "登录后再搜"; onClicked: page.login() }
                        PillButton { objectName: "searchWeb"; visible: page.gate; text: "在浏览器里打开"; onClicked: page.web("https://search.bilibili.com/" + (page.tab === "user" ? "upuser" : page.tab) + "?keyword=" + encodeURIComponent(page.what.term)) }
                    }
                }
            }

            // ---- 活动和游戏
            Item {
                readonly property var list: (page.got.cards ?? []).slice(0, 2)
                visible: list.length > 0
                width: parent.width; height: 36 + 170 + .8
                Repeater { model: parent.list; EventCard { required property var modelData; required property int index; objectName: "event-" + index; x: page.pad + index * (width + 16); y: 36; width: (page.inner - 16) / 2; card: modelData; onGo: url => page.web(url); onSpace: mid => page.space(mid) } }
                Rectangle { x: page.pad; y: parent.height - .8; width: page.inner; height: .8; color: Theme.dark ? "#27272c" : "#f1f2f3" }
            }
            // ---- 综合里的番剧和影视
            Item {
                id: shows
                readonly property var list: (page.got.media ?? []).slice(0, 2)
                visible: list.length > 0
                readonly property real head: page.above(1) ? 18 : 36
                width: parent.width; height: head + 198 + 30 + 1
                z: 1
                Repeater { model: shows.list; MediaCard { required property var modelData; required property int index; objectName: "media-" + index; x: page.pad + index * ((page.inner + 16) / 2); y: shows.head; width: (page.inner - 16) / 2; card: modelData; onGo: url => page.web(url) } }
                Rectangle { x: page.pad; y: parent.height - 1; width: page.inner; height: 1; color: Theme.dark ? "#27272c" : "#f1f2f3" }
            }
            // ---- 综合里的 UP 主
            Item {
                visible: !!page.got.user
                width: parent.width; height: big.y + big.height
                z: 1
                BigPerson {
                    id: big
                    x: page.pad; y: page.above(2) ? 18 : 36; width: page.inner
                    card: page.got.user ?? null
                    most: page.width < 1100 ? 5 : page.width < 1700 ? 6 : page.width < 2200 ? 7 : 8
                    followed: !!page.follows[card?.mid]
                    laters: page.laters
                    onOpen: page.space(card.mid)
                    onAll: page.space(card.mid)
                    onFollow: page.follow(card.mid)
                    onPlay: film => page.play(film)
                    onKeep: film => page.keep(film)
                }
            }
            // ---- 主播
            Item {
                id: hosts
                // 全部里只放前几位，点查看更多才全列出来
                readonly property bool whole: page.what.kind === "host"
                readonly property var list: { const all = page.got.people ?? []; return whole ? all : all.slice(0, page.peopleColumns * 2) }
                readonly property int rows: Math.ceil(list.length / page.peopleColumns)
                visible: page.tab === "live" && page.what.kind !== "room" && list.length > 0
                width: parent.width; height: 30 + 34 + 20 + rows * 138
                Label { id: hostWord; x: page.pad; y: 32; height: 30; text: "主播"; px: 24; bold: true; color: Theme.text1 }
                Label { x: hostWord.x + hostWord.implicitWidth + 15; y: 38; height: 17.5; text: "共找到" + page.found(hosts.whole ? page.got.total : page.got.peopleTotal) + "个结果"; px: 14; color: Theme.text3 }
                SortChip { objectName: "moreHosts"; visible: !hosts.whole; x: parent.width - page.pad - 100; y: 30; width: 100; height: 34; kind: "frame"; text: "查看更多"; tail: 17; onClicked: page.change({ kind: "host" }); Nib { x: 73; anchors.verticalCenter: parent.verticalCenter;  color: parent.ink } }
                Repeater {
                    model: hosts.visible ? hosts.list : []
                    Person { required property var modelData; required property int index; objectName: "host-" + index; width: (page.inner + 16) / page.peopleColumns - 16; x: page.pad + index % page.peopleColumns * (width + 16); y: 84 + Math.floor(index / page.peopleColumns) * 138; card: modelData; followed: !!page.follows[modelData.mid]; onOpen: page.web(modelData.url); onFollow: page.follow(modelData.mid) }
                }
            }
            Item {
                visible: page.tab === "live" && page.what.kind !== "host" && page.cards.length > 0
                width: parent.width; height: hosts.visible ? 40 : 60
                Label { id: roomWord; x: page.pad; y: parent.height - 30; height: 30; text: "直播间"; px: 24; bold: true; color: Theme.text1 }
                Row {
                    x: roomWord.x + roomWord.implicitWidth + 10; y: roomWord.y + 1; spacing: 10
                    Repeater { model: [["综合排序", ""], ["最新开播", "live_time"]]; SortChip { required property var modelData; objectName: "room-" + modelData[1]; width: 100; height: 28; px: 13; round: 14; text: modelData[0]; on: (page.what.order || "") === modelData[1]; onClicked: if (!on) page.change({ order: modelData[1] }) } }
                    Label { leftPadding: 5; height: 28; text: "共找到" + page.found(page.got.total) + "个结果"; px: 14; color: Theme.text3 }
                }
            }
            // ---- 视频、直播间
            Item {
                id: wall
                visible: page.grid && page.what.kind !== "host" && page.shown.length > 0
                readonly property real rowH: page.cell * 9 / 16 + (page.tab === "live" ? 82 : 112)
                readonly property real head: page.tab === "live" ? 20 : page.tab === "video" ? (more.open ? 14 : 30) : page.above(3) ? 18 : 36
                width: parent.width; height: head + Math.ceil(page.shown.length / page.columns) * rowH
                Repeater {
                    model: wall.visible ? page.shown : []
                    SearchCard {
                        required property var modelData
                        required property int index
                        objectName: "result-" + index
                        x: page.pad + index % page.columns * (page.cell + 16); y: wall.head + Math.floor(index / page.columns) * wall.rowH
                        width: page.cell
                        card: modelData
                        later: !!page.laters[modelData.bvid]
                        onPlay: live ? page.web(modelData.url) : page.play(modelData)
                        onOwner: live ? page.web(modelData.url) : page.space(modelData.mid)
                        onKeep: page.keep(modelData)
                    }
                }
            }
            // ---- 番剧、影视
            Item {
                id: stack
                visible: (page.tab === "bangumi" || page.tab === "pgc") && page.cards.length > 0
                width: parent.width; height: 30 + Math.ceil(page.cards.length / 2) * 238
                Repeater { model: stack.visible ? page.cards : []; MediaCard { required property var modelData; required property int index; objectName: "result-" + index; z: 100 - index; width: (page.inner - 16) / 2; x: page.pad + index % 2 * (width + 16); y: 30 + Math.floor(index / 2) * 238; card: modelData; onGo: url => page.web(url) } }
            }
            // ---- 专栏
            Item {
                id: reads
                visible: page.tab === "article" && page.cards.length > 0
                width: parent.width; height: 20 + Math.ceil(page.cards.length / 2) * 156
                Repeater { model: reads.visible ? page.cards : []; ArticleCard { required property var modelData; required property int index; objectName: "result-" + index; width: (page.inner - 16) / 2; x: page.pad + index % 2 * (width + 16); y: 20 + Math.floor(index / 2) * 156; card: modelData; onGo: page.web(modelData.url); onSpace: page.space(modelData.mid) } }
            }
            // ---- 用户
            Item {
                id: crowd
                visible: page.tab === "user" && page.cards.length > 0
                width: parent.width; height: 40 + Math.ceil(page.cards.length / page.peopleColumns) * 146
                Repeater { model: crowd.visible ? page.cards : []; Person { required property var modelData; required property int index; objectName: "result-" + index; width: (page.inner + 16) / page.peopleColumns - 16; x: page.pad + index % page.peopleColumns * (width + 16); y: 40 + Math.floor(index / page.peopleColumns) * 146; card: modelData; followed: !!page.follows[modelData.mid]; onOpen: page.space(modelData.mid); onFollow: page.follow(modelData.mid) } }
            }

            // ---- 翻页
            Item {
                id: foot
                readonly property int now: page.turn
                readonly property int all: page.pages
                function jump(n) { page.change({ page: n, step: page.grid ? page.step : 0 }) }
                visible: !page.loading && !page.problem && !page.gate && page.pages > 1
                width: parent.width; height: 50 + 34 + 50
                Pager { objectName: "pager"; anchors.horizontalCenter: parent.horizontalCenter; y: 50; page: foot.now; pages: foot.all; onTurn: n => foot.jump(n) }
            }
            Item { width: 1; height: 30 }
        }
    }
    // 前 n 块里有没有东西：活动、番剧影视、UP 主
    function above(n) { return [(got.cards ?? []).length, (got.media ?? []).length, got.user].slice(0, n).some(v => v) }
    function found(n) { return (n ?? 0) >= 1000 ? "1000+" : String(n ?? 0) }
}
