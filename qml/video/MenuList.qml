import QtQuick
import BiliSpace

// 控制栏弹出框里的一列选项。items：{ line } 是分隔线，{ title } 是小标题，
// { text, on, act } 是一行，带 flip 的右边画开关，不带的选中时变蓝；dim 的变灰、点不了
Column {
    id: list
    property var items: []
    property string tag
    width: parent ? parent.width : 0
    topPadding: 6; bottomPadding: 6
    Repeater {
        model: list.items
        Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool pick: !!modelData.act && !modelData.dim
            opacity: modelData.dim ? .35 : 1
            objectName: list.tag + "-" + (modelData.name ?? index)
            width: list.width
            height: modelData.line ? 9 : modelData.title ? 26 : 32
            Rectangle { visible: !!row.modelData.line; x: 10; y: 4; width: parent.width - 20; height: 1; color: "#1fffffff" }
            Rectangle { anchors.fill: parent; visible: row.pick; color: hot.hovered ? "#1affffff" : "transparent" }
            Label { visible: !!text; x: 14; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.title ?? row.modelData.text ?? ""; px: row.modelData.title ? 12 : 13; color: row.modelData.title ? "#80ffffff" : row.modelData.on && !row.modelData.flip ? "#00aeec" : "#e6ffffff" }
            Rectangle {
                visible: !!row.modelData.flip
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                width: 28; height: 16; radius: 8; antialiasing: true
                color: row.modelData.on ? "#00aeec" : "#4dffffff"
                Rectangle { x: row.modelData.on ? 14 : 2; y: 2; width: 12; height: 12; radius: 6; antialiasing: true; color: "white" }
            }
            HoverHandler { id: hot; enabled: row.pick; cursorShape: Qt.PointingHandCursor }
            Tap { enabled: row.pick; onTapped: row.modelData.act() }
        }
    }
}
