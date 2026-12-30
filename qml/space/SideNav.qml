import QtQuick
import BiliSpace

// 左边那列：视频 689、图文 46。滚动时粘在标签栏下面
Item {
    id: nav
    // [[名字, 编号, 数量]]，数量可以不给
    property var items: []
    property string at
    property real stick: 0
    signal picked(string id)
    width: 150; height: items.length * 60 - 8
    transform: Translate { y: nav.stick }
    Repeater {
        model: nav.items
        Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool on: nav.at === modelData[1]
            objectName: "side-" + modelData[1]
            y: index * 60; width: nav.width; height: 52
            Plate { anchors.fill: parent; radius: 6; plain: true; color: row.on ? "#00aeec" : hot.hovered ? Theme.dark ? "#202023" : "#f1f2f3" : "transparent"; Behavior on color { ColorAnimation { duration: 200 } } }
            Label { x: 16; height: 52; text: row.modelData[0]; px: 14; bold: row.on; color: row.on ? "white" : Theme.text1 }
            Label { anchors { right: parent.right; rightMargin: 16 } height: 52; text: row.modelData[2] ?? ""; px: 14; color: row.on ? "white" : Theme.text2 }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!row.on) nav.picked(row.modelData[1]) }
        }
    }
}
