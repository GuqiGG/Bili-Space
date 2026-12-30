import QtQuick
import BiliSpace
import BiliSpace.Core

// 举报评论。理由和编号照网页；B站给了新的分类就用给的
Modal {
    id: dialog
    property Remark note: null
    property Talk talk
    property int reason: -1
    property bool sending: false
    readonly property var usual: [
        { name: "违反法律法规", options: [["违法违规", 9], ["色情", 2], ["低俗", 10], ["赌博诈骗", 12], ["违法信息外链", 23]] },
        { name: "谣言类不实信息", options: [["涉政谣言", 19], ["虚假不实信息", 22], ["涉社会事件谣言", 20]] },
        { name: "侵犯个人权益", options: [["人身攻击", 7], ["侵犯隐私", 15]] },
        { name: "有害社区环境", options: [["垃圾广告", 1], ["引战", 4], ["剧透", 5], ["刷屏", 3], ["视频不相关", 8], ["违规抽奖", 18], ["青少年不良信息", 17]] },
        { name: "", options: [["其他", 0]] }]
    property var groups: usual
    // 这几个编号要写说明
    property var wordy: [0]
    readonly property bool asking: wordy.includes(reason)
    signal say(string text)
    fill: Theme.page
    boxWidth: 520; boxHeight: 66 + body.height + 80
    function ask(which) {
        note = which
        reason = -1
        words.clear()
        sending = false
        open = true
        const id = which.id
        Account.get("/x/v2/reply/report/metadata", { oid: talk.oid, type: talk.kind }, (data, error) => {
            if (error || !dialog.note || dialog.note.id !== id) return
            if (data?.reason_list?.length) {
                dialog.groups = [{ name: "", options: data.reason_list.map(r => [r.tag_name, r.tag_id]) }]
                dialog.wordy = data.reason_list.filter(r => r.content_required).map(r => r.tag_id)
            } else if (data?.report_groups?.length) dialog.groups = data.report_groups.map(g => ({ name: g.name, options: g.report_options.map(o => [o.label, o.value]) }))
        })
    }
    function fire() {
        if (sending) return
        const text = words.text.trim()
        if (reason < 0) { say("请选择举报理由"); return }
        if (asking && !text) { say("请完善举报理由"); return }
        if (asking && (text.length < 2 || text.length > 200)) { say("自定义举报内容长度为2-200字符"); return }
        sending = true
        talk.report(note, reason, asking ? text : "", Prefs.reportBlock, good => { dialog.sending = false; if (good) dialog.open = false })
    }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 13; height: 24; text: "举报"; px: 16; bold: true; color: Theme.text1 }
    Column {
        id: body
        x: 12; y: 66; width: parent.width - 24
        Item {
            width: parent.width; height: 42
            Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#202023" : "#f6f7f8" }
            Label { x: 12; height: 42; text: "申请加入风纪委员会，共治更好的社区氛围"; px: 13; bold: true; color: Theme.text2 }
            Icon { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } size: 16; name: "right"; color: Theme.text2 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: App.openUrl("https://www.bilibili.com/judgement/") }
        }
        Item { width: 1; height: 4 }
        Repeater {
            model: dialog.groups
            Item {
                id: group
                required property var modelData
                width: body.width; height: 12 + (modelData.name ? 33 : 0) + Math.ceil(modelData.options.length / 4) * 37
                Label { visible: !!group.modelData.name; y: 12; height: 18; text: group.modelData.name; px: 12; bold: true; color: Theme.text3 }
                Repeater {
                    model: group.modelData.options
                    Item {
                        id: one
                        required property var modelData
                        required property int index
                        readonly property bool chosen: dialog.reason === modelData[1]
                        objectName: "report-" + modelData[1]
                        x: index % 4 * 124; y: (group.modelData.name ? 45 : 12) + Math.floor(index / 4) * 37
                        width: 124; height: 21
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData[0]
                        Accessible.checked: chosen
                        Rectangle { y: 2.5; width: 16; height: 16; radius: 8; antialiasing: true; color: one.chosen ? "#00aeec" : Theme.dark ? "#202023" : "#ffffff"; border { width: one.chosen ? 0 : 1; color: Theme.dark ? "#73737e" : "#c9ccd0" } Rectangle { visible: one.chosen; anchors.centerIn: parent; width: 6; height: 6; radius: 3; antialiasing: true; color: "white" } }
                        Label { x: 24; height: 21; text: one.modelData[0]; px: 14; bold: true; color: Theme.text2 }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: { dialog.reason = one.modelData[1]; if (dialog.asking) words.forceActiveFocus() } }
                    }
                }
            }
        }
        Item {
            visible: dialog.asking
            width: parent.width; height: 92
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#f6f7f8"; borderWidth: 1; borderColor: words.activeFocus ? "#00aeec" : Theme.edge }
            Flickable {
                x: 12; y: 10; width: parent.width - 24; height: 56
                clip: true; interactive: false
                contentY: Math.max(0, words.contentHeight / 8 - height)
                TextEdit { id: words; objectName: "reportWords"; width: parent.width * 8; height: Math.max(56 * 8, contentHeight); scale: .125; transformOrigin: Item.TopLeft; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45); font.family: Theme.font; font.pixelSize: 13 * 8; cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: words.cursorVisible } onTextChanged: if (length > 200) remove(200, length); Keys.onEscapePressed: dialog.open = false }
                Label { visible: !words.text && !words.preeditText; width: parent.width; text: "请填写具体违规内容出现时间点和详细描述，更容易举报成功"; px: 13; color: Theme.text3; wrapMode: Text.Wrap; line: 20 }
            }
            Label { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 6 } text: words.length + "/200"; px: 12; color: Theme.text3 }
        }
    }
    Item {
        x: 12; width: parent.width - 24; height: 64; y: parent.height - 64
        Tick { objectName: "reportBlock"; y: 21; box: 16; text: "拉黑 @" + (dialog.note?.raw.member.uname ?? ""); ink: Theme.text2; rim: Theme.text3; checked: Prefs.reportBlock; onToggled: on => Prefs.reportBlock = on }
        Item {
            objectName: "reportNo"
            x: parent.width - 212; y: 16; width: 100; height: 32
            Rectangle { anchors.fill: parent; radius: 6; antialiasing: true; color: no.hovered ? Theme.bone : "transparent"; border { width: 1; color: Theme.edge } }
            Label { anchors.centerIn: parent; text: "取消"; px: 13; color: Theme.text1 }
            HoverHandler { id: no; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: dialog.open = false }
        }
        WebButton { objectName: "reportYes"; x: parent.width - 100; y: 16; width: 100; height: 32; round: 6; px: 13; text: "确定"; onClicked: dialog.fire() }
    }
}
