import QtQuick
import BiliSpace
import BiliSpace.Core

// 综合最上面的活动和游戏
Item {
    id: tile
    property var card
    readonly property bool game: card?.kind === "game"
    readonly property real artW: game ? 140 : 241
    signal go(string url)
    signal space(string mid)
    height: 140
    Item {
        width: tile.artW; height: 140
        Plate { anchors.fill: parent; radius: tile.game ? 28 : 6; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: tile.game ? 28 : 6; plain: true; address: tile.card?.cover ?? "" }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.go(tile.card.url) }
    }
    Item {
        x: tile.artW + 16; width: tile.width - x; height: 140
        Item {
            id: tag
            visible: tile.game
            y: .2; width: visible ? 35.6 : 0; height: 17.6
            Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: .8; borderColor: "#9499a0" }
            Label { anchors.centerIn: parent; text: "游戏"; px: 12; color: "#9499a0" }
        }
        Label { x: tag.visible ? 41.6 : 0; width: parent.width - x; height: 18; elide: Text.ElideRight; raw: true; text: tile.card?.title ?? ""; px: 16; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go(tile.card.url) } }
        Label { y: 26; width: parent.width; height: 18; elide: Text.ElideRight; text: (tile.game ? tile.card.line : tile.card?.about) ?? ""; px: 13; color: Theme.text2 }
        Label { visible: tile.game; y: 48; width: parent.width; height: 18; elide: Text.ElideRight; text: tile.card?.about ?? ""; px: 13; color: Theme.text3 }
        Label { visible: tile.game; y: 77; height: 24; text: tile.card?.score ?? ""; px: 20; bold: true; color: "#ffa058" }
        Row {
            y: 106; spacing: 8
            SortChip { width: 100; height: 34; kind: "main"; text: tile.game ? tile.card.go : "查看详情"; onClicked: tile.go(tile.card.url) }
            SortChip { visible: tile.game && tile.card.mid !== "0" && tile.width > 480; width: 100; height: 34; kind: "frame"; quiet: true; text: "官方动态"; onClicked: tile.space(tile.card.mid) }
            SortChip { visible: tile.game && tile.width > 480; height: 34; kind: "frame"; quiet: true; text: tile.card?.talk ?? ""; onClicked: tile.go(tile.card.url) }
        }
    }
}
