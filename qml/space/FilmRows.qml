import QtQuick
import BiliSpace
import BiliSpace.Core

// 投稿的列表样式：左边封面 256 宽，右边标题、简介、播放弹幕日期。照网页的 list-mode
Item {
    id: rows
    property var desk
    property var films: []
    property string prefix: "film-"
    property bool own: false
    readonly property real rowH: 144 + 20
    height: films.length ? films.length * rowH - 20 : 0
    Repeater {
        model: rows.films
        Item {
            id: line
            required property var modelData
            required property int index
            objectName: rows.prefix + index
            y: index * rows.rowH; width: rows.width; height: 144
            FilmCard {
                width: 256; height: 144; clip: true
                // 播放和弹幕数写在右边了，封面上只留时长
                card: Object.assign({}, line.modelData, { play: "", danmaku: "" }); note: ""
                later: !!rows.desk.laters[line.modelData.bvid]
                own: rows.own
                onPlay: if (!line.modelData.gone) rows.desk.play(line.modelData)
                onKeep: rows.desk.keep(line.modelData)
                onDots: from => rows.desk.cardMenu(from, line.modelData)
            }
            Item {
                x: 272; width: parent.width - x; height: parent.height
                Label { id: head; width: parent.width; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: line.modelData.title; px: 16; line: 24; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: rows.desk.play(line.modelData) } }
                Label { y: head.height + 8; width: parent.width; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: line.modelData.desc ?? ""; px: 13; line: 20; color: Theme.text3 }
                Row {
                    anchors.bottom: parent.bottom; height: 20; spacing: 16
                    component Fact: Row { property string icon; property string text; spacing: 4; height: 20; Glyph { anchors.verticalCenter: parent.verticalCenter; name: parent.icon; size: 18; color: "#9499a0" } Label { height: 20; raw: true; text: parent.text; px: 13; color: Theme.text3 } }
                    Fact { icon: "views"; text: line.modelData.play }
                    Fact { icon: "danmaku"; text: line.modelData.danmaku }
                    Label { height: 20; raw: true; text: line.modelData.date; px: 13; color: Theme.text3 }
                }
            }
        }
    }
}
