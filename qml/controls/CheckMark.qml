import QtQuick
import BiliSpace

// 方的勾选框
Item {
    id: mark
    property bool on: false
    width: 18; height: 18
    Plate { anchors.fill: parent; radius: 5; plain: true; color: mark.on ? "#00aeec" : "transparent"; borderWidth: mark.on ? 0 : 1.5; borderColor: Theme.text3; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 140 } } }
    Icon { anchors.centerIn: parent; visible: mark.on; name: "check"; size: 13; stroke: 2.4; color: "white" }
}
