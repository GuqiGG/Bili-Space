import QtQuick
import BiliSpace
import BiliSpace.Core

// 写反馈。没发出去的内容会留着，下次打开还在
Modal {
    id: dialog
    property string kind: "bug"
    property string page
    property bool diag: true
    property bool busy: false
    property string note
    property bool offline: false
    signal say(string text)
    property alias wording: words.text
    property alias mailbox: mail.text
    boxWidth: 520; boxHeight: 508; round: 20; fill: Theme.bg
    readonly property var kinds: [["bug", "遇到问题"], ["idea", "功能建议"], ["other", "其他"]]
    function ask(where) {
        let old = {}
        try { old = JSON.parse(Prefs.feedbackDraft || "{}") } catch (e) {}
        page = where; kind = old.kind || "bug"; words.text = old.text || ""; mail.text = old.email || ""; note = ""; offline = false; diag = true
        open = true
        words.forceActiveFocus()
    }
    function keep() { Prefs.feedbackDraft = words.text || mail.text ? JSON.stringify({ kind: kind, text: words.text, email: mail.text }) : "" }
    function fire() {
        if (busy) return
        const text = words.text.trim(), to = mail.text.trim()
        note = ""; busy = true
        Memo.send(kind, text, to, diag, page)
    }
    onOpenChanged: if (!open) keep()
    Connections {
        target: Memo
        function onSent(good, why) {
            if (!dialog.busy) return
            dialog.busy = false
            if (good) {
                const to = mail.text.trim()
                words.text = ""; dialog.keep(); dialog.open = false
                dialog.say(to ? "已收到，开发者会通过邮箱回复你" : "已收到，谢谢你的反馈")
            } else if (why === "offline") { dialog.offline = true; dialog.note = "连不上反馈服务器。可以复制内容，换个方式发给开发者。" }
            else dialog.note = why
        }
    }
    function state() { return { feedback: true, open: open, kind: kind, text: words.text, email: mail.text, note: note, busy: busy } }

    Label { x: 26; y: 24; height: 26; text: "反馈"; px: 20; bold: true }
    Row {
        x: 26; y: 66; spacing: 8
        Repeater {
            model: dialog.kinds
            Item {
                id: one
                required property var modelData
                readonly property bool on: dialog.kind === modelData[0]
                objectName: "feedback-" + modelData[0]
                width: (dialog.boxWidth - 52 - 16) / 3; height: 36
                Rectangle { anchors.fill: parent; radius: 10; antialiasing: true; color: one.on || hot.hovered ? Theme.field : "transparent"; border { width: 1; color: one.on ? Theme.accent : Theme.edge } Behavior on color { ColorAnimation { duration: 200 } } Behavior on border.color { ColorAnimation { duration: 200 } } }
                Label { anchors.centerIn: parent; text: one.modelData[1]; px: 13; color: one.on ? Theme.accent : Theme.ink }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: dialog.kind = one.modelData[0] }
            }
        }
    }
    component Frame: Rectangle { property bool on: false; radius: 12; antialiasing: true; color: Theme.field; border { width: 1; color: on ? Theme.accent : Theme.edge } Behavior on border.color { ColorAnimation { duration: 200 } } }
    Label { x: 26; y: 118; height: 18; text: "想说的话"; px: 13; color: Theme.muted }
    Frame {
        x: 26; y: 142; width: parent.width - 52; height: 132; on: words.activeFocus
        Flickable {
            id: view
            anchors { fill: parent; margins: 10; leftMargin: 12; rightMargin: 12 }
            contentHeight: words.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: words
                objectName: "feedbackWords"
                width: view.width; height: Math.max(view.height, contentHeight)
                wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                color: Theme.ink; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.ink
                font { family: Theme.font; pixelSize: 14 }
                onTextChanged: { if (length > 4000) remove(4000, length); dialog.note = "" }
                onCursorRectangleChanged: { const r = cursorRectangle; if (view.contentY > r.y) view.contentY = r.y; else if (view.contentY + view.height < r.y + r.height) view.contentY = r.y + r.height - view.height }
                KeyNavigation.tab: mail
                Label { visible: !words.text && !words.preeditText; width: parent.width; wrapMode: Text.Wrap; text: "遇到了什么、在哪个页面、怎么操作会出现……写得越具体越好"; px: 14; line: 22; color: Theme.muted }
            }
        }
    }
    Label { anchors { right: parent.right; rightMargin: 26 } y: 278; height: 18; raw: true; text: words.length + " / 4000"; px: 12; color: Theme.muted }
    Label { x: 26; y: 300; height: 18; text: "邮箱（可选）"; px: 13; color: Theme.muted }
    Frame { x: 26; y: 324; width: parent.width - 52; height: 42; on: mail.editing; TextLine { id: mail; name: "feedbackMail"; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } px: 14; maximumLength: 254; hint: "name@example.com"; onEdited: dialog.note = ""; onEscaped: dialog.open = false; onAccepted: dialog.fire() } }
    Label { x: 26; y: 370; height: 18; text: "不填也能提交，但开发者就没法回复你。"; px: 12; color: Theme.muted }
    Item {
        objectName: "feedbackDiag"
        x: 26; y: 398; width: parent.width - 52; height: 20
        CheckMark { on: dialog.diag; scale: .9 }
        Label { x: 26; height: 18; text: "附带版本号和系统信息（不含账号、Cookie 和浏览记录）"; px: 12; color: Theme.muted }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: dialog.diag = !dialog.diag }
    }
    Label { x: 26; y: 424; width: parent.width - 52; height: 18; elide: Text.ElideRight; text: dialog.note; px: 13; color: "#e5484d" }
    Row {
        anchors { right: parent.right; rightMargin: 26; bottom: parent.bottom; bottomMargin: 20 } spacing: 10
        PillButton {
            visible: dialog.offline; height: 36; text: "复制反馈内容"
            onClicked: { App.copy(["【Bili-Space 反馈 · " + dialog.kinds.find(k => k[0] === dialog.kind)[1] + " · v" + App.version + "】", words.text.trim(), mail.text.trim() ? "邮箱：" + mail.text.trim() : ""].filter(t => t).join("\n")); dialog.say("已复制，可以粘贴发给开发者") }
        }
        PillButton { objectName: "feedbackNo"; height: 36; text: "取消"; onClicked: dialog.open = false }
        PillButton { objectName: "feedbackYes"; height: 36; primary: true; enabled: !dialog.busy; text: dialog.busy ? "正在发送…" : "提交反馈"; onClicked: dialog.fire() }
    }
}
