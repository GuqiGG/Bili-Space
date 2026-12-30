import QtQuick
import BiliSpace
import BiliSpace.Core

// 写一小段字的框：签名、公告、分组名、置顶理由
Modal {
    id: dialog
    property string title
    property string hint
    property int most: 70
    property int rows: 1
    property bool empty: false
    property string word: "保存"
    property var act: null
    boxWidth: 440; boxHeight: 134 + rows * 24 + 24
    // what：title text hint most rows empty（能不能留空） word；done(文字, 关掉)
    function ask(what, done) {
        title = what.title; hint = what.hint ?? ""; most = what.most ?? 70; rows = what.rows ?? 1; empty = what.empty === true; word = what.word ?? "保存"; act = done
        words.text = what.text ?? ""
        open = true
        words.forceActiveFocus(); words.selectAll()
    }
    readonly property bool fine: (empty || words.text.trim().length > 0) && words.text.length <= most
    function fire() { if (fine && act) act(words.text.trim(), () => dialog.open = false) }
    Label { x: 28; y: 26; height: 24; text: dialog.title; px: 16; bold: true; color: Theme.text1 }
    Plate { x: 28; y: 64; width: parent.width - 56; height: dialog.rows * 24 + 18; radius: 8; plain: true; color: Theme.dark ? "#29292e" : "#f1f2f3" }
    Flickable {
        id: view
        x: 40; y: 73; width: parent.width - 80; height: dialog.rows * 24
        contentHeight: words.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        TextEdit {
            id: words
            objectName: "writeWords"
            width: view.width; height: Math.max(view.height, contentHeight)
            wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; verticalAlignment: dialog.rows === 1 ? TextEdit.AlignVCenter : TextEdit.AlignTop
            color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.text1
            font { family: Theme.font; pixelSize: 14 }
            onCursorRectangleChanged: { const r = cursorRectangle; if (view.contentY > r.y) view.contentY = r.y; else if (view.contentY + view.height < r.y + r.height) view.contentY = r.y + r.height - view.height }
            Keys.onPressed: event => { if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (dialog.rows === 1 || event.modifiers & Qt.ControlModifier)) { event.accepted = true; dialog.fire() } }
            Label { visible: !words.text; height: 24; text: dialog.hint; px: 14; color: Theme.text3 }
        }
    }
    Label { x: 28; anchors { bottom: parent.bottom; bottomMargin: 26 } height: 20; text: words.text.length + "/" + dialog.most; px: 12; color: words.text.length > dialog.most ? "#f0525a" : Theme.text3 }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { objectName: "writeNo"; height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "writeYes"; width: 100; height: 32; opacity: dialog.fine ? 1 : .5; text: dialog.word; onClicked: dialog.fire() }
    }
}
