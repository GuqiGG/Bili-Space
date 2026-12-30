import QtQuick
import BiliSpace
import BiliSpace.Core

// 番剧页右边的相关推荐
Column {
    id: kin
    property var page
    Item {
        width: parent.width; height: 61
        Rectangle { y: 14; width: parent.width; height: 1; color: Theme.edge }
        Label { y: 28.8; height: 20; text: "相关推荐"; px: 16; bold: true; color: Theme.text1 }
    }
    Repeater {
        model: kin.page.sided ? [] : kin.page.kin
        Item {
            id: row
            required property var modelData
            required property int index
            objectName: "kin-" + index
            width: kin.width; height: 92
            Plate { width: 141; height: 80; radius: 6; plain: true; color: Theme.bone }
            Picture { width: 141; height: 80; radius: 6; plain: true; address: row.modelData.new_ep?.cover || row.modelData.cover || ""; zoom: over.hovered ? 1.04 : 1 }
            Label { x: 151; width: parent.width - x; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: row.modelData.title; px: 14; line: 18; bold: true; color: over.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } }
            Label { x: 151; y: 44; height: 16; width: parent.width - x; elide: Text.ElideRight; text: row.modelData.new_ep?.index_show ?? ""; px: 12; color: Theme.text3 }
            Row { x: 150; y: 62; spacing: 3; Glyph { name: "views"; size: 18; color: Theme.text3 } Label { height: 18; text: kin.page.amount(row.modelData.stat?.view) + "  "; px: 12; color: Theme.text3 } Glyph { name: "danmaku"; size: 18; color: Theme.text3 } Label { height: 18; text: kin.page.amount(row.modelData.stat?.danmaku); px: 12; color: Theme.text3 } }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: kin.page.go({ ss: String(row.modelData.season_id), title: row.modelData.title, cover: row.modelData.cover }) }
        }
    }
}
