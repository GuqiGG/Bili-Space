import QtQuick
import BiliSpace
import BiliSpace.Core

// 追番追剧里的一部
Item {
    id: tile
    property var card
    // 主页上的小一号，没有后面几行
    property bool small: false
    signal go
    readonly property real coverW: 154
    height: 205
    Plate { width: tile.coverW; height: 205; radius: 6; plain: true; color: Theme.bone }
    Picture { width: tile.coverW; height: 205; radius: 6; plain: true; address: tile.card?.cover ?? ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go() } }
    Item {
        visible: !!tile.card?.badge
        x: tile.coverW - width; y: 10; width: mark.implicitWidth + 14; height: 22
        Rectangle { anchors.fill: parent; topLeftRadius: 4; bottomLeftRadius: 4; color: tile.card?.tone || "#ff6699" }
        Label { id: mark; anchors.centerIn: parent; raw: true; text: tile.card?.badge ?? ""; px: 12; color: "white" }
    }
    Column {
        x: tile.coverW + 12; width: Math.max(0, parent.width - x - 28); spacing: 0
        Label { width: parent.width; height: 22; elide: Text.ElideRight; raw: true; text: tile.card?.title ?? ""; px: 16; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go() } }
        Item { width: 1; height: 12 }
        Label { width: parent.width; wrapMode: Text.Wrap; lines: 3; elide: Text.ElideRight; text: tile.card?.about ?? ""; px: 14; line: 20; color: Theme.text2 }
        Item { width: 1; height: 12 }
        Repeater { model: tile.card?.lines ?? []; Label { required property string modelData; width: tile.width - tile.coverW - 40; height: 24; elide: Text.ElideRight; text: modelData; px: 14; color: Theme.text3 } }
    }
}
