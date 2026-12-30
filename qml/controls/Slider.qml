import QtQuick
import BiliSpace

Item {
    id: control
    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0
    property real z1: 1
    property string name
    signal moved(real value)
    readonly property real at: to > from ? (value - from) / (to - from) : 0
    implicitWidth: 130 * z1
    implicitHeight: 16 * z1
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: name
    Keys.onLeftPressed: push(value - step)
    Keys.onRightPressed: push(value + step)

    function push(v) {
        const next = Math.max(from, Math.min(to, from + Math.round((v - from) / step) * step))
        if (next !== value) moved(next)
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8 * control.z1
        radius: height / 2
        color: Theme.dark ? "#3b3b3b" : "#efefef"
        border.color: Theme.dark ? "#858585" : "#b2b2b2"
        border.width: 1
        antialiasing: true
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: knob.x + knob.width / 2
        height: 8 * control.z1
        radius: height / 2
        color: Theme.accent
        antialiasing: true
    }
    Rectangle {
        id: knob
        x: (control.width - width) * control.at
        anchors.verticalCenter: parent.verticalCenter
        width: 16 * control.z1
        height: width
        radius: width / 2
        color: hover.hovered || area.pressed ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
        antialiasing: true
    }
    HoverHandler { id: hover }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -6
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function place(x) { control.push(control.from + (x - 6 - knob.width / 2) / (control.width - knob.width) * (control.to - control.from)) }
        onPressed: mouse => place(mouse.x)
        onPositionChanged: mouse => { if (pressed) place(mouse.x) }
    }
}
