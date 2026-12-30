import QtQuick
import BiliSpace
import BiliSpace.Core

// 关注列表和粉丝列表
Item {
    id: people
    property var desk
    readonly property var what: desk.what
    readonly property bool fans: desk.tab === "fans"
    readonly property bool mine: desk.mine
    readonly property int page: what.page || 1
    // 分组编号：空是全部，-10 特别关注，whisper 悄悄关注，0 默认分组
    readonly property string group: what.group ?? ""
    property var groups: []
    property var list: []
    property int total: 0
    property bool ready: false
    property string wrong: ""
    property int turn: 0
    readonly property real sideW: desk.width < 1560 ? 195 : desk.width < 1860 ? 233 : 269
    readonly property int columns: desk.width < 960 ? 2 : 3
    height: Math.max(side.y + side.height, 30 + main.height)

    // ---- 分组和批量管理
    property bool picking: false
    property var picked: ({})
    property bool working: false
    readonly property var chosen: list.map(p => p.mid).filter(id => picked[id])
    function regroup() { groups = []; load() }
    function name_(group_) {
        desk.writing.ask({ title: group_ ? "编辑分组名称" : "新建分组", text: group_?.name ?? "", hint: "分组名称", most: 16 }, (text, shut) => Account.post(group_ ? "/x/relation/tag/update" : "/x/relation/tag/create", group_ ? { tagid: group_.tagid, name: text } : { tag: text }, (data, error) => { if (error) return desk.say(error); shut(); desk.say(group_ ? "编辑成功" : "创建成功"); regroup() }))
    }
    function erase(group_) {
        desk.asking.ask("删除分组\n删除后，该分组下的用户依旧保留", () => Account.post("/x/relation/tag/del", { tagid: group_.tagid }, (data, error) => { if (error) return desk.say(error); desk.say("分组已删除"); groups = []; if (group === String(group_.tagid)) desk.visit("follow"); else load() }))
    }
    function act(id) {
        const ids = chosen
        if (!ids.length || working) return
        if (id === "group") return desk.grouping.ask(groups, ids)
        desk.asking.ask("确定取消关注这 " + ids.length + " 个人吗？", () => {
            working = true
            desk.oneByOne(ids, (mid, next) => Account.post("/x/relation/modify", { fid: mid, act: 2, re_src: 11 }, (data, error) => next(error)), (done, error) => { working = false; desk.say(error ? "取消了 " + done.length + " 个，后面的没成功：" + error : "取消关注成功(ง •̀_•́)ง"); picked = ({}); regroup() })
        })
    }
    Connections { target: people.desk.grouping; function onDone() { people.picked = ({}); people.regroup() } }
    function load() {
        const now = ++turn, id = desk.mid
        list = []; ready = false; wrong = ""; total = 0
        if (mine && !groups.length) Account.get("/x/relation/tags", { only_master: false }, (data, error) => { if (!error) groups = Array.from(data ?? []) })
        const over = (data, error, code) => {
            if (now !== turn) return
            ready = true
            if (error) { wrong = code === 22115 || code === 22118 ? fans ? "Ta关闭了展示粉丝列表～" : "Ta关闭了展示关注列表～" : error; return }
            const rows = data?.length !== undefined ? Array.from(data) : data?.list ?? []
            list = rows.map(p => ({ mid: String(p.mid), name: p.uname, face: p.face, sign: Words.plain(p.sign ?? ""), proof: p.official_verify?.type ?? -1, vip: p.vip?.vipStatus === 1 || !!p.vip?.nickname_color, first: p.attribute ?? 0 }))
            total = data?.total ?? groups.find(g => String(g.tagid) === group)?.count ?? list.length
            // 自己的列表里带着关系，别人的要另外问
            const next = Object.assign({}, desk.bonds)
            if (mine && !fans) { for (const p of list) next[p.mid] = p.first === 6 ? 2 : 1; desk.bonds = next } else desk.askBonds(list.map(p => p.mid))
            desk.settled()
        }
        if (fans) return Account.get("/x/relation/fans", { vmid: id, pn: page, ps: 24, web_location: 333.1387 }, over)
        if (what.word) return Account.get("/x/relation/followings/search", { vmid: id, name: what.word, pn: page, ps: 24, web_location: 333.1387 }, over)
        if (group === "whisper") return Account.get("/x/relation/whispers", { pn: page, ps: 24 }, over)
        if (group) return Account.get("/x/relation/tag", { mid: id, tagid: group, pn: page, ps: 24, order_type: what.order || "" }, over)
        Account.get("/x/relation/followings", { vmid: id, pn: page, ps: 24, order: "desc", order_type: what.order || "", web_location: 333.1387 }, over)
    }
    component Entry: Item {
        id: entry
        property string text
        property string icon: "people"
        property var amount
        property bool on: false
        signal picked
        // 自己建的分组能改名、能删
        property var own: null
        width: people.sideW; height: 60
        Plate { width: parent.width; height: 52; radius: 6; plain: true; color: entry.on ? "#00aeec" : hot.hovered ? Theme.dark ? "#202023" : "#f1f2f3" : "transparent" }
        Icon { x: 16; y: 14; size: 24; name: entry.icon; color: entry.on ? "white" : Theme.text1 }
        Label { x: 48; width: parent.width - 48 - 60; height: 52; elide: Text.ElideRight; text: entry.text; px: 14; bold: true; color: entry.on ? "white" : Theme.text1 }
        Label { anchors { right: parent.right; rightMargin: 16 } height: 52; visible: !entry.own || !hot.hovered; text: entry.amount ?? ""; px: 14; bold: true; color: entry.on ? "white" : Theme.text1 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (!entry.on) entry.picked() }
        Row {
            visible: !!entry.own && hot.hovered
            anchors { right: parent.right; rightMargin: 12 }
            y: 14; spacing: 8
            Repeater { model: [["manage", "groupEdit-"], ["close", "groupDrop-"]]; Item { id: tool; required property var modelData; required property int index; objectName: modelData[1] + (entry.own?.tagid ?? ""); width: 24; height: 24; Icon { anchors.centerIn: parent; size: 17; name: tool.modelData[0]; color: entry.on ? "white" : on_.hovered ? "#00aeec" : Theme.text2 } HoverHandler { id: on_; cursorShape: Qt.PointingHandCursor } MouseArea { anchors.fill: parent; onClicked: if (tool.index) people.erase(entry.own); else people.name_(entry.own) } } }
        }
    }
    Column {
        id: side
        Label { height: 62; text: people.mine ? "我的关注" : "Ta的关注"; px: 16; bold: true; color: Theme.text1 }
        Entry { objectName: "group-"; text: "全部关注"; icon: "crowd"; amount: people.desk.fame.following; on: !people.fans && !people.group; onPicked: people.desk.visit("follow") }
        Repeater { model: people.mine ? people.groups.filter(g => g.tagid === -10) : []; delegate: tagged }
        Entry { visible: people.mine; objectName: "group-whisper"; text: "悄悄关注"; amount: people.desk.fame.whisper; on: !people.fans && people.group === "whisper"; onPicked: people.desk.visit("follow", { group: "whisper" }) }
        Repeater { model: people.mine ? people.groups.filter(g => g.tagid !== -10) : []; delegate: tagged }
        Component { id: tagged; Entry { required property var modelData; objectName: "group-" + modelData.tagid; text: modelData.name; amount: modelData.count; own: modelData.tagid > 0 ? modelData : null; on: !people.fans && people.group === String(modelData.tagid); onPicked: people.desk.visit("follow", { group: String(modelData.tagid) }) } }
        Entry { visible: people.mine; objectName: "groupNew"; icon: "plus"; text: "新建分组"; onPicked: people.name_(null) }
        Item { width: 1; height: 16 }
        Rectangle { width: people.sideW; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
        Label { height: 62; text: people.mine ? "我的粉丝" : "Ta的粉丝"; px: 16; bold: true; color: Theme.text1 }
        Entry { objectName: "group-fans"; text: people.mine ? "我的粉丝" : "Ta的粉丝"; amount: people.desk.fame.follower === undefined ? "" : people.desk.cut(people.desk.fame.follower); on: people.fans; onPicked: people.desk.visit("fans") }
    }
    Item {
        id: main
        x: people.sideW + 34; y: 30; width: parent.width - x
        readonly property real head: people.fans ? 96 : 130
        height: head + (people.list.length ? Math.ceil(people.list.length / people.columns) * 138 + (foot.visible ? 100 : 40) : 340)
        Label { y: 2; height: 34; text: people.fans ? people.mine ? "我的粉丝" : "Ta的粉丝" : people.group === "whisper" ? "悄悄关注" : people.groups.find(g => String(g.tagid) === people.group && people.group)?.name ?? "全部关注"; px: 24; bold: true; color: Theme.text1 }
        Row { visible: !people.fans && people.group !== "whisper"; y: 66; spacing: 12; Repeater { model: [["最近关注", ""], ["最常访问", "attention"]]; OrderChip { required property var modelData; objectName: "peopleorder-" + modelData[1]; text: modelData[0]; on: (people.what.order || "") === modelData[1]; onClicked: if (!on) people.desk.visit("follow", Object.assign({ order: modelData[1] }, people.group ? { group: people.group } : {})) } } }
        Item {
            visible: !people.fans
            anchors.right: parent.right; y: 66; width: 232; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: 1; borderColor: word.editing ? "#00aeec" : Theme.dark ? "#38383f" : "#e3e5e7" }
            TextLine { id: word; name: "peopleWord"; anchors { fill: parent; leftMargin: 10; rightMargin: 40 } px: 14; hint: "输入关键词"; hintColor: Theme.text3; color: Theme.text1; text: people.what.word ?? ""; onAccepted: ask.fire() }
            Icon { id: ask; x: parent.width - 32; y: 7; size: 20; name: "search"; color: Theme.text1; function fire() { const w = word.text.trim(); people.desk.visit("follow", w ? { word: w } : {}) } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: ask.fire() } }
        }
        PickBar {
            visible: people.mine && !people.fans && people.list.length > 0
            anchors.right: parent.right; y: 4
            on: people.picking; count: people.chosen.length; all: people.list.length; busy: people.working
            acts: people.group === "whisper" ? [["取消关注", "drop"]] : [["设置分组", "group"], ["取消关注", "drop"]]
            onStart: { people.picked = ({}); people.picking = true }
            onStop: people.picking = false
            onEvery: { const next = {}; if (people.chosen.length < people.list.length) for (const p of people.list) next[p.mid] = true; people.picked = next }
            onAct: id => people.act(id)
        }
        Repeater {
            model: people.list
            Fellow {
                required property var modelData
                required property int index
                readonly property real gap: 32
                objectName: "fellow-" + index
                width: (main.width - (people.columns - 1) * gap) / people.columns
                x: index % people.columns * (width + gap); y: main.head + Math.floor(index / people.columns) * 138
                card: modelData; fan: people.fans && people.mine; bond: people.desk.bonds[modelData.mid] ?? 0
                picking: people.picking && people.mine && !people.fans; picked: people.picked[modelData.mid] === true
                onToggled: people.picked = Object.assign({}, people.picked, { [modelData.mid]: !picked })
                onOpen: people.desk.space(modelData.mid)
                onFollow: people.desk.follow(modelData.mid, bond > 0, () => people.desk.bonds = Object.assign({}, people.desk.bonds, { [modelData.mid]: bond > 0 ? 0 : people.fans && people.mine ? 2 : 1 }))
            }
        }
        JumpPager { id: foot; visible: people.list.length > 0 && pages > 1; x: Math.max(0, (parent.width - width) / 2); y: main.head + Math.ceil(people.list.length / people.columns) * 138 + 20; page: people.page; pages: Math.ceil(people.total / 24); total: people.total; onTurn: n => people.desk.change({ page: n }) }
        Hollow { visible: people.ready && !people.list.length; y: main.head; width: parent.width; empty: true; text: people.wrong || (people.what.word ? "未找到相关用户_(:зゝ∠)_" : "这里还什么都没有呢～"); desk: people.desk }
    }
}
