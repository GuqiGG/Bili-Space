import QtQuick
import BiliSpace
import BiliSpace.Core

// 主页：代表作，然后按 UP 主自己排的顺序放视频、收藏夹、追番、合集、投币、点赞
Item {
    id: home
    property var desk
    property var best: []
    property var films: []
    property int filmCount: 0
    property string order: "pubdate"
    property bool gate: false
    property string wrong: ""
    property var lists: []
    property var folders: []
    property var shows: []
    property int showCount: 0
    property var coins: []
    property var likes: []
    property bool ready: false
    property int turn: 0
    readonly property int columns: desk.columns
    readonly property real mainW: width - (desk.asideW ? desk.asideW + 36 : 0)
    readonly property var privacy: desk.setup.privacy ?? {}
    height: Math.max(main.height, aside.height)

    function load() {
        const now = ++turn, id = desk.mid
        let left = 0
        const ask = (path, query, take) => { left++; Account.get(path, query, (data, error, code) => { if (now !== turn) return; take(data, error, code); if (--left === 0) { ready = true; desk.settled() } }) }
        const films_ = list => (list ?? []).map(v => Words.film(v)).filter(f => f.bvid)
        ask("/x/space/masterpiece", { vmid: id }, data => best = films_(data))
        ask("/x/polymer/web-space/home/seasons_series", { mid: id, page_size: 10, page_num: 1 }, data => {
            const all = data?.items_lists ?? {}
            lists = [].concat((all.seasons_list ?? []).map(s => ({ id: s.meta.season_id, type: "season", title: s.meta.name || "合集·" + s.meta.title, total: s.meta.total, films: films_(s.archives) })), (all.series_list ?? []).map(s => ({ id: s.meta.series_id, type: "series", title: "系列·" + s.meta.name, total: s.meta.total, films: films_(s.archives) }))).filter(l => l.films.length)
        })
        ask("/x/v3/fav/folder/created/list", { up_mid: id, ps: 20, pn: 1 }, data => folders = data?.list ?? [])
        ask("/x/space/bangumi/follow/list", { vmid: id, type: 1 }, data => { shows = (data?.list ?? []).map(s => home.show(s)); showCount = data?.total ?? 0 })
        ask("/x/space/coin/video", { vmid: id }, data => coins = films_(data))
        ask("/x/space/like/video", { vmid: id }, data => likes = films_(data?.list))
        left++; sort(order, () => { if (now === turn && --left === 0) { ready = true; desk.settled() } })
    }
    function show(s) { return { title: Words.plain(s.title), cover: s.cover, about: s.evaluate ?? "", badge: s.badge ?? "", tone: s.badge_info?.bg_color ?? "", url: s.url || "https://www.bilibili.com/bangumi/play/ss" + s.season_id, lines: [[s.season_type_name, (s.areas ?? []).map(a => a.name).join("、")].filter(t => t).join(" · ")].concat(s.new_ep?.index_show ? [s.new_ep.index_show] : []) } }
    function sort(by, done) {
        const now = turn, id = desk.mid
        order = by
        desk.posts({ order: by, ps: 25, pn: 1, index: 1 }, (data, error, code) => {
            if (now !== turn || by !== order) return
            gate = code === -352 || (!error && !data?.list); wrong = gate ? "" : error
            films = (data?.list?.vlist ?? []).map(v => Words.film(v)).filter(f => f.bvid); filmCount = data?.page?.count ?? 0
            done?.()
        })
    }
    // 接口里的编号：1 稿件 2 收藏夹 3 番剧 5 投币 7 合集 10 点赞
    readonly property var parts: {
        const known = { 1: "films", 2: "folders", 3: "shows", 5: "coins", 7: "lists", 10: "likes" }
        const own = (desk.setup.index_order ?? []).map(o => known[o.id]).filter(n => n)
        return own.concat(["films", "lists", "folders", "shows", "coins", "likes"].filter(n => !own.includes(n)))
    }

    Column {
        id: main
        width: home.mainW
        Part {
            visible: !!home.desk.topFilm
            width: parent.width; title: "置顶视频"
            contentH: topRow.height
            FilmGrid { id: topRow; desk: home.desk; width: parent.width; columns: 3; films: home.desk.topFilm ? [home.desk.topFilm] : []; note: card => card.reason || card.date; prefix: "top-"; own: home.desk.mine }
        }
        Part {
            visible: home.best.length > 0
            width: parent.width; title: "代表作"
            contentH: bestRow.height
            FilmGrid { id: bestRow; desk: home.desk; width: parent.width; columns: 3; films: home.best.slice(0, 3); note: () => ""; prefix: "best-"; own: home.desk.mine }
        }
        Repeater { model: home.parts; Loader { required property string modelData; width: main.width; sourceComponent: ({ films: filmsPart, lists: listsPart, folders: foldersPart, shows: showsPart, coins: coinsPart, likes: likesPart })[modelData] } }
        Hollow { visible: home.ready && !home.gate && !home.best.length && !home.films.length && !home.lists.length && !home.folders.length && !home.shows.length && !home.coins.length && !home.likes.length && !home.wrong; width: parent.width; text: home.desk.mine ? "这里什么都没有~" : "空间主人还没投过稿，这里什么也没有..." }
    }
    Component {
        id: filmsPart
        Item {
            readonly property bool on: home.films.length > 0 || home.gate || !!home.wrong
            visible: on
            height: on ? inner.height : 0
            Part {
                id: inner
                width: parent.width; title: "视频"; amount: home.filmCount || home.desk.counts.video || ""
                contentH: home.films.length ? grid.height : 200
                tools: Repeater { model: home.gate ? [] : [["最新发布", "pubdate"], ["最多播放", "click"], ["最多收藏", "stow"]]; OrderChip { required property var modelData; objectName: "sort-" + modelData[1]; text: modelData[0]; on: home.order === modelData[1]; onClicked: if (!on) home.sort(modelData[1]) } }
                buttons: [
                    PlayAll { objectName: "playAll"; visible: home.films.length > 0; onClicked: home.desk.playAll(home.desk.mine ? "我的视频" : "TA的视频", home.films) },
                    MoreButton { objectName: "moreFilms"; onClicked: home.desk.visit("video") }
                ]
                FilmGrid { id: grid; desk: home.desk; width: parent.width; columns: home.columns; films: home.films.slice(0, home.columns * 2) }
                Hollow { visible: !home.films.length; width: parent.width; height: 200; empty: false; gate: home.gate; text: home.wrong; retry: true; address: home.gate ? home.desk.home + "/upload/video" : ""; desk: home.desk; onAgain: home.sort(home.order) }
            }
        }
    }
    Component {
        id: listsPart
        Column {
            Repeater {
                model: home.lists
                Part {
                    id: one
                    required property var modelData
                    required property int index
                    width: main.width; title: modelData.title; amount: modelData.total
                    contentH: row.height
                    buttons: [ PlayAll { onClicked: home.desk.playAll(one.modelData.title, one.modelData.films) }, MoreButton { objectName: "moreList-" + one.index; onClicked: home.desk.visit("lists", { list: one.modelData.id, type: one.modelData.type }) } ]
                    FilmGrid { id: row; desk: home.desk; width: parent.width; columns: home.columns; films: one.modelData.films.slice(0, home.columns); prefix: "list" + one.index + "-" }
                }
            }
        }
    }
    Component {
        id: foldersPart
        Item {
            readonly property bool on: home.folders.length > 0
            visible: on; height: on ? inner.height : 0
            Part {
                id: inner
                width: parent.width; title: "收藏夹"; amount: home.folders.length; hidden: home.desk.mine && home.privacy.fav_video !== 1
                contentH: 16 + cell * 9 / 16 + 56
                readonly property real cell: (width - (home.columns - 1) * 16) / home.columns
                buttons: MoreButton { onClicked: home.desk.visit("fav") }
                Repeater {
                    model: home.folders.slice(0, home.columns)
                    Item {
                        id: folder
                        required property var modelData
                        required property int index
                        x: index * (inner.cell + 16); width: inner.cell; height: inner.contentH
                        Folder { width: parent.width; cover: folder.modelData.cover ?? ""; amount: folder.modelData.media_count + "个视频" }
                        Label { y: 16 + inner.cell * 9 / 16 + 10; width: parent.width; height: 24; elide: Text.ElideRight; raw: true; text: folder.modelData.title; px: 16; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1 }
                        Label { y: 16 + inner.cell * 9 / 16 + 38; height: 18; text: folder.modelData.attr & 1 ? "私密" : "公开"; px: 12; color: Theme.text3 }
                        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: home.desk.visit("fav", { folder: String(folder.modelData.id) }) }
                    }
                }
            }
        }
    }
    Component {
        id: showsPart
        Item {
            readonly property bool on: home.shows.length > 0
            readonly property int columns: home.mainW >= 900 ? 3 : 2
            visible: on; height: on ? inner.height : 0
            Part {
                id: inner
                width: parent.width; title: "订阅追番"; amount: home.showCount || home.shows.length; hidden: home.desk.mine && home.privacy.bangumi !== 1
                contentH: 205
                buttons: MoreButton { onClicked: home.desk.visit("shows") }
                Repeater { model: home.shows.slice(0, inner.parent.columns); ShowCard { required property var modelData; required property int index; width: (inner.width - (inner.parent.columns - 1) * 16) / inner.parent.columns; x: index * (width + 16); card: modelData; onGo: home.desk.web(modelData.url) } }
            }
        }
    }
    component Recent: Item {
        id: recent
        property var films: []
        property string title
        property string key
        readonly property bool on: films.length > 0
        visible: on; height: on ? inner.height : 0
        Part { id: inner; width: parent.width; title: recent.title; hidden: home.desk.mine && home.privacy[recent.key] !== 1; contentH: grid.height; FilmGrid { id: grid; desk: home.desk; width: parent.width; columns: home.columns; named: true; note: () => ""; films: recent.films.slice(0, home.columns * 2); prefix: recent.key + "-" } }
    }
    Component { id: coinsPart; Recent { films: home.coins; title: "最近投币的视频"; key: "coins_video" } }
    Component { id: likesPart; Recent { films: home.likes; title: "最近点赞的视频"; key: "likes_video" } }
    SpaceAside { id: aside; visible: home.desk.asideW > 0; x: parent.width - width; width: home.desk.asideW; desk: home.desk }
}
