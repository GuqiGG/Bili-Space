import QtQuick
import BiliSpace
import BiliSpace.Core

// 一条动态：头像、名字、时间，中间是内容，下面转发、评论、点赞，再往下是展开的转发框或评论区。
// tiled 是动态页的卡片，bare 是动态页的单列（没有边框），都不是就是个人主页里的样子
Item {
    id: moment
    property var raw
    property var desk
    property bool tiled: false
    property bool bare: false
    // 拆掉再建时要记得的：点过赞、展开过。flow 给
    property var memo: ({})
    // 自己在滚动内容里的位置，评论区要用
    property Flickable view
    property real deep: 0
    // 别处改过的关注状态
    property var bonds: ({})
    readonly property var parts: raw?.modules ?? {}
    readonly property var who: parts.module_author ?? {}
    readonly property var tally: parts.module_stat ?? {}
    readonly property var chat: parts.module_interaction?.items ?? []
    readonly property bool pinned: !!parts.module_tag?.text
    readonly property bool followed: bonds[String(who.mid)] ?? who.following !== false
    // 番剧更新没有人，头像是方的
    readonly property bool person: who.type === undefined || who.type === "AUTHOR_TYPE_NORMAL"
    property bool liked: memo.liked ?? tally.like?.status === true
    property int likes: memo.likes ?? tally.like?.count ?? 0
    property int shares: memo.shares ?? tally.forward?.count ?? 0
    // 下面展开的是什么：talk、share 或空
    property string panel: ""
    readonly property bool busy: panel !== ""
    readonly property string page: "https://t.bilibili.com/" + (raw?.id_str ?? "")
    readonly property real gut: tiled ? 14 : 88.8
    readonly property real room: tiled ? width - 28 : width - 88.8 - 20.8
    readonly property real top_: tiled ? 84 : 74.8
    readonly property real foot: top_ + body.height + (chat.length ? talk.height + (tiled ? 25 : 13) : 0) + (tiled ? 2 : 0)
    readonly property real natural: foot + 50 + (tiled ? 4 : 1) + (below.item ? below.item.height + 2 : 0)
    height: natural
    function visit() { if (person) desk.space(String(who.mid)); else if (who.jump_url) desk.web(who.jump_url.startsWith("//") ? "https:" + who.jump_url : who.jump_url) }
    function like() {
        if (!desk.able()) return
        const on = !liked
        const set = (v, n) => { liked = memo.liked = v; likes = memo.likes = n }
        set(on, likes + (on ? 1 : -1))
        Account.postJson("/x/dynamic/feed/dyn/thumb", { dyn_id_str: raw.id_str, up: on ? 1 : 2, spmid: "333.1365.0.0" }, (data, error) => { if (!moment) return; if (error) { set(!on, likes + (on ? -1 : 1)); desk.say(error) } else desk.say(on ? "点赞成功" : "取消点赞成功") })
    }
    function unfold(what) { if (panel === what) { panel = ""; return } if (what === "share" && !desk.able()) return; panel = what }

    Plate { visible: !moment.tiled && !moment.bare; anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: .8; borderColor: Theme.dark ? "#303034" : "#e3e5e7" }
    Face {
        visible: moment.person
        x: moment.tiled ? 10 : 20; y: moment.tiled ? 8 : 20; size: moment.tiled ? 37.4 : 48
        member: ({ avatar: moment.who.face ?? "", pendant: moment.who.pendant, official_verify: moment.who.official_verify ?? moment.who.official, vip: { vipStatus: moment.who.vip?.status, vipType: moment.who.vip?.type } })
        onClicked: moment.visit()
    }
    Picture { visible: !moment.person; x: moment.tiled ? 10 : 20; y: moment.tiled ? 8 : 20; width: moment.tiled ? 37.4 : 48; height: width; radius: 4; plain: true; address: moment.who.face ?? ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: moment.visit() } }
    Label { objectName: "momentName"; x: moment.tiled ? 60 : 88.8; y: moment.tiled ? 30 : 17; height: 24; width: Math.min(implicitWidth, parent.width - x - 120); elide: Text.ElideRight; raw: true; text: moment.who.name ?? ""; px: 17; bold: true; color: name.hovered ? "#00aeec" : moment.who.vip?.status === 1 ? "#ff6699" : Theme.text1; HoverHandler { id: name; cursorShape: Qt.PointingHandCursor } Tap { onTapped: moment.visit() } }
    Row {
        x: moment.tiled ? 60 : 88.8; y: moment.tiled ? 59 : 46; spacing: 4
        Label { height: 18; text: [moment.who.pub_time, moment.who.pub_action].filter(t => t).join(" · ") || Words.date(Number(moment.who.pub_ts ?? 0)); px: 13; color: when.hovered ? "#00aeec" : Theme.text3; HoverHandler { id: when; cursorShape: Qt.PointingHandCursor } Tap { onTapped: moment.desk.web(moment.page) } }
        Image { visible: status === Image.Ready; y: 1; width: 60; height: 16; mipmap: true; asynchronous: true; source: moment.who.icon_badge?.render_img ? Account.picture(moment.who.icon_badge.render_img) : "" }
    }
    Label { visible: moment.pinned; anchors { right: parent.right; rightMargin: 60 } y: moment.tiled ? 33 : 22; height: 18; text: moment.parts.module_tag?.text ?? ""; px: 12; color: "#ff6699" }
    // 三个点
    Item {
        id: dots
        objectName: "momentDots"
        visible: moment.desk.choices(moment.raw).length > 0
        x: parent.width - (moment.tiled ? 36 : 40.8); y: moment.tiled ? 27 : 27; width: 24; height: 24
        Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: "#1a9499a0"; visible: spot.hovered }
        Icon { anchors.fill: parent; size: 24; name: "dots"; color: Theme.dark ? "#4a4a52" : "#c9ccd0" }
        HoverHandler { id: spot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: moment.desk.dots(dots, moment) }
    }
    // 粉丝装扮：一张图，上面写着编号。卡片里放不下，不显示
    Item {
        readonly property var suit: moment.who.decorate
        visible: !!suit?.card_url && !moment.tiled
        x: parent.width - 44 - 110; y: 22.5; width: 110; height: 33
        Image { anchors.fill: parent; fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignRight; asynchronous: true; mipmap: true; source: parent.suit?.card_url ? Account.picture(parent.suit.card_url) : "" }
        Label { x: 27.8; height: 33; text: parent.suit?.fan?.num_str ?? ""; px: 12; bold: true; color: parent.suit?.fan?.color || "#fdc773" }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: moment.desk.web(parent.suit?.jump_url || moment.page) }
    }
    MomentBody { id: body; x: moment.gut; y: moment.top_; width: moment.room; raw: moment.raw; desk: moment.desk; tiled: moment.tiled; memo: moment.memo; host: moment }
    // 谁点了赞、热门评论
    Column {
        id: talk
        x: moment.gut; y: moment.top_ + body.height + 12; width: moment.room
        Repeater {
            model: moment.chat.slice(0, 2)
            Item {
                id: line
                required property var modelData
                width: talk.width; height: note.height
                // 名字亮一点
                function words() {
                    const safe = t => String(t ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"), nodes = modelData.desc?.rich_text_nodes ?? []
                    return nodes.length ? nodes.map(n => n.type === "RICH_TEXT_NODE_TYPE_AT" ? "<font color=\"" + (Theme.dark ? "#d4d4dc" : "#61666d") + "\">" + safe(n.text) + "</font>" : safe(n.text)).join("") : safe(modelData.desc?.text)
                }
                Rectangle { width: 1; height: parent.height; color: Theme.dark ? "#36363b" : "#c9ccd0" }
                Glyph { x: 6; y: 4; size: 14; name: line.modelData.type === 0 ? "thumb" : "chat"; color: Theme.text3 }
                Label { id: note; x: 26; width: parent.width - 26; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; format: Text.StyledText; text: line.words(); px: 13; line: 22; color: Theme.text3 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: if (moment.panel !== "talk") moment.unfold("talk") }
            }
        }
    }
    component Deed: Item {
        id: deed
        property string icon
        property string text
        property bool lit: false
        signal fired
        width: 104; height: 50
        Glyph { y: 16; size: 18; name: deed.icon; color: deed.lit || hot.hovered ? "#00aeec" : Theme.text2 }
        Label { x: 21; height: 50; text: deed.text; px: 13; color: deed.lit || hot.hovered ? "#00aeec" : Theme.text2 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: deed.fired() }
    }
    Item {
        x: moment.gut; y: moment.foot; width: moment.room; height: 50
        readonly property real gap: moment.tiled ? Math.max(0, (width - 20 - 312) / 3) : 0
        readonly property real step: moment.tiled ? Math.min(104 + gap, (width - 80) / 2) : Math.min(201.4, (width - 104) / 2)
        readonly property real lead: moment.tiled ? gap / 2 : 0
        Deed { objectName: "momentShare"; x: parent.lead; icon: "forward"; lit: moment.panel === "share"; text: moment.shares > 0 ? moment.desk.amount(moment.shares) : "转发"; onFired: moment.unfold("share") }
        Deed { objectName: "momentTalk"; x: parent.lead + parent.step; icon: "chat"; lit: moment.panel === "talk"; text: moment.tally.comment?.count ? moment.desk.amount(moment.tally.comment.count) : "评论"; onFired: moment.unfold("talk") }
        Deed { objectName: "momentLike"; x: parent.lead + parent.step * 2; icon: "thumb"; lit: moment.liked; text: moment.likes > 0 ? moment.desk.amount(moment.likes) : "点赞"; onFired: moment.like() }
    }
    // 高度跟着里面走，不能写死 height，写了里面就长不高了
    Loader { id: below; readonly property var host: moment; y: moment.foot + 50; width: parent.width; sourceComponent: moment.panel === "share" ? shareBox : moment.panel === "talk" ? talkBox : null }
    Component { id: shareBox; ForwardBox { desk: moment.desk; moment: below.host; onDone: { moment.shares = moment.memo.shares = moment.shares + 1; moment.panel = "" } } }
    Component {
        id: talkBox
        Item {
            height: remarks.height + 20
            Talk {
                id: remarks_
                kind: moment.raw.basic?.comment_type ?? 17
                link: moment.page
                about: (moment.raw.modules?.module_author?.name ?? "") + " 的动态"
                onSay: text => moment.desk.say(text)
                onLogin: moment.desk.login()
                onOpen: href => { const who = href.match(/^https:\/\/space\.bilibili\.com\/(\d+)\/?$/), film = href.match(/bilibili\.com\/video\/(BV[0-9A-Za-z]{10})/); if (who) moment.desk.space(who[1]); else if (film) moment.desk.play({ bvid: film[1], title: "" }); else moment.desk.web(href) }
            }
            TalkView { id: remarks; objectName: "momentRemarks"; x: 24; y: 2; width: parent.width - 48; side: moment.tiled; talk: remarks_; desk: moment.desk; view: moment.view; base: moment.deep + below.y + y }
            Component.onCompleted: remarks_.start(String(moment.raw.basic?.comment_id_str ?? moment.raw.id_str), String(moment.who.mid ?? ""))
            Component.onDestruction: remarks_.clear()
        }
    }
}
