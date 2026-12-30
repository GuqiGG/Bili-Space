import QtQuick
import BiliSpace

Item {
    id: link
    property string text
    property real z1: 1
    property color color: Theme.accent
    signal clicked
    implicitWidth: label.implicitWidth
    implicitHeight: 16 * z1
    activeFocusOnTab: true
    opacity: enabled ? 1 : .5
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    scale: tap.pressed ? .97 : 1
    Label { id: label; anchors.centerIn: parent; text: link.text; color: link.color; px: 12 * link.z1; underline: link.activeFocus && link.Window.window && link.Window.window.keyboardUsed === true }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Tap { id: tap; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: link.clicked() }
}
