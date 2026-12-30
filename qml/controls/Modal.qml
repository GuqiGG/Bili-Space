import QtQuick
import BiliSpace

// 盖住整个窗口的弹窗：后面变暗，中间一个框。点外面、按 Esc 都能关
FocusScope {
    id: modal
    property bool open: false
    property real boxWidth: 400
    property real boxHeight: 300
    property bool crossed: true
    property real round: 6
    property color fill: Theme.dark ? "#202023" : "#ffffff"
    default property alias content: inner.data
    anchors.fill: parent
    visible: dim.opacity > 0
    enabled: open
    // 关掉以后键盘要还回去，由用它的那一页来接
    signal closed
    onOpenChanged: if (open) forceActiveFocus(); else closed()
    Keys.onEscapePressed: open = false
    Keys.onPressed: event => event.accepted = true
    Rectangle { id: dim; anchors.fill: parent; color: "#a6000000"; opacity: modal.open ? 1 : 0; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 200 } } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onClicked: modal.open = false; onWheel: wheel => wheel.accepted = true }
    Item {
        id: box
        anchors.centerIn: parent
        width: modal.boxWidth; height: modal.boxHeight
        opacity: dim.opacity
        scale: modal.open || Theme.still ? 1 : .96
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Shade { corner: modal.round; blur: 40; offset: Qt.vector2d(0, 10); color: "#66000000" }
        Plate { anchors.fill: parent; radius: modal.round; plain: true; color: modal.fill }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Item { id: inner; anchors.fill: parent }
        Item {
            visible: modal.crossed
            objectName: "modalClose"
            x: parent.width - 38; y: 10; width: 28; height: 28
            Icon { anchors.centerIn: parent; size: 16; name: "close"; color: shut.hovered ? Theme.text1 : Theme.text3 }
            HoverHandler { id: shut; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: modal.open = false }
        }
    }
}
