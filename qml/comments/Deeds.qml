import QtQuick
import BiliSpace

// 一条评论最下面：时间、赞、踩、回复、更多。窄的时候时间自己一行
Item {
    id: deeds
    property Remark note
    property Talk talk
    property bool narrow: false
    property bool lit: false
    signal reply
    signal more(Item from)
    readonly property string system: "Microsoft YaHei UI"
    height: narrow ? 49.4 : 25.9
    Row {
        id: when
        y: deeds.narrow ? 0 : 3.2; height: 19.5; spacing: 10
        Label { height: 19.5; text: deeds.talk.stamp(deeds.note.raw.ctime); px: 13; bold: true; color: Theme.text3 }
        Label { visible: !!text; height: 19.5; text: deeds.note.raw.reply_control?.location ?? ""; px: 13; color: Theme.text3 }
    }
    Row {
        x: deeds.narrow ? 0 : when.width + 20
        y: deeds.narrow ? 23.5 : 0
        height: 24; spacing: 20
        Item {
            objectName: "remarkLike"
            width: 16 + (deeds.note.likes > 0 ? 5 + much.implicitWidth : 5); height: 24
            Icon { y: 4; size: 16; name: "thumb"; color: deeds.note.mood === 1 || up.hovered ? "#00aeec" : Theme.text3; scale: press.pressed ? .8 : 1; Behavior on scale { NumberAnimation { duration: 120 } } }
            Label { id: much; visible: deeds.note.likes > 0; x: 21; height: 24; text: deeds.talk.amount(deeds.note.likes); family: deeds.system; px: 13; color: deeds.note.mood === 1 || up.hovered ? "#00aeec" : Theme.text3 }
            HoverHandler { id: up; cursorShape: Qt.PointingHandCursor }
            Tap { id: press; onTapped: deeds.talk.like(deeds.note) }
        }
        Item {
            objectName: "remarkHate"
            width: 16; height: 24
            Icon { y: 4; size: 16; rotation: 180; name: "thumb"; color: deeds.note.mood === 2 || down.hovered ? "#00aeec" : Theme.text3 }
            HoverHandler { id: down; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: deeds.talk.hate(deeds.note) }
        }
        Label {
            objectName: "remarkReply"
            height: 25; topPadding: 1; text: "回复"; family: deeds.system; px: 13; color: back.hovered ? "#00aeec" : Theme.text3
            HoverHandler { id: back; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: deeds.reply() }
        }
    }
    Item {
        id: dots
        objectName: "remarkMore"
        visible: deeds.lit
        x: parent.width - 44; y: deeds.narrow ? 24 : 1; width: 24; height: 24
        Icon { anchors.centerIn: parent; size: 16; name: "dots"; color: menu.hovered ? "#00aeec" : Theme.text3 }
        HoverHandler { id: menu; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: deeds.more(dots) }
    }
}
