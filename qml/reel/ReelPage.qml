import QtQuick
import BiliSpace
import BiliSpace.Core

// 精选：一屏一个视频，滚轮、上下键切换，播完自动下一个。推荐和首页是同一个来源
FocusScope {
    id: page
    property var what: ({})
    property Item sheets
    property bool shown: false
    property var list: []
    property int at: 0
    property int next: 1
    property bool busy: false
    property string wrong: ""
    property int turn: 0
    // 两个画面轮着用：front 是哪一个在前面
    property bool swapped: false
    readonly property Reel now: swapped ? second : first
    readonly property Reel wait: swapped ? first : second
    readonly property var card: list[at] ?? null
    // 看到哪了，滑回来接着看
    property var places: ({})
    property var more_: ({})
    property var mine: ({ like: false, coin: 0, favorite: false, follow: false })
    property bool talking: false
    property bool wide: false
    property bool clean: false
    property bool awake: true
    readonly property alias booth: booth_
    readonly property alias typing: words.text
    readonly property var self: page
    readonly property real offset: 0
    readonly property bool scrolled: false
    // 顶栏收起来的时候，画面顶到窗口最上面
    readonly property bool tucked: visible && Prefs.swipeBorderless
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
    signal home
    signal full

    function open(next_, y) { shown = true; if (!list.length) roll(); else { wake(); now.view.paused = false }; forceActiveFocus() }
    function reload() { roll() }
    function toTop() {}
    function scrollTo(y) {}
    function roll() { turn++; list = []; at = 0; next = 1; busy = false; wrong = ""; places = ({}); first.drop(); second.drop(); more() }
    function make(v) { return { bvid: v.bvid, aid: String(v.id ?? v.aid), cid: String(v.cid), title: v.title ?? "", cover: v.pic ?? v.cover ?? "", name: v.owner?.name ?? "", mid: String(v.owner?.mid ?? ""), face: v.owner?.face ?? "", follow: v.is_followed === 1, stat: v.stat ?? {} } }
    function more() {
        if (busy) return
        const now_ = turn
        busy = true
        Account.get("/x/web-interface/index/top/feed/rcmd", { ps: 12, fresh_type: 4, fresh_idx: next, fresh_idx_1h: next, brush: next }, (data, error) => {
            if (now_ !== turn) return
            busy = false
            if (error) { if (!list.length) wrong = error; return }
            const have = new Set(list.map(c => c.bvid)), got = Array.from(data?.item ?? []).filter(v => v.goto === "av" && /^BV/.test(v.bvid ?? "") && v.cid).map(make).filter(c => !Feed.unwanted(c) && !have.has(c.bvid) && have.add(c.bvid)), was = list.length
            next++
            list = list.concat(got)
            if (!list.length) { if (next < 5) more(); else wrong = "B站暂时没给推荐，过一会儿再试"; return }
            if (!was) show(0, 0)
            else ready()
        })
    }
    // 把第 n 条放到前面。step 是往哪边滑：1 往下，-1 往上，0 不滑
    function show(n, step) {
        if (slide.running || n < 0 || n >= list.length) return
        leave()
        const goal = list[n], other = wait
        if (step === 0) { now.front = true; now.load(goal, 0); now.y = 0; wait.y = page.height; at = n; arrive(); return }
        if (other.card?.bvid !== goal.bvid) other.load(goal, places[goal.bvid] ?? 0)
        now.front = false; now.view.paused = true
        other.front = true; other.y = step * page.height
        up.target = now; up.to = -step * page.height
        down.target = other; down.to = 0
        swapped = !swapped
        at = n
        other.view.paused = false
        slide.restart()
        arrive()
    }
    ParallelAnimation {
        id: slide
        NumberAnimation { id: up; property: "y"; duration: Theme.still ? 1 : 420; easing: Curves.ease }
        NumberAnimation { id: down; property: "y"; duration: Theme.still ? 1 : 420; easing: Curves.ease }
        onFinished: { page.wait.drop(); page.ready() }
    }
    // 提前准备下一条。省流模式不提前
    function ready() {
        if (at + 4 >= list.length) more()
        const next_ = list[at + 1]
        if (!next_ || slide.running || Prefs.swipeDataSaver || Prefs.memorySaver || !visible || wait.card?.bvid === next_.bvid) return
        wait.front = false; wait.y = page.height; wait.load(next_, 0)
    }
    onHeightChanged: if (!slide.running) wait.y = height
    // 第一条出来以后就去准备下一条
    Connections { target: page.now.view; function onReadyChanged() { if (page.now.view.ready) page.ready() } }
    function forth() { if (at + 1 < list.length) show(at + 1, 1); else more() }
    function back() { if (at > 0) show(at - 1, -1); else hint("已经是第一条了") }
    function leave() { if (!card) return; beat(true); if (now.view.position > 3 && !now.view.ended) places = Object.assign({}, places, { [card.bvid]: now.view.position }) }
    function arrive() {
        const now_ = card
        talking = wide = rushing = false; more_ = ({}); bumps = ({}); beatAt = 0
        mine = { like: false, coin: 0, favorite: false, follow: now_.follow }
        talk.clear()
        wake()
        Account.get("/x/web-interface/view/detail", { bvid: now_.bvid }, (data, error) => { if (card === now_ && data?.View) more_ = data.View })
        if (Account.signedIn) Account.get("/x/web-interface/archive/relation", { bvid: now_.bvid }, (data, error) => { if (card === now_ && data) mine = { like: data.like === true, coin: data.coin || 0, favorite: data.favorite === true, follow: data.attention === true } })
    }
    onVisibleChanged: { if (!visible) { leave(); now.view.paused = true; wait.drop(); talking = false; booth_.shut() } }
    Connections { target: Account; function onSwitched() { page.shown = false; page.turn++; page.list = []; first.drop(); second.drop(); if (page.visible) page.roll() } }

    readonly property var stat: more_.stat ?? card?.stat ?? ({})
    // 自己点的先加上，不等 B站
    property var bumps: ({})
    function bump(key, by) { bumps = Object.assign({}, bumps, { [key]: (bumps[key] ?? 0) + by }) }
    function pop(...keys) { for (const key of keys) for (let i = 0; i < icons.count; i++) if (icons.itemAt(i)?.key === key) icons.itemAt(i).pop() }
    property real beatAt: 0
    property real began: 0
    function beat(force) {
        const v = now.view
        if (!Account.signedIn || !card || !v.ready || (!force && Date.now() - beatAt < 15000)) return
        if (!beatAt) began = Math.floor(Date.now() / 1000)
        beatAt = Date.now()
        Account.post("/x/click-interface/web/heartbeat", { aid: card.aid, cid: card.cid, bvid: card.bvid, mid: Account.me.mid, played_time: v.ended ? -1 : Math.floor(v.position), realtime: Math.floor(Date.now() / 1000) - began, start_ts: began, type: 3, dt: 2, play_type: 0 }, () => {})
    }
    Timer { interval: 5000; repeat: true; running: page.visible && !page.now.view.paused; onTriggered: { page.beat(false); if (page.card && page.now.view.position > 10) Feed.saw(page.card.bvid) } }

    // ---- 赞这些：先在界面上变，失败再改回来
    function able() { if (Account.signedIn) return true; login(); return false }
    function change(key, value, path, form, good, bad) {
        if (!able()) return
        const was = mine, now_ = card
        mine = Object.assign({}, mine, { [key]: value })
        Account.post(path, form, (data, error) => { if (error) { if (card === now_) { mine = was; bad?.() } say(error) } else good?.(data) })
    }
    function like() { const on = !mine.like; if (Account.signedIn) { bump("like", on ? 1 : -1); if (on) pop("like") } change("like", on, "/x/web-interface/archive/like", scene({ aid: card.aid, like: on ? 1 : 2 }), null, () => bump("like", on ? -1 : 1)) }
    function follow() { const on = !mine.follow; change("follow", on, "/x/relation/modify", { fid: card.mid, act: on ? 1 : 2, re_src: 11 }, () => say(on ? "关注成功" : "已取消关注")) }
    function askCoin() { if (!able()) return; const room = (more_.copyright === 2 ? 1 : 2) - mine.coin; if (room <= 0) say("对本稿件的投币枚数已用完"); else purse.ask(room) }
    // 和视频页一样，把真实的观看情况一起带上，不然投币会回「账号异常」
    property real lived: 0
    onCardChanged: lived = 0
    Timer { interval: 1000; repeat: true; running: page.visible && !!page.card && page.now.view.ready && !page.now.view.paused && !page.now.view.ended && !page.now.view.waiting; onTriggered: page.lived++ }
    function scene(more) { return Object.assign({ cross_domain: true, eab_x: now.view.paused ? 2 : 1, ramval: Math.round(lived), source: "web_normal", ga: 1 }, more) }
    function coins(n, liking) {
        const now_ = card
        Account.post("/x/web-interface/coin/add", scene({ aid: now_.aid, multiply: n, select_like: liking ? 1 : 0 }), (data, error) => {
            if (error) return say(error)
            if (card !== now_) return
            const liked = data?.like === true && !mine.like
            mine = Object.assign({}, mine, { coin: mine.coin + n }, liked ? { like: true } : {})
            bump("coin", n); pop("coin")
            if (liked) { bump("like", 1); pop("like") }
            say("投币成功")
        })
    }
    function triple() {
        if (!able()) return
        const now_ = card, was = mine
        Account.post("/x/web-interface/archive/like/triple", scene({ aid: now_.aid }), (data, error) => {
            if (error) return say(error)
            if (card !== now_) return
            const got = { like: data?.like === true, coin: data?.coin === true, favorite: data?.fav === true }
            mine = Object.assign({}, mine, { like: got.like || was.like, coin: got.coin ? was.coin + (data.multiply || 1) : was.coin, favorite: got.favorite || was.favorite })
            if (got.like && !was.like) bump("like", 1)
            if (got.coin) bump("coin", data.multiply || 1)
            if (got.favorite && !was.favorite) bump("favorite", 1)
            for (const key in got) if (got[key]) pop(key)
            // 三样都成了才放烟花
            if (got.like && got.coin && got.favorite) { say("三连成功"); fireworks.go() } else say("三连没有全部成功")
        })
    }
    function speak() { talking = !talking; if (talking && talk.oid !== card.aid) { talk.link = "https://www.bilibili.com/video/" + card.bvid; talk.count = stat.reply ?? 0; talk.start(card.aid, card.mid) } }
    function nah(how) {
        const one = card
        if (!one) return
        // 后面已经排好的同一个 UP 的也撤掉
        const skip = drop => { const n = at; if (drop) list = list.filter((c, i) => i <= n || !drop(c)); if (at + 1 < list.length) show(at + 1, 1); else { onward = true; more() } }
        const mute = () => { if (one.name && !Prefs.feedBlockUps.includes(one.name)) Prefs.feedBlockUps = Array.from(Prefs.feedBlockUps).concat([one.name]).slice(-300) }
        const same = c => c.mid === one.mid
        if (how === "video") { Prefs.feedHideVideos = Array.from(Prefs.feedHideVideos).filter(b => b !== one.bvid).concat([one.bvid]).slice(-500); say("以后不再推荐这个视频"); return skip(null) }
        if (how === "up") { mute(); say("不再推荐 " + one.name + "，可以在「页面净化」里恢复"); return skip(same) }
        if (!Account.signedIn) return able()
        Account.post("/x/relation/modify", { fid: one.mid, act: 5, re_src: 11 }, (data, error) => { if (error) return say(error); mute(); say("已拉黑 " + one.name); if (card === one) skip(same) })
    }
    property bool onward: false
    onListChanged: if (onward && at + 1 < list.length) { onward = false; Qt.callLater(() => page.show(page.at + 1, 1)) }
    function share() { App.copy(card.title + " https://www.bilibili.com/video/" + card.bvid); say("链接已复制") }
    function shoot(text) {
        if (!able() || !text.trim()) return
        const v = now.view, now_ = card
        Account.post("/x/v2/dm/post", { type: 1, oid: now_.cid, msg: text.trim(), bvid: now_.bvid, progress: Math.floor(v.position * 1000), color: 16777215, fontsize: 25, pool: 0, mode: 1, rnd: Date.now() * 1000 }, (data, error) => { if (error) return say(error); if (card === now_) now.rain.add(text.trim(), 1, 25, "#ffffff") })
    }
    CoinDialog { id: purse; parent: page.sheets; onClosed: page.forceActiveFocus(); onGive: (n, liking) => page.coins(n, liking) }
    FolderDialog { id: folders; parent: page.sheets; onClosed: page.forceActiveFocus(); onSay: text => page.say(text); onChanged: on => { if (on !== page.mine.favorite) { page.bump("favorite", on ? 1 : -1); if (on) page.pop("favorite") } page.mine = Object.assign({}, page.mine, { favorite: on }) } }
    Talk { id: talk; kind: 1; about: page.now?.card?.title ?? ""; onSay: text => page.say(text); onLogin: page.login(); onSeek: t => page.now.view.seek(t); onOpen: href => { const who = href.match(/space\.bilibili\.com\/(\d+)/), film = href.match(/video\/(BV[0-9A-Za-z]{10})/); if (who) page.space(who[1]); else if (film) page.play({ bvid: film[1], title: "" }); else page.web(href) } }

    // ---- 三秒不动鼠标，盖在画面上的都收起来
    readonly property bool pinned: words.editing || talking || charge.running || onTools.hovered
    readonly property bool veil: (awake || pinned) && !clean
    function wake() { awake = true; doze.restart() }
    Timer { id: doze; interval: 3000; onTriggered: if (page.pinned) restart(); else page.awake = false }
    function hint(text) { bubble.text = text; bubble.opacity = 1; fade.restart() }
    function toggle() { now.view.paused = !now.view.paused }
    focus: true
    Keys.onPressed: event => {
        event.accepted = true
        switch (event.key) {
        case Qt.Key_Down: case Qt.Key_PageDown: if (!event.isAutoRepeat) page.forth(); break
        case Qt.Key_Up: case Qt.Key_PageUp: if (!event.isAutoRepeat) page.back(); break
        case Qt.Key_Space: if (!event.isAutoRepeat) page.toggle(); break
        case Qt.Key_Left: page.now.view.seek(page.now.view.position - 5); break
        // 点一下往后五秒，按住是快进
        case Qt.Key_Right: if (!event.isAutoRepeat) held.restart(); break
        case Qt.Key_F: if (!event.isAutoRepeat) page.full(); break
        case Qt.Key_Return: case Qt.Key_Enter: if (words.visible && box.visible) { page.wake(); words.forceActiveFocus() } break
        case Qt.Key_M: Prefs.playerMuted = !Prefs.playerMuted; page.hint(Prefs.playerMuted ? "已静音" : "已取消静音"); break
        case Qt.Key_C: if (!event.isAutoRepeat) page.speak(); break
        case Qt.Key_D: Prefs.dmOn = !Prefs.dmOn; page.hint(Prefs.dmOn ? "弹幕已打开" : "弹幕已关闭"); break
        case Qt.Key_Escape: if (page.talking) page.talking = false; else if (page.clean) page.clean = false; else page.home(); break
        default: event.accepted = false
        }
    }
    property bool rushing: false
    Timer { id: held; interval: 300; onTriggered: { page.rushing = true; if (page.now.view.paused) page.now.view.paused = false } }
    Keys.onReleased: event => {
        if (event.key !== Qt.Key_Right || event.isAutoRepeat) return
        event.accepted = true
        const brief = held.running
        held.stop()
        if (rushing) rushing = false; else if (brief) now.view.seek(now.view.position + 5)
    }
    onActiveFocusChanged: if (!activeFocus) { held.stop(); rushing = false }
    // 最小化就停，还原再接着放
    property bool rested: false
    readonly property bool folded: Window.window?.visibility === Window.Minimized
    onFoldedChanged: { if (!visible) return; if (folded) { rested = !now.view.paused; now.view.paused = true } else if (rested) { rested = false; now.view.paused = false } }
    readonly property real talkW: talking ? Math.max(320, Math.min(460, width * .34)) : 0
    property real room: talkW
    Behavior on room { enabled: !Theme.still; NumberAnimation { duration: 460; easing: Curves.ease } }

    Rectangle { anchors.fill: parent; color: "black" }
    Item {
        id: stage
        width: page.width - page.room; height: page.height
        clip: true
        Reel { id: first; width: parent.width; height: parent.height; desk: page.self; onOver: page.forth() }
        Reel { id: second; width: parent.width; height: parent.height; y: page.height; desk: page.self; onOver: page.forth() }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: page.awake || page.pinned || page.clean ? Qt.ArrowCursor : Qt.BlankCursor
            property real spun: 0
            Timer { id: calm; interval: 220; onTriggered: parent.spun = 0 }
            onPositionChanged: page.wake()
            onClicked: { page.forceActiveFocus(); page.toggle() }
            // 触控板一下会来很多次小的滚动，攒够一格才翻
            onWheel: wheel => { if (slide.running) return; spun += wheel.angleDelta.y; calm.restart(); if (Math.abs(spun) < 100) return; const down_ = spun < 0; spun = 0; if (down_) page.forth(); else page.back() }
        }
        Label { visible: !!text; anchors.centerIn: parent; text: page.now.wrong || (!page.list.length ? page.wrong : ""); px: 15; color: "white"; shadow: true }
        // 停着的时候，中间一个播放标志
        RateHint { anchors.horizontalCenter: parent.horizontalCenter; y: 18; on: page.rushing }
        PauseMark { anchors.centerIn: parent; width: 80; height: 80; on: page.now.view.paused && page.now.view.ready && !slide.running; onClicked: page.toggle() }
        Item {
            id: bubble
            property string text
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * .14; width: said.implicitWidth + 28; height: 36; opacity: 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Timer { id: fade; interval: 900; onTriggered: bubble.opacity = 0 }
            Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc141414" }
            Label { id: said; anchors.centerIn: parent; text: bubble.text; px: 14; bold: true; color: "white" }
        }
        // ---- 盖在画面上的
        Item {
            id: veil
            anchors.fill: parent
            visible: opacity > 0 && !!page.card
            opacity: page.veil ? 1 : 0
            Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 300 } }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 220; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#99000000" } } }
            Item {
                objectName: "reelDetail"
                anchors { right: parent.right; rightMargin: 20 } y: page.tucked ? 62 : 18; width: 84; height: 32
                Plate { anchors.fill: parent; radius: 16; plain: true; color: open_.hovered ? "#e6303034" : "#b3171719" }
                Label { anchors.centerIn: parent; text: "看详情"; px: 13; bold: true; color: "white" }
                HoverHandler { id: open_; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: page.play({ bvid: page.card.bvid, aid: page.card.aid, cid: page.card.cid, title: page.card.title, cover: page.card.cover }) }
            }
            StageButton { id: sharp; objectName: "reelQuality"; visible: Prefs.swipeQualityControls && page.now.qualities.length > 0; anchors { right: parent.right; rightMargin: 120 } y: page.tucked ? 68 : 24; text: page.now.qualities.find(q => q.id === page.now.quality)?.name ?? "清晰度"; menu: StageMenu { button: sharp; width: 110; height: sharpList.implicitHeight; MenuList { id: sharpList; tag: "reelQn"; items: page.now.qualities.map(q => ({ name: String(q.id), text: q.name, on: page.now.quality === q.id, act: () => page.now.pick(q.id) })) } } }
            Column {
                anchors { right: parent.right; rightMargin: 18 } y: parent.height * .42 - 40; spacing: 8
                Repeater {
                    model: [-1, 1]
                    Item { id: way; required property int modelData; objectName: modelData > 0 ? "reelNext" : "reelBack"; width: 36; height: 36; opacity: modelData < 0 && page.at === 0 ? .35 : 1; Plate { anchors.fill: parent; radius: 18; plain: true; color: lit.hovered ? "#a6000000" : "#66000000" } Icon { anchors.centerIn: parent; size: 18; name: "chevron"; rotation: way.modelData > 0 ? 0 : 180; color: "white" } HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor } Tap { onTapped: if (way.modelData > 0) page.forth(); else page.back() } }
                }
            }
            // ---- 左下角：谁发的、标题、简介
            Column {
                id: info
                x: 20; anchors { bottom: parent.bottom; bottomMargin: 26 } width: Math.min(520, tools.x - 40, page.width > 1000 && !page.talking ? parent.width * .36 - 40 : 9999); spacing: 8
                Row {
                    spacing: 10; height: 36
                    Picture { width: 36; height: 36; circle: true; radius: 18; address: page.card?.face || page.more_.owner?.face || ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.space(page.card.mid) } }
                    Label { objectName: "reelName"; height: 36; raw: true; text: page.card?.name ?? ""; px: 15; bold: true; color: "white"; shadow: true; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.space(page.card.mid) } }
                    Item { objectName: "reelFollow"; y: 6; width: bond.implicitWidth + 20; height: 24; Plate { anchors.fill: parent; radius: 6; plain: true; color: page.mine.follow ? "#40ffffff" : "#fb7299" } Label { id: bond; anchors.centerIn: parent; text: page.mine.follow ? "已关注" : "+ 关注"; px: 12; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.follow() } }
                }
                Item {
                    width: parent.width; height: name.height
                    Label { id: name; width: page.wide ? parent.width - 30 : Math.min(implicitWidth, parent.width - 30); wrapMode: page.wide ? Text.Wrap : Text.NoWrap; lines: page.wide ? 4 : 1; elide: Text.ElideRight; raw: true; text: page.card?.title ?? ""; px: 15; line: 22; bold: true; color: "white"; shadow: true }
                    Item { objectName: "reelMore"; visible: !!page.more_.desc && page.more_.desc !== "-"; x: name.width + 6; width: 22; height: 22; Plate { anchors.fill: parent; radius: 11; plain: true; color: "#40ffffff" } Icon { anchors.centerIn: parent; size: 12; name: "chevron"; color: "white"; rotation: page.wide ? 0 : 180; Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } } } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: page.wide = !page.wide } }
                }
                Item {
                    width: parent.width; height: page.wide ? Math.min(160, about.implicitHeight) : 0; clip: true; visible: height > 0
                    Behavior on height { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } }
                    Label { id: about; width: parent.width; wrapMode: Text.Wrap; lines: 8; elide: Text.ElideRight; raw: true; text: page.more_.desc ?? ""; px: 13; line: 20; color: "#d9ffffff" }
                }
            }
            // ---- 中间：发弹幕
            Item {
                id: box
                readonly property bool nest: true
                visible: page.width > 1000 && !page.talking
                anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: Math.min(0, parent.width / 2 - tools.width - 44 - width / 2); bottom: parent.bottom; bottomMargin: 30 } width: Math.max(240, Math.min(440, parent.width * .28)); height: 32
                Plate { anchors.fill: parent; radius: 8; plain: true; color: words.editing ? "#99000000" : "#9e18191c" }
                // 鼠标放上去、点进去都有反应
                Rectangle { anchors.fill: parent; radius: 8; antialiasing: true; color: "transparent"; border { width: 1; color: words.editing ? "#00aeec" : typeHere.hovered ? "#8000aeec" : "#0000aeec" } Behavior on border.color { ColorAnimation { duration: 200 } } }
                HoverHandler { id: typeHere }
                Item { objectName: "reelRain"; x: 4; y: 4; width: 24; height: 24; Plate { anchors.fill: parent; radius: 6; plain: true; color: Prefs.dmOn ? "#00aeec" : "#2effffff" } Label { anchors.centerIn: parent; text: "弹"; px: 13; bold: true; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: Prefs.dmOn = !Prefs.dmOn } }
                TextLine { id: words; name: "reelInput"; x: 36; width: parent.width - 100; height: 28; anchors.verticalCenter: parent.verticalCenter; px: 13; maximumLength: 100; color: "white"; hintColor: "#9effffff"; hint: Account.signedIn ? "发个弹幕呗~" : "登录后才能发弹幕"; enabled: Account.signedIn; onAccepted: { page.shoot(text); text = ""; page.forceActiveFocus() } onEscaped: page.forceActiveFocus() }
                Item { objectName: "reelSend"; anchors { right: parent.right; rightMargin: 3 } y: 3; width: 50; height: 26; Plate { anchors.fill: parent; radius: 6; plain: true; color: "#00aeec" } Label { anchors.centerIn: parent; text: "发送"; px: 13; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: { if (!Account.signedIn) return page.login(); page.shoot(words.text); words.text = ""; page.forceActiveFocus() } } }
            }
            // ---- 最底下：进度条
            MouseArea {
                id: rail
                objectName: "reelRail"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 14
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
                readonly property real part: pressed ? Math.max(0, Math.min(1, mouseX / width)) : page.now.view.duration > 0 ? page.now.view.position / page.now.view.duration : 0
                readonly property bool lit: containsMouse || pressed
                onReleased: page.now.view.seek(part * page.now.view.duration)
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: rail.lit ? 6 : 3; color: "#38ffffff"; Behavior on height { NumberAnimation { duration: 180 } } }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width * rail.part; height: rail.lit ? 6 : 3; color: "#00aeec"; Behavior on height { NumberAnimation { duration: 180 } } }
                Rectangle { x: parent.width * rail.part - 6; y: 5; width: 12; height: 12; radius: 6; antialiasing: true; scale: rail.lit ? 1 : 0; Behavior on scale { NumberAnimation { duration: 180 } } }
                Label { visible: rail.lit; anchors { right: parent.right; rightMargin: 16 } y: -16; height: 16; text: Words.clock(Math.floor(rail.part * page.now.view.duration)) + " / " + Words.clock(Math.floor(page.now.view.duration)); px: 12; color: "white"; shadow: true }
            }
        }
        // ---- 右下角一排。清屏以后只留最后那个
        Row {
            id: tools
            anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 26 } spacing: page.width > 1000 && !page.talking ? 22 : 14
            visible: !!page.card
            HoverHandler { id: onTools }
            Repeater {
                id: icons
                model: [["like", "thumb", "点赞"], ["coin", "coin", "投币"], ["favorite", "star", "收藏"], ["talk", "chat", "评论"], ["share", "share", "分享"], ["nope", "forbid", "不想看"], ["clean", page.clean ? "hidden" : "eye", "清屏"]]
                Item {
                    id: tool
                    required property var modelData
                    required property int index
                    readonly property string key: modelData[0]
                    function pop() { bounce.restart(); ring.go() }
                    SequentialAnimation { id: bounce; NumberAnimation { target: tool; property: "kick"; to: Theme.still ? 1 : 1.35; duration: 130; easing.type: Easing.OutQuad } NumberAnimation { target: tool; property: "kick"; to: 1; duration: 520; easing: Curves.spring } }
                    property real kick: 1
                    Burst { id: ring; x: 0; y: 4; width: parent.width; height: 30 }
                    readonly property bool on: key === "like" ? page.mine.like : key === "coin" ? page.mine.coin > 0 : key === "favorite" ? page.mine.favorite : key === "talk" && page.talking
                    readonly property real sum: ({ like: page.stat.like, coin: page.stat.coin, favorite: page.stat.favorite, talk: page.stat.reply, share: page.stat.share })[key] ?? 0
                    objectName: "reel-" + key
                    width: 44; height: 60
                    opacity: page.veil || (page.clean && key === "clean" && page.awake) ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 300 } }
                    Rectangle { visible: tool.key === "coin"; anchors.centerIn: art; width: 27; height: 27; radius: 13.5; antialiasing: true; color: "transparent"; border { width: 2.4; color: art.color } scale: art.scale }
                    Icon { id: art; anchors.horizontalCenter: parent.horizontalCenter; y: 4; size: 30; name: tool.modelData[1]; color: tool.on ? "#00aeec" : "white"; scale: (tap.pressed ? .85 : hot.hovered ? 1.08 : 1) * tool.kick; Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 160; easing: Curves.ease } } }
                    Rectangle { visible: charge.running && tool.index < 3; x: 4; y: 42; width: 36 * charge.part; height: 2; radius: 1; color: "#00aeec" }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 42; height: 16; text: tool.sum > 0 ? Words.amount(tool.sum + (page.bumps[tool.key] ?? 0)) : tool.modelData[2]; px: 13; bold: true; color: "white"; shadow: true }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap {
                        id: tap
                        onPressedChanged: if (tool.key === "like") { if (pressed) charge.restart(); else charge.stop() }
                        onTapped: { if (charge.done) { charge.done = false; return } if (tool.key === "like") page.like(); else if (tool.key === "coin") page.askCoin(); else if (tool.key === "favorite") { if (page.able()) folders.ask(page.card.aid) } else if (tool.key === "talk") page.speak(); else if (tool.key === "share") page.share(); else if (tool.key === "nope") nope.open = !nope.open; else page.clean = !page.clean }
                    }
                }
            }
        }
        // ---- 不想看：前两个只在这台电脑上算数，最后一个才是真的拉黑。选完就换下一条
        Item {
            anchors.fill: parent; visible: nope.open
            Tap { onTapped: nope.open = false }
        }
        PopCard {
            id: nope
            objectName: "reelNope"
            anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 100 }
            width: 162; height: 6 * 2 + 3 * 36; corner: 12; small: .94; originX: width * .8; originY: height; rise: 6
            color: "#f227272b"; shadeBlur: 40; shadeY: 14; shadeColor: "#66000000"
            Column {
                x: 6; y: 6
                Repeater {
                    model: [["video", "不看这个视频"], ["up", "不看这个 UP 主"], ["block", "拉黑 UP 主"]]
                    Item {
                        id: way
                        required property var modelData
                        objectName: "nope-" + modelData[0]
                        width: 150; height: 36
                        Rectangle { anchors.fill: parent; radius: 8; antialiasing: true; color: "white"; opacity: warm.hovered ? .09 : 0 }
                        Label { x: 12; anchors.verticalCenter: parent.verticalCenter; text: way.modelData[1]; px: 13; color: "white" }
                        HoverHandler { id: warm; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: { nope.open = false; page.nah(way.modelData[0]) } }
                    }
                }
            }
        }
        Burst { id: fireworks; big: true; anchors.centerIn: parent; width: 1; height: 1 }
        // 按住点赞一秒半：一键三连
        NumberAnimation { id: charge; property real part: 0; property bool done: false; target: charge; property: "part"; from: 0; to: 1; duration: 1500; onStarted: done = false; onFinished: { done = true; page.triple() } }
    }
    // ---- 评论：从右边推出来，画面让开
    Item {
        x: page.width - page.room; width: Math.max(320, Math.min(460, page.width * .34)); height: page.height
        visible: page.room > 1
        Rectangle { anchors.fill: parent; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
        Smooth {
            id: view
            objectName: "reelTalk"
            anchors { fill: parent; topMargin: page.tucked ? 44 : 8 }
            contentHeight: remarks.height + 40
            TalkView { id: remarks; x: 16; y: 10; width: parent.width - 32; side: true; talk: talk; desk: booth_; view: view; base: 10 }
        }
    }
    MomentDesk {
        id: booth_
        anchors.fill: parent
        sheets: page.sheets; view: view
        onPlay: card => page.play(card)
        onSpace: mid => page.space(mid)
        onWeb: url => page.web(url)
        onSay: text => page.say(text)
        onLogin: page.login()
        onLook: (pictures, at) => page.look(pictures, at)
        onSave: address => page.save(address)
        onFiles: page.files()
        onFreed: page.forceActiveFocus()
    }
}
