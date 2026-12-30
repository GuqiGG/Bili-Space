import QtQuick
import BiliSpace
import BiliSpace.Core

// 历史记录。左边一条时间线，按今天、昨天、近一周分段
Item {
    id: page
    // type（all archive live article）、word、length（时长）、day（时间）、from、to、device
    property var what: ({})
    property Item sheets
    property var groups: [[], [], [], [], []]
    readonly property var names: ["今天", "昨天", "近一周", "一周前", "一个月前"]
    property var cursor: ({ max: 0, view_at: 0, business: "" })
    property int next: 1
    property bool busy: false
    property bool done: false
    property bool ready: false
    property bool guest: false
    property string wrong: ""
    property bool recording: true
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

    readonly property string type: what.type || "all"
    readonly property var kinds: [["综合", "all"], ["视频", "archive"], ["直播", "live"], ["专栏", "article"]]
    readonly property bool sifted: !!(what.word || what.length || what.day || what.device)
    readonly property bool listed: Prefs.historyRows === true
    readonly property var all: [].concat(...groups)
    readonly property int picked: Object.keys(chosen).length
    // 小组件里写 view: view 会指到它自己身上，所以换个名字
    readonly property alias scroller: view
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    // 排版照网页：左边留 72 给时间线
    readonly property int columns: width >= 1920 ? 5 : width >= 1180 ? 4 : 3
    readonly property real inner: listed ? Math.min(width >= 1440 ? 890 : 790, width - 212) : width >= 1920 ? 1360 : width >= 1283 ? 1080 : width >= 1180 ? width - 212 : Math.min(800, width - 212)
    readonly property real left_: width >= 1283 && !listed ? (width - inner - 72) / 2 + 72 : Math.max(162, (width - inner - 212) / 2 + 162)
    readonly property real navH: 74 + (sifting && !managing ? 138 : 0)
    readonly property real top_: 70 + navH + 20

    function open(next_, y) {
        // 点标签进来的没有 y，看过的东西随时在变，重新要；退回来的停在原处
        if (shown && y !== undefined && JSON.stringify(next_ ?? {}) === JSON.stringify(what) && (all.length || busy)) return
        const same = shown
        what = next_ ?? {}
        landing = y || 0
        if (what.length || what.day || what.device) sifting = true
        shown = true
        load()
        if (!same) state_()
        view.contentY = view.goal = same && !landing ? Math.min(view.contentY, 70) : 0
    }
    function reload() { load(); state_(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function state_() { if (Account.signedIn) Account.get("/x/v2/history/shadow", {}, (data, error) => { if (!error) page.recording = !data }) }
    function load() { turn++; groups = [[], [], [], [], []]; cursor = { max: 0, view_at: 0, business: "" }; next = 1; done = false; busy = false; ready = false; guest = false; wrong = ""; quit(); more() }
    function quit() { managing = false; chosen = ({}) }
    function change(more_) { const to = Object.assign({}, what, more_); for (const k of Object.keys(to)) if (!to[k] || to[k] === "all") delete to[k]; go(to) }
    function midnight(back) { const d = new Date(); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - back); return Math.floor(d.getTime() / 1000) }
    function more() {
        if (busy || done) return
        if (!Account.signedIn) { guest = true; done = true; ready = true; return }
        const now = turn
        busy = true
        const take = (data, error, code) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { if (code === -101) guest = true; else wrong = error; done = true; return }
            const got = Array.from(data?.list ?? [])
            if (sifted) { next++; done = !data?.has_more || !got.length } else { done = !got.length || (data.cursor?.max === cursor.max && data.cursor?.view_at === cursor.view_at); cursor = data?.cursor ?? cursor }
            const days = [midnight(0), midnight(1), midnight(7), midnight(30)], to = groups.map(g => g.slice()), have = new Set(all.map(c => c.key))
            for (const raw of got) { const card = make(raw); if (have.has(card.key)) continue; have.add(card.key); let k = days.findIndex(d => card.at >= d); to[k < 0 ? 4 : k].push(card) }
            groups = to
            soon.restart()
        }
        if (!sifted) return Account.get("/x/web-interface/history/cursor", { max: cursor.max, view_at: cursor.view_at, business: cursor.business, ps: 20, type: type, web_location: "333.1391" }, take)
        const q = { pn: next, keyword: what.word || "", business: type, add_time_start: 0, add_time_end: 0, arc_max_duration: 0, arc_min_duration: 0, device_type: what.device || 0, web_location: "333.1391" }
        if (what.length === 1) q.arc_max_duration = 599
        if (what.length === 2) { q.arc_min_duration = 600; q.arc_max_duration = 1800 }
        if (what.length === 3) { q.arc_min_duration = 1800; q.arc_max_duration = 3600 }
        if (what.length === 4) q.arc_min_duration = 3601
        if (what.day === 1) q.add_time_start = midnight(0)
        if (what.day === 2) { q.add_time_start = midnight(1); q.add_time_end = midnight(0) - 1 }
        if (what.day === 3) q.add_time_start = midnight(7)
        if (what.day === 9) { q.add_time_start = what.from; q.add_time_end = what.to }
        Account.get("/x/web-interface/history/search", q, take)
    }
    // 哪种设备看的，编号照网页
    readonly property var devices: ({ 1: "phone", 2: "desktop", 3: "phone", 4: "pad", 5: "phone", 6: "pad", 7: "phone", 10: "pad", 11: "tv", 12: "phone", 13: "pad", 14: "desktop", 33: "tv" })
    function stamp(s) {
        const d = new Date(s * 1000), two = n => String(n).padStart(2, "0"), time = two(d.getHours()) + ":" + two(d.getMinutes())
        if (s >= midnight(0)) return "今天" + time
        if (s >= midnight(1)) return "昨天" + time
        const day = two(d.getMonth() + 1) + "-" + two(d.getDate())
        return (d.getFullYear() === new Date().getFullYear() ? day : d.getFullYear() + "-" + day) + " " + time
    }
    function make(raw) {
        const h = raw.history ?? {}, kind = h.business ?? "", film = kind === "archive", live = kind === "live", text = kind.startsWith("article"), length = raw.duration ?? 0, at = raw.progress ?? 0
        const url = raw.uri || (live ? "https://live.bilibili.com/" + h.oid : kind === "article" ? "https://www.bilibili.com/read/cv" + h.oid : kind === "pgc" ? "https://www.bilibili.com/bangumi/play/ep" + h.epid : "")
        return {
            key: kind + "_" + raw.kid, kind: kind, at: raw.view_at ?? 0, title: Words.plain(raw.title ?? ""), cover: raw.cover || (raw.covers?.[0] ?? ""),
            badge: raw.badge ?? "", grey: live && raw.live_status !== 1,
            right: live ? raw.tag_name ?? "" : text ? "" : at === -1 ? "已看完" : Words.clock(at) + "/" + Words.clock(length),
            part: live || text || !length ? 0 : at === -1 ? 1 : at / length,
            name: raw.author_name || raw.show_title || raw.long_title || "", person: !!raw.author_name, mid: String(raw.author_mid ?? ""),
            sub: !raw.author_name ? raw.new_desc ?? "" : "", device: devices[h.dt] ?? "", note: stamp(raw.view_at ?? 0),
            bvid: film ? h.bvid ?? "" : "", aid: film ? String(h.oid ?? "") : "", cid: film ? String(h.cid ?? "") : "", url: url, seconds: length
        }
    }
    function visit(card) { if (card.bvid) play({ bvid: card.bvid, aid: card.aid, cid: card.cid === "0" ? "" : card.cid, title: card.title, cover: card.cover }); else if (card.url) web(card.url.startsWith("//") ? "https:" + card.url : card.url) }
    function remove(keys) {
        const gone = new Set(keys), whole = keys.length === all.length
        Account.post("/x/v2/history/delete", { kid: keys.join(",") }, (data, error) => {
            if (error) return say(error)
            quit()
            // 看得见的全删了，后面的要重新接上
            if (whole) return load()
            groups = groups.map(g => g.filter(c => !gone.has(c.key)))
            say("删除成功")
            soon.restart()
        })
    }
    // 只清现在这一类
    function wipe() {
        const parts = { all: [""], archive: ["archive", "pgc", "cheese"], live: ["live"], article: ["article", "article-list"] }[type]
        let left = parts.length, bad = ""
        for (const p of parts) Account.post("/x/v2/history/clear", { business: p }, (data, error) => { bad = bad || error; if (--left) return; if (bad) say(bad); load() })
    }
    function record(on) {
        const put = () => { recording = on; Account.post("/x/v2/history/shadow/set", { switch: !on }, (data, error) => { if (error) { recording = !on; say(error) } }) }
        if (on) put(); else sure.ask("确认要停用历史记录？", "停用之后浏览记录将不再更新", put)
    }
    function hungry() { if (!busy && !done && shown && visible && view.contentHeight - view.contentY - view.height < 700) more() }
    Timer { id: soon; interval: 0; onTriggered: { if (page.landing) { page.scrollTo(page.landing); if (view.contentY >= page.landing - 1 || page.done) page.landing = 0; else page.more() } page.hungry() } }
    Connections { target: Account; function onSwitched() { page.shown = false; if (page.visible) page.open(page.what) } }

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "historyView"
        anchors.fill: parent
        contentHeight: Math.max(height, page.top_ + line.height + 114)
        onContentYChanged: Qt.callLater(page.hungry)
        // ---- 标题
        Item {
            x: page.left_; y: 20; width: page.inner; height: 40
            Icon { y: 4; size: 32; name: "clock"; color: Theme.text1 }
            Label { x: 48; height: 40; text: "历史记录"; px: 28; bold: true; color: Theme.text1 }
            Row {
                anchors.right: parent.right; y: 4; height: 32
                Item { objectName: "historyRecord"; visible: !page.guest; width: 124; height: 32; Rectangle { y: 6; width: 32; height: 20; radius: 10; antialiasing: true; color: page.recording ? "#00aeec" : Theme.dark ? "#4a4a52" : "#c9ccd0"; Behavior on color { ColorAnimation { duration: 300 } } } Rectangle { x: page.recording ? 15 : 3; y: 9; width: 14; height: 14; radius: 7; antialiasing: true; color: "white"; Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } } } Label { x: 40; height: 32; text: "记录浏览历史"; px: 14; color: Theme.text1 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.record(!page.recording) } }
                Item { visible: !page.guest; width: 41; height: 32; Rectangle { x: 20; y: 10; width: 1; height: 12; color: Theme.dark ? "#303034" : "#e3e5e7" } }
                Item { objectName: "historyMode"; width: 28; height: 32; Icon { y: 2; size: 28; name: page.listed ? "tiles" : "rows"; color: mode.hovered ? "#00aeec" : "#9499a0" } HoverHandler { id: mode; cursorShape: Qt.PointingHandCursor } Tap { onTapped: { Prefs.set("historyRows", !page.listed); soon.restart() } } }
            }
        }
        // ---- 时间线：开头淡入，结尾淡出
        Rectangle { visible: page.all.length > 0; x: page.left_ - 57; y: 70; width: 2; height: page.top_ - 70; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: line.ink } } }
        Rectangle { visible: page.all.length > 0; x: page.left_ - 57; y: page.top_ + line.height; width: 2; height: 94; gradient: Gradient { GradientStop { position: 0; color: line.ink } GradientStop { position: 1; color: "transparent" } } }
        Column {
            id: line
            readonly property color ink: Theme.dark ? "#45454c" : "#c9ccd0"
            y: page.top_; width: view.width
            Repeater {
                id: spans
                model: 5
                Item {
                    id: span
                    required property int index
                    readonly property var cards: page.groups[index]
                    readonly property bool last: page.groups.slice(index + 1).every(g => !g.length)
                    objectName: "span-" + index
                    visible: cards.length > 0
                    width: line.width; height: grid.height + (last ? 0 : 100)
                    Rectangle { x: page.left_ - 57; width: 2; height: parent.height; color: line.ink }
                    ShelfGrid { id: grid; x: page.left_; width: page.inner; cards: span.cards; columns: page.columns; listed: page.listed; beside: true; gapY: page.listed ? 20 : 48; view: page.scroller; base: page.top_ + span.y; managing: page.managing; chosen: page.chosen; prefix: "past" + span.index + "-"; onOpen: card => page.visit(card); onOwner: card => page.space(card.mid); onDrop: card => page.remove([card.key]); onChoose: card => page.toggle(card.key) }
                    // 段名：现在这一段停在上面，下一段先挂在最下面，点一下滚过去
                    Item {
                        id: mark
                        readonly property real home: page.top_ + span.y
                        readonly property real high: view.contentY + page.navH + 20
                        readonly property real low: view.contentY + view.height - 72
                        readonly property bool below: home > low
                        // 前面还有没露头的那段时不显示，只挂一个
                        readonly property bool queued: below && page.groups.slice(0, span.index).some((g, i) => g.length && page.top_ + (spans.itemAt(i)?.y ?? 0) > low)
                        objectName: "mark-" + span.index
                        visible: !queued
                        x: page.left_ - 132; y: (below ? low : Math.max(home, Math.min(high, home + span.height - (span.last ? 0 : 100) - 16))) - home; width: 90; height: 16
                        Label { width: 60; height: 16; horizontalAlignment: Text.AlignRight; text: page.names[span.index]; px: 16; bold: true; color: lit.hovered ? "#00aeec" : Theme.text2 }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: 76 - width / 2; width: mark.below ? 5 : 16; height: width; radius: width / 2; antialiasing: true; color: Theme.dark ? "#202023" : "#ffffff"; border { width: 1.6; color: lit.hovered ? "#00aeec" : "#61666d" } Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 300 } } }
                        HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: view.glide(Math.max(0, Math.min(mark.home - page.navH - 20, view.contentHeight - view.height)), 420) }
                    }
                }
            }
        }
        Label { visible: page.all.length > 0; anchors.horizontalCenter: parent.horizontalCenter; y: page.top_ + line.height + 50; height: 20; text: page.wrong ? page.wrong : page.done ? "已经到底啦~" : "加载中..."; px: 14; color: Theme.text3 }
        Hollow { visible: page.ready && !page.all.length && !page.guest; x: page.left_; y: page.top_; width: page.inner; empty: !page.wrong; retry: !!page.wrong; text: page.wrong || "还没有观看记录"; desk: page; onAgain: page.reload() }
        Item { visible: page.guest; x: page.left_; y: page.top_ + 90; width: page.inner; height: 120; Label { width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: "登录发现更多精彩"; px: 16; color: Theme.text2 } WebButton { objectName: "historyLogin"; anchors.horizontalCenter: parent.horizontalCenter; y: 40; width: 120; height: 36; px: 14; text: "立即登录"; onClicked: page.login() } }
    }
    function toggle(key) { const c = Object.assign({}, chosen); if (c[key]) delete c[key]; else c[key] = true; chosen = c }
    // ---- 分类和按钮那一行，滚上去就停在顶上
    Item {
        id: nav
        readonly property bool stuck: view.contentY > 70
        y: Math.max(0, 70 - view.contentY); width: parent.width; height: page.navH
        clip: false
        Shade { visible: nav.stuck; blur: 12; offset: Qt.vector2d(0, 3); color: "#30000000" }
        Rectangle { visible: nav.stuck; anchors.fill: parent; color: Theme.dark ? "#202023" : "#ffffff" }
        MouseArea { anchors.fill: parent; visible: nav.stuck; acceptedButtons: Qt.LeftButton }
        Item {
            visible: !page.managing
            x: page.left_; width: page.inner; height: 74
            Repeater {
                model: page.kinds
                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool on: page.type === modelData[1]
                    objectName: "history-" + modelData[1]
                    x: index * 80; y: 14; width: 52; height: 46
                    Label { anchors.centerIn: parent; text: tab.modelData[0]; px: 14; bold: true; color: tab.on || hot.hovered ? "#00aeec" : Theme.text2; Behavior on color { ColorAnimation { duration: 200 } } }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: if (!tab.on) page.change({ type: tab.modelData[1] }) }
                }
            }
            Rectangle { x: 12 + 80 * Math.max(0, page.kinds.findIndex(k => k[1] === page.type)); y: 56; width: 28; height: 4; radius: 2; color: "#00aeec"; Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } } }
            GreyButton { objectName: "historySift"; space: 4; x: 316; y: 20; text: "更多筛选"; arrow: page.sifting ? -90 : 90; onClicked: { page.sifting = !page.sifting; if (!page.sifting && (page.what.length || page.what.day || page.what.device)) page.change({ length: 0, day: 0, from: 0, to: 0, device: 0 }) } }
            Row {
                anchors.right: parent.right; y: 20; spacing: 8
                SeekBox { id: seek; name: "historyWord"; hint: "搜索标题/up主昵称"; always: page.width >= 1283 && !page.listed; word: page.what.word ?? ""; onSeek: word => page.change({ word: word }) }
                // 宽度是 0 的会被跳过，留一点
                Item { width: .1; height: 1 }
                GreyButton { objectName: "historyWipe"; icon: "brush"; text: "清空历史"; slim: seek.wide && !seek.always; onClicked: if (page.all.length) sure.ask(page.type === "all" ? "确认要清空所有历史记录？" : "确认要删除所有" + page.kinds.find(k => k[1] === page.type)[0] + "记录？", "记录清空后将不可恢复", () => page.wipe()) }
                GreyButton { objectName: "historyManage"; icon: "checks"; text: "批量管理"; slim: seek.wide && !seek.always; onClicked: if (page.all.length) page.managing = true }
            }
        }
        Item {
            visible: page.managing
            x: page.left_; width: page.inner; height: 74
            Tick { id: every; objectName: "historyAll"; y: 27; text: "全选"; px: 14; gap: 8; ink: Theme.text1; rim: Theme.dark ? "#46464b" : "#c9ccd0"; checked: page.picked > 0 && page.picked === page.all.length; onToggled: on => { const c = {}; if (on) for (const card of page.all) c[card.key] = true; page.chosen = c } }
            Label { x: 80; y: 20; height: 34; text: "已经选择 " + page.picked + " 条历史记录"; px: 14; color: Theme.text2 }
            Rectangle { x: 274; y: 28; width: 1; height: 18; color: Theme.dark ? "#303034" : "#e3e5e7" }
            GreyButton { objectName: "historyDrop"; x: 299; y: 20; icon: "trash"; text: "删除"; opacity: page.picked ? 1 : .5; onClicked: if (page.picked) sure.ask("确认要删除选中的历史记录？", "记录删除后将不可恢复", () => page.remove(Object.keys(page.chosen))) }
            GreyButton { objectName: "historyQuit"; anchors.right: parent.right; y: 20; text: "退出管理"; onClicked: page.quit() }
        }
        Column {
            visible: page.sifting && !page.managing
            x: page.left_; y: 72; spacing: 12
            PickRow { width: page.inner; filled: true; prefix: "length-"; at: page.what.length || 0; choices: [["全部时长", 0], ["10分钟以下", 1], ["10-30分钟", 2], ["30-60分钟", 3], ["60分钟以上", 4]]; onPicked: v => page.change({ length: v }) }
            PickRow { z: 2; width: page.inner; filled: true; prefix: "day-"; at: page.what.day || 0; choices: [["全部时间", 0], ["今天", 1], ["昨天", 2], ["近一周", 3]]; onPicked: v => page.change({ day: v, from: 0, to: 0 }); DayRange { from: page.what.day === 9 ? page.what.from : 0; to: page.what.day === 9 ? page.what.to : 0; onPicked: (from, to) => page.change({ day: 9, from: from, to: to }) } }
            PickRow { width: page.inner; filled: true; prefix: "device-"; at: page.what.device || 0; choices: [["全部设备", 0], ["PC", 1], ["手机", 2], ["平板", 3], ["TV", 4]]; onPicked: v => page.change({ device: v }) }
        }
    }
    SureDialog { id: sure; parent: page.sheets; onClosed: page.freed() }
}
