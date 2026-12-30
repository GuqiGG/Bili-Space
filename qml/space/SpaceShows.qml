import QtQuick
import BiliSpace
import BiliSpace.Core

// 追番追剧
Item {
    id: shows
    property var desk
    readonly property var what: desk.what
    readonly property string sub: what.sub || "1"
    property var list: []
    property int total: 0
    property bool ready: false
    property string wrong: ""
    property int turn: 0
    readonly property int columns: desk.width < 1340 ? 2 : 3
    height: Math.max(side.height, 128 + (list.length ? Math.ceil(list.length / columns) * 225 + 60 : 340))
    function load() {
        const now = ++turn
        list = []; ready = false; wrong = ""; total = 0
        Account.get("/x/space/bangumi/follow/list", { vmid: desk.mid, type: sub, pn: what.page || 1, ps: 24, playform: "web", follow_status: what.state || 0, web_location: 333.1387 }, (data, error, code) => {
            if (now !== turn) return
            ready = true
            if (error) { wrong = code === 53013 ? "由于对方隐私设置，无法查看空间内容" : error; return }
            total = data?.total ?? 0
            list = (data?.list ?? []).map(s => ({ title: Words.plain(s.title), cover: s.cover, about: s.evaluate ?? "", badge: s.badge ?? "", tone: s.badge_info?.bg_color ?? "", url: s.url || "https://www.bilibili.com/bangumi/play/ss" + s.season_id, lines: [[s.season_type_name, (s.areas ?? []).map(a => a.name).join("、")].filter(t => t).join(" · ")].concat(s.new_ep?.index_show ? [s.new_ep.index_show] : [], s.progress ? [s.progress] : []) }))
            desk.settled()
        })
    }
    SideNav { id: side; stick: Math.min(shows.desk.stick, Math.max(0, shows.height - height)); items: [["追番", "1", shows.desk.counts.bangumi ?? ""], ["追剧", "2", shows.desk.counts.cinema ?? ""]]; at: shows.sub; onPicked: id => shows.desk.visit("shows", { sub: id }) }
    Label { x: 166; height: 34; text: shows.sub === "1" ? "追番" : "追剧"; px: 24; bold: true; color: Theme.text1 }
    Row { x: 166; y: 64; spacing: 12; Repeater { model: ["全部", "想看", "在看", "看过"]; OrderChip { required property string modelData; required property int index; objectName: "state-" + index; text: modelData; on: (shows.what.state || 0) === index; onClicked: if (!on) shows.desk.visit("shows", { sub: shows.sub, state: index }) } } }
    Repeater { model: shows.list; ShowCard { required property var modelData; required property int index; objectName: "show-" + index; width: (shows.width - 166 - (shows.columns - 1) * 24) / shows.columns; x: 166 + index % shows.columns * (width + 24); y: 128 + Math.floor(index / shows.columns) * 225; card: modelData; onGo: shows.desk.web(modelData.url) } }
    JumpPager { visible: shows.list.length > 0 && pages > 1; x: 166 + (shows.width - 166 - width) / 2; y: 128 + Math.ceil(shows.list.length / shows.columns) * 225 + 10; page: shows.what.page || 1; pages: Math.ceil(shows.total / 24); total: shows.total; onTurn: n => shows.desk.change({ page: n }) }
    Hollow { visible: shows.ready && !shows.list.length; x: 166; y: 128; width: shows.width - 166; empty: !shows.wrong; retry: !!shows.wrong; text: shows.wrong || "这里还什么都没有呢～"; desk: shows.desk; onAgain: shows.load() }
}
