import QtQuick
import BiliSpace
import BiliSpace.Core

Item {
    id: control
    property bool checked: false
    property real z1: 1
    property string name
    property color tint: Theme.accent
    signal toggled(bool on)
    implicitWidth: 34 * z1
    implicitHeight: 20 * z1
    opacity: enabled ? 1 : .6
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.checked: checked
    Accessible.onPressAction: toggled(!checked)
    Accessible.onToggleAction: toggled(!checked)
    Keys.onSpacePressed: toggled(!checked)

    Plate {
        anchors.fill: parent
        radius: 18 * control.z1
        color: control.checked ? control.tint : "#70777780"
    }
    Rectangle {
        x: (control.checked ? 17 : 3) * control.z1
        y: 3 * control.z1
        width: 14 * control.z1
        height: width
        radius: width / 2
        color: "white"
        antialiasing: true
        Behavior on x {
            enabled: !Theme.still
            NumberAnimation { duration: 130; easing: Curves.out }
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: control.toggled(!control.checked) }
}
