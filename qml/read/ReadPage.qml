import QtQuick
import BiliSpace
import BiliSpace.Core

// 专栏首页：上面是分区，下面是推荐的文章，一直往下加
Item {
    id: page
    // { id } 是分区编号，0 是推荐；大分区下面还有小分区
    property var what: ({})
    property var kinds: []
    property var list: []
    property int next: 1
    property bool busy: false
    property bool done: false
    property bool ready: false
    property bool shown: false
    property string wrong: ""
    property int turn: 0
    property real landing: 0
    readonly property int id_: what.id ?? 0
    // 选中的大分区。选的是小分区时是它的上一级
    readonly property var big: kinds.find(k => k.id === id_ || k.sub.some(s => s.id === id_)) ?? null
    signal go(var next)
    signal read(string cv)
    signal space(string mid)
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property real edge: Math.max(20, (width - 1080) / 2)
    readonly property real inner: width - edge * 2

    function open(next_, y) {
        const same = shown && (next_?.id ?? 0) === id_
        if (same && (list.length || busy) && y !== undefined) return
        what = next_ ?? {}
        landing = y || 0
        shown = true
        load()
        view.contentY = view.goal = 0
    }
    function reload() { load(); view.contentY = view.goal = 0 }
    function toTop() { view.glide(0, 420) }
    function load() {
        turn++
        list = []; next = 1; busy = done = ready = false; wrong = ""
        if (!kinds.length) Account.get("/x/article/categories", {}, (data, error) => { if (!error) kinds = Array.from(data ?? []).map(k => ({ id: k.id, name: k.name, sub: Array.from(k.children ?? []).map(c => ({ id: c.id, name: c.name })) })) })
        more()
    }
    function more() {
        if (busy || done) return
        const now = turn
        busy = true
        Account.get("/x/article/recommends", { cid: id_, pn: next, ps: 20, sort: 0 }, (data, error) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { wrong = error; done = true; return }
            const have = new Set(list.map(a => a.id)), got = Array.from(data ?? []).map(a => ({ id: String(a.id), title: a.title ?? "", brief: (a.summary ?? "").replace(/\s+/g, " "), cover: a.image_urls?.[0] ?? a.banner_url ?? "", mid: String(a.author?.mid ?? ""), by: a.author?.name ?? "", face: a.author?.face ?? "", kind: a.category?.name ?? "", at: a.publish_time ?? 0, view: a.stats?.view ?? 0, like: a.stats?.like ?? 0, reply: a.stats?.reply ?? 0 })).filter(a => !have.has(a.id) && have.add(a.id))
            list = list.concat(got)
            next++
            done = !got.length
            soon.restart()
        })
    }
    function hungry() { if (shown && visible && ready && !busy && !done && view.contentHeight - view.contentY - view.height < Math.max(700, height)) more() }
    Timer { id: soon; interval: 0; onTriggered: { if (page.landing) { const most = view.contentHeight - view.height; view.contentY = view.goal = Math.max(0, Math.min(page.landing, most)); if (most >= page.landing || page.done) page.landing = 0; else return page.more() } page.hungry() } }
    onVisibleChanged: Qt.callLater(hungry)

    component Chip: Item {
        id: chip
        property string text
        property bool on: false
        property real px: 14
        signal picked
        width: word.implicitWidth + 28; height: px + 18
        Plate { anchors.fill: parent; radius: height / 2; color: chip.on ? Theme.accent : hot.hovered ? Theme.edge : Theme.bone; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
        Label { id: word; anchors.centerIn: parent; text: chip.text; px: chip.px; color: chip.on ? "white" : Theme.text2 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (!chip.on) chip.picked() }
    }
    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "readView"
        anchors.fill: parent
        contentHeight: wall.y + wall.height + 90
        onContentYChanged: Qt.callLater(page.hungry)
        Column {
            id: wall
            x: page.edge; y: 24; width: page.inner; spacing: 12
            Flow {
                width: parent.width; spacing: 8
                Chip { objectName: "readKind-0"; text: "推荐"; on: page.id_ === 0; onPicked: page.go({}) }
                Repeater { model: page.kinds; Chip { required property var modelData; objectName: "readKind-" + modelData.id; text: modelData.name; on: page.big?.id === modelData.id; onPicked: page.go({ id: modelData.id }) } }
            }
            Flow {
                visible: !!page.big?.sub.length
                width: parent.width; spacing: 8
                Chip { px: 12.5; text: "全部"; on: page.id_ === page.big?.id; onPicked: page.go({ id: page.big.id }) }
                Repeater { model: page.big?.sub ?? []; Chip { required property var modelData; objectName: "readKind-" + modelData.id; px: 12.5; text: modelData.name; on: page.id_ === modelData.id; onPicked: page.go({ id: modelData.id }) } }
            }
            Repeater {
                model: page.list
                Item {
                    id: card
                    required property var modelData
                    required property int index
                    objectName: "article-" + index
                    width: page.inner; height: 148
                    Shade { corner: 16; blur: hot.hovered ? 26 : 16; offset: Qt.vector2d(0, hot.hovered ? 8 : 4); color: Theme.dark ? "#52000000" : "#14000000"; Behavior on blur { NumberAnimation { duration: 180 } } }
                    Plate { anchors.fill: parent; radius: 16; color: Theme.dark ? "#25252a" : "#ffffff" }
                    readonly property real textW: width - 40 - (pic.visible ? pic.width + 20 : 0)
                    Label { raw: true; x: 20; y: 16; width: card.textW; height: 24; elide: Text.ElideRight; text: card.modelData.title; px: 17; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1 }
                    Label { raw: true; x: 20; y: 46; width: card.textW; text: card.modelData.brief; px: 13; line: 21; lines: 2; wrapMode: Text.Wrap; elide: Text.ElideRight; color: Theme.text2 }
                    Row {
                        x: 20; y: 108; height: 24; spacing: 8
                        Item {
                            objectName: "articleBy-" + card.index
                            width: 24 + 8 + by.implicitWidth; height: 24
                            Picture { width: 24; height: 24; circle: true; address: Account.thumb(card.modelData.face, 48, 48) }
                            Label { id: by; raw: true; x: 32; height: 24; text: card.modelData.by; px: 12.5; color: own.hovered ? "#00aeec" : Theme.text2 }
                            HoverHandler { id: own; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.space(card.modelData.mid) }
                        }
                        Label { height: 24; text: [card.modelData.kind, Words.date(card.modelData.at), Words.amount(card.modelData.view) + "阅读", Words.amount(card.modelData.like) + "点赞", Words.amount(card.modelData.reply) + "评论"].filter(Boolean).join(" · "); px: 12; color: Theme.text3 }
                    }
                    Picture { id: pic; visible: !!card.modelData.cover; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } width: 186; height: 116; radius: 10; address: visible ? Account.thumb(card.modelData.cover, 372, 232) : "" }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: page.read(card.modelData.id) }
                }
            }
            Item {
                width: parent.width; height: page.list.length ? 60 : 320
                LoadMark { anchors.centerIn: parent; visible: page.busy && !page.list.length }
                Column {
                    anchors.centerIn: parent; spacing: 12
                    visible: !page.busy || page.list.length > 0
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: page.wrong || (page.done ? page.list.length ? "没有更多了" : "这里还什么都没有呢～" : "正在加载…"); px: 13; color: Theme.text3 }
                    PillButton { objectName: "readAgain"; visible: !!page.wrong; anchors.horizontalCenter: parent.horizontalCenter; text: "重试"; onClicked: page.list.length ? (page.done = false, page.wrong = "", page.more()) : page.reload() }
                }
            }
        }
    }
}
