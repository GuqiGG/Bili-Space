import QtQuick
import BiliSpace
import BiliSpace.Core

// 一条通知：谁、做了什么、说了什么、对着哪个东西。回复框在下面展开
Item {
    id: row
    property var owner
    property var fact
    property bool edge: true
    readonly property var desk: owner.desk
    readonly property bool writing: owner.writing === fact.id
    readonly property bool liked: owner.liked(fact)
    readonly property bool muted: owner.muted(fact)
    readonly property bool love: owner.kind === "love"
    readonly property real room: width - 92 - (muted ? 104 : 76)
    objectName: "notice-" + fact.id
    height: 24 + words.height + 24 + (writing ? 85 : 0) + (edge ? .8 : 0)

    function rich(text) {
        let out = desk.safe(text)
        for (const n of fact.names) if (n.name) out = out.split("@" + desk.safe(n.name)).join(desk.anchor("mid:" + n.mid, "@" + desk.safe(n.name)))
        return out.replace(/https?:\/\/[\w\-./?%&=#:~+,;!]+/g, u => u.includes('"') ? u : desk.anchor(u.replace(/&amp;/g, "&"), "网页链接"))
    }
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: row.owner.act(row.fact, "open") }

    component Head: Picture {
        property var one
        property var desk
        circle: true; address: one?.face ?? ""
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { enabled: !parent.one?.guest; onTapped: parent.desk.space(parent.one.mid) }
    }
    Head { visible: row.fact.people.length < 2; x: 16; y: 24; width: 46; height: 46; one: row.fact.people[0]; desk: row.desk }
    Head { visible: row.fact.people.length > 1; x: 16; y: 24; width: 32; height: 32; one: row.fact.people[1]; desk: row.desk }
    Rectangle { visible: row.fact.people.length > 1; x: 28; y: 34; width: 36; height: 36; radius: 18; antialiasing: true; color: Theme.dark ? "#202023" : Theme.page; Head { x: 2; y: 2; width: 32; height: 32; one: row.fact.people[0]; desk: row.desk } }

    Column {
        id: words
        x: 76; y: 24; width: row.room
        Item {
            width: parent.width; height: 15
            Row {
                id: names
                height: 15
                Repeater {
                    model: row.fact.people.slice(0, 2)
                    Label { required property var modelData; required property int index; height: 15; text: (index ? "、" : "") + modelData.name; px: 14; bold: true; color: near.hovered ? Theme.blue : Theme.text1; HoverHandler { id: near; cursorShape: Qt.PointingHandCursor } Tap { enabled: !modelData.guest; onTapped: row.desk.space(modelData.mid) } }
                }
            }
            Label { x: names.width + 8; width: Math.max(0, parent.width - x); height: 15; elide: Text.ElideRight; text: row.fact.did; px: 14; color: Theme.text2 }
        }
        Item {
            visible: !!row.fact.text
            width: parent.width; height: visible ? 10 + (plain.visible ? plain.height : Math.min(36, linked.item?.height ?? 18)) : 0; clip: !plain.visible
            Label { id: plain; visible: !linked.active; y: 10; width: parent.width; height: Math.min(2, Math.max(1, Math.round(implicitHeight / 18))) * 18; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: row.fact.text; px: 14; line: 18; bold: true; color: Theme.text1 }
            Loader { id: linked; active: row.fact.names.length > 0 || /https?:\/\//.test(row.fact.text); y: 10; width: parent.width; sourceComponent: RichLabel { width: linked.width; html: row.rich(row.fact.text); px: 14; line: 18; onLink: href => row.desk.follow(href) } }
        }
        Item {
            visible: !!row.fact.quote
            width: parent.width; height: visible ? 24 : 0
            Rectangle { y: 8; width: 2; height: 16; color: Theme.edge }
            Label { x: 6; y: 8; width: parent.width - 6; height: 16; elide: Text.ElideRight; text: row.fact.quote.replace(/\s+/g, " "); px: 12; color: Theme.text3 }
        }
        Row {
            topPadding: 10; height: 31
            component Act: Item {
                id: act
                property string name
                property string icon
                property string text
                property bool on: false
                property bool shown: true
                width: visible ? 18 + said.implicitWidth + 14 : 0; height: 21
                objectName: "act-" + name
                opacity: shown ? 1 : 0; enabled: shown
                Icon { y: 2.5; size: 16; name: act.icon; color: act.on || lit.hovered ? Theme.blue : Theme.text3 }
                Label { id: said; x: 18; height: 21; text: act.text; px: 14; bold: true; color: act.on || lit.hovered ? Theme.blue : Theme.text3 }
                HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: row.owner.act(row.fact, act.name) }
            }
            Label { height: 21; text: row.desk.stamp(row.fact.at); px: 12; color: Theme.text3 }
            Item { width: 15; height: 1 }
            Act { visible: !!row.fact.talk; name: "reply"; icon: "chat"; text: "回复"; on: row.writing }
            Act { visible: !!row.fact.like; name: "like"; icon: row.liked ? "like" : "thumb"; text: row.liked ? "已赞" : "点赞"; on: row.liked }
            Act { name: "delete"; icon: "trash"; text: "删除该通知"; shown: over.hovered }
            Act { visible: row.love; name: "notice"; icon: row.muted ? "bell" : "bellOff"; text: row.muted ? "接收通知" : "不再通知"; shown: over.hovered }
        }
    }
    Glyph { visible: row.muted; x: row.width - 16 - 76 - 16; y: 24 + words.height / 2 - 8; size: 16; name: "bellMute"; color: Theme.text3 }
    Item {
        x: row.width - 76; y: 17; width: 60; height: 60
        Picture { visible: !!row.fact.cover; anchors.fill: parent; radius: 2; plain: true; address: row.fact.cover }
        Label { visible: !row.fact.cover; width: 60; wrapMode: Text.Wrap; lines: 4; elide: Text.ElideRight; text: row.fact.label; px: 14; line: 15; color: Theme.text3 }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (row.love) row.desk.follow(row.fact.url); else row.owner.act(row.fact, "open") }
    }
    Loader {
        active: row.writing
        y: 24 + words.height + 20; width: row.width - 16; height: 65
        sourceComponent: Item {
            id: pen
            readonly property bool nest: true
            property bool sending: false
            function fire() { const t = input.text.trim(); if (!t) return; row.owner.send(row.fact, t) }
            Component.onCompleted: input.forceActiveFocus()
            MouseArea { anchors.fill: parent }
            Picture { x: 16; width: 46; height: 46; circle: true; address: Account.me.face ?? "" }
            Item {
                id: field
                x: 72; width: parent.width - 72 - 80; height: 65
                Plate { anchors.fill: parent; radius: 4; plain: true; color: input.activeFocus ? Theme.page : Theme.bone; borderWidth: .8; borderColor: input.activeFocus ? Theme.blue : Theme.edge }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }
                Flickable {
                    id: box
                    x: 10; y: 5; width: parent.width - 20; height: 55; clip: true; interactive: false; contentHeight: input.height / 8
                    TextEdit {
                        id: input
                        objectName: "noticeWords"
                        width: box.width * 8; height: Math.max(box.height * 8, contentHeight); scale: .125; transformOrigin: Item.TopLeft
                        wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                        color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.text1; font.family: Theme.font; font.pixelSize: 96
                        cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: input.cursorVisible }
                        onCursorRectangleChanged: { const r = cursorRectangle, a = r.y / 8, b = (r.y + r.height) / 8; if (a < box.contentY) box.contentY = a; else if (b > box.contentY + box.height) box.contentY = b - box.height }
                        Keys.onPressed: event => { if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) { pen.fire(); event.accepted = true } else if (event.key === Qt.Key_Escape) { row.owner.writing = ""; event.accepted = true } }
                    }
                    Label { visible: !input.text && !input.preeditText; width: parent.width; height: 16; elide: Text.ElideRight; text: "请自觉遵守互联网相关的政策法规，严禁发布色情、暴力、反动的言论。"; px: 12; color: Theme.text3 }
                }
            }
            Item { objectName: "noticeSend"; x: parent.width - 70; width: 70; height: 65; Plate { anchors.fill: parent; radius: 4; plain: true; color: go.hovered ? Qt.lighter(Theme.blue, 1.12) : Theme.blue } Label { anchors.centerIn: parent; text: "发表评论"; px: 13; bold: true; color: "white" } HoverHandler { id: go; cursorShape: Qt.PointingHandCursor } Tap { onTapped: pen.fire() } }
        }
    }
    Rectangle { visible: row.edge; x: 76; y: row.height - .8; width: row.width - 76; height: 1; color: Theme.edge }
}
