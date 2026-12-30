import QtQuick
import BiliSpace
import BiliSpace.Core

// 发动态时附带的东西：投票、视频和直播预约、转发抽奖。
// 点确定就先在 B站建好，拿到编号以后挂在动态上；限制和说法照网页
Modal {
    id: dialog
    // vote video live lottery
    property string kind: "vote"
    property var done: null
    property bool busy: false
    property string trouble: ""
    property var choices: ["", ""]
    property int count: 1
    property real hours: 24
    property int stype: 0
    property bool follow: false
    property bool agreed: false
    property int most: 100
    property string spent: ""
    // 每一奖：几个人、奖品、要不要邮寄
    property var prizes: [{ count: "", desc: "", post: false }]
    readonly property bool votes: kind === "vote"
    readonly property bool draws: kind === "lottery"
    signal say(string text)
    signal web(string url)
    boxWidth: 480; boxHeight: Math.min(form.height + 160, dialog.height > 0 ? dialog.height - 40 : 640)
    function ask(kind_, then) {
        kind = kind_; done = then; busy = false; trouble = ""; choices = ["", ""]; count = 1; hours = 24; stype = 0; follow = false; most = 100; spent = ""
        prizes = [{ count: "", desc: "", post: false }]
        topicLine.text = ""; aboutLine.text = ""
        open = true
        if (!draws) topicLine.forceActiveFocus()
        if (!draws) return
        Account.get("/x/community/lottery/prize_count_limit", {}, (data, error) => { const one = Array.from(data?.items ?? []).find(i => (i.business_type ?? i.type) === 1), n = one?.max_count ?? one?.limit ?? 0; if (n > 0) most = n })
        Account.get("/lottery_svr/v1/lottery_svr/query_lottery_times", { business_type: 1 }, (data, error) => { if (!error && data?.max_times) spent = "已用 " + (data.lottery_times ?? 0) + "/" + data.max_times + " 次" })
    }
    function edit(at, more) { prizes = prizes.map((p, i) => i === at ? Object.assign({}, p, more) : p) }
    function put(at, text) { const next = choices.slice(); next[at] = text; choices = next }
    readonly property var when: { open; return new Date(Date.now() + hours * 3600000) }
    function told() { const t = when, two = n => String(n).padStart(2, "0"); return (t.getMonth() + 1) + "月" + t.getDate() + "日 " + two(t.getHours()) + ":" + two(t.getMinutes()) }
    function wrong() {
        if (!draws && !topicLine.text.trim()) return "请填写标题"
        if (votes) { const at = choices.findIndex(c => !c.trim()); if (at >= 0) return "请填写选项" + (at + 1) + "的内容" }
        if (draws) {
            for (const p of prizes) {
                const n = Number(p.count)
                if (!(n >= 1 && n <= most && Math.floor(n) === n)) return "请填写正确的获奖人数，最少1人，最多" + most + "人"
                if (!p.desc.trim()) return "请填写奖品描述"
            }
            if (!agreed) return "请先勾选下方协议"
        }
        return ""
    }
    function fire() {
        if (busy) return
        trouble = wrong()
        if (trouble) return
        busy = true
        const title = topicLine.text.trim(), at = Math.floor((Date.now() + hours * 3600000) / 1000)
        const over = (id, error, text) => { busy = false; if (error || !id) { trouble = error || "没有成功，再试一次"; return } open = false; done?.({ kind: kind, id: String(id), title: text }) }
        if (votes) return Account.postJson("/x/vote/create", { vote_info: { title: title, desc: aboutLine.text.trim(), type: 0, choice_cnt: Math.min(count, choices.length), duration: Math.floor(hours * 3600), options: choices.map(c => ({ opt_desc: c.trim(), img_url: "" })), only_fans_level: 0, vote_publisher: Number(Account.me.mid), release_scene: "dynamic" } }, (data, error) => over(data?.vote_id, error, title))
        if (draws) {
            const form = { feed_limit: follow ? 1 : 0, lottery_time: at, business_type: 1, need_post: 0, at_num: 0 }, names = ["first", "second", "third"]
            prizes.forEach((p, i) => { form[names[i] + "_prize"] = Number(p.count); form[names[i] + "_prize_cmt"] = p.desc.trim(); if (p.post) form.need_post += Math.pow(2, i) })
            return Account.post("/lottery_svr/v1/lottery_svr/create_lottery", form, (data, error) => over(data?.lottery_id, error, "互动抽奖"))
        }
        const live = kind === "live", ask = { type: live ? 2 : 1, title: title, stime: "", sub_type: stype, from: 1 }
        ask[live ? "live_plan_start_time" : "reserve_callback_time"] = at
        Account.post("/x/new-reserve/up/reserve/create", ask, (data, error) => over(data?.sid, error, title))
    }
    component Row_: Item {
        id: line
        property string label
        property alias text: input.text
        property alias name: input.name
        property alias hint: input.hint
        property alias most: input.maximumLength
        property real spare: 0
        signal edited(string text)
        function forceActiveFocus() { input.forceActiveFocus() }
        width: parent.width; height: 36
        Label { visible: !!line.label; height: 36; text: line.label; px: 13; color: Theme.text2 }
        Plate { x: line.label ? 78 : 0; width: parent.width - x - line.spare; height: 36; radius: 8; plain: true; color: Theme.dark ? "#29292e" : "#f1f2f3" }
        TextLine { id: input; x: (line.label ? 78 : 0) + 12; width: parent.width - x - 12 - line.spare; height: 36; px: 13.5; color: Theme.text1; hintColor: Theme.text3; onEdited: { dialog.trouble = ""; line.edited(text) } }
    }
    component Pick: Row {
        id: pick
        property string label
        property var options: []
        property var value
        property string tag
        signal picked(var value)
        spacing: 8
        Label { width: 70; height: 32; text: pick.label; px: 13; color: Theme.text2 }
        Repeater {
            model: pick.options
            Item {
                id: one
                required property var modelData
                readonly property bool on: pick.value === modelData[1]
                objectName: pick.tag + "-" + modelData[1]
                width: said.implicitWidth + 22; height: 32
                Plate { anchors.fill: parent; radius: 8; plain: true; color: one.on ? Theme.dark ? "#2900aeec" : "#1f00aeec" : Theme.dark ? "#29292e" : "#f1f2f3" }
                Label { id: said; anchors.centerIn: parent; text: one.modelData[0]; px: 13; color: one.on ? "#00aeec" : Theme.text1 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: pick.picked(one.modelData[1]) }
            }
        }
    }
    component Word: Label { id: word; signal clicked; height: 28; px: 13; color: over.hovered ? "#40c5f1" : "#00aeec"; HoverHandler { id: over; cursorShape: Qt.PointingHandCursor } Tap { onTapped: word.clicked() } }

    Label { x: 28; y: 26; height: 24; text: ({ vote: "发起投票", video: "视频预约", live: "直播预约", lottery: "转发抽奖" })[dialog.kind]; px: 16; bold: true; color: Theme.text1 }
    Label { visible: dialog.draws; anchors { right: parent.right; rightMargin: 28 } y: 28; height: 20; text: dialog.spent; px: 12; color: Theme.text3 }
    Smooth {
        y: 62; width: parent.width; height: parent.height - 62 - 86
        contentHeight: form.height + 4
        Column {
            id: form
            x: 28; width: parent.width - 56; spacing: 10
            Row_ { id: topicLine; visible: !dialog.draws; name: "addTitle"; label: "标题"; most: dialog.votes ? 32 : 14; hint: dialog.votes ? "想问什么" : dialog.kind === "live" ? "播什么" : "要发什么视频" }
            Row_ { id: aboutLine; visible: dialog.votes; name: "addAbout"; label: "说明"; most: 100; hint: "选填" }
            Repeater {
                model: dialog.votes ? dialog.choices.length : 0
                Row_ {
                    id: choice
                    required property int index
                    name: "addChoice-" + index; label: "选项" + (index + 1); most: 20; spare: dialog.choices.length > 2 ? 34 : 0
                    Component.onCompleted: text = dialog.choices[index]
                    onEdited: text => dialog.put(index, text)
                    Icon { visible: dialog.choices.length > 2; x: parent.width - 24; y: 10; size: 16; name: "close"; color: Theme.text3; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: { const at = choice.index; const next = dialog.choices.filter((c, i) => i !== at); dialog.choices = []; dialog.choices = next; dialog.count = Math.min(dialog.count, next.length) } } }
                }
            }
            Word { visible: dialog.votes && dialog.choices.length < 20; objectName: "addMore"; text: "＋ 添加选项"; onClicked: { const next = dialog.choices.concat([""]); dialog.choices = []; dialog.choices = next } }
            Row {
                visible: dialog.votes; spacing: 8
                Label { width: 70; height: 32; text: "可以选"; px: 13; color: Theme.text2 }
                Select { objectName: "addCount"; anchors.verticalCenter: parent.verticalCenter; name: "可以选"; options: dialog.choices.map((c, i) => [i + 1, i ? "最多选" + (i + 1) + "项" : "单选"]); value: dialog.count; onPicked: v => dialog.count = v }
            }
            Pick { visible: dialog.kind === "live"; tag: "addWho"; label: "谁能看"; options: [["公开直播", 0], ["大航海专属", 1]]; value: dialog.stype; onPicked: v => dialog.stype = v }
            Pick { visible: dialog.draws; tag: "addFollow"; label: "参与条件"; options: [["不限制", false], ["关注我", true]]; value: dialog.follow; onPicked: v => dialog.follow = v }
            Repeater {
                model: dialog.draws ? dialog.prizes.length : 0
                Column {
                    id: prize
                    required property int index
                    width: form.width; spacing: 8
                    Item {
                        width: parent.width; height: 28
                        Label { height: 28; text: ["一", "二", "三"][prize.index] + "等奖"; px: 14; bold: true; color: Theme.text1 }
                        Word { visible: prize.index > 0 && prize.index === dialog.prizes.length - 1; anchors.right: parent.right; text: "删除"; onClicked: { const next = dialog.prizes.slice(0, -1); dialog.prizes = next } }
                    }
                    Row_ { name: "prizeWhat-" + prize.index; label: "奖品"; most: 40; hint: "奖品描述"; Component.onCompleted: text = dialog.prizes[prize.index]?.desc ?? ""; onEdited: text => dialog.edit(prize.index, { desc: text }) }
                    Row_ { name: "prizeCount-" + prize.index; label: "人数"; most: 5; hint: "最多" + dialog.most + "人"; Component.onCompleted: text = dialog.prizes[prize.index]?.count ?? ""; onEdited: text => dialog.edit(prize.index, { count: text }) }
                    Pick { tag: "prizePost-" + prize.index; label: "发放"; options: [["不需邮寄", false], ["需邮寄", true]]; value: dialog.prizes[prize.index]?.post ?? false; onPicked: v => dialog.edit(prize.index, { post: v }) }
                }
            }
            Word { visible: dialog.draws && dialog.prizes.length < 3; objectName: "addPrize"; text: "＋ 添加奖项"; onClicked: dialog.prizes = dialog.prizes.concat([{ count: "", desc: "", post: false }]) }
            Pick { tag: "addWhen"; label: dialog.votes ? "截止" : dialog.draws ? "开奖" : "时间"; options: [["1小时后", 1], ["明天", 24], ["3天后", 72], ["7天后", 168], ["30天后", 720]]; value: [1, 24, 72, 168, 720].includes(dialog.hours) ? dialog.hours : null; onPicked: v => dialog.hours = v }
            Row {
                spacing: 8
                Item { width: 70; height: 28 }
                Label { height: 28; text: dialog.told(); px: 13; color: Theme.text2 }
                Word { objectName: "addLess"; text: "早1小时"; onClicked: dialog.hours = Math.max(1, dialog.hours - 1) }
                Word { objectName: "addLater"; text: "晚1小时"; onClicked: dialog.hours = Math.min(2160, dialog.hours + 1) }
            }
            Row {
                visible: dialog.draws; spacing: 8
                CheckMark { objectName: "addAgree"; y: 5; on: dialog.agreed; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: dialog.agreed = !dialog.agreed } }
                Label { height: 28; text: "我已阅读并同意"; px: 13; color: Theme.text2 }
                Word { text: "《动态抽奖服务协议》"; onClicked: dialog.web("https://www.bilibili.com/blackboard/help.html#/?qid=402&pid=398") }
            }
            Label { visible: dialog.draws; width: parent.width; wrapMode: Text.Wrap; text: "转发本条动态可参与。到时间自动开奖，并私信通知中奖的人"; px: 12; line: 18; color: Theme.text3 }
        }
    }
    Label { objectName: "addTrouble"; x: 28; anchors { bottom: parent.bottom; bottomMargin: 26 } width: parent.width - 270; height: 20; elide: Text.ElideRight; text: dialog.trouble; px: 12.5; color: "#f0525a" }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { objectName: "addNo"; height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "addYes"; width: 100; height: 32; opacity: dialog.busy ? .5 : 1; text: dialog.busy ? "请稍候…" : "确定"; onClicked: dialog.fire() }
    }
}
