import QtQuick
import BiliSpace
import BiliSpace.Core

// 一个直播间
Item {
    id: tile
    property var card
    signal play
    signal owner
    readonly property real coverH: width * 9 / 16
    height: coverH + 62
    Plate { width: tile.width; height: tile.coverH; radius: 8; plain: true; color: Theme.bone }
    Picture { width: tile.width; height: tile.coverH; radius: 8; plain: true; address: tile.card.cover ?? ""; zoom: over.hovered ? 1.05 : 1 }
    Plate { y: tile.coverH - 44; width: tile.width; height: 44; topLeft: 0; topRight: 0; bottomLeft: 8; bottomRight: 8; plain: true; fading: true; color: "#99000000" }
    Label { x: 10; y: tile.coverH - 26; width: parent.width - 90; height: 20; elide: Text.ElideRight; raw: true; text: tile.card.name ?? ""; px: 13; color: "white" }
    Row { anchors { right: parent.right; rightMargin: 10 } y: tile.coverH - 26; spacing: 4; Glyph { y: 2; name: "eye"; size: 16; color: "white" } Label { height: 20; text: tile.card.heat ?? ""; px: 13; color: "white" } }
    Plate { visible: tile.card.living !== false; x: 8; y: 8; width: 54; height: 20; radius: 4; plain: true; color: "#fb7299"; Label { anchors.centerIn: parent; text: "直播中"; px: 12; color: "white" } }
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    Picture { id: face; y: tile.coverH + 10; width: 36; height: 36; circle: true; radius: 18; address: tile.card.face ?? ""; Tap { id: who; onTapped: tile.owner() } }
    Label { x: 46; y: tile.coverH + 9; width: parent.width - 46; height: 20; elide: Text.ElideRight; raw: true; text: tile.card.title ?? ""; px: 14; bold: true; color: over.hovered ? "#00aeec" : Theme.text1 }
    Label { x: 46; y: tile.coverH + 31; width: parent.width - 46; height: 18; elide: Text.ElideRight; text: tile.card.area ?? ""; px: 12; color: Theme.text3 }
    HoverHandler { id: onFace; parent: face }
    Tap { onTapped: if (!onFace.hovered) tile.play() }
}
