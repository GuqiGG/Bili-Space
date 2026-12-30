import QtQuick
import BiliSpace
import BiliSpace.Core

// 投稿：视频、图文、音频。在标签栏里搜东西也落在这里（tab 是 search）
Item {
    id: posted
    property var desk
    readonly property var what: desk.what
    readonly property bool finding: desk.tab === "search"
    readonly property string sub: what.sub || "video"
    readonly property string order: what.order || "pubdate"
    readonly property int page: what.page || 1
    readonly property int size: finding ? 20 : 40
    property var films: []
    property int total: 0
    property var cards: []
    property string offset: ""
    property bool done: false
    property bool busy: false
    property bool gate: false
    property bool ready: false
    property string wrong: ""
    property int turn: 0
    property int moments: -1
    readonly property bool rowed: Prefs.spaceList === "list"
    readonly property int columns: desk.width < 960 ? 3 : desk.width < 1340 ? 4 : desk.width < 1680 ? 5 : 6
    readonly property real mainW: width - 166
    height: Math.max(side.height, body.height)

    function load() {
        turn++; films = []; cards = []; offset = ""; done = false; busy = false; gate = false; wrong = ""; ready = false; total = 0; moments = -1
        const now = turn
        if (sub === "video") {
            desk.posts({ pn: page, ps: size, tid: 0, special_type: "", order: order, index: 0, keyword: finding ? what.word : "" }, (data, error, code) => {
                if (now !== turn) return
                ready = true
                gate = code === -352 || (!error && !data?.list); wrong = gate ? "" : error
                films = (data?.list?.vlist ?? []).map(v => Words.film(v)).filter(f => f.bvid); total = data?.page?.count ?? 0
                desk.settled()
            })
        } else if (sub === "opus" && !finding) more(); else ready = true
        if (finding) feed.item?.load()
    }
    // 图文是一直往下加的
    function more() {
        if (sub !== "opus" || finding || busy || done) return
        const now = turn
        busy = true
        Account.get("/x/polymer/web-dynamic/v1/opus/feed/space", { host_mid: desk.mid, page: Math.floor(cards.length / 20) + 1, offset: offset, type: what.kind || "all", web_location: 333.1387 }, (data, error, code) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { wrong = error; done = true; return }
            cards = cards.concat((data?.items ?? []).map(o => ({ url: "https://www.bilibili.com/opus/" + o.opus_id, text: Words.plain(o.content ?? ""), likes: o.stat?.like || "0", cover: o.cover?.url ?? "", ratio: o.cover?.width > 0 ? Math.max(.5, Math.min(1.3125, o.cover.height / o.cover.width)) : 1 })))
            offset = data?.offset ?? ""; done = !data?.has_more || !offset
            desk.settled(); Qt.callLater(desk.hungry)
        })
    }

    SideNav {
        id: side
        stick: Math.min(posted.desk.stick, Math.max(0, posted.height - height))
        items: posted.finding ? [["视频", "video", posted.total || ""], ["动态", "dynamic", posted.moments < 0 ? "" : posted.moments]] : [["视频", "video", posted.desk.counts.video ?? ""], ["图文", "opus", posted.desk.counts.opus ?? ""], ["音频", "audio", posted.desk.counts.audio ?? ""]]
        at: posted.sub
        onPicked: id => posted.desk.visit(posted.desk.tab, Object.assign(id === "video" ? {} : { sub: id }, posted.finding ? { word: posted.what.word } : {}))
    }
    Item {
        id: body
        x: 166; width: posted.mainW
        height: posted.sub === "video" ? list.y + (posted.films.length ? grid.height + (foot.visible ? 120 : 40) : 340) : posted.sub === "opus" ? 64 + (posted.cards.length ? wall.height + 40 : 340) : posted.sub === "audio" ? 64 + (songs.item?.height ?? 340) : posted.finding ? feed.height : 340
        Label { height: 34; text: posted.sub === "video" ? posted.desk.mine ? "我的视频" : "TA的视频" : posted.sub === "audio" ? posted.desk.mine ? "我的音频" : "TA的音频" : ""; px: 24; bold: true; color: Theme.text1 }
        // ---- 视频
        PlayAll { objectName: "playPosted"; visible: posted.sub === "video" && !posted.finding && posted.films.length > 0; anchors.right: parent.right; onClicked: posted.desk.playAll(posted.desk.mine ? "我的视频" : "TA的视频", posted.films) }
        Label { visible: posted.finding && posted.sub === "video" && posted.ready; y: 50; height: 20; text: "共找到关于\"" + posted.what.word + "\"的 " + posted.total + " 个视频"; px: 14; color: Theme.text1 }
        Item {
            id: list
            visible: posted.sub === "video"
            y: (posted.finding ? 100 : 64) + 64; width: parent.width
            Row { y: -64; spacing: 12; Repeater { model: [["最新发布", "pubdate"], ["最多播放", "click"], ["最多收藏", "stow"]]; OrderChip { required property var modelData; objectName: "order-" + modelData[1]; text: modelData[0]; on: posted.order === modelData[1]; onClicked: if (!on) posted.desk.visit(posted.desk.tab, Object.assign({ order: modelData[1] }, posted.finding ? { word: posted.what.word } : {})) } } }
            FilmGrid { id: tiles_; visible: !posted.rowed; desk: posted.desk; width: parent.width; columns: posted.columns; films: posted.rowed ? [] : posted.films; own: posted.desk.mine }
            FilmRows { id: rows_; visible: posted.rowed; desk: posted.desk; width: parent.width; films: posted.rowed ? posted.films : []; own: posted.desk.mine }
            Item { id: grid; height: posted.rowed ? rows_.height : tiles_.height }
            // 一格一格、一行一行，选过的记下来
            Row {
                anchors.right: parent.right; y: -64; spacing: 4
                Repeater {
                    model: [["grid", "tiles", "网格"], ["list", "rows", "列表"]]
                    Item {
                        id: way
                        required property var modelData
                        readonly property bool on: posted.rowed === (modelData[0] === "list")
                        objectName: "way-" + modelData[0]
                        width: 34; height: 34
                        Plate { anchors.fill: parent; radius: 6; plain: true; color: way.on ? Qt.alpha("#00aeec", .14) : wayHot.hovered ? Theme.bone : "transparent" }
                        Icon { anchors.centerIn: parent; size: 19; name: way.modelData[1]; color: way.on || wayHot.hovered ? "#00aeec" : Theme.text3; Behavior on color { ColorAnimation { duration: 200 } } }
                        Hint { text: way.modelData[2]; shown: wayHot.hovered && !way.on }
                        HoverHandler { id: wayHot; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: { Prefs.spaceList = way.modelData[0]; posted.desk.settled() } }
                    }
                }
            }
            JumpPager { id: foot; objectName: "postedPager"; visible: posted.films.length > 0 && pages > 1; x: (parent.width - width) / 2; y: grid.height + 60; page: posted.page; pages: Math.ceil(posted.total / posted.size); total: posted.total; onTurn: n => posted.desk.change({ page: n }) }
            Hollow { visible: posted.ready && !posted.films.length; width: parent.width; empty: !posted.gate && !posted.wrong; gate: posted.gate; retry: !!posted.wrong; text: posted.wrong || (posted.finding ? "这里什么都没有~" : "空间主人还没投过视频，这里什么也没有..."); address: posted.gate ? posted.desk.home + "/upload/video" : ""; desk: posted.desk; onAgain: posted.load() }
        }
        // ---- 图文：几列各放各的，哪列短往哪列放
        Row {
            visible: posted.sub === "opus" && !posted.finding
            spacing: 0
            Repeater {
                model: [["全部图文", ""], ["专栏", "article"], ["动态", "dynamic"]]
                Item {
                    id: kind
                    required property var modelData
                    required property int index
                    readonly property bool on: (posted.what.kind || "") === modelData[1]
                    objectName: "opus-" + modelData[1]
                    width: words.implicitWidth + 34; height: 34
                    Label { id: words; height: 34; text: kind.modelData[0]; px: 24; bold: true; color: kind.on ? Theme.text1 : hot.hovered ? "#00aeec" : Theme.text3 }
                    Rectangle { visible: kind.index < 2; x: parent.width - 17; y: 8; width: 1; height: 18; color: Theme.dark ? "#303034" : "#e3e5e7" }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: if (!kind.on) posted.desk.visit("video", { sub: "opus", kind: kind.modelData[1] }) }
                }
            }
        }
        Item {
            id: wall
            visible: posted.sub === "opus" && !posted.finding
            y: 64; width: parent.width
            readonly property int columns: posted.mainW >= 1400 ? 6 : posted.mainW >= 1100 ? 5 : posted.mainW >= 760 ? 4 : 3
            readonly property real cell: (width - (columns - 1) * 20) / columns
            readonly property var places: {
                const tops = Array(columns).fill(0)
                const out = posted.cards.map(c => {
                    const at = tops.indexOf(Math.min(...tops)), y = tops[at]
                    // 一行大概放得下几个字，算出文字占几行
                    const rows = Math.min(c.cover ? 2 : 6, Math.max(1, Math.ceil(c.text.length * (c.cover ? 14 : 12) / Math.max(1, cell - (c.cover ? 0 : 20)))))
                    const h = c.cover ? cell * c.ratio + (c.text ? 12 + rows * 17 : 0) : 20 + rows * 20 + 25
                    tops[at] += h + 20
                    return { x: at * (cell + 20), y: y, h: h, rows: rows }
                })
                return { all: out, height: Math.max(...tops, 0) }
            }
            height: places.height
            Repeater {
                model: wall.visible ? posted.cards : []
                Item {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var at: wall.places.all[index] ?? { x: 0, y: 0, h: 10, rows: 1 }
                    objectName: "card-" + index
                    x: at.x; y: at.y; width: wall.cell; height: at.h
                    Plate { visible: !card.modelData.cover; anchors.fill: parent; radius: 4; plain: true; color: Theme.bone }
                    Item {
                        visible: !!card.modelData.cover
                        width: parent.width; height: width * card.modelData.ratio
                        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
                        Picture { anchors.fill: parent; radius: 6; plain: true; address: card.modelData.cover }
                        Plate { anchors.bottom: parent.bottom; width: parent.width; height: 34; plain: true; bottomLeft: 6; bottomRight: 6; color: "#cc000000"; fading: true }
                        Row { x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; spacing: 2; Glyph { name: "thumb"; size: 16 } Label { height: 16; text: card.modelData.likes; px: 12; color: "white" } }
                    }
                    Label { x: card.modelData.cover ? 0 : 10; y: card.modelData.cover ? width * card.modelData.ratio + 6 : 10; width: parent.width - x * 2; wrapMode: Text.Wrap; lines: card.at.rows; elide: Text.ElideRight; text: card.modelData.text; px: card.modelData.cover ? 14 : 12; line: card.modelData.cover ? 17 : 20; color: hot.hovered ? "#00aeec" : Theme.text1 }
                    Row { visible: !card.modelData.cover; x: 10; y: parent.height - 27; spacing: 4; Glyph { name: "thumb"; size: 16; color: "#9499a0" } Label { height: 16; text: card.modelData.likes; px: 12; color: "#9499a0" } }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: posted.desk.web(card.modelData.url) }
                }
            }
        }
        Hollow { visible: posted.sub === "opus" && !posted.finding && posted.ready && !posted.cards.length; y: 64; width: parent.width; empty: !posted.wrong; retry: !!posted.wrong; text: posted.wrong || "空间主人还没投过图文内容，这里什么也没有..."; desk: posted.desk; onAgain: posted.load() }
        // ---- 音频
        Loader { id: songs; active: posted.sub === "audio"; visible: active; y: 64; width: parent.width; sourceComponent: AudioPart { desk: posted.desk; onSettled: posted.desk.settled() } }
        Loader { id: feed; active: posted.finding; visible: posted.sub === "dynamic"; width: Math.min(parent.width, 636); sourceComponent: MomentList { desk: posted.desk; booth: posted.desk.booth; host: posted.desk.mid; view: posted.desk.scroller; base: posted.desk.partY; word: posted.what.word ?? ""; onSettled: posted.desk.settled(); onTotalChanged: posted.moments = total } }
    }
}
