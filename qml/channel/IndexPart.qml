import QtQuick
import BiliSpace
import BiliSpace.Core

// 索引：左边排序和海报墙，右边一列筛选
Item {
    id: part
    property var desk
    property int kind: 1
    // 排序、方向、页码和各项筛选，都在 desk.what 里
    readonly property var what: desk.what
    property var filters: []
    property int known: 0
    property var orders: []
    property var cards: []
    property int total: 0
    property bool busy: false
    property string wrong: ""
    property int turn: 0
    readonly property string order: what.order ?? orders[0]?.field ?? "3"
    readonly property int page: what.page ?? 1
    readonly property real side: width >= 760 ? 250 : 0
    readonly property int columns: Math.max(3, Math.floor((width - side + 20) / 180))
    readonly property real cell: (width - side - (side ? 36 : 0) - 20 * (columns - 1)) / columns
    height: Math.max(sieve.y + sieve.height, wall.y + (cards.length ? wall.height + 90 : 420)) + 40

    function open() {
        if (filters.length && known === kind) return load()
        const now = ++turn
        busy = true; cards = []
        Account.get("/pgc/season/index/condition", { season_type: kind, type: 1 }, (data, error) => {
            if (now !== turn) return
            if (error || !data) { busy = false; wrong = error || "加载失败，请稍后重试"; return }
            const got = Array.from(data.filter ?? []).map(f => ({ field: f.field, name: f.name, values: Array.from(f.values ?? []) }))
            known = kind; filters = got; orders = Array.from(data.order ?? [])
            load()
        })
    }
    function load() {
        const now = ++turn, q = { season_type: kind, type: 1, page: page, pagesize: 20, order: order, sort: what.sort ?? 0, st: kind }
        for (const f of filters) q[f.field] = what[f.field] ?? "-1"
        busy = true; wrong = ""
        Account.get("/pgc/season/index/result", q, (data, error) => {
            if (now !== turn) return
            busy = false
            if (error) { wrong = error; cards = []; return }
            total = data?.total ?? 0
            cards = Array.from(data?.list ?? []).map(v => ({ sid: String(v.season_id), title: v.title, sub: v.index_show ?? "", cover: v.cover, note: v.order ?? "", badge: v.badge ?? "", badgeColor: v.badge_info?.bg_color ?? "", link: v.link }))
        })
    }
    function pick(more) { const to = Object.assign({}, what, { page: 1 }, more); for (const k of Object.keys(to)) if (to[k] === "-1" || (k === "page" && to[k] === 1)) delete to[k]; desk.go(to) }

    Row {
        spacing: 26
        Repeater {
            model: part.orders
            Item {
                id: way
                required property var modelData
                readonly property bool on: part.order === modelData.field
                objectName: "order-" + modelData.field
                width: word.implicitWidth + 16; height: 24
                Label { id: word; height: 24; text: way.modelData.name; px: 14; bold: way.on; color: way.on || over.hovered ? "#00aeec" : Theme.text1 }
                Icon { x: word.implicitWidth + 4; y: 6; size: 12; name: "chevron"; rotation: way.on && part.what.sort === 1 ? 180 : 0; color: way.on ? "#00aeec" : Theme.text3; Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 200 } } }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: part.pick({ order: way.modelData.field, sort: way.on && way.modelData.sort.includes("1") ? (part.what.sort === 1 ? 0 : 1) : 0 }) }
            }
        }
    }
    Item {
        id: wall
        y: 42
        width: part.width - part.side - (part.side ? 36 : 0)
        height: Math.ceil(part.cards.length / part.columns) * (part.cell * 4 / 3 + 78)
        opacity: part.busy ? .5 : 1
        Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 160 } }
        Repeater {
            model: part.cards
            ShowTile { required property var modelData; required property int index; objectName: "index-" + index; tall: true; x: index % part.columns * (part.cell + 20); y: Math.floor(index / part.columns) * (part.cell * 4 / 3 + 78); width: part.cell; card: modelData; desk: part.desk }
        }
    }
    Label { visible: !part.cards.length; x: 0; y: 180; width: wall.width; horizontalAlignment: Text.AlignHCenter; text: part.wrong || (part.busy ? "加载中..." : "没有符合条件的作品"); px: 14; color: Theme.text3 }
    Pager { visible: part.cards.length > 0; anchors.horizontalCenter: wall.horizontalCenter; y: wall.y + wall.height + 20; page: part.page; pages: Math.max(1, Math.min(50, Math.ceil(part.total / 20))); onTurn: n => part.pick({ page: n }) }
    Column {
        id: sieve
        visible: part.side > 0
        x: part.width - part.side; width: part.side
        spacing: 16
        Label { height: 24; text: "筛选"; px: 16; bold: true; color: Theme.text1 }
        Repeater {
            model: part.filters
            Item {
                id: group
                required property var modelData
                readonly property string now: part.what[modelData.field] ?? "-1"
                width: part.side; height: flow.height
                Label { height: 26; text: group.modelData.name; px: 13; color: Theme.text3 }
                Flow {
                    id: flow
                    x: 40; width: parent.width - 40; spacing: 4
                    Repeater {
                        model: group.modelData.values
                        Item {
                            id: chip
                            required property var modelData
                            readonly property bool on: group.now === modelData.keyword
                            objectName: "sift-" + group.modelData.field + "-" + modelData.name
                            width: label.implicitWidth + 16; height: 26
                            Plate { anchors.fill: parent; radius: 4; plain: true; color: chip.on ? "#1f00aeec" : hot.hovered ? Theme.bone : "transparent" }
                            Label { id: label; anchors.centerIn: parent; text: chip.modelData.name; px: 13; color: chip.on ? "#00aeec" : hot.hovered ? Theme.text1 : Theme.text2 }
                            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: if (!chip.on) part.pick({ [group.modelData.field]: chip.modelData.keyword }) }
                        }
                    }
                }
            }
        }
    }
}
