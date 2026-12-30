import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态右上角三个点。有哪几项由 B站给
PopCard {
    id: menu
    property var moment: null
    property var items: []
    signal act(var item, var moment)
    width: 142; height: items.length * 40 + 24
    corner: 8; plain: true; small: .94
    originX: width; originY: 0
    color: Theme.dark ? "#202023" : "#ffffff"
    Column {
        y: 12; width: parent.width
        Repeater {
            model: menu.items
            Item {
                id: line
                required property var modelData
                // 关注状态可能在别处改过
                readonly property string words: modelData.type === "THREE_POINT_FOLLOWING" ? menu.moment?.followed ? "取消关注" : "关注" : modelData.label
                objectName: "dot-" + modelData.type
                width: menu.width; height: 40
                Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: on.hovered }
                Label { x: 27; height: 40; text: line.words; px: 13; color: on.hovered ? "#00aeec" : Theme.text2 }
                HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { menu.open = false; menu.act(line.modelData, menu.moment) } }
            }
        }
    }
}
