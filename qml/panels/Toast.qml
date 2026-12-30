import QtQuick
import BiliSpace
import BiliSpace.Core

Item {
    id: toast
    property string text
    function show(message) { text = message; opacity = 1; gone.restart() }
    anchors.horizontalCenter: parent.horizontalCenter
    // 有弹窗时放到上面，不挡弹窗底下的按钮
    property bool high: false
    y: high ? 24 : parent.height - height - 28
    width: Math.min(parent.width * .8, label.implicitWidth + 47.6)
    height: label.implicitHeight + 27.6
    opacity: 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200; easing: Curves.quick } }
    Timer { id: gone; interval: 2600; onTriggered: toast.opacity = 0 }
    Shade { corner: 15; blur: 32; offset: Qt.vector2d(0, 8); color: "#33000000" }
    Plate { anchors.fill: parent; radius: 15; color: Theme.panel; borderColor: Theme.line; borderWidth: 1 }
    Label { id: label; anchors.centerIn: parent; width: Math.min(implicitWidth + 1.5, toast.width - 45.6); text: toast.text; px: 12; elide: Text.ElideRight; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
}
