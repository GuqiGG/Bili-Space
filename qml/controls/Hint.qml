import QtQuick
import BiliSpace
import BiliSpace.Core

// 鼠标停在按钮上时冒出来的一句话，深色小泡
Item {
    id: hint
    property string text
    property bool shown: false
    // 在按钮上面还是下面
    property bool under: false
    anchors.horizontalCenter: parent?.horizontalCenter
    y: (under ? (parent?.height ?? 0) + 8 : -height - 8) + (shown ? 0 : under ? -4 : 4)
    z: 50
    width: words.implicitWidth + 20; height: 30
    opacity: shown && text ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 180 } }
    Behavior on y { NumberAnimation { duration: Theme.still ? 1 : 180; easing: Curves.ease } }
    Rectangle { anchors.fill: parent; radius: 8; color: "#e62f3238"; antialiasing: true }
    Label { id: words; anchors.centerIn: parent; raw: true; text: Tongue.on ? Tongue.say(hint.text) : hint.text; px: 12; color: "white" }
}
