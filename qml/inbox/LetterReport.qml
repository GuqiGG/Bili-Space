import QtQuick
import BiliSpace
import BiliSpace.Core

// 举报和自己聊天的人。理由和编号照网页，最近几条消息的编号会一起交上去
Modal {
    id: dialog
    property string who
    property string name
    property bool crowd: false
    property var keys: []
    property int reason: -1
    property bool sending: false
    readonly property var reasons: [["色情低俗", 1], ["政治敏感", 2], ["违法有害", 3], ["广告骚扰", 4], ["人身攻击", 5], ["诈骗", 6], ["其他问题", 0]]
    readonly property bool ready: reason > 0 || (reason === 0 && words.text.trim().length > 0)
    signal say(string text)
    fill: Theme.page; round: 12
    boxWidth: 400; boxHeight: 420
    function ask(mid, called, group, list) { who = mid; name = called; crowd = group; keys = Array.from(list).filter(k => /^\d+$/.test(k)); reason = -1; words.clear(); sending = false; open = true }
    function fire() {
        if (sending) return
        if (!ready) return say("请选择举报理由")
        sending = true
        Account.post("/x/bplus/im/report/add", { biz_code: 4, accused_uid: who, object_id: who, reason_type: reason, reason_desc: reason ? reasons.find(r => r[1] === reason)[0] : words.text.trim(), module: crowd ? 603 : 607, comment: JSON.stringify({ group_id: crowd ? Number(who) : 0, msg_key: "" }), extra: JSON.stringify({ msg_keys: keys }) }, (data, error) => { sending = false; if (error) return say(error); say("举报已提交"); open = false })
    }
    Label { y: 28; width: parent.width; height: 24; horizontalAlignment: Text.AlignHCenter; text: dialog.crowd ? "举报该应援团" : "举报该用户"; px: 16; bold: true; color: Theme.text1 }
    Label { x: 24; y: 64; width: 352; wrapMode: Text.Wrap; text: "请选择您举报 " + dialog.name + " 的理由，该对话近期内的消息将作为证据一并提交。"; px: 14; line: 21; color: Theme.text2 }
    Repeater {
        model: dialog.reasons
        Choice { required property var modelData; required property int index; objectName: "letterReason-" + modelData[1]; x: 24 + index % 2 * 176; y: 122 + Math.floor(index / 2) * 38; text: modelData[0]; on: dialog.reason === modelData[1]; onPicked: { dialog.reason = modelData[1]; if (!dialog.reason) words.forceActiveFocus() } }
    }
    Label { x: 24; y: 276; width: 352; height: 17; text: "为帮助审核人员更快处理，请补充问题类型和出现位置等详细信息"; px: 12; color: Theme.text3 }
    Item {
        x: 24; y: 298; width: 352; height: 60
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: .8; borderColor: words.activeFocus ? Theme.blue : Theme.edge }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: words.forceActiveFocus() }
        TextEdit { id: words; objectName: "letterReportWords"; x: 10; y: 6; width: 332 * 8; height: 34 * 8; scale: .125; transformOrigin: Item.TopLeft; clip: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); font.family: Theme.font; font.pixelSize: 104; cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: words.cursorVisible } onTextChanged: if (length > 60) remove(60, length) }
        Label { anchors { right: parent.right; rightMargin: 10; bottom: parent.bottom; bottomMargin: 5 } text: words.length + "/60"; px: 12; color: Theme.text3 }
    }
    component Half: Item { id: half; property string text; property bool main: false; signal clicked; width: 130; height: 32; Plate { anchors.fill: parent; radius: 6; plain: true; color: half.main ? dialog.ready ? Theme.blue : Theme.bone : on.hovered ? Theme.bone : "transparent"; borderWidth: half.main ? 0 : .8; borderColor: Theme.edge } Label { anchors.centerIn: parent; text: half.text; px: 13; bold: true; color: half.main && dialog.ready ? "white" : Theme.text1 } HoverHandler { id: on; cursorShape: Qt.PointingHandCursor } Tap { onTapped: half.clicked() } }
    Half { objectName: "letterReportNo"; x: 64; y: 374; text: "取消"; onClicked: dialog.open = false }
    Half { objectName: "letterReportYes"; x: 206; y: 374; main: true; text: "确认提交"; onClicked: dialog.fire() }
}
