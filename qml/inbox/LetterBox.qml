import QtQuick
import BiliSpace
import BiliSpace.Core

// 写私信：图片、表情、文字、发送。回车发送，Shift 加回车换行
Item {
    id: box
    property var desk
    property var pane
    readonly property bool nest: true
    readonly property int most: 500
    readonly property bool ready: input.text.trim().length > 0 && input.length <= most
    signal returned(string text)
    function fire() { if (!ready) { if (input.length > most) desk.say("最多只能写 500 个字"); return } const t = input.text.trim(); input.clear(); returned(t) }
    // 换个人聊，写了一半的话各记各的
    property var drafts: ({})
    property string at: ""
    readonly property string to: pane?.active ?? ""
    onToChanged: { const keep = Object.assign({}, drafts); if (at) keep[at] = input.text; drafts = keep; at = to; input.text = drafts[to] ?? ""; input.cursorPosition = input.length }
    component Tool: Item {
        id: tool
        property string icon
        property bool on: false
        signal clicked
        width: 24; height: 24
        Icon { anchors.centerIn: parent; size: 24; name: tool.icon; color: tool.on || lit.hovered ? Theme.blue : Theme.text3 }
        HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tool.clicked() }
    }
    Tool { objectName: "letterPhoto"; x: 16; y: 12; icon: "picture"; onClicked: box.desk.files() }
    Tool { id: smile; objectName: "letterSmile"; x: 56; y: 12; icon: "smile"; on: box.desk.picking; onClicked: box.desk.emotes(smile, t => { input.insert(input.cursorPosition, t); input.forceActiveFocus() }) }
    MouseArea { x: 16; y: 48; width: parent.width - 32; height: 60; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }
    Flickable {
        id: field
        x: 16; y: 48; width: parent.width - 32; height: 60
        clip: true; interactive: false; contentHeight: input.height / 8
        Wheel { view: field }
        TextEdit {
            id: input
            objectName: "letterWords"
            width: field.width * 8; height: Math.max(field.height * 8, contentHeight); scale: .125; transformOrigin: Item.TopLeft
            wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
            color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.text1; font.family: Theme.font; font.pixelSize: 112
            cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: input.cursorVisible }
            onCursorRectangleChanged: { const r = cursorRectangle, a = r.y / 8, b = (r.y + r.height) / 8; if (a < field.contentY) field.contentY = a; else if (b > field.contentY + field.height) field.contentY = b - field.height }
            Accessible.name: "请输入消息内容"
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (event.matches(StandardKey.Paste)) { const file = App.pasted(); if (String(file)) { box.desk.takeFiles([file]); event.accepted = true; return } }
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) { if (!input.preeditText) box.fire(); event.accepted = true }
                else if (event.key === Qt.Key_Escape) { box.desk.freed(); event.accepted = true }
            }
        }
        Label { visible: !input.text && !input.preeditText; height: 20; text: "请输入消息内容"; px: 14; color: Theme.text3 }
    }
    Row { anchors { right: go.left; rightMargin: 12 } y: 122; height: 18; Label { height: 18; text: input.length; px: 12; color: input.length > box.most ? "#f85a54" : Theme.text3 } Label { height: 18; text: "/" + box.most; px: 12; color: Theme.text3 } }
    Item {
        id: go
        objectName: "letterSend"
        x: parent.width - 105.6; y: 115; width: 89.6; height: 31.6
        Plate { anchors.fill: parent; radius: 4; plain: true; color: box.ready ? hot.hovered ? Qt.lighter(Theme.blue, 1.12) : Theme.blue : Theme.dark ? Theme.page : "#fafafa"; borderWidth: box.ready ? 0 : .8; borderColor: Theme.edge }
        Label { anchors.centerIn: parent; text: "发送"; px: 13; bold: true; color: box.ready ? "white" : Theme.text1 }
        HoverHandler { id: hot; cursorShape: box.ready ? Qt.PointingHandCursor : Qt.ForbiddenCursor }
        Tap { onTapped: box.fire() }
    }
}
