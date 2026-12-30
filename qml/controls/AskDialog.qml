import QtQuick
import BiliSpace

// 确认一下再做
Modal {
    id: dialog
    property string text
    property string yes: "确定"
    property var act: null
    function ask(words, action, label) { text = words; act = action; yes = label ?? "确定"; open = true }
    boxWidth: 400; boxHeight: 92 + words.height + 36
    crossed: false
    Label { id: words; x: 28; y: 30; width: parent.width - 56; text: dialog.text; px: 14; line: 22; color: Theme.text1; wrapMode: Text.Wrap }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { objectName: "askNo"; height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "askYes"; width: 80; height: 32; text: dialog.yes; onClicked: { dialog.open = false; dialog.act?.() } }
    }
}
