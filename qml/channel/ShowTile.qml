import QtQuick
import BiliSpace
import BiliSpace.Core

// 频道页的一张作品卡片。tall 是竖版海报；rank 大于 0 时左下角画名次
Item {
    id: tile
    property var card
    property bool tall: false
    property int rank: 0
    property var desk
    readonly property real coverH: width * (tall ? 4 / 3 : 105 / 188)
    readonly property alias hovered: over.hovered
    height: coverH + 52
    Item {
        id: cover
        width: tile.width; height: tile.coverH
        Plate { anchors.fill: parent; radius: tile.tall ? 12 : 8; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: tile.tall ? 12 : 8; plain: true; address: tile.card.cover; zoom: over.hovered ? 1.05 : 1 }
        // 停一会儿就放一段
        Timer { id: patience; interval: 350; running: over.hovered && !!tile.card?.clip; onRunningChanged: if (!running && !over.hovered) peek.active = false; onTriggered: peek.active = true }
        Loader { id: peek; active: false; anchors.fill: parent; sourceComponent: Teaser { corner: tile.tall ? 12 : 8; clip: tile.card.clip; on: true; desk: tile.desk } }
        // 底下压一层暗的，字才看得清
        Plate { visible: tile.rank > 0 || !!tile.card.score || !!tile.card.note; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * .42; topLeft: 0; topRight: 0; bottomLeft: tile.tall ? 12 : 8; bottomRight: tile.tall ? 12 : 8; plain: true; fading: true; color: "#99000000" }
        Label { visible: tile.rank > 0; x: 8; anchors { bottom: parent.bottom; bottomMargin: -6 } text: tile.rank; color: "white"; px: tile.rank > 9 ? 56 : 68; heavy: true }
        Label { visible: !tile.rank && !!tile.card.score; anchors { right: parent.right; rightMargin: 10; bottom: parent.bottom; bottomMargin: 6 } text: tile.card.score ?? ""; color: "white"; px: 24; bold: true; italic: true }
        Plate {
            visible: !!tile.card.badge
            anchors { right: parent.right; top: parent.top; margins: 6 }
            width: mark.implicitWidth + 12; height: 20; radius: 4; plain: true; color: tile.card.badgeColor || "#fb7299"
            Label { id: mark; anchors.centerIn: parent; raw: true; text: tile.card.badge ?? ""; color: "white"; px: 12 }
        }
        Label { visible: !!tile.card.note; x: 8; anchors { bottom: parent.bottom; bottomMargin: 7 } text: tile.card.note ?? ""; color: "white"; px: 12; bold: true }
    }
    Label { y: tile.coverH + 10; width: parent.width - (tile.tall ? 12 : 0); height: 22; elide: Text.ElideRight; raw: true; text: tile.card.title; px: 15; bold: true; color: over.hovered ? "#00aeec" : Theme.text1; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
    Label { y: tile.coverH + 35; width: parent.width - (tile.tall ? 12 : 0); height: 17; elide: Text.ElideRight; text: tile.card.sub ?? ""; px: 13; color: Theme.text3 }
    Accessible.role: Accessible.Link
    Accessible.name: tile.card.title
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: tile.desk.enter(tile.card) }
}
