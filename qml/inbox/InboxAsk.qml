import QtQuick
import BiliSpace

// 消息页的确认框，比别处的窄。danger 时确定是红的
Modal {
    id: dialog
    property string title
    property string text
    property string yes: "确定"
    property bool danger: false
    property var act: null
    function ask(heading, words, action, label, red) { title = heading; text = words; act = action; yes = label ?? "确定"; danger = red === true; open = true }
    boxWidth: 320; boxHeight: 108 + said.height + 16; round: 12
    fill: Theme.page
    Label { y: 32; width: parent.width; height: 24; horizontalAlignment: Text.AlignHCenter; text: dialog.title; px: 16; bold: true; color: Theme.text1 }
    Label { id: said; x: 16; y: 66; width: 288; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: dialog.text; px: 14; line: 21; color: Theme.text2 }
    component Half: Item {
        id: half
        property string text
        property bool main: false
        property color fill: Theme.blue
        signal clicked
        width: 130; height: 32
        Plate { anchors.fill: parent; radius: 6; plain: true; color: half.main ? on.hovered ? Qt.lighter(half.fill, 1.12) : half.fill : on.hovered ? Theme.bone : "transparent"; borderWidth: half.main ? 0 : .8; borderColor: Theme.edge }
        Label { anchors.centerIn: parent; text: half.text; px: 13; bold: true; color: half.main ? "white" : Theme.text1 }
        HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: half.clicked() }
    }
    Half { objectName: "inboxNo"; x: 24; y: dialog.boxHeight - 48; text: "取消"; onClicked: dialog.open = false }
    Half { objectName: "inboxYes"; x: 166; y: dialog.boxHeight - 48; main: true; fill: dialog.danger ? Theme.dark ? "#d13b3e" : "#f85a54" : Theme.blue; text: dialog.yes; onClicked: { dialog.open = false; dialog.act?.() } }
}
