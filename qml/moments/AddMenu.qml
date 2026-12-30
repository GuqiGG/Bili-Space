import QtQuick
import BiliSpace
import BiliSpace.Core

// 发布框的加号：投票、预约、抽奖
Item {
    id: menu
    property bool open: false
    property var box: null
    signal pick(string kind)
    width: 150; height: 4 * 40 + 16
    visible: open || card.shown > 0
    PopCard {
        id: card
        open: menu.open
        width: menu.width; height: menu.height; corner: 8; plain: true; small: .94; originX: 20; originY: 0
        color: Theme.dark ? "#202023" : "#ffffff"
        Column {
            y: 8
            Repeater {
                model: [["投票", "vote"], ["视频预约", "video"], ["直播预约", "live"], ["转发抽奖", "lottery"]]
                Item {
                    id: row
                    required property var modelData
                    objectName: "add-" + modelData[1]
                    width: menu.width; height: 40
                    Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: hot.hovered }
                    Label { x: 24; height: 40; text: row.modelData[0]; px: 13; color: hot.hovered ? "#00aeec" : Theme.text2 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { menu.open = false; menu.pick(row.modelData[1]) } }
                }
            }
        }
    }
}
