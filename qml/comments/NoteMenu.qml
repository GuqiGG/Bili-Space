import QtQuick
import BiliSpace
import BiliSpace.Core

// 评论右边三个点的菜单
PopCard {
    id: menu
    property Remark note: null
    property Remark root: null
    property Talk talk
    readonly property bool mine: !!note && note.mid === String(Account.me.mid ?? "")
    readonly property var items: mine ? [["复制评论链接", "copy"], ["删除", "remove"]] : [["复制评论链接", "copy"], ["加入黑名单", "block"], ["举报", "report"]]
    signal act(string what)
    width: 124; height: items.length * 36 + 12
    corner: 6; plain: true; small: .94
    originX: width; originY: 0
    color: Theme.dark ? "#29292e" : "#ffffff"
    Column {
        y: 6; width: parent.width
        Repeater {
            model: menu.items
            Item {
                id: line
                required property var modelData
                objectName: "note-" + modelData[1]
                width: menu.width; height: 36
                Rectangle { anchors.fill: parent; color: Theme.text1; opacity: on.hovered ? .07 : 0 }
                Label { x: 16; height: 36; text: line.modelData[0]; px: 13; bold: true; color: on.hovered ? "#00aeec" : Theme.text1 }
                HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { menu.open = false; menu.act(line.modelData[1]) } }
            }
        }
    }
}
