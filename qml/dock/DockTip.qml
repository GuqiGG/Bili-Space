import QtQuick
import BiliSpace
import BiliSpace.Core

// 第一次用视频坞时的小技巧，十二秒后自己走
Item {
    id: tip
    property bool open: false
    property real in_: open ? 1 : 0
    Behavior on in_ { enabled: !Theme.still; NumberAnimation { duration: tip.open ? 450 : 250; easing { type: Easing.BezierSpline; bezierCurve: [.32, .72, 0, 1, 1, 1] } } }
    visible: in_ > 0
    opacity: in_
    width: 300; height: lines.height + 32
    scale: .97 + .03 * in_
    transform: Translate { x: (1 - tip.in_) * 24 }
    function offer() { if (Prefs.dockTipSeen) return; Prefs.dockTipSeen = true; open = true; gone.restart() }
    Timer { id: gone; interval: 12000; onTriggered: tip.open = false }
    Shade { corner: 16; blur: 40; offset: Qt.vector2d(0, 14); color: "#70000000" }
    Plate { anchors.fill: parent; radius: 16; plain: true; color: Theme.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    component Key: Rectangle { property alias text: cap.text; width: cap.implicitWidth + 14; height: 20; radius: 6; color: Theme.field; Label { id: cap; anchors.centerIn: parent; px: 12; bold: true } }
    component Word: Label { height: 20; px: 13; color: Theme.ink }
    Column {
        id: lines
        x: 18; y: 18; width: parent.width - 36; spacing: 8
        Label { text: "视频坞小技巧"; px: 15; bold: true; color: Theme.ink }
        Row { spacing: 4; Word { text: "按住" } Key { text: "Alt" } Word { text: "指着一个视频，再点" } Key { text: "左键" } Word { text: "关掉" } }
        Row { spacing: 4; Word { text: "或者用" } Key { text: "鼠标中键" } Word { text: "点一下" } }
        Row { spacing: 4; Key { text: "Ctrl + 1 ~ 9" } Word { text: "直接切到第几个" } }
        Word { text: "直播间也会放进视频坞" }
        Item {
            width: parent.width; height: 34
            Rectangle { objectName: "dockTipOk"; anchors { right: parent.right; bottom: parent.bottom } width: 72; height: 30; radius: 15; color: Theme.accent; Label { anchors.centerIn: parent; text: "知道了"; px: 13; bold: true; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: tip.open = false } }
        }
    }
}
