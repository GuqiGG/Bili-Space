import QtQuick
import BiliSpace
import BiliSpace.Core

// 一条评论和它下面的回复。尺寸都是从网页量的
Item {
    id: thread
    property Remark note
    property Talk talk
    property var desk
    readonly property var who: note.raw.member
    readonly property var pictures: note.raw.content.pictures ?? []
    readonly property var card: who.user_sailing?.cardbg ?? who.user_sailing_v2?.card_bg ?? null
    // 正在回复谁
    property Remark target: null
    readonly property bool busy: !!target
    readonly property int most: note.raw.content.max_line || 6
    readonly property bool long: words.rows > most
    function answer(to) { if (!Account.signedIn) { talk.login(); return } target = target === to ? null : to; if (target) focusing.start() }
    Timer { id: focusing; interval: 1; onTriggered: box.item?.focusIn() }
    implicitHeight: column.height + 14.8

    HoverHandler { id: over }
    Image {
        visible: !!thread.card?.image
        x: parent.width - 288; y: 7; width: 288; height: 48
        source: thread.card?.image ? Account.thumb(thread.card.image, 576, 96) : ""
        asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignRight
        Column {
            visible: (thread.card?.fan?.is_fan ?? 0) === 1
            x: 237; y: 12
            Label { height: 11.2; text: thread.card?.fan?.num_prefix || "NO."; px: 10; bold: true; family: "Consolas"; color: thread.card?.fan?.color || Theme.text3 }
            Label { height: 11.2; text: thread.card?.fan?.num_desc ?? ""; px: 12; bold: true; family: "Consolas"; color: thread.card?.fan?.color || Theme.text3 }
        }
    }
    Face { x: 20; y: 22; size: 40; member: thread.who; onClicked: thread.talk.open("https://space.bilibili.com/" + thread.note.mid) }
    // 有回复时，头像下面的线接到第一条
    Rectangle { visible: thread.note.kids.length > 0 && Prefs.commentTree; x: 39; y: 66; width: 1.6; height: kids.y - 66; color: Theme.dark ? "#3c3c44" : "#d9dce0" }
    Row {
        x: 80; y: 22; height: 30; spacing: 5
        Label { height: 30; raw: true; text: thread.who.uname; px: 13; bold: true; color: thread.who.vip?.vipStatus === 1 ? "#fb7299" : Theme.text2; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: thread.talk.open("https://space.bilibili.com/" + thread.note.mid) } }
        Badges { level: thread.who.level_info?.current_level ?? 0; senior: thread.who.is_senior_member === 1; up: thread.note.mid === thread.talk.upMid }
    }
    Column {
        id: column
        width: parent.width
        Item { width: 1; height: 56 }
        Item {
            x: 80; width: parent.width - 80
            height: thread.long && !thread.note.spread ? thread.most * 24 : words.implicitHeight
            clip: thread.long && !thread.note.spread
            Rectangle { visible: thread.note.top; y: 2.2; width: 31.6; height: 19.6; radius: 3; antialiasing: true; color: "transparent"; border { width: 1; color: "#ff6699" } Label { anchors.centerIn: parent; text: "置顶"; px: 12; bold: true; color: "#ff6699" } }
            RichLabel { id: words; width: parent.width; indent: thread.note.top ? 35.4 : 0; loose: thread.talk.bulky(thread.note.raw.content); html: thread.talk.html(thread.note.raw.content, Theme.blue); onLink: href => thread.talk.follow(href) }
        }
        Label {
            objectName: "spread"
            visible: thread.long
            x: 80; height: 24; text: thread.note.spread ? "收起" : "展开"; px: 14; color: Theme.blue
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: thread.note.spread = !thread.note.spread }
        }
        Item {
            visible: thread.pictures.length > 0
            x: 80; width: parent.width - 80; height: grid.height + 8
            Grid {
                id: grid
                readonly property bool one: thread.pictures.length === 1
                readonly property real shape: one ? thread.pictures[0].img_width / Math.max(1, thread.pictures[0].img_height) : 1
                y: 8; spacing: 4
                columns: Math.max(1, Math.min(thread.pictures.length === 4 ? 2 : 3, Math.floor((parent.width + 4) / 92)))
                Repeater {
                    model: thread.pictures
                    Item {
                        id: shot
                        required property var modelData
                        required property int index
                        objectName: "remarkPicture"
                        width: grid.one ? (grid.shape >= 1 ? Math.min(240, grid.parent.width) : 135) : 88
                        height: grid.one ? (grid.shape >= 1 ? 135 : 180) : 88
                        Rectangle { anchors.fill: parent; radius: 6; color: Theme.bone }
                        Picture { readonly property bool quick: Prefs.saveCommentImages; anchors.fill: parent; radius: 6; plain: true; address: shot.modelData.img_src }
                        Rectangle { visible: /\.gif$/i.test(shot.modelData.img_src); anchors { right: parent.right; bottom: parent.bottom; margins: 4 } width: 30; height: 16; radius: 3; color: "#99000000"; Label { anchors.centerIn: parent; text: "动图"; px: 10; color: "white" } }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: thread.desk.photos(thread.pictures.map(p => p.img_src), shot.index) }
                        Tap { acceptedButtons: Qt.RightButton; enabled: Prefs.saveCommentImages; onTapped: thread.desk.save(shot.modelData.img_src) }
                    }
                }
            }
        }
        Item { width: 1; height: 3 }
        Deeds { id: deeds; x: 80; width: parent.width - 80; narrow: width < 260; note: thread.note; talk: thread.talk; lit: over.hovered; onReply: thread.answer(thread.note); onMore: from => thread.desk.menu(from, thread.note, null) }
        Item {
            visible: (thread.note.raw.card_label ?? []).length > 0
            x: 80; width: parent.width - 80; height: 32.4
            Row {
                y: 6.4; spacing: 10
                Repeater {
                    model: thread.note.raw.card_label ?? []
                    Rectangle { id: tag; required property var modelData; width: tagged.implicitWidth + 12; height: 24; radius: 2; color: Theme.dark ? modelData.label_color_night || "#1e2022" : modelData.label_color_day || "#f4f4f4"; Label { id: tagged; anchors.centerIn: parent; text: tag.modelData.text_content; px: 12; color: Theme.dark ? tag.modelData.text_color_night || "#939393" : tag.modelData.text_color_day || "#757575" } }
                }
            }
        }
        Item { width: 1; height: 2 }
        Column {
            id: kids
            width: parent.width
            Repeater {
                model: thread.note.kids
                ReplyRow { required property var modelData; width: kids.width; note: modelData; talk: thread.talk; onReply: thread.answer(note); onMore: from => thread.desk.menu(from, note, thread.note) }
            }
            Item {
                id: foot
                readonly property int pages: Math.ceil(thread.note.total / 10)
                readonly property bool rest: thread.note.total > thread.note.kids.length
                visible: thread.note.page > 0 || rest
                width: parent.width; height: 21.5
                Rails { visible: thread.note.kids.length > 0 && Prefs.commentTree; height: 12; bend: 10.8; lines: [{ at: 0, elbow: true, on: false }] }
                component Word: Label {
                    id: word
                    property bool now: false
                    signal hit
                    height: 21.5; px: 13; bold: true
                    color: now || on.hovered ? "#00aeec" : Theme.text1
                    HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: word.hit() }
                }
                Row {
                    visible: thread.note.page === 0
                    x: 80
                    Label { height: 21.5; text: "共" + thread.note.total + "条回复，"; px: 13; bold: true; color: Theme.text3 }
                    Word { objectName: "kidsOpen"; text: thread.note.loading ? "正在加载…" : "点击查看"; color: on_.hovered ? "#00aeec" : Theme.text3; HoverHandler { id: on_ } onHit: thread.talk.expand(thread.note, 1) }
                }
                Row {
                    visible: thread.note.page > 0
                    x: 80; spacing: 8
                    Label { visible: foot.pages > 1; height: 21.5; text: "共" + foot.pages + "页"; px: 13; bold: true; color: Theme.text1 }
                    Item { visible: foot.pages > 1; width: 4; height: 1 }
                    Word { visible: thread.note.page > 1; text: "上一页"; onHit: thread.talk.expand(thread.note, thread.note.page - 1) }
                    Repeater {
                        // 页数多时只列当前页附近的
                        model: {
                            const now = thread.note.page, all = foot.pages, out = []
                            if (all < 2) return out
                            for (let i = 1; i <= all; i++) if (i === 1 || i === all || Math.abs(i - now) < 3) { if (out.length && i - out[out.length - 1] > 1) out.push(-i); out.push(i) }
                            return out
                        }
                        Word { required property int modelData; objectName: "kidsPage-" + modelData; text: modelData < 0 ? "…" : modelData; now: modelData === thread.note.page; onHit: if (modelData > 0 && !now) thread.talk.expand(thread.note, modelData) }
                    }
                    Word { objectName: "kidsNext"; visible: thread.note.page < foot.pages; text: "下一页"; onHit: thread.talk.expand(thread.note, thread.note.page + 1) }
                    Word { objectName: "kidsFold"; text: "收起"; onHit: thread.talk.fold(thread.note) }
                }
            }
        }
        Loader {
            id: box
            active: !!thread.target
            x: 80; width: parent.width - 80
            height: item ? item.implicitHeight + 35 : 0
            function focusIn() { item?.focusIn() }
            sourceComponent: Item {
                implicitHeight: write.implicitHeight
                function focusIn() { write.focusIn() }
                RemarkBox { id: write; y: 25; width: parent.width; height: implicitHeight; talk: thread.talk; desk: thread.desk; root: thread.note; parentNote: thread.target; hint: thread.target === thread.note && thread.talk.childHint ? "回复 @" + thread.who.uname + " :" : "回复 @" + (thread.target?.raw.member.uname ?? "") + " :"; onSent: thread.target = null }
            }
        }
    }
    Rectangle { x: 80; y: parent.height - .8; width: parent.width - 80; height: .8; color: Theme.dark ? "#333338" : "#e3e5e7" }
}
