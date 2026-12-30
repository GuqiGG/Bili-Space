import QtQuick
import BiliSpace
import BiliSpace.Core

// 画面下面的礼物栏，照直播网页：鼠标放上去变成浮起来的卡片、图动起来、底下冒出「投喂1个」，按它就送一个；
// 点礼物别的地方弹出一张卡，选好数量、写清楚一共多少电池，再按「投喂」
// 一电池是一百个金瓜子，一毛钱
Item {
    id: bar
    property var room
    property var gifts: []
    property var bag: []
    property real gold: -1
    property bool sending: false
    // 现在弹着哪一个：{ gift, bag }
    property var picked: null
    property int count: 1
    property bool wide: false
    property bool bagged: false
    height: 84
    readonly property int fit: Math.max(1, Math.floor((width - 20 - tail.width - 12) / 78))
    readonly property real cost: picked && !picked.bag ? picked.gift.price * count : 0
    function coins(v) { return v % 100 ? (v / 100).toFixed(1) : String(v / 100) }

    function load() {
        const now = room.turn
        gifts = []; bag = []; gold = -1; picked = null; wide = false
        Account.get("/xlive/web-room/v1/giftPanel/roomGiftList", { platform: "pc", room_id: room.real_, area_parent_id: room.info.parent_area_id ?? 0, area_id: room.info.area_id ?? 0 }, (data, error) => {
            if (now !== room.turn || error) return
            const all = {}
            for (const g of Array.from(data?.gift_config?.base_config?.list ?? []).concat(Array.from(data?.gift_config?.room_config ?? []))) all[g.id] = g
            gifts = Array.from(data?.gift_data?.room_gift_list?.gold_list ?? []).map(o => all[o.gift_id]).filter(g => g && g.coin_type === "gold" && g.price > 0 && !g.privilege_required).map(make)
            const faces = {}
            for (const id in all) faces[all[id].name] = all[id].img_basic
            room.giftFaces = faces
        })
        if (Account.signedIn) { purse(); sack() }
    }
    function make(g) { return { id: g.id, name: g.name, price: g.price, image: g.img_basic, moving: g.webp || g.gif || g.img_basic, desc: g.desc || "", mark: g.corner_mark || "", most: g.max_send_limit || 5000, counts: Array.from(g.count_map ?? []).filter(c => c.num > 0).map(c => ({ num: c.num, text: c.text || String(c.num) })) } }
    function purse() { Account.get("/xlive/revenue/v1/wallet/myWallet", { need_bp: 1, need_metal: 1, platform: "pc" }, (data, error) => { if (!error && data) gold = Number(data.gold) || 0 }) }
    function sack() { const now = room.turn; Account.get("/xlive/web-room/v1/gift/bag_list", { t: Date.now(), room_id: room.real_ }, (data, error) => { if (now === room.turn && !error) bag = Array.from(data?.list ?? []).filter(b => b.gift_num > 0).map(b => { const g = gifts.find(g => g.id === b.gift_id); return { bag: b.bag_id, left: b.gift_num, mark: b.corner_mark || "", gift: { id: b.gift_id, name: b.gift_name, price: 0, image: b.img || g?.image || room.giftFaces[b.gift_name] || "", moving: g?.moving || b.img || "", desc: g?.desc ?? "", counts: [], most: b.gift_num } } }) }) }
    function calm() { picked = null; wide = false }
    // 直接送一个
    function feed(one) { if (!Account.signedIn) return room.desk.login(); picked = one; count = 1; send() }
    function pick(one) { if (!Account.signedIn) return room.desk.login(); if (picked && picked.gift.id === one.gift.id && picked.bag === one.bag) { picked = null; return } picked = one; count = 1 }
    function send() {
        if (!picked || sending) return
        // 数目大的再问一次，手滑不至于
        if (cost >= 100000) return room.desk.sure("投喂「" + picked.gift.name + "」x" + count + "？", "一共 " + coins(cost) + " 电池（" + (cost / 1000) + " 元），送出去就退不回来了。", "投喂", give)
        give()
    }
    function give() {
        const one = picked, n = count, uid = String(room.info.uid)
        if (!one) return
        sending = true
        // 照网页的样子：参数全在网址上，带签名；receive_users 里的 uid 必须是数字，写成字符串它会回「服务器错误」
        Account.postSigned("/xlive/revenue/v2/gift/" + (one.bag ? "sendBagMultiUser" : "sendGoldMultiUser"), {
            uid: String(Account.me.mid), gift_id: one.gift.id, ruid: uid, send_ruid: 0, gift_num: n, coin_type: "gold", bag_id: one.bag || 0, platform: "pc", biz_code: "Live", biz_id: room.real_, storm_beat_id: 0, metadata: "", price: one.gift.price,
            receive_users: "[{\"uid\":" + uid + "}]",
            live_statistics: JSON.stringify({ pc_client: "pcWeb", jumpfrom: "-99998", room_category: "0", source_event: 0, official_channel: { program_room_id: "-99998", program_up_id: "-99998" } }),
            statistics: JSON.stringify({ platform: 5, pc_client: "pcWeb", appId: 100 }), web_location: "444.8"
        }, {}, (data, error, code) => {
            sending = false
            if (error) return room.desk.say(error)
            room.desk.say("已投喂 " + one.gift.name + " x" + n)
            picked = null
            if (one.bag) sack(); else purse()
        })
    }

    component Gift: Item {
        id: gift
        property var one
        property string tag: "gift"
        width: 78; height: 84
        objectName: tag + "-" + one.gift.id
        z: hot.hovered ? 1 : 0
        readonly property bool on: bar.picked?.gift.id === one.gift.id && bar.picked?.bag === one.bag
        Item {
            anchors.fill: parent
            opacity: hot.hovered || gift.on ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 100; easing.type: Easing.OutQuad } }
            Shade { corner: 4; blur: 20; offset: Qt.vector2d(0, 4); color: "#29000000" }
            Rectangle { anchors.fill: parent; radius: 4; color: Theme.dark ? "#2f3238" : "#ffffff" }
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            y: hot.hovered ? 2 : 8; width: 40; height: 40
            scale: hot.hovered && !Theme.still ? 1.08 : 1
            Behavior on y { NumberAnimation { duration: Theme.still ? 1 : 120; easing: Curves.ease } }
            Behavior on scale { NumberAnimation { duration: 150; easing: Curves.ease } }
            Picture { anchors.fill: parent; plain: true; fade: 0; address: gift.one.gift.image; visible: !live.item || live.item.status !== Image.Ready }
            // 停着的时候放会动的那张
            Loader { id: live; anchors.fill: parent; active: hot.hovered && !Theme.still && !!gift.one.gift.moving && gift.one.gift.moving !== gift.one.gift.image; sourceComponent: Film { address: gift.one.gift.moving; fillMode: Image.PreserveAspectFit; playing: true } }
        }
        Label { y: 49; width: parent.width - 6; x: 3; height: 17; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: true; text: gift.one.gift.name; px: 12; color: Theme.text1; opacity: hot.hovered ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 80 } } }
        Label { y: hot.hovered ? 43 : 67; width: parent.width; height: 12; horizontalAlignment: Text.AlignHCenter; raw: true; text: gift.one.bag ? "x" + gift.one.left : bar.coins(gift.one.gift.price) + "电池"; px: 9.5; color: Theme.text3; Behavior on y { NumberAnimation { duration: Theme.still ? 1 : 120; easing: Curves.ease } } }
        Rectangle { visible: !!gift.one.mark; x: 2; y: 1; width: badge.implicitWidth + 8; height: 14; radius: 2; color: "#fb7299"; Label { id: badge; anchors.centerIn: parent; raw: true; text: gift.one.mark ?? ""; px: 9; color: "white" } }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: bar.pick(gift.one) }
        Item {
            objectName: gift.tag + "Feed-" + gift.one.gift.id
            y: 58 + (hot.hovered ? 0 : 8); width: 78; height: 26; clip: true
            opacity: hot.hovered ? 1 : 0; visible: opacity > 0
            Behavior on y { NumberAnimation { duration: Theme.still ? 1 : 120; easing: Curves.ease } }
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 100 } }
            Rectangle { y: -4; width: 78; height: 30; radius: 4; antialiasing: true; color: tapped.pressed ? "#e65382" : over.hovered ? "#ff85ad" : Theme.dark ? "#d44e7d" : "#ff6699"; Behavior on color { ColorAnimation { duration: 120 } } }
            Label { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: "投喂1个"; px: 13; color: "white" }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            Tap { id: tapped; onTapped: bar.feed(gift.one) }
        }
    }
    Row { anchors { right: tail.left; rightMargin: 4 } Repeater { model: bar.gifts.slice(0, bar.fit); Gift { required property var modelData; one: ({ gift: modelData, bag: 0, mark: modelData.mark }) } } }
    Label { visible: !bar.gifts.length; x: 20; height: parent.height; text: "正在取礼物…"; px: 13; color: Theme.text3 }
    Row {
        id: tail
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 8
        Item {
            objectName: "giftMore"
            anchors.verticalCenter: parent.verticalCenter; width: 24; height: 64
            readonly property bool on: bar.wide && !bar.bagged
            Rectangle { anchors.fill: parent; radius: 4; color: wider.hovered ? Theme.edge : Theme.bone; Behavior on color { ColorAnimation { duration: 150 } } }
            Icon { anchors.centerIn: parent; size: 11; name: "chevron"; color: wider.hovered ? "#ff6699" : Theme.text3; rotation: parent.on ? 0 : 180; Behavior on rotation { NumberAnimation { duration: Theme.still ? 1 : 250; easing: Curves.ease } } }
            Hint { text: "全部礼物"; shown: wider.hovered && !parent.on }
            HoverHandler { id: wider; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: { if (bar.wide && !bar.bagged) bar.wide = false; else { bar.bagged = false; bar.wide = true } } }
        }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 50; color: Theme.edge }
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 8
            component Side: Item {
                id: side
                property string text
                property string icon
                property color hue: "#ff6699"
                property bool on: false
                signal clicked
                width: 80; height: 26
                scale: press.pressed ? .95 : 1
                Behavior on scale { NumberAnimation { duration: 120 } }
                Rectangle { anchors.fill: parent; radius: 12; antialiasing: true; color: side.on ? Qt.alpha("#ff6699", .18) : Qt.alpha(Theme.text3, over.hovered ? .22 : .1); Behavior on color { ColorAnimation { duration: 200 } } }
                Icon { x: 9; anchors.verticalCenter: parent.verticalCenter; size: 16; name: side.icon; color: side.hue; rotation: over.hovered && !Theme.still ? -10 : 0; Behavior on rotation { NumberAnimation { duration: 200; easing: Curves.ease } } }
                Label { x: 29; width: 48; height: 26; elide: Text.ElideRight; text: side.text; px: 12; color: side.on ? "#ff6699" : Theme.text1 }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                Tap { id: press; onTapped: side.clicked() }
                Hint { text: side.objectName === "giftPurse" ? "电池，点一下去充值" : ""; shown: over.hovered }
            }
            Side { objectName: "giftPurse"; icon: "bolt"; hue: "#ffb027"; text: bar.gold >= 0 ? bar.coins(bar.gold) : "充值"; onClicked: bar.room.topUp() }
            Side { objectName: "giftBag"; icon: "parcel"; text: "包裹" + (bar.bag.length ? " " + bar.bag.length : ""); on: bar.wide && bar.bagged; onClicked: { if (!Account.signedIn) return bar.room.desk.login(); if (bar.wide && bar.bagged) bar.wide = false; else { bar.bagged = true; bar.wide = true; bar.sack() } } }
        }
    }
    // ---- 全部礼物、包裹
    Item {
        id: shelf
        opacity: bar.wide ? 1 : 0; visible: opacity > 0; scale: bar.wide || Theme.still ? 1 : .5; transformOrigin: Item.BottomRight
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
        readonly property var list: bar.bagged ? bar.bag : bar.gifts.map(g => ({ gift: g, bag: 0, mark: g.mark }))
        width: Math.min(bar.width, 660); height: 300
        x: bar.width - width; y: -height - 8; z: 2
        Shade { corner: 10; blur: 30; offset: Qt.vector2d(0, 8); color: "#60000000" }
        Plate { anchors.fill: parent; radius: 10; plain: true; color: Theme.panel }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
        Smooth { x: 8; y: 8; width: parent.width - 16; height: parent.height - 16; contentHeight: grid.height; Grid { id: grid; columns: Math.floor((shelf.width - 16) / 80); spacing: 2; Repeater { model: shelf.visible ? shelf.list : []; Gift { required property var modelData; tag: bar.bagged ? "bag" : "all"; one: modelData } } } }
        Label { visible: !shelf.list.length; anchors.centerIn: parent; text: "包裹里还没有礼物"; px: 13; color: Theme.text3 }
    }
    // ---- 选好的那个：多少个、一共多少
    Item {
        id: card
        opacity: bar.picked ? 1 : 0; visible: opacity > 0; scale: bar.picked || Theme.still ? 1 : .5; transformOrigin: Item.BottomLeft
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
        // 收起来的时候内容先留着，不然缩回去那一下是空的
        property var kept: null
        readonly property var one: bar.picked?.gift ?? kept
        Connections { target: bar; function onPickedChanged() { if (bar.picked) card.kept = bar.picked.gift } }
        readonly property var counts: { const c = one?.counts ?? []; return c.length ? c : [1, 10, 66, 99].filter(n => n <= (one?.most ?? 1)).map(n => ({ num: n, text: String(n) })) }
        width: 330; height: body.height + 28
        x: bar.wide ? Math.max(0, shelf.x - width - 8) : 0; y: -height - 8; z: 3
        Shade { corner: 12; blur: 30; offset: Qt.vector2d(0, 8); color: "#60000000" }
        Plate { anchors.fill: parent; radius: 12; plain: true; color: Theme.panel }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => { bar.count = Math.max(1, Math.min(card.one?.most ?? 1, bar.count + (wheel.angleDelta.y > 0 ? 1 : -1))); wheel.accepted = true } }
        Column {
            id: body
            x: 16; y: 14; width: parent.width - 32; spacing: 10
            Row {
                spacing: 12
                Picture { width: 64; height: 64; plain: true; full: true; address: card.one?.image ?? "" }
                Column { width: card.width - 108; spacing: 2; Label { width: parent.width; elide: Text.ElideRight; height: 22; raw: true; text: card.one?.name ?? ""; px: 15; bold: true; color: Theme.text1 } Label { width: parent.width; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: card.one?.desc ?? ""; px: 12; line: 18; color: Theme.text3 } }
            }
            Flow {
                width: parent.width; spacing: 6
                Repeater { model: card.counts; Rectangle { id: many; required property var modelData; objectName: "giftCount-" + modelData.num; width: say.implicitWidth + 20; height: 26; radius: 6; color: bar.count === modelData.num ? Qt.alpha("#fb7299", .2) : over_.hovered ? Theme.edge : Theme.field; Behavior on color { ColorAnimation { duration: 150 } } Label { id: say; anchors.centerIn: parent; raw: true; text: many.modelData.text; px: 12; color: bar.count === many.modelData.num ? "#fb7299" : Theme.text2 } HoverHandler { id: over_; cursorShape: Qt.PointingHandCursor } Tap { onTapped: bar.count = many.modelData.num } } }
            }
            Row {
                spacing: 10; height: 34
                Rectangle {
                    width: 92; height: 34; radius: 8; color: Theme.field
                    TextInput { id: typed; objectName: "giftNumber"; anchors.fill: parent; anchors.margins: 8; horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter; color: Theme.text1; font { family: Theme.font; pixelSize: 14 } validator: IntValidator { bottom: 1; top: 5000 } selectByMouse: true; text: bar.count; onTextEdited: { const n = parseInt(text); if (n > 0) bar.count = Math.min(card.one?.most ?? 1, n) } onAccepted: bar.send() }
                    Connections { target: bar; function onCountChanged() { if (typed.text !== String(bar.count)) typed.text = bar.count } }
                }
                Label { width: 108; height: 34; text: bar.picked?.bag ? "还有 " + bar.picked.left + " 个" : "共 " + bar.coins(bar.cost) + " 电池"; px: 13; color: Theme.text2 }
                PillButton { objectName: "giftSend"; anchors.verticalCenter: parent.verticalCenter; primary: true; enabled: !bar.sending; text: bar.sending ? "正在送…" : "投喂"; onClicked: bar.send() }
            }
            Label { visible: bar.gold >= 0 && bar.cost > bar.gold; text: "电池不够了，先去充值"; px: 12; color: "#f25d6e"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: bar.room.topUp() } }
        }
        Icon { anchors { right: parent.right; rightMargin: 12 } y: 12; size: 12; name: "close"; color: Theme.text3; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: bar.picked = null } }
    }
    function state() { return { gifts: gifts.length, first: gifts[0]?.name ?? "", bag: bag.map(b => b.gift.name + b.left), gold: gold, picked: picked?.gift.name ?? "", count: count, cost: cost, wide: wide } }
}
