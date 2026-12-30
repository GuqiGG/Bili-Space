import QtQuick
import BiliSpace
import BiliSpace.Core

// 全屏时鼠标碰到最上沿，滑下来两个按钮。2.5 秒没碰它就收起
Item {
    id: bar
    property bool on: false
    property bool shown: false
    signal exit
    signal shut
    visible: on
    height: 120
    onOnChanged: if (!on) shown = false
    Item {
        width: parent.width; height: 36
        HoverHandler { id: brim; onHoveredChanged: if (hovered) { bar.shown = true; rest.interval = 2500; rest.restart() } else if (bar.shown && !over.hovered) { rest.interval = 700; rest.restart() } }
    }
    Timer { id: rest; onTriggered: if (over.hovered) restart(); else bar.shown = false }
    Item {
        objectName: "fullBar"
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.shown ? 14 : -60
        opacity: bar.shown ? 1 : 0; visible: opacity > 0
        width: row.width + 10; height: 42
        Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 240; easing: Curves.ease } }
        Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 180 } }
        Shade { corner: 12; blur: 28; offset: Qt.vector2d(0, 8); color: "#66000000" }
        Plate { anchors.fill: parent; radius: 12; color: "#e6141416" }
        HoverHandler { id: over; onHoveredChanged: if (!hovered) { rest.interval = 700; rest.restart() } }
        Row {
            id: row
            x: 5; y: 5; spacing: 6
            Repeater {
                model: [["exit", "退出全屏", "#f2f2f4"], ["shut", "关闭视频", "#ff8fb0"]]
                Item {
                    id: key
                    required property var modelData
                    objectName: "full-" + modelData[0]
                    width: word.implicitWidth + 28; height: 32
                    Plate { anchors.fill: parent; radius: 8; color: warm.hovered ? "#1fffffff" : "#00ffffff" }
                    Label { id: word; anchors.centerIn: parent; text: key.modelData[1]; px: 13; bold: true; color: key.modelData[2] }
                    HoverHandler { id: warm; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { bar.shown = false; if (key.modelData[0] === "exit") bar.exit(); else bar.shut() } }
                }
            }
        }
    }
}
