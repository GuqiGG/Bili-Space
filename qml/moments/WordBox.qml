import QtQuick
import BiliSpace
import BiliSpace.Core

// 写动态的文字区：高度跟着字走，打 @ 会找人，Ctrl+回车发送
Item {
    id: box
    property var desk
    property string name
    property string hint
    property real px: 15
    property real line: 24
    property real least: line
    property real most: 240
    property int limit: 0
    property bool pictures: false
    property alias text: input.text
    // @ 过谁：名字对应编号
    property var known: ({})
    readonly property alias editing: input.activeFocus
    signal fire
    signal pasted(url file)
    height: Math.max(least, Math.min(most, input.contentHeight / 8 + 4))
    function focusIn() { input.forceActiveFocus() }
    function insert(t) { input.insert(input.cursorPosition, t); input.forceActiveFocus() }
    function clear() { input.clear(); known = ({}) }
    // 真的写在文字里的那几个人
    function names() { const all = {}; for (const n of Object.keys(known)) if (input.text.includes("@" + n)) all[n] = known[n]; return all }
    function hunt() {
        const m = input.activeFocus && Account.signedIn ? input.text.slice(0, input.cursorPosition).match(/@([^\s@]{0,20})$/) : null
        if (!m) { desk?.mention(null); return }
        desk.mention(caret, m[1], (name, mid) => {
            const end = input.cursorPosition, at = input.text.lastIndexOf("@", end - 1)
            input.remove(at < 0 ? end - m[1].length : at + 1, end)
            input.insert(input.cursorPosition, name + " ")
            box.known = Object.assign({}, box.known, { [name]: mid })
            input.forceActiveFocus()
        })
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: { if (!input.activeFocus) input.cursorPosition = input.length; input.forceActiveFocus() } }
    Flickable {
        id: field
        anchors.fill: parent
        clip: true; interactive: false
        contentHeight: input.height / 8
        function show(r) { const top = r.y / 8, bottom = (r.y + r.height) / 8; if (top < contentY) contentY = top; else if (bottom > contentY + height) contentY = bottom - height }
        TextEdit {
            id: input
            objectName: box.name
            width: field.width * 8; height: Math.max(field.height * 8, contentHeight)
            scale: .125; transformOrigin: Item.TopLeft
            wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
            color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.text1
            font.family: Theme.font; font.pixelSize: box.px * 8
            cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: input.cursorVisible }
            onCursorRectangleChanged: field.show(cursorRectangle)
            onTextChanged: { if (box.limit && length > box.limit) remove(box.limit, length); Qt.callLater(box.hunt) }
            onCursorPositionChanged: Qt.callLater(box.hunt)
            onActiveFocusChanged: Qt.callLater(box.hunt)
            Accessible.name: box.hint
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (box.desk.mentionKey(event.key)) { event.accepted = true; return }
                if (box.pictures && event.matches(StandardKey.Paste)) { const file = App.pasted(); if (String(file)) { box.pasted(file); event.accepted = true; return } }
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) { box.fire(); event.accepted = true }
                else if (event.key === Qt.Key_Escape) { box.desk.calm(); event.accepted = true }
            }
        }
    }
    Item { id: caret; x: input.cursorRectangle.x / 8; y: input.cursorRectangle.y / 8 - field.contentY; width: 1; height: box.line }
    Label { visible: !input.text && !input.preeditText; width: parent.width; height: box.line; elide: Text.ElideRight; text: box.hint; px: box.px; color: Theme.text3 }
}
