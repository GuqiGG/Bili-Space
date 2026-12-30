import QtQuick
import BiliSpace

// 拉黑管理、下载任务里的那种小按钮；primary 是强调色的
Item {
    id: button
    property string text
    property real z1: 1
    property bool primary: false
    signal clicked
    implicitWidth: label.implicitWidth + (primary ? 28 : 23.6) * z1
    implicitHeight: (primary ? 32 : 33.6) * z1
    opacity: enabled ? 1 : .5
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    scale: tap.pressed ? .97 : 1
    Shade { visible: button.primary; corner: 13.5 * button.z1; blur: 10 * button.z1; offset: Qt.vector2d(0, 3 * button.z1); color: Qt.alpha(Theme.accent, .28) }
    Plate { anchors.fill: parent; radius: (button.primary ? 13.5 : 10.5) * button.z1; color: button.primary ? Theme.accent : Theme.frost ? Theme.glass : Theme.field; borderColor: button.primary ? "transparent" : Theme.line; borderWidth: button.primary ? 0 : 1 }
    Label { id: label; anchors.centerIn: parent; text: button.text; px: 12 * button.z1; bold: button.primary; color: button.primary ? "white" : Theme.ink }
    HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    Tap { id: tap; enabled: button.enabled; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: button.clicked() }
}
