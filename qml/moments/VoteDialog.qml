import QtQuick
import BiliSpace
import BiliSpace.Core

// 投票
Modal {
    id: dialog
    property string vote
    property var info: null
    property var chosen: []
    property var mine: []
    property var moment: null
    property bool sending: false
    readonly property int most: info?.choice_cnt ?? 1
    // 投过了或者结束了，只看结果
    readonly property bool over: mine.length > 0 || (!!info && (info.status === 4 || (info.end_time > 0 && info.end_time * 1000 < Date.now())))
    readonly property int sum: (info?.options ?? []).reduce((s, o) => s + (o.cnt ?? 0), 0)
    signal say(string text)
    boxWidth: 560; boxHeight: Math.min(parent ? parent.height - 80 : 600, 52 + 126 + (info?.options.length ?? 3) * 62 + 72)
    function ask(id, from) {
        vote = String(id); moment = from ?? null; info = null; chosen = []; mine = []; sending = false; open = true
        Account.get("/x/vote/vote_info", { vote_id: id }, (data, error) => { if (vote !== String(id)) return; if (error || !data?.vote_info) { open = false; return say(error || "投票打不开") } const v = data.vote_info; info = v; mine = Array.from(v.my_votes ?? data.my_votes ?? []) })
    }
    function toggle(n) {
        if (over) return
        if (chosen.includes(n)) chosen = chosen.filter(c => c !== n)
        else if (most === 1) chosen = [n]
        else if (chosen.length >= most) say("最多选" + most + "项")
        else chosen = chosen.concat([n])
    }
    function fire() {
        if (sending || !chosen.length || over) return
        sending = true
        Account.postJson("/x/vote/do_vote", { vote_id: Number(vote), votes: chosen, voter_uid: Number(Account.me.mid), status: 0, op_bit: 0, dynamic_id: moment?.raw?.id_str ?? "0" }, (data, error) => {
            sending = false
            if (error) return say(error)
            say("投票成功")
            info = Object.assign({}, info, { join_num: info.join_num + 1, options: Array.from(info.options).map(o => Object.assign({}, o, { cnt: (o.cnt ?? 0) + (chosen.includes(o.opt_idx) ? 1 : 0) })) }); mine = chosen
        })
    }
    Label { anchors.horizontalCenter: parent.horizontalCenter; height: 52; text: "投票"; px: 16; bold: true; color: Theme.text1 }
    Label { visible: !dialog.info; anchors.centerIn: parent; text: "加载中..."; px: 14; color: Theme.text3 }
    Flickable {
        id: scroll
        visible: !!dialog.info
        y: 52; width: parent.width; height: parent.height - 52 - 72; clip: true; boundsBehavior: Flickable.StopAtBounds; contentHeight: body.height
        Wheel { view: scroll }
        Column {
            id: body
            x: 32; width: scroll.width - 64
            Label { width: parent.width; topPadding: 18; wrapMode: Text.Wrap; raw: true; text: dialog.info?.title ?? ""; px: 17; line: 26; bold: true; color: Theme.text1 }
            Item { width: parent.width; height: 48; Picture { y: 10; width: 28; height: 28; circle: true; address: dialog.info?.face ?? "" } Label { x: 36; height: 48; text: (dialog.info?.name ?? dialog.info?.uname ?? "") + " 发起"; px: 13; color: Theme.text2 } Label { anchors.right: parent.right; height: 48; text: dialog.amount(dialog.info?.join_num) + "人参与"; px: 13; color: "#00aeec" } }
            Item { width: parent.width; height: 34; Label { height: 34; text: "投票选项"; px: 13; color: Theme.text2 } Label { anchors.right: parent.right; height: 34; text: dialog.most > 1 ? "最多选" + dialog.most + "项" : "单选"; px: 12; color: Theme.text3 } }
            Repeater {
                model: dialog.info?.options ?? []
                Item {
                    id: option
                    required property var modelData
                    readonly property bool on: (dialog.over ? dialog.mine : dialog.chosen).includes(modelData.opt_idx)
                    readonly property real share: dialog.over && dialog.sum > 0 ? (modelData.cnt ?? 0) / dialog.sum : 0
                    objectName: "vote-" + modelData.opt_idx
                    width: body.width; height: 62
                    Plate { width: parent.width; height: 50; radius: 6; plain: true; color: Theme.dark ? "#29292e" : "#f6f7f8"; borderWidth: option.on ? 1 : 0; borderColor: "#00aeec" }
                    Plate { visible: option.share > 0; width: Math.max(12, parent.width * option.share); height: 50; radius: 6; plain: true; color: option.on ? "#3300aeec" : Theme.dark ? "#36363b" : "#e3e5e7" }
                    Picture { visible: !!option.modelData.img_url; x: 8; y: 7; width: 36; height: 36; radius: 4; plain: true; address: option.modelData.img_url ?? "" }
                    Label { x: option.modelData.img_url ? 54 : 16; width: parent.width - x - 90; height: 50; elide: Text.ElideRight; text: option.modelData.opt_desc; px: 14; color: option.on ? "#00aeec" : Theme.text1 }
                    Label { visible: dialog.over; anchors { right: parent.right; rightMargin: 16 } height: 50; text: Math.round(option.share * 100) + "%"; px: 13; color: Theme.text2 }
                    Rectangle { visible: !dialog.over; x: parent.width - 38; y: 14; width: 22; height: 22; radius: 11; antialiasing: true; color: option.on ? "#00aeec" : "transparent"; border { width: option.on ? 0 : 1; color: Theme.text3 } Icon { visible: option.on; anchors.centerIn: parent; size: 14; name: "check"; color: "white" } }
                    HoverHandler { enabled: !dialog.over; cursorShape: Qt.PointingHandCursor }
                    Tap { enabled: !dialog.over; onTapped: dialog.toggle(option.modelData.opt_idx) }
                }
            }
        }
    }
    function amount(n) { return Words.amount(n ?? 0) }
    Item {
        objectName: "voteFire"
        visible: !!dialog.info
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 58; width: 136; height: 44
        Plate { anchors.fill: parent; radius: 6; plain: true; color: dialog.chosen.length && !dialog.over ? "#00aeec" : Theme.dark ? "#333338" : "#e3e5e7" }
        Label { anchors.centerIn: parent; text: dialog.mine.length ? "已投票" : dialog.over ? "已结束" : "投票"; px: 15; color: dialog.chosen.length && !dialog.over ? "white" : Theme.text3 }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: dialog.fire() }
    }
}
