import QtQuick
import BiliSpace

// 主页上的一段：大标题、数量、右边的按钮，下面是内容，最后一条线
Item {
    id: part
    property string title
    property string amount
    property bool hidden: false
    property alias tools: left.data
    property alias buttons: right.data
    default property alias content: inner.data
    property real contentH: 0
    height: 34 + 16 + contentH + 24.8 + 24
    Label { id: words; height: 34; width: Math.min(implicitWidth, Math.max(60, parent.width - right.width - left.width - 120)); elide: Text.ElideRight; raw: true; text: part.title; px: 24; bold: true; color: Theme.text1 }
    Label { id: many; visible: !!part.amount; x: words.x + words.width + 6; height: 34; text: "·"; px: 16; color: Theme.text2 }
    Label { id: count; visible: many.visible; x: many.x + 12; height: 34; text: part.amount; px: 16; color: Theme.text2 }
    Row { visible: part.hidden; x: many.visible ? count.x + count.implicitWidth + 16 : words.x + words.width + 16; height: 34; spacing: 4; Icon { size: 16; name: "hidden"; color: Theme.text3; anchors.verticalCenter: parent.verticalCenter } Label { height: 34; text: "仅自己可见"; px: 12; color: Theme.text3 } }
    Row { id: left; x: count.x + count.implicitWidth + 32; spacing: 12 }
    Row { id: right; anchors.right: parent.right; spacing: 12 }
    Item { id: inner; y: 50; width: parent.width; height: part.contentH }
    Rectangle { y: 50 + part.contentH + 24; width: parent.width; height: .8; color: Theme.dark ? "#303034" : "#e3e5e7" }
}
