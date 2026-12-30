import QtQuick
import BiliSpace

// B站网页的蓝色按钮
Item {
    id: button
    property string text
    property real px: 14
    property real round: 4
    property bool on: true
    property color hover: "#40c5f1"
    readonly property alias hovered: hot.hovered
    signal clicked
    activeFocusOnTab: on
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (on) clicked()
    Keys.onReturnPressed: if (on) clicked()
    Plate { anchors.fill: parent; radius: button.round; plain: true; color: !button.on ? (Theme.dark ? "#36363b" : "#e3e5e7") : hot.hovered ? button.hover : "#00aeec"; Behavior on color { ColorAnimation { duration: 200 } } }
    Label { anchors.centerIn: parent; text: button.text; px: button.px; bold: true; color: button.on ? "white" : Theme.text3 }
    HoverHandler { id: hot; cursorShape: button.on ? Qt.PointingHandCursor : Qt.ArrowCursor }
    Tap { enabled: button.on; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: button.clicked() }
}
