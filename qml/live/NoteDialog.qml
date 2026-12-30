import QtQuick
import BiliSpace
import BiliSpace.Core

// 发醒目留言：选档位、写内容。价钱、时长、字数都是 B站给的；真的付钱之前再确认一次
Modal {
    id: dialog
    property var room
    property var tiers: []
    property int at: 0
    property int goods: 12
    property string hint
    property bool busy: false
    property string note
    readonly property var tier: tiers[at] ?? null
    readonly property int most: tier?.limit || 40
    boxWidth: 440; boxHeight: 336 + rows.height; round: 12
    function ask() {
        if (!Account.signedIn) return room.desk.login()
        note = ""; busy = false; words.text = ""
        const now = room.turn
        Account.get("/av/v1/SuperChat/config", { room_id: room.real_, parent_area_id: room.info.parent_area_id ?? 0, area_id: room.info.area_id ?? 0, ruid: String(room.info.uid) }, (data, error) => {
            if (now !== room.turn) return
            const list = Array.from(data?.price_configs ?? []).filter(p => p.price > 0)
            if (error || !list.length) return room.desk.say(error || "这个直播间没有开醒目留言")
            if (data.user_ban_info?.limited) return room.desk.say(data.user_ban_info.limited_tip || "现在不能发醒目留言")
            tiers = list.map(p => ({ id: p.id, level: p.level, price: p.price, second: p.second, limit: p.limit, color: p.background_color || "#EDF5FF", dark: p.background_bottom_color || "#2A60B2" }))
            goods = data.goods_id || 12; hint = data.placeholder || "说点什么吧，主播和大家都能看到"; at = 0
            open = true
            words.forceActiveFocus()
        })
    }
    function wake() { words.forceActiveFocus() }
    function long_(s) { return s >= 3600 ? s / 3600 + " 小时" : s >= 60 ? Math.round(s / 6) / 10 + " 分钟" : s + " 秒" }
    function fire() {
        const text = words.text.trim(), one = tier
        if (busy || !one) return
        if (!text) { note = "请输入留言内容"; return }
        note = ""
        room.desk.sure("发送醒目留言？", "一共 " + one.price * 10 + " 电池（" + one.price + " 元），置顶 " + long_(one.second) + "。发出去就退不回来了。", "发送", () => pay(text, one))
    }
    function pay(text, one) {
        busy = true
        Account.post("/xlive/revenue/v1/order/createOrder", {
            context_id: room.real_, context_type: 1, ruid: String(room.info.uid), goods_id: goods, goods_num: 1, pay_gold: one.price * 1000, platform: "pc",
            biz_extra: JSON.stringify({ msg: text, level: one.level, trans_key: "", biz_id: one.id, sc_image_id: 0 }),
            live_statistics: JSON.stringify({ pc_client: "pcWeb", jumpfrom: "-99998", room_category: "0", trackid: "-99998", official_channel: { program_room_id: "-99998", program_up_id: "-99998" } }),
            statistics: JSON.stringify({ platform: 5, pc_client: "pcWeb", appId: 100 })
        }, (data, error, code) => {
            busy = false
            if (code === 1300012) { note = "电池不够了，先去充值"; return }
            if (error) { note = error; return }
            if (data?.status === 12) { note = "支付失败"; return }
            open = false
            room.desk.say("醒目留言已发送")
            room.goods.purse()
        })
    }
    function state() { return { open: open, tiers: tiers.map(t => t.price), at: at, note: note, text: words.text } }
    Label { x: 24; y: 22; height: 24; text: "醒目留言"; px: 17; bold: true; color: Theme.text1 }
    Flow {
        id: rows
        x: 24; y: 60; width: parent.width - 48; spacing: 8
        Repeater {
            model: dialog.tiers
            Item {
                id: one
                required property var modelData
                required property int index
                readonly property bool on: dialog.at === index
                objectName: "tier-" + modelData.price
                width: (rows.width - 16) / 3; height: 52
                Rectangle { anchors.fill: parent; radius: 8; antialiasing: true; color: one.on ? Qt.alpha(one.modelData.dark, .16) : hot.hovered ? Theme.edge : Theme.bone; border { width: one.on ? 1.5 : 0; color: one.modelData.dark } Behavior on color { ColorAnimation { duration: 150 } } }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 7; height: 20; text: one.modelData.price * 10 + " 电池"; px: 14; bold: true; color: Theme.text1 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 28; height: 16; text: "置顶 " + dialog.long_(one.modelData.second); px: 11; color: Theme.text3 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { dialog.at = one.index; if (words.length > dialog.most) words.remove(dialog.most, words.length) } }
            }
        }
    }
    // 预览就是写字的地方：颜色和发出去一样
    Item {
        id: paper
        x: 24; y: rows.y + rows.height + 16; width: parent.width - 48; height: 148
        Plate { anchors.fill: parent; radius: 8; plain: true; color: dialog.tier?.dark ?? "#2a60b2" }
        Plate { width: parent.width; height: 46; topLeft: 8; topRight: 8; plain: true; color: dialog.tier?.color ?? "#edf5ff" }
        Picture { x: 10; y: 7; width: 32; height: 32; circle: true; address: Account.me.face ?? "" }
        Label { x: 50; y: 6; width: 220; height: 17; elide: Text.ElideRight; raw: true; text: Account.me.name ?? ""; px: 13; color: "#333333" }
        Label { x: 50; y: 24; height: 16; raw: true; text: "¥" + (dialog.tier?.price ?? 0); px: 12; bold: true; color: "#333333" }
        TextEdit {
            id: words
            objectName: "noteWords"
            x: 12; y: 56; width: parent.width - 24; height: 66
            wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; clip: true
            color: "white"; selectionColor: "#66ffffff"; selectedTextColor: "white"
            font { family: Theme.font; pixelSize: 14 }
            onTextChanged: { dialog.note = ""; if (/[\r\n]/.test(text)) text = text.replace(/[\r\n]+/g, " "); else if (length > dialog.most) remove(dialog.most, length) }
            Keys.onReturnPressed: dialog.fire()
            Label { visible: !words.text && !words.preeditText; width: parent.width; elide: Text.ElideRight; height: 20; raw: true; text: dialog.hint; px: 14; color: "#99ffffff" }
        }
        Label { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 6 } raw: true; text: words.length + "/" + dialog.most; px: 11; color: "#b3ffffff" }
    }
    Label { x: 24; y: paper.y + paper.height + 12; width: parent.width - 48; height: 18; elide: Text.ElideRight; text: dialog.note; px: 13; color: "#f25d6e" }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 } spacing: 10
        PillButton { visible: dialog.note.startsWith("电池不够"); height: 34; text: "去充值"; onClicked: { dialog.open = false; dialog.room.topUp() } }
        PillButton { height: 34; text: "取消"; onClicked: dialog.open = false }
        PillButton { objectName: "noteSend"; height: 34; primary: true; enabled: !dialog.busy; text: dialog.busy ? "正在发送…" : "发送"; onClicked: dialog.fire() }
    }
}
