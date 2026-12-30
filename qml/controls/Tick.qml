import QtQuick
import BiliSpace

// B站网页的勾选框
Item {
    id: tick
    property bool checked: false
    property string text
    property real box: 14
    property real px: 12
    property real gap: 6
    property color ink: "white"
    property color rim: "#99ffffff"
    signal toggled(bool on)
    implicitWidth: box + gap + words.implicitWidth
    implicitHeight: Math.max(box, 16)
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checked: checked
    Accessible.onPressAction: toggled(!checked)
    Keys.onSpacePressed: toggled(!checked)
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: tick.box; height: tick.box; radius: 3; antialiasing: true; color: tick.checked ? "#00aeec" : "transparent"; border { width: tick.checked ? 0 : 1.2; color: tick.rim } Icon { visible: tick.checked; anchors.centerIn: parent; size: tick.box; name: "check"; color: "white" } }
    Label { id: words; x: tick.box + tick.gap; anchors.verticalCenter: parent.verticalCenter; text: tick.text; px: tick.px; bold: true; color: tick.ink }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: tick.toggled(!tick.checked) }
}
