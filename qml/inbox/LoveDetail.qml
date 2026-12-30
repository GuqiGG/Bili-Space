import QtQuick
import BiliSpace
import BiliSpace.Core

// 点赞详情：上面是被赞的东西，下面是谁赞的
Item {
    id: detail
    property var desk
    property string card
    property var info: null
    property var people: []
    property var bonds: ({})
    property int page_: 0
    property string last
    property bool busy: false
    property bool done: false
    property string wrong
    readonly property bool gone: !!info && !info.title && !info.image && !info.desc
    readonly property int count: people.length
    width: parent ? parent.width : 0
    height: col.height
    Component.onCompleted: more()
    function more() {
        if (busy || done || wrong) return
        busy = true
        const q = { card_id: card, pn: page_ + 1, platform: "web", build: 0, mobi_app: "web" }
        if (last) q.last_mid = last
        Account.get("/x/msgfeed/like_detail", q, (data, error) => {
            if (!detail) return
            busy = false
            if (error) { wrong = error; if (count) desk.say(error); return }
            if (!info) info = data?.card ?? {}
            const got = Array.from(data?.items ?? []).map(i => ({ mid: String(i.user?.mid ?? ""), name: i.user?.nickname ?? "", face: i.user?.avatar ?? "", guest: !!i.user?.guest, followed: !!i.user?.follow, at: Number(i.like_time ?? 0) }))
            page_++
            people = people.concat(got)
            if (got.length) last = got[got.length - 1].mid
            done = !got.length || data?.page?.is_end === true || data?.cursor?.is_end === true
        })
    }
    function bond(one) {
        if (one.guest) return desk.say("暂不支持关注游客用户")
        const on = !(bonds[one.mid] ?? one.followed)
        Account.post("/x/relation/modify", { fid: one.mid, act: on ? 1 : 2, re_src: 235, build: 0, mobi_app: "web" }, (data, error) => { if (error) desk.say(error); else if (detail) bonds = Object.assign({}, bonds, { [one.mid]: on }) })
    }
    Column {
        id: col
        width: parent.width; spacing: 10
        Item {
            visible: !!detail.info
            width: parent.width; height: detail.info?.image ? 92 : 69
            Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
            Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
            Label { x: 16; y: 24; width: parent.width - 32 - (thumb.visible ? 76 : 0); height: 21; elide: Text.ElideRight; text: detail.gone ? (detail.info?.business ?? "") + "资源已失效" : (detail.info?.business ?? "") + "：" + (detail.info?.title || detail.info?.desc || ""); px: 14; bold: true; color: top_.hovered && !detail.gone ? Theme.blue : Theme.text1 }
            Picture { id: thumb; visible: !!detail.info?.image; x: parent.width - 76; y: 16; width: 60; height: 60; radius: 2; plain: true; address: detail.info?.image ?? "" }
            HoverHandler { id: top_; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!detail.gone) detail.desk.follow(detail.info?.uri ?? "") }
        }
        Item {
            visible: detail.count > 0
            width: parent.width; height: list.height
            Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
            Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
            Column {
                id: list
                width: parent.width
                Repeater {
                    model: detail.people
                    Item {
                        id: one
                        required property var modelData
                        required property int index
                        readonly property bool on: detail.bonds[modelData.mid] ?? modelData.followed
                        width: list.width; height: 97.8
                        Picture { x: 16; y: 24; width: 46; height: 46; circle: true; address: one.modelData.face; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: if (!one.modelData.guest) detail.desk.space(one.modelData.mid) } }
                        Label { id: who; x: 76; y: 24; height: 21; text: one.modelData.name; px: 14; bold: true; color: near.hovered ? Theme.blue : Theme.text1; HoverHandler { id: near; cursorShape: Qt.PointingHandCursor } Tap { onTapped: if (!one.modelData.guest) detail.desk.space(one.modelData.mid) } }
                        Label { x: 76 + who.width + 8; y: 24; height: 21; text: "赞了我"; px: 14; color: Theme.text2 }
                        Label { x: 76; y: 55; height: 18; text: detail.desk.stamp(one.modelData.at); px: 12; color: Theme.text3 }
                        Item {
                            objectName: "loveBond-" + one.index
                            x: parent.width - 89.6; y: 35.8; width: 73.6; height: 25.6
                            Plate { anchors.fill: parent; radius: 4; plain: true; color: one.on ? Theme.bone : Theme.page; borderWidth: .8; borderColor: Theme.edge }
                            Label { anchors.centerIn: parent; text: one.on ? hot.hovered ? "取消关注" : "已关注" : "关注"; px: 12; bold: true; color: Theme.text2 }
                            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: detail.bond(one.modelData) }
                        }
                        Rectangle { visible: one.index < detail.count - 1; x: 76; y: parent.height - 1; width: parent.width - 92; height: 1; color: Theme.edge }
                    }
                }
            }
        }
        InboxHollow { visible: !detail.busy && !detail.count; width: parent.width; wrong: detail.wrong; onAgain: { detail.wrong = ""; detail.more() } }
        Label { visible: detail.busy; width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; text: "加载中..."; px: 13; color: Theme.text3 }
    }
}
