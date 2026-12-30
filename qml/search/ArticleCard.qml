import QtQuick
import BiliSpace
import BiliSpace.Core

// 专栏
Item {
    id: tile
    property var card
    readonly property real textW: width - 166 - 15
    signal go
    signal space
    height: 116
    Plate { width: 154; height: 116; radius: 6; plain: true; color: Theme.bone }
    Picture { width: 154; height: 116; radius: 6; plain: true; address: tile.card?.cover ?? ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go() } }
    HitText { x: 166; width: tile.textW; height: 22.5; elide: Text.ElideRight; shown: tile.card?.shown ?? ""; px: 18; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go() } }
    Label { x: 166; y: 27.5; width: tile.textW; height: 19; elide: Text.ElideRight; text: [tile.card?.zone, tile.card?.line].filter(t => t).join(" · "); px: 14; color: Theme.text2 }
    Label { x: 166; y: 51.4; width: tile.textW; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: tile.card?.about ?? ""; px: 13; line: 16; color: Theme.text3 }
    Owner { x: 166; y: 97; width: tile.textW; card: tile.card; px: 13; mark: 18; onPicked: tile.space() }
}
