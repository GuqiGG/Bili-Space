import QtQuick
import BiliSpace
import BiliSpace.Core

// 消息中心：我的消息（私信）、回复我的、@我的、收到的赞、系统通知、消息设置
Item {
    id: mail
    // 现在看的：tab（whisper reply at love system config）、card（点赞详情）、mid（在和谁聊）、box（折起来的那几类）
    property var what: ({})
    property Item sheets
    property bool shown: false
    // 账号的消息设置。fold 是把没关注的人收起来
    property var rules: ({})
    property bool ruled: false
    readonly property string tab: what.tab || "reply"
    readonly property bool guest: !Account.signedIn
    readonly property var part: tab === "whisper" ? desk_.item : flat.item
    readonly property bool letters: tab === "whisper"
    readonly property bool scrolled: false
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login
    signal look(var pictures, int at)
    signal save(string address)
    signal files
    signal freed

    function open(next, y) {
        const old = what, was = tab, fresh = !shown
        what = next ?? {}
        shown = true
        faces.open = false
        if (guest) return
        if (fresh) rule()
        // 从别处退回来，或者只是换了个人聊，东西都还在
        if (!fresh && was === tab && (letters || (old.card ?? "") === (what.card ?? "") && part)) return
        swap()
    }
    function reload() { if (guest) return; rule(); if (letters) part?.load(); else swap() }
    function swap() {
        view.contentY = view.goal = 0
        flat.sourceComponent = null
        desk_.active = letters
        if (!letters) flat.sourceComponent = tab === "system" ? notes : tab === "config" ? config : what.card ? detail : feed
        appear.restart()
    }
    function pick(to) { if (to === tab && !what.card) reload(); else go({ tab: to }) }
    function rule() {
        Account.get("/link_setting/v1/link_setting/get", { msg_notify: 1, show_unfollowed_msg: 1, build: 0, mobi_app: "web" }, (data, error) => { if (!error && data) rules = data; ruled = true })
    }
    // 改一项设置，没成功就改回来
    function setRule(key, value) {
        const was = rules[key]
        if (was === value) return
        rules = Object.assign({}, rules, { [key]: value })
        Account.post("/link_setting/v1/link_setting/set", { [key]: value, build: 0, mobi_app: "web" }, (data, error) => { if (!error) return; mail.rules = Object.assign({}, mail.rules, { [key]: was }); mail.say(error) })
    }
    // ---- 全部已读。回复、@、赞：要一次列表，B站就算看过了；系统通知报看到最新哪条；私信一个一个报
    property bool sweeping: false
    readonly property int waiting: guest ? 0 : Account.inbox[0] + Account.inbox[1] + Account.inbox[2] + (Account.inbox[3] === true ? 1 : 0) + Account.letters.follow + Account.letters.stranger
    function readAll() {
        if (sweeping || guest) return
        if (!waiting) return say("没有未读消息")
        sweeping = true
        const base = { build: 0, mobi_app: "web" }, jobs = []
        let bad = ""
        const next = error => { if (error) bad = error; const job = jobs.shift(); if (job) return job(); mail.sweeping = false; Account.refreshUnread(0); mail.say(bad ? "有的没标上：" + bad : "已全部标为已读"); if (mail.letters) mail.part?.load() }
        const feeds = [["reply", "reply"], ["at", "at"], ["like", "love"]]
        for (let i = 0; i < 3; i++) if (Account.inbox[i] > 0) jobs.push(() => Account.get("/x/msgfeed/" + feeds[i][0], Object.assign({ platform: "web" }, base), (data, error) => { if (!error) Account.markRead(feeds[i][1]); next(error) }))
        if (Account.inbox[3] === true) {
            let newest = ""
            const look = way => () => Account.get("/x/sys-msg/" + way, Object.assign({ page_size: 10 }, base), (data, error) => {
                // 编号有十九位，只能当字比
                for (const n of Array.from(data?.system_notify_list ?? [])) { const c = String(n.cursor); if (c.length > newest.length || c.length === newest.length && c > newest) newest = c }
                next(error)
            })
            jobs.push(look("query_unified_notify"), look("query_user_notify"), () => newest ? Account.get("/x/sys-msg/update_cursor", Object.assign({ cursor: newest, has_up: 0 }, base), (data, error) => { if (!error) Account.markRead("system"); next(error) }) : next())
        }
        // 1 是关注的人和聊过的，2 是没关注的，3 是应援团
        const talks = (type, end, page) => () => Account.get("/session_svr/v1/session_svr/get_sessions", Object.assign({ session_type: type, group_fold: 1, unfollow_fold: type === 2 || rules.show_unfollowed_msg ? 1 : 0, sort_rule: 2 }, end ? { end_ts: end } : {}, base), (data, error) => {
            const list = Array.from(data?.session_list ?? []), fresh = list.filter(t => Number(t.unread_count) > 0)
            const acks = fresh.map(t => () => slow.run(() => Account.post("/session_svr/v1/session_svr/update_ack", Object.assign({ talker_id: String(t.talker_id), session_type: Number(t.session_type) || 1, ack_seqno: String(t.max_seqno ?? t.last_msg?.msg_seqno ?? 0) }, base), (done, wrong) => next(wrong))))
            // 没读的都排在前面几页，翻到整页都读过就不用再翻
            if (!error && data?.has_more && fresh.length && page < 10) acks.push(talks(type, Number(list[list.length - 1].session_ts), page + 1))
            jobs.unshift(...acks)
            next(error)
        })
        if (Account.letters.follow > 0) jobs.push(talks(1, 0, 1))
        if (Account.letters.stranger > 0) jobs.push(talks(2, 0, 1))
        if (Account.letters.follow + Account.letters.stranger > 0) jobs.push(talks(3, 0, 1))
        next()
    }
    // 一个一个报的时候隔一小会儿，不一口气全发
    Timer { id: slow; property var act: null; interval: App.testing ? 1 : 150; function run(what) { act = what; restart() } onTriggered: act?.() }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    readonly property real offset: view.contentY

    // ---- 给各部分用的
    function safe(text) { return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/\n/g, "<br>") }
    function anchor(href, inside, blue) { return '<a href="' + safe(href) + '" style="color:' + (blue ?? Theme.blue) + ';text-decoration:none">' + inside + "</a>" }
    function two(n) { return String(n).padStart(2, "0") }
    function stamp(s) {
        const then = new Date(s * 1000), clock = two(then.getHours()) + ":" + two(then.getMinutes())
        return (then.toDateString() === new Date().toDateString() ? "今天" : then.getFullYear() + "年" + (then.getMonth() + 1) + "月" + then.getDate() + "日") + " " + clock
    }
    function amount(n) { return Words.amount(n ?? 0) }
    function ask(title, text, act, yes, red) { sure.ask(title, text, act, yes, red) }
    // 站内能打开的就在这里开，别的交给浏览器
    function follow(url) {
        if (!url) return
        if (url.startsWith("mid:")) return space(url.slice(4))
        const to = url.startsWith("//") ? "https:" + url : url, note = to.match(/#reply(\d+)/)?.[1] ?? "", film = to.match(/bilibili\.com\/video\/(BV[0-9A-Za-z]{10})/), old = to.match(/bilibili\.com\/video\/av(\d+)/i), who = to.match(/space\.bilibili\.com\/(\d+)/)
        if (film) return play({ bvid: film[1], note: note })
        if (old) return Account.get("/x/web-interface/view", { aid: old[1] }, (data, error) => { if (error || !data?.bvid) mail.web(to); else mail.play({ bvid: data.bvid, title: data.title, note: note }) })
        if (who) return space(who[1])
        web(to)
    }
    function emotes(from, pick) {
        if (faces.open) { faces.open = false; return }
        faces.pick = pick; faces.load()
        const at = from.mapToItem(mail, 0, 0)
        faces.x = Math.min(at.x, mail.width - faces.width - 8); faces.y = Math.max(8, at.y - faces.height - 8)
        faces.open = true
    }
    readonly property bool picking: faces.open
    readonly property alias packs: faces.packs
    function takeFiles(list) { desk_.item?.takeFiles(list) }
    function aside(at, item) {
        for (let up = item; up; up = up.parent) if (up.nest === true) { const p = up.mapFromItem(null, at.x, at.y); if (p.x >= 0 && p.y >= 0 && p.x <= up.width && p.y <= up.height) return; break }
        if (faces.visible) { const p = faces.mapFromItem(null, at.x, at.y); if (p.x >= 0 && p.y >= 0 && p.x <= faces.width && p.y <= faces.height) return }
        freed()
    }
    Connections { target: Account; function onSwitched() { mail.shown = mail.ruled = false; mail.rules = {}; flat.sourceComponent = null; desk_.active = false; if (mail.visible) mail.open({ tab: mail.tab }) } }
    // 菜单开着时点别处就关
    MouseArea { z: 3; anchors.fill: parent; visible: faces.open; acceptedButtons: Qt.AllButtons; onPressed: faces.open = false }
    EmotePanel { id: faces; z: 4 }

    Item {
        id: shell
        x: Math.round((mail.width - width) / 2); y: 17
        width: Math.min(1440, mail.width - 48); height: mail.height - 33
        // 左边一列
        Plate { width: 140; height: parent.height; plain: true; topLeft: 18; bottomLeft: 18; color: Theme.dark ? "#202023" : "#ccffffff" }
        Plate { x: 140; width: parent.width - 140; height: parent.height; plain: true; topRight: 18; bottomRight: 18; color: Theme.dark ? "transparent" : "#80ffffff" }
        Glyph { x: 30; y: 24; size: 14; name: "plane"; color: Theme.text1 }
        Label { x: 54; y: 20.5; height: 21; text: "消息中心"; px: 14; bold: true; color: Theme.text1 }
        component Way: Item {
            id: way
            property string text
            property string icon
            property bool on: false
            property int n: 0
            property bool dot: false
            signal clicked
            readonly property color ink: on || lit.hovered ? Theme.blue : Theme.text2
            width: 120; height: 40
            activeFocusOnTab: true
            Accessible.role: Accessible.PageTab
            Accessible.name: text
            Keys.onReturnPressed: clicked()
            Rectangle { visible: !way.icon; x: 2; y: 17; width: 6; height: 6; radius: 3; antialiasing: true; color: way.ink }
            Glyph { visible: !!way.icon; x: 1; y: 12; size: 16; name: way.icon; color: way.ink }
            Label { id: name; x: 20; height: 40; text: way.text; px: 14; bold: true; color: way.ink }
            Rectangle { visible: way.n > 0; x: 20 + Math.max(56, name.implicitWidth) + 4; y: 12; width: 28; height: 16; radius: 8; antialiasing: true; color: Theme.dark ? "#d44e7d" : "#ff6699"; Label { anchors.centerIn: parent; text: way.n > 99 ? "99+" : way.n; px: 12; bold: true; color: "white" } }
            Rectangle { visible: way.dot && !way.n; x: 20 + Math.max(56, name.implicitWidth) + 4; y: 16; width: 8; height: 8; radius: 4; antialiasing: true; color: Theme.dark ? "#d44e7d" : "#ff6699" }
            HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: way.clicked() }
        }
        Column {
            x: 20; y: 62
            Way { objectName: "inbox-whisper"; text: "我的消息"; on: mail.tab === "whisper"; n: mail.guest ? 0 : Account.letters.follow + (mail.rules.show_unfollowed_msg ? 0 : Account.letters.stranger); onClicked: mail.pick("whisper") }
            Way { objectName: "inbox-reply"; text: "回复我的"; on: mail.tab === "reply"; n: Account.inbox[0]; onClicked: mail.pick("reply") }
            Way { objectName: "inbox-at"; text: "@ 我的"; on: mail.tab === "at"; n: Account.inbox[1]; onClicked: mail.pick("at") }
            Way { objectName: "inbox-love"; text: "收到的赞"; on: mail.tab === "love"; n: Account.inbox[2]; onClicked: mail.pick("love") }
            Way { objectName: "inbox-system"; text: "系统通知"; on: mail.tab === "system"; dot: Account.inbox[3] === true; onClicked: mail.pick("system") }
        }
        Rectangle { y: 272; width: 140; height: 1; color: Theme.page }
        Way { objectName: "inbox-config"; x: 20; y: 282.8; text: "消息设置"; icon: "nut"; on: mail.tab === "config"; onClicked: mail.pick("config") }

        // 右边
        Item {
            id: main
            x: 150; y: 10; width: parent.width - 160; height: parent.height - 20
            Shade { visible: !Theme.dark; width: parent.width; height: 42; anchors.fill: undefined; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
            Plate { width: parent.width; height: 42; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
            Row {
                x: 16; height: 42; spacing: 4
                Label { height: 42; text: ({ whisper: "我的消息", reply: "回复我的", at: "@ 我的", love: "收到的赞", system: "系统通知", config: "消息设置" })[mail.tab] ?? ""; px: 15; color: up.enabled && up.hovered ? Theme.blue : Theme.dark ? Theme.text1 : Theme.text2; HoverHandler { id: up; enabled: !!mail.what.card; cursorShape: Qt.PointingHandCursor } Tap { enabled: !!mail.what.card; onTapped: mail.go({ tab: "love" }) } }
                Label { visible: !!mail.what.card; height: 42; text: "> 点赞详情"; px: 15; color: Theme.dark ? Theme.text1 : Theme.text2 }
            }
            Item {
                objectName: "inboxReadAll"
                visible: !mail.guest
                anchors.right: parent.right; width: every.implicitWidth + 44; height: 42
                opacity: mail.waiting || mail.sweeping ? 1 : .45
                Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; size: 16; name: "checks"; color: every.color }
                Label { id: every; x: 32; height: 42; text: mail.sweeping ? "正在标记..." : "全部已读"; px: 13; color: sweep_.hovered && mail.waiting ? Theme.blue : Theme.text2 }
                HoverHandler { id: sweep_; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: mail.readAll() }
            }
            Item {
                id: body
                y: 52; width: parent.width; height: parent.height - 52
                property real slide: 0
                transform: Translate { y: body.slide }
                ParallelAnimation {
                    id: appear
                    NumberAnimation { target: body; property: "opacity"; from: Theme.still ? 1 : 0; to: 1; duration: Theme.still ? 0 : 200 }
                    NumberAnimation { target: body; property: "slide"; from: Theme.still ? 0 : 10; to: 0; duration: Theme.still ? 0 : 260; easing.type: Easing.OutCubic }
                }
                Smooth {
                    id: view
                    visible: !mail.letters && !mail.guest
                    anchors.fill: parent
                    contentHeight: flat.height + 4
                    onContentYChanged: near()
                    onContentHeightChanged: near()
                    function near() { if (visible && contentHeight - contentY - height < 600) mail.part?.more?.() }
                    Loader { id: flat; width: view.width }
                }
                Loader { id: desk_; active: false; visible: mail.letters && !mail.guest; anchors.fill: parent; sourceComponent: LetterPane { desk: mail } }
                Item {
                    visible: mail.guest
                    anchors.fill: parent
                    Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
                    Label { y: parent.height / 2 - 60; width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: "登录后才能看消息"; px: 16; color: Theme.text2 }
                    WebButton { objectName: "inboxLogin"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 - 22; width: 120; height: 36; text: "立即登录"; onClicked: mail.login() }
                }
            }
        }
    }
    Component { id: feed; NoticeFeed { desk: mail; kind: mail.tab; view: mail.scroller } }
    Component { id: detail; LoveDetail { desk: mail; card: mail.what.card ?? "" } }
    Component { id: notes; SystemFeed { desk: mail } }
    Component { id: config; InboxConfig { desk: mail } }
    readonly property alias scroller: view
    InboxAsk { id: sure; parent: mail.sheets; onClosed: mail.freed() }
}
