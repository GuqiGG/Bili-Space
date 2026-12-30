import QtQuick
import BiliSpace
import BiliSpace.Core

// 举报动态。理由和编号照网页
Modal {
    id: dialog
    property string moment
    property string who
    property int reason: -1
    property bool sending: false
    readonly property var reasons: [["垃圾广告", 4], ["引战", 8], ["色情", 1], ["人身攻击", 5], ["违法信息", 3], ["涉政谣言", 9], ["涉社会事件谣言", 10], ["虚假不实信息", 12], ["违法信息外链", 13], ["其他", 0]]
    readonly property bool ready: reason > 0 || (reason === 0 && words.text.trim().length > 0)
    signal say(string text)
    fill: Theme.page
    boxWidth: 560; boxHeight: 516
    function ask(id, mid) { moment = id; who = mid; reason = -1; words.clear(); sending = false; open = true }
    function fire() {
        if (sending || !ready) return
        sending = true
        Account.post("/x/dynamic/feed/dynamic_report/add", { accused_uid: who, dynamic_id: moment, reason_type: reason, reason_desc: reason === 0 ? words.text.trim() : "" }, (data, error) => { sending = false; if (error) return say(error); say("举报成功"); open = false })
    }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 32; height: 24; text: "我要举报"; px: 16; color: Theme.text1 }
    Label { x: 24; y: 78; height: 20; text: "请选择举报的理由："; px: 14; color: Theme.text3 }
    Repeater {
        model: dialog.reasons
        Item {
            id: one
            required property var modelData
            required property int index
            readonly property bool chosen: dialog.reason === modelData[1]
            objectName: "momentReason-" + modelData[1]
            x: 24 + index % 2 * 256; y: 112 + Math.floor(index / 2) * 44; width: 200; height: 22
            Rectangle { width: 22; height: 22; radius: 11; antialiasing: true; color: "transparent"; border { width: 1; color: one.chosen ? "#00aeec" : Theme.text3 } Rectangle { visible: one.chosen; anchors.centerIn: parent; width: 12; height: 12; radius: 6; antialiasing: true; color: "#00aeec" } }
            Label { x: 30; height: 22; text: one.modelData[0]; px: 14; color: Theme.text1 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: { dialog.reason = one.modelData[1]; if (!dialog.reason) words.forceActiveFocus() } }
        }
    }
    Label { x: 24; y: 328; height: 17; text: "为帮助审核人员更快处理，请补充问题类型和出现位置等详细信息"; px: 12; color: Theme.text3 }
    Item {
        x: 24; y: 349; width: 512; height: 88
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: 1; borderColor: words.activeFocus ? "#00aeec" : Theme.dark ? "#303034" : "#e3e5e7" }
        TextEdit { id: words; objectName: "momentReportWords"; x: 10; y: 8; width: 492 * 8; height: 56 * 8; scale: .125; transformOrigin: Item.TopLeft; clip: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.text1; font.family: Theme.font; font.pixelSize: 13 * 8; cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: words.cursorVisible } onTextChanged: if (length > 60) remove(60, length); Keys.onEscapePressed: dialog.open = false }
        Label { anchors { right: parent.right; rightMargin: 10; bottom: parent.bottom; bottomMargin: 6 } text: words.length + "/60"; px: 12; color: Theme.text3 }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 461; spacing: 12
        Item { objectName: "momentReportNo"; width: 130; height: 32; Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: no.hovered ? Theme.bone : "transparent"; border { width: 1; color: Theme.dark ? "#4a4a52" : "#c9ccd0" } } Label { anchors.centerIn: parent; text: "取消"; px: 14; color: Theme.text1 } HoverHandler { id: no; cursorShape: Qt.PointingHandCursor } Tap { onTapped: dialog.open = false } }
        Item { objectName: "momentReportYes"; width: 130; height: 32; Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: dialog.ready ? "#00aeec" : Theme.dark ? "#29292e" : "#e3e5e7" } Label { anchors.centerIn: parent; text: "确定"; px: 14; color: dialog.ready ? "white" : Theme.text3 } HoverHandler { cursorShape: dialog.ready ? Qt.PointingHandCursor : Qt.ArrowCursor } Tap { onTapped: dialog.fire() } }
    }
}
