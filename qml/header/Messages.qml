import QtQuick
import BiliSpace

// 消息：鼠标放上去三个点一个接一个鼓起来
Bounce {
    id: button
    readonly property real u: Theme.ui
    property int unread: 0
    property bool dot: false
    implicitWidth: 36 * u
    implicitHeight: 36 * u
    tip: unread ? "消息 · " + unread + " 条未读" : "消息"
    property real beat: 0
    NumberAnimation on beat { running: button.hovered && !Theme.still; from: 0; to: 1; duration: 1150; loops: Animation.Infinite; onStopped: button.beat = 0 }

    Plate { anchors.fill: parent; radius: 12 * button.u; color: button.hovered ? Theme.field : "transparent" }
    Icon {
        id: bubble
        anchors.centerIn: parent
        size: 22 * button.u
        name: "messages"
        color: button.hovered ? Theme.ink : Theme.muted
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real t: (button.beat + 1 - index * .16 / 1.15) % 1
                readonly property real k: button.hovered && !Theme.still ? (t < .24 ? ease(t / .24) : t < .56 ? 1 - ease((t - .24) / .32) : 0) : 0
                function ease(x) { return x * x * (3 - 2 * x) }
                width: 1.8 * bubble.size / 24
                height: width
                radius: width / 2
                antialiasing: true
                color: bubble.color
                x: (8 + index * 4) * bubble.size / 24 - width / 2
                y: 11 * bubble.size / 24 - height / 2
                scale: 1 + .75 * k
            }
        }
    }
    Rectangle {
        visible: button.unread > 0 || button.dot
        readonly property bool small: button.unread <= 0
        x: button.width - (small ? 10 : 0) * button.u - (small ? 0 : width - 6 * button.u)
        y: (small ? 2 : -2) * button.u
        width: small ? 9 * button.u : Math.max(18 * button.u, count.implicitWidth + 12 * button.u)
        height: (small ? 9 : 18) * button.u
        radius: height / 2
        color: "#f04452"
        border.color: Theme.bg
        border.width: 2 * button.u
        antialiasing: true
        Label { id: count; visible: !parent.small; anchors.centerIn: parent; text: button.unread > 99 ? "99+" : button.unread; color: "white"; px: 10 * button.u; bold: true }
    }
}
