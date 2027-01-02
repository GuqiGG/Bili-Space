import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态页。设置里开着「关注动态卡片」是一格一格的卡片，关掉是网页原来的三栏单列
Item {
    id: page
    // 现在看的：kind（all video pgc article）、up（只看谁）
    property var what: ({})
    property Item sheets
    property var me: null
    property var lives: []
    property int liveCount: 0
    property var ups: []
    property string upsNext: ""
    property bool upsMore: false
    property var seen: ({})
    property real landing: 0
    property bool shown: false
    // 有几条新的
    property int fresh: 0
    readonly property alias booth: booth_
    readonly property alias list: list
    readonly property string kind: what.kind || "all"
    readonly property string up: what.up || ""
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property bool cards: Prefs.dynamicCards !== false
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal visit(string tab)
    signal web(string url)
    signal say(string text)
    signal login
    signal search(string word)
    signal look(var pictures, int at)
    signal save(string address)
    signal files
    signal freed

    readonly property real sideW: cards && width >= 1560 ? 264 : 194
    // 卡片：两边留 28，中间最宽 1680。单列：三栏 194 + 556 + 246 居中，窗口窄了右栏收起
    readonly property bool third: !cards && width >= 1060
    readonly property real mainW: cards ? Math.min(1680, width - 56 - sideW - 28) : width >= 1500 ? 720 : 556
    readonly property real left_: cards ? 28 : Math.max(20, (width - sideW - 12 - mainW - (third ? 12 + 246 : 0)) / 2)
    readonly property real mainX: left_ + sideW + (cards ? 28 : 12)
    readonly property real top_: cards ? 8 : 24
    function amount(n) { return Words.amount(n ?? 0) }

    function open(next, y) {
        const same = shown && !list.wrong && JSON.stringify(next ?? {}) === JSON.stringify(what)
        // 从别处退回来，东西还在
        if (same && (list.count || list.busy)) return
        landing = y || 0
        what = next ?? {}
        if (!shown) { shown = true; portal() }
        list.load()
        if (up) seen = Object.assign({}, seen, { [up]: true })
        const top = Math.min(view.contentY, publish.height + 8)
        view.contentY = view.goal = landing ? 0 : up || kind !== "all" ? top : 0
    }
    function reload() { fresh = 0; seen = ({}); portal(); list.load(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    function settled() { if (landing && list.flow.height > landing) Qt.callLater(() => { scrollTo(landing); landing = 0 }) }
    function pick(mid) { if (mid !== up) go(mid ? { up: mid } : {}); else if (!mid) reload() }
    function portal() {
        hot.load()
        if (!Account.signedIn) { me = null; lives = []; ups = []; return }
        Account.get("/x/polymer/web-dynamic/v1/portal", { up_list_more: 1, web_location: "333.1365" }, (data, error) => {
            if (error) return
            me = data?.my_info ?? null
            lives = Array.from(data?.live_users?.items ?? []); liveCount = data?.live_users?.count ?? 0
            ups = Array.from(data?.up_list?.items ?? []); upsNext = data?.up_list?.offset ?? ""; upsMore = data?.up_list?.has_more === true
        })
    }
    property bool asking: false
    function moreUps() {
        if (asking || !upsMore) return
        asking = true
        Account.get("/x/polymer/web-dynamic/v1/uplist", { offset: upsNext, platform: "web", web_location: "333.1365" }, (data, error) => { asking = false; if (error) { upsMore = false; return } const got = Array.from(data?.items ?? []), have = new Set(ups.map(u => String(u.mid))); ups = ups.concat(got.filter(u => !have.has(String(u.mid)))); upsNext = data?.offset ?? ""; upsMore = data?.has_more === true && got.length > 0 })
    }
    // 半分钟问一次有没有新的，和网页一样；窗口不在前面就不问
    Timer {
        interval: App.testing ? 1500 : 30000; repeat: true
        running: page.visible && Account.signedIn && !page.up && (Application.active || App.testing) && !!list.newest
        onTriggered: Account.get("/x/polymer/web-dynamic/v1/feed/all/update", { type: page.kind, update_baseline: list.newest, web_location: "333.1365" }, (data, error) => { if (!error) page.fresh = Number(data?.update_num ?? 0) })
    }
    Connections { target: Account; function onSwitched() { page.shown = false; page.me = null; if (page.visible) page.open(page.what, 0) } }
    onVisibleChanged: if (!visible) booth_.shut()

    Rectangle { anchors.fill: parent; color: Theme.dark ? Theme.page : "#d3e9e8" }
    // 浅色时网页有张底图
    Image { visible: !Theme.dark; anchors.fill: parent; source: Theme.dark ? "" : Account.picture("https://i0.hdslb.com/bfs/static/jinkela/long/images/dynamic/bg.png"); fillMode: Image.PreserveAspectCrop; verticalAlignment: Image.AlignBottom; asynchronous: true; mipmap: true }
    Smooth {
        id: view
        objectName: "momentsView"
        anchors.fill: parent
        contentHeight: Math.max(height, main.y + main.height + 40)
        MomentAside { id: aside; x: page.left_; y: page.top_; width: page.sideW; desk: page; me: page.me; lives: page.lives; liveCount: page.liveCount; stick: view.contentY - page.top_ }
        HotList { id: hot; visible: page.third; x: page.mainX + page.mainW + 12; y: page.top_; width: 246; desk: page; stick: view.contentY - page.top_ }
        Item {
            id: main
            x: page.mainX; y: page.top_; width: page.mainW
            height: list.y + list.height
            PublishBox { id: publish; visible: Account.signedIn; width: parent.width; desk: booth_ }
            UpStrip { id: strip; visible: page.ups.length > 0; y: publish.height + 8; width: parent.width; ups: page.ups; at: page.up; more: page.upsMore; seen: page.seen; onPicked: mid => page.pick(mid); onHungry: page.moreUps() }
            readonly property real below: (publish.visible ? publish.height + 8 : 0) + (strip.visible ? strip.height + 8 : 0)
            Item {
                id: tabs
                visible: !page.up && Account.signedIn
                y: main.below; width: parent.width; height: 48
                Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#161618" : "#fafafa" }
                property real mark: 28
                Repeater {
                    model: [["全部", "all"], ["视频投稿", "video"], ["追番追剧", "pgc"], ["专栏", "article"]]
                    Label {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool on: page.kind === modelData[1]
                        objectName: "momentTab-" + modelData[1]
                        x: [20, 82, 174, 266][index]; height: 48; text: modelData[0]; px: 15; bold: on; color: on || hot_.hovered ? "#00aeec" : Theme.text2
                        onOnChanged: if (on) tabs.mark = Qt.binding(() => x + (index % 3 ? 30 : 15) - 7)
                        Component.onCompleted: if (on) tabs.mark = Qt.binding(() => x + (index % 3 ? 30 : 15) - 7)
                        HoverHandler { id: hot_; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: if (!tab.on) page.go(tab.modelData[1] === "all" ? {} : { kind: tab.modelData[1] }); else page.reload() }
                    }
                }
                // 卡片和网页原来的单列，在这儿直接换，不用去设置里找
                Item {
                    objectName: "momentShape"
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: shape_.implicitWidth + 44; height: 32
                    Plate { anchors.fill: parent; radius: 10; plain: true; color: swap_.hovered ? Theme.bone : "transparent" }
                    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; size: 18; name: page.cards ? "rows" : "tiles"; color: swap_.hovered ? "#00aeec" : Theme.text2 }
                    Label { id: shape_; x: 34; height: 32; text: page.cards ? "换成网页版样式" : "换成卡片样式"; px: 13; color: swap_.hovered ? "#00aeec" : Theme.text2 }
                    HoverHandler { id: swap_; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: Prefs.dynamicCards = !page.cards }
                }
                Rectangle { x: tabs.mark; y: 38; width: 14; height: 2; radius: 1; color: "#00aeec"; Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } } }
            }
            // 有新的
            Item {
                id: news
                objectName: "momentsNew"
                visible: page.fresh > 0 && !page.up
                y: tabs.y + 56; width: parent.width; height: 42
                Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#fafafa" }
                Label { anchors.centerIn: parent; text: "有新动态，点击查看"; px: 14; color: again.hovered ? "#40c5f1" : "#00aeec" }
                HoverHandler { id: again; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: page.reload() }
            }
            MomentList {
                id: list
                y: main.below + (tabs.visible ? 56 : 0) + (news.visible ? 50 : 0); width: parent.width
                desk: page; booth: booth_; feed: Account.signedIn ? "all" : "hot"; host: page.up; kind: page.kind
                tiled: page.cards; bare: !page.cards; gap: page.cards ? 14 : 8; view: view; base: page.top_ + y
                onSettled: page.settled()
            }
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
        onFreed: page.freed()
        // 自己发的要过一会儿 B站才放进列表
        onPosted: late.restart()
    }
    Timer { id: late; interval: 1500; onTriggered: if (page.visible && !page.up && page.kind === "all" && view.contentY < page.height) page.reload() }
}
