import QtQuick
import BiliSpace
import BiliSpace.Core

// 左下角的投稿、过滤、设置
Bounce {
    id: button
    property string icon
    property real iconSize: 23
    property color ink: Theme.ink
    property bool awake: false
    width: 44
    height: 44
    shrink: .92 * .97
    opacity: hovered || awake || activeFocus || !Prefs.cornerAutoHide ? 1 : .5
    Behavior on opacity { NumberAnimation { duration: 180; easing: Curves.quick } }
    Shade { corner: 19.5; blur: 3; offset: Qt.vector2d(0, 1); color: Theme.dark ? "#4d000000" : "#1f000000" }
    Shade { corner: 19.5; blur: 18; offset: Qt.vector2d(0, 6); color: Theme.dark ? "#40000000" : "#1a000000" }
    Plate { anchors.fill: parent; radius: 19.5; color: Theme.pad; borderColor: Theme.dark ? "#1fffffff" : "#1c000000"; borderWidth: Theme.frost ? 0 : 1 }
    Icon { anchors.centerIn: parent; name: button.icon; size: button.iconSize; color: button.ink }
}
