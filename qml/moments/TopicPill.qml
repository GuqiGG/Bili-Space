import QtQuick
import BiliSpace
import BiliSpace.Core

// 话题：没选时是一个小胶囊，选了以后是名字和叉
Item {
    id: pill
    property var desk
    property var topic: null
    property bool bare: false
    width: topic ? name.x + name.width + 22 : 96; height: 24
    Plate { visible: !pill.topic && !pill.bare; anchors.fill: parent; radius: 12; plain: true; color: Theme.dark ? "#202023" : "#f1f1f3" }
    Icon { x: pill.topic ? 0 : 8; y: 4; size: 16; name: "topic"; color: pill.topic ? "#00aeec" : Theme.dark ? "#4a4a52" : "#c9ccd0" }
    Label { id: name; x: pill.topic ? 20 : 28; height: 24; text: pill.topic?.name ?? "选择话题"; px: 14; bold: !!pill.topic; color: pill.topic ? "#00aeec" : on.hovered ? "#00aeec" : Theme.text3 }
    Item { objectName: "topicDrop"; visible: !!pill.topic; x: name.x + name.width + 8; y: 5; width: 14; height: 14; Rectangle { anchors.fill: parent; radius: 7; antialiasing: true; color: "#3300aeec" } Icon { anchors.centerIn: parent; size: 9; name: "close"; color: "#00aeec" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: pill.topic = null } }
    HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
    Tap { enabled: !pill.topic; onTapped: pill.desk.topics(pill, t => pill.topic = { id: t.id, name: t.name }) }
}
