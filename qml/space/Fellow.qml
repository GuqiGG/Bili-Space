import QtQuick
import BiliSpace
import BiliSpace.Core

// 关注列表、粉丝列表里的一个人
Item {
    id: tile
    property var card
    // 0 没关注，1 关注了，2 互相关注
    property int bond: 0
    property bool fan: false
    signal open
    signal follow
    height: 118
    Face { y: 18; size: 80; member: ({ avatar: tile.card?.face ?? "", official_verify: { type: tile.card?.proof ?? -1 } }); onClicked: tile.open() }
    Label { x: 96; y: 17; width: Math.max(0, parent.width - x); height: 20; elide: Text.ElideRight; raw: true; text: tile.card?.name ?? ""; px: 16; bold: true; color: hot.hovered ? "#00aeec" : tile.card?.vip ? "#ff6699" : Theme.text1; HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.open() } }
    Label { x: 96; y: 40; width: Math.max(0, parent.width - x); height: 16; elide: Text.ElideRight; text: tile.card?.sign || "这个人没有填简介啊~~~"; px: 12; color: Theme.text2 }
    Item {
        id: button
        objectName: "bond-" + (tile.card?.mid ?? "")
        x: 96; y: 61.5; width: 96; height: 35
        readonly property bool on: tile.bond > 0
        Plate { anchors.fill: parent; radius: 6; plain: true; color: button.on ? Theme.dark ? "#202023" : "#f1f2f3" : over.hovered ? Theme.dark ? "#15323f" : "#dff6fd" : "transparent"; borderWidth: button.on ? 0 : 1; borderColor: "#00aeec" }
        Row {
            anchors.centerIn: parent; spacing: 4
            Glyph { visible: button.on; name: "lines"; size: 16; color: Theme.text3; anchors.verticalCenter: parent.verticalCenter }
            Label { text: button.on ? over.hovered ? "取消关注" : tile.bond === 2 ? "已互粉" : "已关注" : tile.fan ? "回关" : "关注"; px: 14; bold: true; color: button.on ? Theme.text3 : "#00aeec" }
        }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: tile.follow() }
    }
    property bool picking: false
    property bool picked: false
    signal toggled
    Item {
        visible: tile.picking
        anchors.fill: parent
        CheckMark { x: 60; y: 78; on: tile.picked }
        MouseArea { objectName: "pickMan-" + (tile.card?.mid ?? ""); anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.toggled() }
    }
}
