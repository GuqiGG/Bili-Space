import QtQuick
import BiliSpace

// 聊天里的小菜单：右上角三个点、消息上点右键
PopCard {
    id: menu
    property var items: []
    signal picked(string id)
    height: items.length * 40 + 8
    corner: 6; plain: true; small: .4; originY: 0; rise: 0; enterMs: 260
    color: Theme.dark ? "#27272b" : "#ffffff"
    shadeBlur: 20; shadeY: 6; shadeColor: "#40000000"
    Column {
        y: 4; width: parent.width
        Repeater {
            model: menu.items
            Item {
                id: line
                required property var modelData
                objectName: "letter-" + modelData.id
                width: menu.width; height: 40
                Rectangle { anchors.fill: parent; visible: on.hovered; color: Theme.dark ? "#333338" : "#f1f2f3" }
                Label { anchors.centerIn: parent; text: line.modelData.text; px: 14; color: on.hovered ? Theme.blue : Theme.text1 }
                HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { menu.open = false; menu.picked(line.modelData.id) } }
            }
        }
    }
}
