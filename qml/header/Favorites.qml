import QtQuick
import BiliSpace
import BiliSpace.Core

Bounce {
    id: button
    readonly property real u: Theme.ui
    property bool open: false
    implicitWidth: 36 * u
    implicitHeight: 36 * u
    tip: "收藏夹"
    onOpenChanged: if (open && !Theme.still) kick.restart()

    Plate {
        anchors.fill: parent
        radius: 15 * button.u
        color: button.hovered || button.open ? Theme.field : Qt.alpha(Theme.field, 0)
        Behavior on color { ColorAnimation { duration: 160; easing: Curves.quick } }
    }
    Icon {
        id: mark
        anchors.centerIn: parent
        size: 22 * button.u
        name: "favorites"
        color: button.open ? Theme.accent : button.hovered ? Theme.ink : Theme.muted
        inside: button.open ? Theme.accent : Qt.alpha(Theme.accent, 0)
        Behavior on inside { ColorAnimation { duration: 200; easing: Curves.quick } }
    }
    SequentialAnimation {
        id: kick
        NumberAnimation { target: mark; property: "scale"; from: 1; to: .84; duration: 147; easing: Curves.ease }
        NumberAnimation { target: mark; property: "scale"; to: 1.06; duration: 147; easing: Curves.ease }
        NumberAnimation { target: mark; property: "scale"; to: 1; duration: 126; easing: Curves.ease }
    }
}
