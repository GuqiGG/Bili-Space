import QtQuick
import BiliSpace
import BiliSpace.Core

// 楼中楼的一条
Item {
    id: row
    property Remark note
    property Talk talk
    signal reply
    signal more(Item from)
    readonly property real inset: 80 + note.depth * 32
    readonly property var who: note.raw.member
    height: 8 + 6 + words.implicitHeight + 3 + deeds.height + 8
    Rails { height: parent.height; lines: row.note.rails }
    Item {
        x: row.inset; width: parent.width - x; height: parent.height
        Face { y: 11; size: 24; member: ({ avatar: row.who.avatar }); onClicked: row.talk.open("https://space.bilibili.com/" + row.note.mid) }
        RichLabel {
            id: words
            x: 34; y: 11; width: parent.width - 34 - 9
            indent: info.width + 3
            loose: row.talk.bulky(row.note.raw.content)
            html: row.talk.html(row.note.raw.content, Theme.blue)
            onLink: href => row.talk.follow(href)
        }
        Row {
            id: info
            x: 34; y: 8; height: 30; spacing: 5
            Label { id: name; height: 30; text: row.who.uname; px: 13; bold: true; color: row.who.vip?.vipStatus === 1 ? "#fb7299" : Theme.text2; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: row.talk.open("https://space.bilibili.com/" + row.note.mid) } }
            Badges { level: row.who.level_info?.current_level ?? 0; senior: row.who.is_senior_member === 1; up: row.note.mid === row.talk.upMid }
        }
        Deeds { id: deeds; x: 34; y: 14 + words.implicitHeight + 3; width: parent.width - 34; narrow: width < 260; note: row.note; talk: row.talk; lit: over.hovered; onReply: row.reply(); onMore: from => row.more(from) }
        HoverHandler { id: over }
    }
}
