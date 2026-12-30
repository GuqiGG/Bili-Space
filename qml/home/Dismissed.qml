import QtQuick
import QtQuick.Effects
import BiliSpace
import BiliSpace.Core

// 点了「不感兴趣」以后：封面糊掉，盖上说明和撤销
Item {
    id: veil
    property var card
    signal undo
    Image { id: under; anchors.fill: parent; source: Account.thumb(veil.card?.cover ?? "", 160, 90); visible: false; asynchronous: true }
    Rectangle { id: mask; anchors.fill: parent; radius: 6; visible: false; layer.enabled: true }
    MultiEffect { anchors.fill: parent; source: under; blurEnabled: true; blur: 1; blurMax: 32; autoPaddingEnabled: false; maskEnabled: true; maskSource: mask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: "#66000000" }
    Column {
        id: words
        x: 3
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - revert.width - 14
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 36; height: 41
            Rectangle { x: 3; y: 3; width: 30; height: 30; radius: 15; color: "white"; antialiasing: true }
            Icon { name: "frown"; size: 36; color: "#3a3a3a" }
        }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: veil.card?.disliked === 4 ? "不想看此UP主" : "内容不感兴趣"; color: "white"; px: 14; line: 20; bold: true }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere; lines: 2; text: "将减少此类内容推荐"; color: "#99ffffff"; px: 12; line: 16 }
    }
    Item {
        id: revert
        objectName: "undo"
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: 66; height: 32
        Plate { anchors.fill: parent; radius: 6; plain: true; color: hot.hovered ? "#4dffffff" : "#33ffffff" }
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: "revert"; size: 16; color: "white" }
        Label { x: 30; anchors.verticalCenter: parent.verticalCenter; text: "撤销"; color: "white"; px: 13 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: veil.undo() }
    }
}
