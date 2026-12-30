import QtQuick
import BiliSpace
import BiliSpace.Core

// 直播首页：推荐、关注的人、各个分区
Item {
    id: home
    property var desk
    // area 是大分区（0 推荐，-1 关注），kind 是小分区
    readonly property int area: desk.what.area ?? 0
    readonly property int kind: desk.what.kind ?? 0
    property var areas: []
    property var cards: []
    property int next: 1
    property bool busy: false
    property bool done: false
    property bool ready: false
    property string wrong: ""
    property int turn: 0
    property bool all: false
    readonly property var group: areas.find(a => a.id === area) ?? null
    readonly property real edge: Math.max(20, Math.min(48, width * .03)) + (width >= 1560 ? 140 : width >= 1140 ? 60 : 0)
    readonly property real inner: width - edge * 2
    readonly property int columns: width <= 800 ? 2 : width <= 1100 ? 3 : Math.max(4, Math.min(8, Math.floor(width / 280)))
    readonly property alias view: view

    function make(v) { return { room: String(v.roomid ?? v.room_id), title: v.title ?? "", cover: v.user_cover || v.cover || v.keyframe || v.system_cover || v.cover_from_user || "", face: v.face ?? "", name: v.uname ?? "", mid: String(v.uid ?? ""), heat: v.watched_show?.text_small || Words.amount(v.online ?? 0), area: v.area_v2_name || v.area_name || "", living: v.live_status === undefined || v.live_status === 1 } }
    function load() {
        turn++; cards = []; next = 1; busy = done = ready = false; wrong = ""; all = false
        if (!areas.length) Account.get("/room/v1/Area/getList", { need_entrance: 1, parent_id: 0 }, (data, error) => { if (!error) areas = Array.from(data ?? []).map(a => ({ id: Number(a.id), name: a.name, list: Array.from(a.list ?? []).filter(k => k.id !== "0").map(k => ({ id: Number(k.id), name: k.name })) })) })
        more()
    }
    function more() {
        if (busy || done) return
        const now = turn
        if (area === -1 && !Account.signedIn) { ready = done = true; return }
        const path = area === -1 ? "/xlive/web-ucenter/user/following" : "/room/v3/area/getRoomList"
        const ask = area === -1 ? { page: next, page_size: 9, ignoreRecord: 1, hit_ab: "true" } : { platform: "web", parent_area_id: area, cate_id: 0, area_id: kind, sort_type: "online", page: next, page_size: 30 }
        busy = true
        Account.get(path, ask, (data, error) => {
            if (now !== turn) return
            busy = false; ready = true
            if (error) { wrong = error; done = true; return }
            const have = new Set(cards.map(c => c.room)), list = Array.from(data?.list ?? []), got = list.map(make).filter(c => !have.has(c.room) && have.add(c.room) && (area !== -1 || c.living))
            cards = cards.concat(got)
            next++
            // 关注的人里没开播的排在后面，碰到了就不用再要
            done = !list.length || (area === -1 ? list.some(v => v.live_status !== 1) || next > (data?.totalPage ?? 1) : !got.length || cards.length >= (data?.count ?? 0))
            Qt.callLater(hungry)
        })
    }
    function hungry() { if (visible && ready && !busy && !done && view.contentHeight - view.contentY - view.height < Math.max(700, height * 1.4)) more() }
    onVisibleChanged: Qt.callLater(hungry)

    component Chip: Item {
        id: chip
        property string text
        property bool on: false
        property bool minor: false
        signal picked
        width: Math.max(minor ? 0 : 72, word.implicitWidth + 24); height: minor ? 30 : 36
        Plate { anchors.fill: parent; radius: chip.minor ? 15 : 8; plain: true; color: chip.on ? (Theme.dark ? "#2900aeec" : "#1f00aeec") : hot.hovered ? Theme.edge : Theme.bone; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
        Label { id: word; anchors.centerIn: parent; text: chip.text; px: chip.minor ? 13 : 15; bold: chip.on; color: chip.on ? "#00aeec" : Theme.text2 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (!chip.on) chip.picked() }
    }
    Smooth {
        id: view
        objectName: "liveView"
        anchors.fill: parent
        contentHeight: Math.max(height, wall.y + wall.height + 90)
        onContentYChanged: Qt.callLater(home.hungry)
        Label { x: home.edge; y: 26; height: 40; text: "直播"; px: 28; bold: true; color: Theme.text1 }
        Flow {
            id: top
            x: home.edge; y: 80; width: home.inner; spacing: 10
            Repeater { model: [{ id: 0, name: "推荐" }, { id: -1, name: "关注" }].concat(home.areas); Chip { required property var modelData; objectName: "liveArea-" + modelData.id; text: modelData.name; on: home.area === modelData.id; onPicked: home.desk.go(modelData.id ? { area: modelData.id } : {}) } }
        }
        Flow {
            id: sub
            visible: !!home.group
            x: home.edge; y: top.y + top.height + 16; width: home.inner; spacing: 8
            readonly property var list: home.group ? [{ id: 0, name: "全部" }].concat(home.all ? home.group.list : home.group.list.slice(0, 24)) : []
            Repeater { model: sub.list; Chip { required property var modelData; objectName: "liveKind-" + modelData.id; minor: true; text: modelData.name; on: home.kind === modelData.id; onPicked: home.desk.go(Object.assign({ area: home.area }, modelData.id ? { kind: modelData.id } : {})) } }
            Chip { visible: (home.group?.list.length ?? 0) > 24; minor: true; text: home.all ? "收起" : "全部分类"; onPicked: home.all = !home.all }
        }
        Endless {
            id: wall
            x: home.edge; y: (sub.visible ? sub.y + sub.height : top.y + top.height) + 26; width: home.inner
            view: view; gap: 16; columns: home.columns; rowH: cellW * 9 / 16 + 84; count: home.cards.length
            cell: LiveCard { readonly property int at: parent?.at ?? 0; objectName: "live-" + at; card: home.cards[at] ?? ({}); onPlay: home.desk.go({ room: card.room }); onOwner: home.desk.space(card.mid) }
        }
        Repeater { model: home.ready ? 0 : home.columns * 3; Plate { required property int index; x: home.edge + index % home.columns * (wall.cellW + 16); y: wall.y + Math.floor(index / home.columns) * wall.rowH; width: wall.cellW; height: width * 9 / 16; radius: 8; plain: true; color: Theme.bone } }
        Hollow { visible: home.ready && !home.cards.length; x: home.edge; y: wall.y; width: home.inner; empty: !home.wrong && (home.area !== -1 || Account.signedIn); retry: !!home.wrong; text: home.wrong || (home.area === -1 ? Account.signedIn ? "关注的人都没在直播" : "登录以后才能看到关注的人谁在直播" : "这里现在没有人直播"); desk: home.desk; onAgain: home.load() }
        Label { visible: home.cards.length > 0; anchors.horizontalCenter: parent.horizontalCenter; y: wall.y + wall.height + 20; height: 24; text: home.wrong || (home.done ? "已经探索到底了～" : "加载中..."); px: 14; color: Theme.text3 }
    }
}
