import QtQuick
import BiliSpace
import BiliSpace.Core

// 图片上点右键：看大图、保存、复制。软件里所有用 Picture 画的图都能用，由 Main 找到点中的是哪张
Item {
    id: menu
    property string address
    property bool open: false
    // 已经在看大图了
    property bool looking: false
    readonly property bool moves: /\.gif$/i.test(address)
    signal look
    signal save
    signal copy
    anchors.fill: parent
    visible: open || card.shown > 0
    function ask(address_, x, y, looking_) { address = address_; looking = looking_; card.x = Math.min(x, width - card.width - 8); card.y = y + card.height > height - 8 ? Math.max(8, y - card.height) : y; open = true }
    MouseArea { anchors.fill: parent; visible: menu.open; acceptedButtons: Qt.AllButtons; onPressed: menu.open = false; onWheel: menu.open = false }
    PopCard {
        id: card
        open: menu.open
        width: 148; height: rows.height + 12; corner: 12; small: .94; originX: 0; originY: 0
        color: Theme.dark ? "#29292e" : "#ffffff"
        Column {
            id: rows
            y: 6
            Repeater {
                model: (menu.looking ? [] : [["查看大图", "look"]]).concat([[menu.moves ? "保存动图" : "保存图片", "save"]], menu.moves ? [] : [["复制图片", "copy"]])
                Item {
                    id: row
                    required property var modelData
                    objectName: "image-" + modelData[1]
                    width: card.width; height: 36
                    Rectangle { anchors.fill: parent; color: Theme.text1; opacity: hot.hovered ? .07 : 0 }
                    Label { x: 18; height: 36; text: row.modelData[0]; px: 13; color: hot.hovered ? Theme.accent : Theme.text1 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { menu.open = false; const act = row.modelData[1]; if (act === "look") menu.look(); else if (act === "save") menu.save(); else menu.copy() } }
                }
            }
        }
    }
}
