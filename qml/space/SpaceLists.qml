import QtQuick
import BiliSpace
import BiliSpace.Core

// 合集和系列：先是一排一排的，点进去是一整页
Item {
    id: lists
    property var desk
    readonly property var what: desk.what
    readonly property bool inside: !!what.list
    property var all: []
    property var films: []
    property var meta: ({})
    property int total: 0
    property bool ready: false
    property string wrong: ""
    property int turn: 0
    readonly property int columns: desk.width < 960 ? 4 : desk.width < 1340 ? 5 : 6
    readonly property int size: 30
    height: inside ? detail.height : index.height

    function load() {
        const now = ++turn, id = desk.mid
        ready = false; wrong = ""
        const films_ = list => (list ?? []).map(v => Words.film(v)).filter(f => f.bvid)
        const over = (error, take) => { if (now !== turn) return; ready = true; if (error) { wrong = error; return } take(); desk.settled() }
        if (inside) {
            films = []; meta = ({}); total = 0
            const pn = what.page || 1, back = what.back === true
            if (what.type === "series") {
                Account.get("/x/series/series", { series_id: what.list }, (data, error) => { if (now === turn && data) meta = { name: "系列·" + data.meta.name, kind: "系列", total: data.meta.total, at: data.meta.last_update_ts } })
                Account.get("/x/series/archives", { mid: id, series_id: what.list, only_normal: true, sort: back ? "asc" : "desc", pn: pn, ps: size }, (data, error) => over(error, () => { films = films_(data?.archives); total = data?.page?.total ?? 0 }))
            } else Account.get("/x/polymer/web-space/seasons_archives_list", { mid: id, season_id: what.list, sort_reverse: back, page_num: pn, page_size: size, web_location: 333.1387 }, (data, error) => over(error, () => { films = films_(data?.archives); total = data?.page?.total ?? 0; meta = { name: data?.meta?.name || "合集·" + (data?.meta?.title ?? ""), kind: "合集", total: data?.meta?.total ?? total, at: data?.meta?.ptime ?? 0 } }))
            return
        }
        all = []
        Account.get("/x/polymer/web-space/seasons_series_list", { mid: id, page_size: 20, page_num: 1, web_location: 333.1387 }, (data, error) => over(error, () => {
            const got = data?.items_lists ?? {}
            all = [].concat((got.seasons_list ?? []).map(s => ({ id: s.meta.season_id, type: "season", title: s.meta.name || "合集·" + s.meta.title, total: s.meta.total, films: films_(s.archives) })), (got.series_list ?? []).map(s => ({ id: s.meta.series_id, type: "series", title: "系列·" + s.meta.name, total: s.meta.total, films: films_(s.archives) })))
        }))
    }

    Column {
        id: index
        visible: !lists.inside
        width: parent.width
        Label { height: 64; bottomPadding: 30; text: "合集和系列"; px: 24; bold: true; color: Theme.text1 }
        Repeater {
            model: lists.all
            Item {
                id: one
                required property var modelData
                required property int index
                width: lists.width; height: 54 + row.height + 24.8 + 30
                Label { id: title; y: 7; height: 20; width: Math.min(implicitWidth, parent.width - 330); elide: Text.ElideRight; raw: true; text: one.modelData.title; px: 20; bold: true; color: Theme.text1 }
                Label { x: title.width + 6; y: 7; height: 20; text: "· " + one.modelData.total; px: 16; color: Theme.text2 }
                Row { anchors.right: parent.right; spacing: 12; PlayAll { onClicked: lists.desk.playAll(one.modelData.title, one.modelData.films) } MoreButton { objectName: "openList-" + one.index; onClicked: lists.desk.visit("lists", { list: one.modelData.id, type: one.modelData.type }) } }
                FilmGrid { id: row; desk: lists.desk; y: 54; width: parent.width; columns: lists.columns; films: one.modelData.films.slice(0, lists.columns); prefix: "list" + one.index + "-" }
                Rectangle { y: 54 + row.height + 24; width: parent.width; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
            }
        }
        Hollow { visible: lists.ready && !lists.all.length; width: parent.width; empty: !lists.wrong; retry: !!lists.wrong; text: lists.wrong || "空间主人还没建过合集和系列，这里什么也没有..."; desk: lists.desk; onAgain: lists.load() }
    }
    Item {
        id: detail
        visible: lists.inside
        width: parent.width; height: 150 + (lists.films.length ? grid.height + (foot.visible ? 120 : 40) : 340)
        Item { objectName: "listBack"; y: 7; width: 20; height: 20; Icon { size: 20; name: "right"; stroke: 1.8; rotation: 180; color: back.hovered ? "#00aeec" : Theme.text1 } HoverHandler { id: back; cursorShape: Qt.PointingHandCursor } Tap { onTapped: lists.desk.visit("lists") } }
        Label { x: 28; height: 34; width: parent.width - 28; elide: Text.ElideRight; raw: true; text: lists.meta.name ?? ""; px: 24; bold: true; color: Theme.text1 }
        Label { visible: !!lists.meta.kind; y: 54; height: 20; text: (lists.meta.kind ?? "") + "  " + (lists.meta.total ?? 0) + "个视频" + (lists.meta.at ? "   " + Words.date(lists.meta.at) + "更新" : ""); px: 14; color: Theme.text3 }
        PlayAll { objectName: "playList"; y: 94; width: 156; onClicked: lists.desk.playAll(lists.meta.name ?? "合集", lists.films) }
        Row { objectName: "listOrder"; anchors.right: parent.right; y: 101; height: 20; spacing: 6; Label { height: 20; text: lists.what.back ? "倒序排序" : "默认排序"; px: 14; color: flip.hovered ? "#00aeec" : Theme.text2 } Nib { y: 3.5; rotation: 90; color: flip.hovered ? "#00aeec" : Theme.text2 } HoverHandler { id: flip; cursorShape: Qt.PointingHandCursor } Tap { onTapped: lists.desk.visit("lists", { list: lists.what.list, type: lists.what.type, back: !lists.what.back }) } }
        FilmGrid { id: grid; desk: lists.desk; y: 150; width: parent.width; columns: lists.columns; films: lists.inside ? lists.films : [] }
        JumpPager { id: foot; visible: lists.films.length > 0 && pages > 1; x: (parent.width - width) / 2; y: 150 + grid.height + 60; page: lists.what.page || 1; pages: Math.ceil(lists.total / lists.size); total: lists.total; onTurn: n => lists.desk.change({ page: n }) }
        Hollow { visible: lists.ready && !lists.films.length; y: 150; width: parent.width; empty: !lists.wrong; retry: !!lists.wrong; text: lists.wrong || "这里什么都没有~"; desk: lists.desk; onAgain: lists.load() }
    }
}
