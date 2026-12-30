import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置按钮旁边冒出来的一次性提示：插件市场在哪儿
Item {
    id: tip
    property bool open: false
    signal look
    width: 270; height: body.height + 30
    opacity: open ? 1 : 0; visible: opacity > 0
    scale: open || Theme.still ? 1 : .94
    transformOrigin: Item.BottomLeft
    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 220 } }
    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 450; easing: Curves.ease } }
    function shut() { open = false; Prefs.marketGuideSeen = true }
    Shade { corner: 18; blur: 44; offset: Qt.vector2d(0, 18); color: "#80000000" }
    Rectangle { x: -5; y: parent.height - 28; width: 12; height: 12; radius: 3; rotation: 45; antialiasing: true; color: Theme.panel }
    Plate { anchors.fill: parent; radius: 18; color: Theme.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    Column {
        id: body
        x: 18; y: 16; width: parent.width - 36; spacing: 4
        Label { text: "插件市场上线了"; px: 15; bold: true }
        Label { width: parent.width; wrapMode: Text.Wrap; text: "别人写好的插件，点一下就能装：换外观、加功能都有。"; px: 13; line: 21; color: Theme.muted }
        Item {
            width: parent.width; height: 42
            Row {
                anchors { right: parent.right; bottom: parent.bottom }
                spacing: 6
                PillButton { objectName: "marketTipNo"; text: "知道了"; onClicked: tip.shut() }
                PillButton { objectName: "marketTipGo"; primary: true; text: "带我去看"; onClicked: { tip.shut(); tip.look() } }
            }
        }
    }
}
