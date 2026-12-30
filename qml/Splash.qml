import QtQuick
import BiliSpace

// 打开软件时的启动画面：小电视转圈，下面「Bili-Space」。首页有内容了就淡出，最多等三秒
Rectangle {
    id: splash
    property bool ready: false
    property bool least: false
    property bool gone: false
    readonly property bool leave: least && ready
    color: Theme.page
    visible: opacity > 0
    opacity: gone ? 0 : 1
    Behavior on opacity { enabled: splash.gone; NumberAnimation { duration: Theme.still ? 0 : 260; easing.type: Easing.OutCubic } }
    onLeaveChanged: if (leave) gone = true
    // 至少转完一圈，不然一闪就没，比没有还难看
    Timer { running: true; interval: 850; onTriggered: splash.least = true }
    Timer { running: true; interval: 3000; onTriggered: splash.gone = true }
    // 盖着的时候下面点不到，但窗口还能拖
    MouseArea { anchors.fill: parent; enabled: !splash.gone; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true; onPressed: splash.Window.window?.startSystemMove() }
    Item {
        id: middle
        anchors.centerIn: parent
        width: 200; height: 110
        // 进来：从小一点点淡入；走：再放大一点点
        scale: splash.gone ? 1.06 : 1
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        NumberAnimation on opacity { from: 0; to: 1; duration: Theme.still ? 0 : 180; easing.type: Easing.OutCubic }
        LittleTv { anchors.horizontalCenter: parent.horizontalCenter; size: 64; running: splash.visible }
        Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: "Bili-Space"; px: 16; tracking: .6; color: Theme.text1 }
    }
}
