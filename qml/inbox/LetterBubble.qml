import QtQuick
import BiliSpace
import BiliSpace.Core

// 聊天里的一条。文字、图片、分享的视频、通知卡片、灰色小字，各有各的样子
Item {
    id: bubble
    property var pane
    property var fact
    property bool clock: false
    readonly property var desk: pane.desk
    readonly property string kind: fact?.kind ?? ""
    readonly property bool mine: fact?.mine === true
    // 通知和投稿卡片居中，不写是谁发的
    readonly property bool middle: ["tip", "notice", "post", "banner"].includes(kind)
    readonly property real room: width - 72
    // 居中的卡片有多宽，窗口窄了跟着窄
    readonly property real wide: Math.min(480, width - 32)
    readonly property color sheet: Theme.dark ? Theme.page : "#fafafa"
    readonly property color link: Theme.dark ? "#58b1d4" : "#008ac5"
    objectName: fact ? "letter_" + fact.key : ""
    height: (clock ? 50 : 0) + (body.item ? body.item.height : 20) + (["notice", "post"].includes(kind) ? 20 : 0) + 16
    Label { visible: bubble.clock; width: parent.width; height: 50; horizontalAlignment: Text.AlignHCenter; text: bubble.fact ? bubble.desk.stamp(bubble.fact.at) : ""; px: 12; color: Theme.text2 }
    Picture {
        visible: !bubble.middle
        x: bubble.mine ? parent.width - 46 : 16; y: bubble.clock ? 50 : 0; width: 30; height: 30; circle: true
        address: bubble.mine ? Account.me.face ?? "" : bubble.pane.crowd ? bubble.pane.faces[bubble.fact?.who]?.face ?? "" : bubble.pane.now ? bubble.pane.faced(bubble.pane.now) : bubble.pane.faces[bubble.pane.mid]?.face ?? ""
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: bubble.desk.space(bubble.fact.who) }
    }
    Loader {
        id: body
        y: bubble.clock ? 50 : 0
        x: bubble.middle ? (bubble.width - (item?.width ?? 0)) / 2 : bubble.mine ? bubble.width - 56 - (item?.width ?? 0) : 56
        sourceComponent: ({ text: words, odd: words, picture: picture, film: film, card: card, notice: notice, post: post, banner: banner, tip: tip })[bubble.kind] ?? null
    }
    MouseArea { objectName: bubble.fact ? "say_" + bubble.fact.key : ""; x: body.x; y: body.y; width: body.item?.width ?? 0; height: body.item?.height ?? 0; cursorShape: undefined; acceptedButtons: Qt.RightButton; onClicked: mouse => bubble.pane.context(this, bubble.fact, Qt.point(mouse.x, mouse.y)) }
    // 正在发、没发出去
    Item {
        visible: !!bubble.fact?.state
        objectName: "letterRetry"
        x: body.x - 28; y: body.y + 8; width: 20; height: 20
        Icon { visible: bubble.fact?.state === "sending"; size: 16; anchors.centerIn: parent; name: "refresh"; color: Theme.text3; RotationAnimation on rotation { running: bubble.fact?.state === "sending" && !Theme.still; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
        Rectangle { visible: bubble.fact?.state === "error"; anchors.fill: parent; radius: 10; antialiasing: true; color: "#f85a54"; Label { anchors.centerIn: parent; text: "!"; px: 14; bold: true; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: bubble.pane.retry(bubble.fact) } }
    }

    Component {
        id: words
        Item {
            readonly property bool blue: bubble.mine
            width: said.inked + 32; height: said.implicitHeight + 16 + (auto.visible ? 34 : 0)
            Plate { anchors.fill: parent; radius: 16; plain: true; topLeft: parent.blue ? 16 : 0; topRight: parent.blue ? 0 : 16; color: parent.blue ? Theme.blue : bubble.sheet }
            RichLabel { id: said; x: 16; y: 8; width: bubble.room - 42; html: bubble.pane.rich(bubble.fact.text, parent.blue); px: 14; line: 21; loose: /\[/.test(bubble.fact.text) && Object.keys(bubble.pane.smiles).some(k => bubble.pane.smiles[k].big && bubble.fact.text.includes(k)); color: bubble.kind === "odd" ? Theme.text2 : parent.blue ? "white" : Theme.text1; onLink: href => bubble.desk.follow(href) }
            Rectangle { visible: auto.visible; x: 16; y: auto.y - 8; width: parent.width - 32; height: 1; color: Theme.edge }
            Label { id: auto; visible: bubble.fact.auto; x: 16; y: said.implicitHeight + 24; height: 18; text: "此条消息为自动回复"; px: 12; color: parent.blue ? "#ccffffff" : Theme.text3 }
        }
    }
    Component {
        id: picture
        Item {
            readonly property real shape: bubble.fact.w / Math.max(1, bubble.fact.h)
            readonly property real wide: Math.min(490, bubble.fact.w)
            readonly property real tall: Math.min(150, wide / shape)
            width: Math.max(24, Math.floor(tall * shape)); height: Math.max(24, Math.floor(tall))
            Rectangle { anchors.fill: parent; radius: 14; color: bubble.sheet }
            Picture { anchors.fill: parent; plain: true; radius: 16; topLeft: bubble.mine ? 13 : 0; topRight: bubble.mine ? 0 : 13; address: bubble.fact.url }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: bubble.desk.look([bubble.fact.url], 0) }
        }
    }
    component By: Item {
        property string name
        property string sort
        property real side: 10
        width: parent.width; height: 32.8
        Rectangle { width: parent.width; height: 1; color: Theme.dark ? "#27272c" : "#f1f2f3" }
        Glyph { visible: !!parent.name; x: parent.side - 1; y: 7.8; size: 16; name: "up_"; color: Theme.text3 }
        Label { x: parent.side + 17; y: 6.8; width: parent.width - 120; height: 18; elide: Text.ElideRight; raw: true; text: parent.name; px: 12; color: Theme.text3 }
        Label { anchors { right: parent.right; rightMargin: parent.side } y: 6.8; height: 18; text: parent.sort; px: 12; color: Theme.text3 }
    }
    Component {
        id: film
        Item {
            width: 360; height: 200 + 20 + name.height + 32.8
            Plate { anchors.fill: parent; radius: 16; plain: true; topLeft: bubble.mine ? 16 : 0; topRight: bubble.mine ? 0 : 16; color: bubble.sheet }
            Picture { width: 360; height: 200; plain: true; topLeft: bubble.mine ? 16 : 0; topRight: bubble.mine ? 0 : 16; address: bubble.fact.cover }
            Glyph { x: 304; y: 144; size: 48; name: "playFull"; color: "#d9ffffff" }
            Label { id: name; x: 10; y: 210; width: 340; height: Math.min(2, Math.max(1, Math.round(implicitHeight / 20))) * 20; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: bubble.fact.title; px: 14; line: 20; color: Theme.text1 }
            By { y: parent.height - 32.8; name: bubble.fact.by; sort: bubble.fact.sort }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: bubble.desk.follow(bubble.fact.url) }
        }
    }
    Component {
        id: card
        Item {
            readonly property real head: bubble.fact.headline ? 25 : 0
            width: 270; height: 12 + head + 66 + 33
            Plate { anchors.fill: parent; radius: 16; plain: true; topLeft: bubble.mine ? 16 : 0; topRight: bubble.mine ? 0 : 16; color: bubble.sheet }
            Label { visible: parent.head > 0; x: 12; y: 12; width: parent.width - 24; height: 21; elide: Text.ElideRight; text: bubble.fact.headline; px: 14; bold: true; color: Theme.text1 }
            Picture { visible: !!bubble.fact.cover; x: 16; y: 12 + parent.head; width: 60; height: 60; radius: 4; plain: true; address: bubble.fact.cover }
            Label { x: bubble.fact.cover ? 82 : 16; y: 12 + parent.head; width: parent.width - x - 16; height: 36; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: bubble.fact.title; px: 12; line: 18; color: Theme.text1 }
            By { y: parent.height - 32.8; side: 16; name: bubble.fact.by; sort: bubble.fact.sort }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: bubble.desk.follow(bubble.fact.url) }
        }
    }
    Component {
        id: notice
        Item {
            width: bubble.wide; height: stack.height
            Plate { anchors.fill: parent; radius: 16; plain: true; color: bubble.sheet }
            Column {
                id: stack
                width: bubble.wide
                Item { width: bubble.wide; height: 36.6; Label { x: 15; y: 15; width: parent.width - 30; height: 21.6; elide: Text.ElideRight; raw: true; text: bubble.fact.title; px: 17; bold: true; color: Theme.text1 } }
                Item { visible: !!bubble.fact.text; width: bubble.wide; height: 12 + said.implicitHeight; RichLabel { id: said; x: 15; y: 12; width: parent.width - 30; html: bubble.pane.rich(bubble.fact.text, false); px: 14; line: 20; color: Theme.text2; onLink: href => bubble.desk.follow(href) } }
                Item {
                    width: bubble.wide; height: bubble.fact.modules.length ? grid.height + 32 : 16
                    Column {
                        id: grid
                        x: 15; y: 16
                        readonly property real side: Math.min(140, Math.max(0, ...Array.from(children).map(c => c.lead ?? 0)))
                        Repeater { model: bubble.fact.modules; Item { required property var modelData; readonly property real lead: key.implicitWidth; width: bubble.wide - 30; height: Math.max(25.6, value.implicitHeight + 8) + 0; Label { id: key; height: 17.6; raw: true; text: modelData.title; px: 13; color: Theme.text3 } Label { id: value; x: grid.side + 15; width: parent.width - x; wrapMode: Text.Wrap; text: modelData.detail; px: 13; line: 17.6; color: Theme.text1 } } }
                    }
                }
                Repeater {
                    model: bubble.fact.jumps
                    Item {
                        required property var modelData
                        width: bubble.wide; height: 43.2
                        Rectangle { width: parent.width; height: 1; color: Theme.edge }
                        Label { x: 15; y: 1; height: 42; text: modelData.text; px: 14; color: go.hovered ? Theme.blue : Theme.text1 }
                        Icon { x: parent.width - 29; y: 15; size: 14; name: "right"; color: go.hovered ? Theme.blue : Theme.text1 }
                        HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: bubble.desk.follow(modelData.url) }
                    }
                }
            }
        }
    }
    Component {
        id: post
        Item {
            width: bubble.wide; height: 96 + (extra.visible ? 42 : 0)
            Plate { anchors.fill: parent; radius: 16; plain: true; color: bubble.sheet }
            Picture { x: 16; y: 12; width: 128; height: 72; radius: 4; plain: true; address: bubble.fact.cover }
            Label { x: 152; y: 12; width: parent.width - 168; height: 36; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: bubble.fact.title; px: 13; line: 18; color: go.hovered ? Theme.blue : Theme.text1 }
            Label { visible: bubble.fact.date > 0; x: 152; y: 52; height: 14; text: { const d = new Date(bubble.fact.date * 1000); return d.getFullYear() + "-" + bubble.desk.two(d.getMonth() + 1) + "-" + bubble.desk.two(d.getDate()) } px: 12; color: Theme.text2 }
            Row {
                x: 152; y: 70; spacing: 2
                Glyph { visible: bubble.fact.views > 0; size: 14; name: "viewsRow"; color: Theme.text2 }
                Label { visible: bubble.fact.views > 0; height: 14; text: bubble.desk.amount(bubble.fact.views) + "  "; px: 12; color: Theme.text2 }
                Glyph { visible: bubble.fact.words > 0; size: 14; name: "danmakuRow"; color: Theme.text2 }
                Label { visible: bubble.fact.words > 0; height: 14; text: bubble.desk.amount(bubble.fact.words); px: 12; color: Theme.text2 }
            }
            Item { id: extra; visible: !!bubble.fact.note; x: 16; y: 92; width: parent.width - 32; height: 34; Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : "#f1f2f3" } Label { x: 12; width: parent.width - 24; height: 34; elide: Text.ElideRight; text: String(bubble.fact.note ?? "").replace(/\s+/g, " "); px: 12; color: Theme.text2 } }
            HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: bubble.desk.follow(bubble.fact.url) }
        }
    }
    Component {
        id: banner
        Item { width: bubble.wide; height: 140; Picture { anchors.fill: parent; radius: 12; plain: true; address: bubble.fact.cover } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: bubble.desk.follow(bubble.fact.url) } }
    }
    Component {
        id: tip
        Item { width: bubble.width - 72; height: said.implicitHeight + 4; RichLabel { id: said; x: Math.max(0, (parent.width - inked) / 2); y: 2; width: parent.width; html: bubble.fact.html; px: 12; line: 16; color: Theme.text2; onLink: href => bubble.desk.follow(href) } }
    }
}
