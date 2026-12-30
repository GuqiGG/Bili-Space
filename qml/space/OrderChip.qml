import QtQuick
import BiliSpace

// 个人主页里的排序：选中的是蓝底白字
Item {
    id: chip
    property string text
    property bool on: false
    property real px: 14
    signal clicked
    width: words.implicitWidth + 30; height: 34
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Plate { anchors.fill: parent; radius: 6; plain: true; color: chip.on ? "#00aeec" : Theme.dark ? "#202023" : "#f6f7f8"; Behavior on color { ColorAnimation { duration: 200 } } }
    Label { id: words; anchors.centerIn: parent; text: chip.text; px: chip.px; color: chip.on ? "white" : hot.hovered ? "#00aeec" : Theme.text2; Behavior on color { ColorAnimation { duration: 200 } } }
    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: chip.clicked() }
}
