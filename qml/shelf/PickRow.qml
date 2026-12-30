import QtQuick
import BiliSpace

// 一行单选：全部时长、10分钟以下……
Item {
    id: row
    property var choices: []
    property var at
    property real cell: 84
    property real gap: 12
    property real px: 14
    property bool filled: false
    property string prefix
    default property alias tail: rest.data
    signal picked(var value)
    height: 34
    Rectangle { visible: row.filled; anchors.fill: parent; color: Theme.dark ? "#26262b" : "#ffffff" }
    Repeater {
        model: row.choices
        Item {
            id: one
            required property var modelData
            required property int index
            readonly property bool on: row.at === modelData[1]
            objectName: row.prefix + modelData[1]
            x: index * (row.cell + row.gap); width: row.cell; height: 34
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData[0]
            Accessible.checked: on
            Plate { anchors.fill: parent; radius: 6; plain: true; color: "#00aeec"; opacity: one.on ? .18 : 0; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 300 } } }
            Label { anchors.centerIn: parent; text: one.modelData[0]; px: row.px; bold: one.on || row.px > 14; color: one.on || hot.hovered ? "#00aeec" : Theme.text2; Behavior on color { ColorAnimation { duration: 200 } } }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!one.on) row.picked(one.modelData[1]) }
        }
    }
    Item { id: rest; x: row.choices.length * (row.cell + row.gap) - row.gap + 8; height: 34 }
}
