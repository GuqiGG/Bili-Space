import QtQuick
import BiliSpace
import BiliSpace.Core

// 收藏：左边是收藏夹，右边是里面的视频
Item {
    id: favs
    property var desk
    readonly property var what: desk.what
    readonly property int page: what.page || 1
    readonly property string order: what.order || "mtime"
    property var folders: []
    property var followed: []
    property string folder: ""
    property var meta: ({})
    property var films: []
    property int total: 0
    property bool ready: false
    property string wrong: ""
    property bool openOwn: true
    property bool openFollowed: true
    property int turn: 0
    readonly property bool season: what.kind === "season"
    readonly property real sideW: desk.width < 1560 ? 190 : desk.width < 1860 ? 228 : 264
    readonly property real mainW: width - sideW - 21
    readonly property int columns: mainW < 700 ? 3 : mainW < 1100 ? 4 : mainW < 1400 ? 5 : 6
    height: Math.max(18 + side.height, 30 + main.height)

    function load() {
        const now = ++turn, id = desk.mid
        if (folders.length) return fetch()
        ready = false; wrong = ""
        Account.get("/x/v3/fav/folder/created/list-all", { up_mid: id }, (data, error) => {
            if (now !== turn) return
            folders = (data?.list ?? []).map(f => ({ id: String(f.id), title: Words.plain(f.title), count: f.media_count || 0, shut: !!(f.attr & 1) }))
            if (error || !folders.length) { ready = true; wrong = error; desk.settled() } else fetch()
        })
        Account.get("/x/v3/fav/folder/collected/list", { pn: 1, ps: 50, up_mid: id, platform: "web" }, (data, error) => { if (!error) followed = (data?.list ?? []).map(f => ({ id: String(f.id), title: Words.plain(f.title), count: f.media_count || 0, kind: f.type === 21 ? "season" : "folder" })) })
    }
    function fetch() {
        const now = ++turn
        folder = what.folder || folders[0]?.id || ""
        ready = false; wrong = ""; films = []; meta = ({}); total = 0
        const over = (error, take) => { if (now !== turn) return; ready = true; if (error) { wrong = error; return } take(); desk.settled() }
        if (season) return Account.get("/x/space/fav/season/list", { season_id: folder, pn: page, ps: 40 }, (data, error) => over(error, () => { meta = { title: data.info?.title ?? "", cover: data.info?.cover ?? "", count: data.info?.media_count ?? 0, play: data.info?.cnt_info?.play ?? 0, kind: "合集" }; total = meta.count; films = (data.medias ?? []).map(v => Words.film(v)).filter(f => f.bvid) }))
        Account.get("/x/v3/fav/resource/list", { media_id: folder, pn: page, ps: 40, keyword: what.word || "", order: order, type: what.all ? 1 : 0, tid: 0, platform: "web", web_location: 333.1387 }, (data, error) => over(error, () => {
            const i = data?.info ?? {}
            meta = { title: Words.plain(i.title ?? ""), cover: i.cover ?? "", count: i.media_count ?? 0, play: i.cnt_info?.play ?? 0, kind: i.attr & 1 ? "私密" : "公开" }
            films = (data?.medias ?? []).map(v => Words.film(v)).filter(f => f.bvid)
            total = what.word ? (page - 1) * 40 + films.length + (data?.has_more ? 40 : 0) : i.media_count ?? 0
        }))
    }
    // ---- 批量取消收藏
    property bool picking: false
    property var picked: ({})
    property bool working: false
    readonly property var chosen: films.filter(f => picked[f.aid])
    onFolderChanged: { picking = false; picked = ({}) }
    function drop() {
        const all = chosen
        if (!all.length || working) return
        desk.asking.ask("取消收藏\n是否确认取消 " + all.length + " 个视频？", () => {
            working = true
            Account.post("/x/v3/fav/resource/batch-del", { resources: all.map(f => f.aid + ":2").join(","), media_id: folder, platform: "web" }, (data, error) => { working = false; if (error) return desk.say(error); desk.say("取消收藏成功"); picked = ({}); folders = []; load() })
        })
    }
    function pick(f) { desk.visit("fav", Object.assign({ folder: f.id }, f.kind === "season" ? { kind: "season" } : {})) }
    function make() {
        const name = fresh.text.trim()
        if (!name) return desk.say("快来给你的收藏夹命名吧")
        Account.post("/x/v3/fav/folder/add", { title: name, privacy: 0 }, (data, error) => { if (error) return desk.say("添加收藏夹失败～"); fresh.text = ""; making.open = false; folders = []; load() })
    }
    component Row_: Item {
        id: row
        property var entry
        readonly property bool on: favs.folder === entry.id
        width: favs.sideW; height: 48
        Plate { anchors.fill: parent; radius: 6; plain: true; color: row.on ? "#00aeec" : hot.hovered ? Theme.dark ? "#202023" : "#f1f2f3" : "transparent" }
        Icon { x: 16; y: 14; size: 20; name: "folder"; color: row.on ? "white" : Theme.text2 }
        Label { x: 44; width: parent.width - 44 - 50; height: 48; elide: Text.ElideRight; text: row.entry.title; px: 14; bold: row.on; color: row.on ? "white" : Theme.text1 }
        Label { anchors { right: parent.right; rightMargin: 16 } height: 48; text: row.entry.count; px: 12; color: row.on ? "white" : Theme.text2 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (!row.on) favs.pick(row.entry) }
    }
    component Head: Item {
        id: top
        property string text
        property bool open: true
        signal flip
        width: favs.sideW; height: 48
        Label { x: 16; height: 48; text: top.text; px: 16; bold: true; color: Theme.text1 }
        Nib { x: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; rotation: top.open ? -90 : 90; color: Theme.text1; Behavior on rotation { NumberAnimation { duration: 200 } } }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: top.flip() }
    }
    Column {
        id: side
        y: 18
        Head { text: favs.desk.mine ? "我创建的收藏夹" : "TA创建的收藏夹"; open: favs.openOwn; onFlip: favs.openOwn = !favs.openOwn }
        Item {
            visible: favs.desk.mine && favs.openOwn
            width: favs.sideW; height: making.open ? 48 + 42 : 48
            Item {
                id: making
                property bool open: false
                objectName: "newFav"
                width: parent.width; height: 48
                Plate { anchors.fill: parent; radius: 6; plain: true; color: lit.hovered ? Theme.dark ? "#202023" : "#f1f2f3" : "transparent" }
                Icon { x: 16; y: 14; size: 20; name: "folderPlus"; color: "#00aeec" }
                Label { x: 44; height: 48; text: "新建收藏夹"; px: 14; color: Theme.text1 }
                HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { making.open = !making.open; if (making.open) fresh.forceActiveFocus() } }
            }
            Item {
                visible: making.open
                x: 10; y: 48; width: parent.width - 20; height: 34
                Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: 1; borderColor: "#00aeec" }
                TextLine { id: fresh; name: "newFavName"; maximumLength: 20; anchors { fill: parent; leftMargin: 10; rightMargin: 50 } px: 13; hint: "收藏夹名字"; color: Theme.text1; onAccepted: favs.make(); onEscaped: making.open = false }
                Label { objectName: "newFavSure"; anchors { right: parent.right; rightMargin: 10 } height: 34; text: "确定"; px: 13; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: favs.make() } }
            }
        }
        Repeater { model: favs.openOwn ? favs.folders : []; Row_ { required property var modelData; required property int index; objectName: "fav-" + index; entry: modelData } }
        Item { width: 1; height: 16 }
        Rectangle { width: favs.sideW; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
        Head { visible: favs.followed.length > 0 || favs.desk.mine; text: favs.desk.mine ? "我追的合集/收藏夹" : "TA追的合集/收藏夹"; open: favs.openFollowed; onFlip: favs.openFollowed = !favs.openFollowed }
        Repeater { model: favs.openFollowed ? favs.followed : []; Row_ { required property var modelData; required property int index; objectName: "track-" + index; entry: modelData } }
        Item { width: 1; height: 16 }
        Rectangle { visible: favs.followed.length > 0 || favs.desk.mine; width: favs.sideW; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
        Item { visible: favs.desk.mine; objectName: "favLater"; width: favs.sideW; height: 48; Label { x: 16; height: 48; text: "稍后再看"; px: 16; bold: true; color: later.hovered ? "#00aeec" : Theme.text1 } HoverHandler { id: later; cursorShape: Qt.PointingHandCursor } Tap { onTapped: favs.desk.later() } }
        Rectangle { visible: favs.desk.mine; width: favs.sideW; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
    }
    Item {
        id: main
        x: favs.sideW + 21; y: 30; width: favs.mainW
        height: 219 + (favs.films.length ? grid.height + (foot.visible ? 120 : 40) : 340)
        Folder { y: -4; width: 178; cover: favs.meta.cover ?? "" }
        Label { x: 196; height: 28; width: parent.width - 196; elide: Text.ElideRight; raw: true; text: favs.meta.title ?? ""; px: 20; bold: true; color: Theme.text1 }
        Label { visible: !!favs.meta.kind; x: 196; y: 32; height: 17; text: (favs.meta.kind ?? "") + "   视频数: " + (favs.meta.count ?? 0) + "  播放量: " + favs.desk.amount(favs.meta.play); px: 14; color: Theme.text3 }
        PlayAll { objectName: "playFav"; x: 196; y: 78; width: 124; onClicked: favs.desk.playAll(favs.meta.title ?? "收藏夹", favs.films) }
        PickBar {
            visible: favs.desk.mine && !favs.season && !favs.what.all && favs.films.length > 0
            anchors.right: parent.right; y: 78
            on: favs.picking; count: favs.chosen.length; all: favs.films.length; busy: favs.working; acts: [["取消收藏", "drop"]]
            onStart: { favs.picked = ({}); favs.picking = true }
            onStop: favs.picking = false
            onEvery: { const next = {}; if (favs.chosen.length < favs.films.length) for (const f of favs.films) next[f.aid] = true; favs.picked = next }
            onAct: favs.drop()
        }
        Rectangle { y: 136; width: parent.width; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
        Row { visible: !favs.season; y: 161; spacing: 12; Repeater { model: [["最近收藏", "mtime"], ["最多播放", "view"], ["最近投稿", "pubtime"]]; OrderChip { required property var modelData; objectName: "favorder-" + modelData[1]; text: modelData[0]; on: favs.order === modelData[1]; onClicked: if (!on) favs.desk.visit("fav", Object.assign({ folder: favs.folder, order: modelData[1] }, favs.what.word ? { word: favs.what.word, all: favs.what.all } : {})) } } }
        Item {
            visible: !favs.season
            anchors.right: parent.right; y: 161; width: 310; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: 1; borderColor: word.editing ? "#00aeec" : Theme.dark ? "#38383f" : "#e3e5e7" }
            Plate { width: 99; height: 34; plain: true; topLeft: 6; bottomLeft: 6; color: Theme.dark ? "#26262b" : "#f6f7f8"; borderWidth: 1; borderColor: Theme.dark ? "#38383f" : "#e3e5e7" }
            Label { width: 99; height: 34; horizontalAlignment: Text.AlignHCenter; text: scope.all ? "全部" : "当前"; px: 14; bold: true; color: Theme.dark ? "#d4d4dc" : Theme.text1 }
            Icon { x: 63; y: 11; size: 12; name: "chevron"; color: Theme.dark ? "#d4d4dc" : Theme.text1 }
            // 当前收藏夹，还是全部收藏夹里找
            Item { id: scope; property bool all: !!favs.what.all; objectName: "favScope"; width: 99; height: 34; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: scope.all = !scope.all } }
            TextLine { id: word; name: "favWord"; anchors { fill: parent; leftMargin: 110; rightMargin: 40 } px: 14; hint: "请输入关键词"; hintColor: Theme.text3; color: Theme.text1; text: favs.what.word ?? ""; onAccepted: ask.fire() }
            Icon { id: ask; x: parent.width - 32; y: 7; size: 20; name: "search"; color: Theme.text1; function fire() { const w = word.text.trim(); favs.desk.visit("fav", Object.assign({ folder: favs.folder }, w ? { word: w, all: scope.all } : {})) } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: ask.fire() } }
        }
        FilmGrid { id: grid; desk: favs.desk; y: 219; width: parent.width; columns: favs.columns; named: true; films: favs.films; picking: favs.picking; picked: favs.picked; onToggled: card => favs.picked = Object.assign({}, favs.picked, { [card.aid]: !favs.picked[card.aid] }); note: card => card.kept ? "收藏于" + Words.date(card.kept) : card.date; prefix: "favfilm-" }
        JumpPager { id: foot; visible: favs.films.length > 0 && pages > 1; x: (parent.width - width) / 2; y: 219 + grid.height + 60; page: favs.page; pages: Math.ceil(favs.total / 40); total: favs.total; onTurn: n => favs.desk.change({ page: n }) }
        Hollow { visible: favs.ready && !favs.films.length; y: 219; width: parent.width; empty: !favs.wrong; retry: !!favs.wrong; text: favs.wrong || (favs.what.word ? "所有收藏夹都没有相关视频_(:зゝ∠)_" : "这里还什么都没有呢～"); desk: favs.desk; onAgain: favs.load() }
    }
}
