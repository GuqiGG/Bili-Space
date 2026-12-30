import QtQuick
import BiliSpace
import BiliSpace.Core

// 标题、几行字、几个按钮的弹窗。更新、日志、插件要权限、插件自己弹的框都用它
Modal {
    id: sheet
    property string title
    property string text
    property var lines: []
    // [{ text, primary, act }]，按下以后自己关
    property var buttons: []
    // 只能按按钮，点外面和 Esc 都不关
    property bool locked: false
    property bool mono: false
    // 标题上面那行小字；raw：内容是别人写的，不翻译
    property string brow: ""
    property bool raw: false
    readonly property real lift: brow ? 18 : 0
    property var gone: null
    round: 24
    crossed: !locked
    fill: Theme.bg
    boxWidth: Math.min(mono ? 620 : 440, width - 48)
    boxHeight: Math.min(body.height + lift + 76 + (buttons.length ? 62 : 26), height - 60)
    function ask(what) {
        title = what.title ?? ""; text = what.text ?? ""; lines = Array.from(what.lines ?? []); buttons = what.buttons ?? []
        locked = what.locked === true; mono = what.mono === true; brow = what.brow ?? ""; raw = what.raw === true; gone = what.gone ?? null
        if (!open) view.contentY = 0
        open = true
        if (mono) Qt.callLater(() => view.contentY = Math.max(0, view.contentHeight - view.height))
    }
    // 没按按钮就关了
    onClosed: { const act = gone; gone = null; act?.() }
    onOpenChanged: if (!open && locked && buttons.length) Qt.callLater(() => { if (sheet.locked) sheet.open = true })
    Label { visible: !!sheet.brow; x: 28; y: 20; height: 18; text: sheet.brow; px: 12; bold: true; color: Theme.accent }
    Label { x: 28; y: 24 + sheet.lift; width: parent.width - 80; elide: Text.ElideRight; raw: true; text: sheet.title; bold: true; px: 17 }
    Smooth {
        id: view
        x: 28; y: 60 + sheet.lift
        width: parent.width - 56; height: parent.height - y - (sheet.buttons.length ? 66 : 24)
        contentHeight: body.height
        Column {
            id: body
            width: view.width
            spacing: 7
            Label { visible: !!text; raw: sheet.raw; width: parent.width; text: sheet.text; px: sheet.mono ? 11 : 13; line: sheet.mono ? 17 : 21; color: sheet.lines.length ? Theme.ink : Theme.text2; wrapMode: Text.Wrap }
            Repeater {
                model: sheet.lines
                Item {
                    required property string modelData
                    width: body.width; height: said.height
                    Rectangle { x: 2; y: 8; width: 5; height: 5; radius: 2.5; color: Theme.accent; antialiasing: true }
                    Label { id: said; x: 18; width: parent.width - 18; text: parent.modelData; px: 13; line: 21; wrapMode: Text.Wrap; color: Theme.text1 }
                }
            }
        }
    }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 10
        Repeater {
            model: sheet.buttons
            PillButton {
                required property var modelData
                required property int index
                objectName: "sheet-" + index
                height: 34
                primary: modelData.primary === true
                text: modelData.text
                onClicked: { sheet.gone = null; sheet.locked = false; sheet.open = false; modelData.act?.() }
            }
        }
    }
    function state() { return { sheet: true, open: open, title: title, text: text, lines: lines.length, buttons: Array.from(buttons).map(b => b.text), locked: locked } }
}
