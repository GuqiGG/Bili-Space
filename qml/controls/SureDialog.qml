import QtQuick
import BiliSpace

// 居中的确认框：一句标题、一句说明、两个一样宽的按钮
Modal {
    id: dialog
    property string title
    property string text
    property string yes: "确认"
    property var act: null
    function ask(heading, words, action, label) { title = heading; text = words; act = action; yes = label ?? "确认"; open = true }
    boxWidth: 400; boxHeight: 164; round: 14
    fill: Theme.dark ? "#18181a" : "#ffffff"
    Label { y: 38; width: parent.width; height: 24; horizontalAlignment: Text.AlignHCenter; text: dialog.title; px: 16; bold: true; color: Theme.text1 }
    Label { y: 66; width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: dialog.text; px: 14; color: Theme.text2 }
    component Half: Item {
        id: half
        property string text
        property bool main: false
        signal clicked
        width: 170; height: 34
        Plate { anchors.fill: parent; radius: 8; plain: true; color: half.main ? Theme.dark ? "#35303a" : "#fb7299" : on.hovered ? Theme.dark ? "#303036" : "#f1f2f3" : Theme.dark ? "#26262b" : "#ffffff"; borderWidth: .8; borderColor: half.main && !Theme.dark ? "transparent" : Theme.dark ? "#38383f" : "#e3e5e7" }
        Label { anchors.centerIn: parent; text: half.text; px: 14; bold: true; color: half.main ? Theme.dark ? "#ff9fbb" : "white" : Theme.dark ? "#d4d4dc" : Theme.text1 }
        HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: half.clicked() }
    }
    Half { objectName: "sureNo"; x: 24; y: 106; text: "取消"; onClicked: dialog.open = false }
    Half { objectName: "sureYes"; x: 206; y: 106; main: true; text: dialog.yes; onClicked: { dialog.open = false; dialog.act?.() } }
}
