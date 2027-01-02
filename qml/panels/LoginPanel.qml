import QtQuick
import BiliSpace
import BiliSpace.Core

// 登录：扫码、密码、短信三种。密码和短信要先过一次安全验证，那一步在 VerifyBox 里
PopCard {
    id: panel
    readonly property string stage: Account.stage
    readonly property bool covered: stage === "scanned" || stage === "expired" || stage === "error"
    // 0 扫码 1 密码 2 短信
    property int way: 0
    property bool checking: false
    property bool busy: false
    property bool peeking: false
    property bool picking: false
    property string note
    property string said
    property var region: ["86", "中国大陆"]
    property var regions: []
    // 还要等几秒才能重新发送
    property int wait: 0
    property bool sent: false
    property var next: null
    property string token
    readonly property bool phoneFine: region[0] !== "86" ? !!phone.text : /^1[3-9]\d{9}$/.test(phone.text)
    // B站的手机验证有两种页面：手机版刚好放进小卡片，电脑版很宽，卡片要跟着放大
    property bool roomy: false
    // 正在用哪家登录：wechat qq weibo
    property string other
    // 从这里到窗口右下角有多大。不能看 parent：它是跟着这个框走的外壳，两边互相量会越缩越小，缩没了
    property size space: Qt.size(1028, 684)
    width: checking && roomy ? Math.min(980, space.width - 48) : checking ? 392 : 360
    height: checking && roomy ? Math.min(660, space.height - 24) : checking ? 540 : 392
    corner: 24
    color: Theme.bg
    enterMs: 420
    fadeAt: .4
    leaveMs: 160
    originX: width - 60
    originY: 0
    Behavior on width { enabled: panel.visible && !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }
    Behavior on height { enabled: panel.visible && !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }

    function begin(adding) { reset(); way = 0; open = true; Account.startLogin(adding === true); close.forceActiveFocus() }
    function reset() {
        box.stop(); checking = busy = peeking = picking = sent = false
        note = said = token = other = ""; wait = 0; next = null
        secret.text = ""; code.text = ""
    }
    function go(to) {
        if (to === way || checking || busy) return
        const kind = to ? "form" : ""
        // 密码和短信之间来回切，发过的验证码还能用
        if (!to || !way) { Account.startLogin(Account.adding, kind); sent = false; wait = 0; code.text = "" }
        way = to
        note = ""
        picking = false
        if (to === 1) (name.text ? secret : name).forceActiveFocus()
        if (to === 2) { phone.forceActiveFocus(); if (!regions.length) Account.countries((data, error) => { if (!error && data?.list) regions = Array.from(data.list).map(r => [String(r.country_code), r.cname]) }) }
    }
    function fail(text) { busy = false; checking = false; note = text }
    // 先验证，过了再做 then
    function verify(then) {
        note = ""; said = ""; busy = true; picking = false
        Account.captcha((data, error) => {
            if (error) return fail(error)
            next = then
            token = data.token
            roomy = false
            other = ""
            checking = true
            box.ask(data, Theme.bg)
        })
    }
    function answered(data, error) {
        if (error) return fail(error)
        // 密码没错，但 B站还要看一次手机
        if (data?.url) { other = ""; said = data.said || ""; roomy = /\/pc\//.test(data.url); checking = true; box.visit(data.url, Theme.bg) }
    }
    // 微信、QQ、微博：打开的是 B站登录页跳过去的那一页，扫码和确认都由用户自己来
    function third(kind) {
        if (busy || checking) return
        if (!way) go(1)
        note = said = ""; picking = false; other = kind
        roomy = checking = true
        box.third(kind, Theme.bg)
    }
    component Others: Row {
        spacing: 11
        Tail { text: "其他方式登录" }
        Repeater { model: [["wechat", "微信"], ["qq", "QQ"], ["weibo", "微博"], ["google", "Google"], ["facebook", "Facebook"]]; Link { required property var modelData; objectName: "loginBy-" + modelData[0]; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; onClicked: panel.third(modelData[0]) } }
    }
    function signIn() {
        if (busy) return
        if (!name.text) { note = "请输入账号"; return name.forceActiveFocus() }
        if (!secret.text) { note = "请输入密码"; return secret.forceActiveFocus() }
        verify(proof => Account.signIn(name.text, secret.text, proof, answered))
    }
    function send() {
        if (busy || wait) return
        if (!phoneFine) { note = phone.text ? "手机号格式不对" : "请输入手机号"; return phone.forceActiveFocus() }
        verify(proof => Account.sendCode(region[0], phone.text, proof, (data, error) => {
            if (error) return fail(error)
            busy = false
            sent = true
            wait = 60
            note = "验证码已发送，5分钟内有效"
            code.forceActiveFocus()
        }))
    }
    function signInByCode() {
        if (busy) return
        if (!phoneFine) { note = phone.text ? "手机号格式不对" : "请输入手机号"; return phone.forceActiveFocus() }
        if (!sent) { note = "请先获取短信验证码"; return }
        if (code.text.length !== 6) { note = "请输入验证码"; return code.forceActiveFocus() }
        note = ""
        busy = true
        Account.signInByCode(region[0], phone.text, code.text, answered)
    }
    function leave() { if (checking) { box.stop(); fail("") } else if (picking) picking = false; else open = false }

    onOpenChanged: if (!open) { Account.stopLogin(); reset() }
    // 登录成功以后账号那边会自己收尾
    onStageChanged: if (open && !stage) open = false; else if (way && stage === "error") fail(Account.trouble)
    Keys.onEscapePressed: leave()
    Timer { interval: 1000; repeat: true; running: panel.wait > 0; onTriggered: panel.wait-- }

    component Field: Item {
        id: field
        default property alias inside: room.data
        property string caption
        property bool lit: false
        width: parent.width; height: 46
        Shade { corner: 15; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
        Plate { anchors.fill: parent; radius: 15; color: Theme.sheen(!field.lit ? Theme.field : Theme.dark ? Qt.lighter(Theme.field, 1.22) : Theme.panel); Behavior on color { ColorAnimation { duration: 180 } } }
        Label { x: 16; anchors.verticalCenter: parent.verticalCenter; text: field.caption; px: 13 }
        Item { id: room; anchors { fill: parent; leftMargin: 70; rightMargin: 14 } }
    }
    component Tail: Label { color: Theme.muted; px: 10.5; anchors.verticalCenter: parent?.verticalCenter }

    // ---- 上面三个标签，下面的短线跟着滑过去
    Item {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        width: row.width; height: 32
        opacity: panel.checking ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 160 } }
        Row {
            id: row
            spacing: 24
            Repeater {
                id: heads
                model: ["扫码登录", "密码登录", "短信登录"]
                Bounce {
                    id: head
                    required property string modelData
                    required property int index
                    readonly property bool on: index === panel.way
                    objectName: "loginWay-" + index
                    width: title.implicitWidth; height: 26
                    grow: 1.05
                    tip: modelData
                    onClicked: panel.go(index)
                    Label { id: title; anchors.centerIn: parent; text: head.modelData; px: 14.5; bold: head.on; color: head.on ? Theme.ink : head.hovered ? Theme.accent : Theme.muted; Behavior on color { ColorAnimation { duration: 160 } } }
                }
            }
        }
        Rectangle {
            readonly property Item on: heads.count ? heads.itemAt(panel.way) : null
            x: on ? on.x + (on.width - width) / 2 : 0
            y: 28
            width: 22; height: 3; radius: 1.5
            color: Theme.accent
            antialiasing: true
            Behavior on x { enabled: panel.visible && !Theme.still; NumberAnimation { duration: 420; easing: Theme.bounce ? Curves.spring : Curves.ease } }
        }
    }
    Bounce {
        id: close
        objectName: "loginClose"
        anchors { right: parent.right; rightMargin: 12 }
        y: 12
        width: 30; height: 30
        grow: 1.03
        tip: "关闭"
        onClicked: panel.open = false
        Icon { anchors.centerIn: parent; name: "close"; size: 18; color: parent.hovered ? Theme.accent : Theme.muted }
    }

    // ---- 三页排成一行，换的时候整行滑过去
    Item {
        id: stand
        y: 72
        width: parent.width; height: parent.height - y
        clip: true
        opacity: panel.checking ? 0 : 1
        visible: opacity > 0
        enabled: !panel.checking
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 160 } }
        Item {
            id: rail
            width: 360; height: parent.height
            x: -panel.way * 360
            Behavior on x { enabled: panel.visible && !Theme.still; NumberAnimation { duration: 380; easing: Curves.ease } }
            Item {
                id: codePage
                width: 360; height: parent.height
                enabled: panel.way === 0
                visible: rail.x > -359
            Item {
                id: board
                objectName: "loginCode"
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: 180; height: 180
                Shade { corner: 18; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
                // 二维码底色永远是白的，深色主题下也好扫
                Plate { anchors.fill: parent; radius: 18; color: panel.stage === "loading" ? Theme.field : "white"; Behavior on color { ColorAnimation { duration: 200 } } }
                Plate {
                    anchors { fill: parent; margins: 12 }
                    radius: 9
                    color: Theme.sheen(Theme.panel)
                    visible: panel.stage === "loading"
                    SequentialAnimation on opacity { running: panel.stage === "loading" && panel.visible && !Theme.still; loops: Animation.Infinite; NumberAnimation { from: .5; to: 1; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { from: 1; to: .5; duration: 700; easing.type: Easing.InOutSine } }
                }
                QrCode {
                    // 对齐到物理像素，不然缩放 125% 时整张图会偏半个像素发糊
                    readonly property point spot: { panel.x; panel.y; panel.k; return board.mapToItem(null, 0, 0) }
                    function snap(at) { return Math.round((at + 10) * Screen.devicePixelRatio) / Screen.devicePixelRatio - at }
                    x: snap(spot.x)
                    y: snap(spot.y)
                    width: 160; height: 160
                    text: Account.code
                    opacity: !Account.code ? 0 : panel.covered ? .08 : 1
                    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 220; easing: Curves.quick } }
                    Accessible.role: Accessible.Graphic
                    Accessible.name: "登录二维码"
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 14
                    opacity: panel.covered ? 1 : 0
                    scale: panel.covered ? 1 : .9
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200 } }
                    Behavior on scale { enabled: !Theme.still && Theme.bounce; NumberAnimation { duration: 650; easing: Curves.spring } }
                    Item {
                        visible: panel.stage === "scanned"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 46; height: 46
                        Rectangle { anchors.fill: parent; radius: 23; color: Theme.accent; antialiasing: true }
                        Icon { anchors.centerIn: parent; name: "check"; size: 26; color: "white" }
                    }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: panel.stage === "expired" ? "二维码过期了" : panel.stage === "error" ? "没有成功" : "扫到了"; color: "#25252a"; bold: true; px: 14 }
                    PillButton { objectName: "loginAgain"; visible: panel.stage !== "scanned"; anchors.horizontalCenter: parent.horizontalCenter; primary: true; text: "换一张"; onClicked: Account.startLogin(Account.adding) }
                }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 204
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: panel.stage === "scanned" ? "在手机上点一下确认\n就登录好了" : panel.stage === "error" ? Account.trouble : panel.stage === "loading" ? "正在取二维码…" : "打开手机上的哔哩哔哩\n用右上角的扫一扫扫它"
                color: Theme.ink
                px: 12
                line: 20
                Accessible.role: Accessible.AlertMessage
                Accessible.name: text
            }
                Others { visible: Qt.platform.os === "windows"; anchors.horizontalCenter: parent.horizontalCenter; y: stand.height - 60 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: stand.height - 34; text: Account.adding ? "登录新账号，当前账号保持不变" : "登录资料加密后只存在这台电脑上"; color: Theme.muted; px: 10 }
            }
            Item {
                x: 360
                width: 360; height: parent.height
                enabled: panel.way === 1
                visible: rail.x < -1 && rail.x > -719
                Column {
                    x: 28; y: 10
                    width: 304
                    spacing: 13
                    Field {
                        caption: "账号"
                        lit: name.editing
                        TextLine { id: name; name: "loginName"; anchors.fill: parent; px: 13; hint: "请输入账号"; maximumLength: 32; hints: Qt.ImhNoPredictiveText; onEdited: { if (/\s/.test(text)) text = text.replace(/\s+/g, ""); panel.note = "" } onAccepted: secret.forceActiveFocus(); onEscaped: panel.leave() }
                    }
                    Field {
                        caption: "密码"
                        lit: secret.editing
                        TextLine { id: secret; name: "loginSecret"; anchors { fill: parent; rightMargin: 104 } px: 13; hint: "请输入密码"; echo: panel.peeking ? TextInput.Normal : TextInput.Password; hints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText; onEdited: panel.note = ""; onAccepted: panel.signIn(); onEscaped: panel.leave() }
                        Bounce {
                            objectName: "loginPeek"
                            anchors { right: forgot.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            width: 26; height: 26
                            grow: 1.08
                            tip: panel.peeking ? "隐藏密码" : "显示密码"
                            onClicked: panel.peeking = !panel.peeking
                            Icon { id: eye; anchors.centerIn: parent; name: "eye"; size: 18; color: parent.hovered ? Theme.accent : Theme.muted }
                            Rectangle { anchors.centerIn: parent; width: panel.peeking ? 0 : 19; height: 1.5; radius: .75; rotation: -45; color: eye.color; antialiasing: true; Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 180; easing: Curves.ease } } }
                        }
                        Link { id: forgot; objectName: "loginForgot"; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "忘记密码？"; onClicked: App.openUrl("https://passport.bilibili.com/pc/passport/findPassword") }
                    }
                }
                Row {
                    x: 28; y: 164
                    spacing: 10
                    PillButton { objectName: "loginRegister"; width: 147; height: 38; text: "没有账号立即注册"; onClicked: panel.go(2) }
                    PillButton { objectName: "loginGo"; width: 147; height: 38; primary: true; enabled: !panel.busy && !!name.text && !!secret.text; text: panel.busy ? "正在登录…" : "登录"; onClicked: panel.signIn() }
                }
            }
            Item {
                x: 720
                width: 360; height: parent.height
                enabled: panel.way === 2
                visible: rail.x < -361
                Column {
                    x: 28; y: 10
                    width: 304
                    spacing: 13
                    Field {
                        lit: phone.editing
                        Bounce {
                            objectName: "loginRegion"
                            x: -58
                            width: area.implicitWidth + 16; height: parent.height
                            grow: 1.03
                            tip: "国家和地区：" + panel.region[1]
                            onClicked: panel.picking = !panel.picking
                            Label { id: area; anchors.verticalCenter: parent.verticalCenter; text: "+" + panel.region[0]; px: 13 }
                            Icon { anchors { left: area.right; leftMargin: 2; verticalCenter: parent.verticalCenter } name: "chevron"; size: 12; color: Theme.muted; rotation: panel.picking ? 180 : 0; Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } } }
                        }
                        TextLine { id: phone; name: "loginPhone"; anchors { fill: parent; rightMargin: 100 } px: 13; hint: "请输入手机号"; maximumLength: 20; hints: Qt.ImhDigitsOnly; onEdited: { if (/\D/.test(text)) text = text.replace(/\D+/g, ""); panel.note = "" } onAccepted: panel.send(); onEscaped: panel.leave() }
                        Link { objectName: "loginSend"; anchors { right: parent.right; verticalCenter: parent.verticalCenter } enabled: !panel.busy && !panel.wait && panel.phoneFine; text: panel.wait ? `重新发送(${panel.wait})` : panel.sent ? "重新发送" : "获取验证码"; onClicked: panel.send() }
                    }
                    Field {
                        caption: "验证码"
                        lit: code.editing
                        TextLine { id: code; name: "loginDigits"; anchors.fill: parent; px: 13; hint: "请输入验证码"; maximumLength: 6; hints: Qt.ImhDigitsOnly; onEdited: { if (/\D/.test(text)) text = text.replace(/\D+/g, ""); panel.note = "" } onAccepted: panel.signInByCode(); onEscaped: panel.leave() }
                    }
                }
                PillButton { objectName: "loginGoCode"; x: 28; y: 164; width: 304; height: 38; primary: true; enabled: !panel.busy && panel.phoneFine && code.text.length === 6; text: panel.busy ? "正在登录…" : "登录/注册"; onClicked: panel.signInByCode() }
            }
        }
        // 密码和短信两页共用的提示和说明，不跟着滑
        Item {
            y: 128
            width: parent.width; height: parent.height - y
            opacity: panel.way ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200 } }
            Label { objectName: "loginNote"; x: 32; width: 296; height: 18; elide: Text.ElideRight; text: panel.note; px: 11.5; color: panel.sent && panel.note.startsWith("验证码已") ? Theme.muted : "#f0525a"; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 96
                spacing: 7
                Tail { anchors.verticalCenter: undefined; anchors.horizontalCenter: parent.horizontalCenter; visible: panel.way === 2; text: "未注册过哔哩哔哩的手机号，我们将自动帮你注册账号" }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    Tail { text: "登录即代表你同意" }
                    Link { z1: .88; text: "用户协议"; onClicked: App.openUrl("https://www.bilibili.com/protocal/licence.html") }
                    Tail { text: "与" }
                    Link { z1: .88; text: "隐私政策"; onClicked: App.openUrl("https://www.bilibili.com/blackboard/privacy-pc.html") }
                }
                Others { visible: Qt.platform.os === "windows"; anchors.horizontalCenter: parent.horizontalCenter }
                Tail { anchors.verticalCenter: undefined; anchors.horizontalCenter: parent.horizontalCenter; text: Account.adding ? "登录新账号，当前账号保持不变" : "密码不保存，登录资料加密后只存在这台电脑上" }
            }
        }
        // 国家和地区
        MouseArea { anchors.fill: parent; visible: panel.picking; onClicked: panel.picking = false }
        Item {
            x: 28; y: 62
            width: 236; height: 222
            transformOrigin: Item.TopLeft
            opacity: panel.picking && panel.way === 2 ? 1 : 0
            scale: panel.picking ? 1 : .96
            visible: opacity > 0
            enabled: panel.picking
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 140 } }
            Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } }
            Shade { corner: 18; blur: 40; offset: Qt.vector2d(0, 14); color: "#55000000" }
            Plate { anchors.fill: parent; radius: 18; color: Theme.panel }
            MouseArea { anchors.fill: parent; onWheel: wheel => wheel.accepted = true }
            Label { anchors.centerIn: parent; visible: !panel.regions.length; text: "正在加载…"; px: 12; color: Theme.muted }
            ListView {
                id: countries
                objectName: "loginRegions"
                anchors { fill: parent; margins: 6 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: panel.regions
                Wheel { view: countries }
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool on: modelData[1] === panel.region[1]
                    objectName: "loginRegion-" + index
                    width: ListView.view.width; height: 32
                    Plate { anchors.fill: parent; radius: 12; color: over.hovered ? Qt.alpha(Theme.ink, .09) : "transparent" }
                    Label { anchors { left: parent.left; leftMargin: 10; right: dial.left; rightMargin: 6; verticalCenter: parent.verticalCenter } text: cell.modelData[1]; px: 12.5; elide: Text.ElideRight; color: cell.on ? Theme.accent : Theme.ink }
                    Label { id: dial; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: "+" + cell.modelData[0]; px: 12.5; color: cell.on ? Theme.accent : Theme.muted }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { panel.region = cell.modelData; panel.picking = false; phone.forceActiveFocus() } }
                }
            }
        }
    }

    // ---- 安全验证
    Item {
        anchors.fill: parent
        opacity: panel.checking ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200 } }
        Bounce {
            objectName: "loginBack"
            x: 12; y: 12
            width: 30; height: 30
            grow: 1.03
            tip: "返回"
            onClicked: panel.leave()
            Icon { anchors.centerIn: parent; name: "left"; size: 18; color: parent.hovered ? Theme.accent : Theme.muted }
        }
        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 16; text: ({ wechat: "微信登录", qq: "QQ 登录", weibo: "微博登录", google: "Google 登录", facebook: "Facebook 登录" })[panel.other] ?? "安全验证"; bold: true; px: 15 }
        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 42; width: parent.width - 60; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; visible: !!panel.said; text: panel.said; px: 11.5; color: Theme.muted }
        Label { anchors.centerIn: parent; visible: !box.shown; text: panel.other ? "正在打开…" : "正在打开验证…"; px: 12.5; color: Theme.muted; SequentialAnimation on opacity { running: panel.checking && !box.shown && !Theme.still; loops: Animation.Infinite; NumberAnimation { from: .5; to: 1; duration: 700 } NumberAnimation { from: 1; to: .5; duration: 700 } } }
        VerifyBox {
            id: box
            span: panel.roomy && !panel.other ? 1106 : 0
            anchors { fill: parent; topMargin: panel.said ? 66 : 50; leftMargin: 10; rightMargin: 10; bottomMargin: 16 }
            onPassed: proof => {
                panel.checking = false
                const all = { token: panel.token }
                for (const key in proof) all[key] = proof[key]
                if (panel.next) panel.next(all)
            }
            onArrived: { panel.checking = false; panel.busy = true }
            onCancelled: panel.fail("")
            onFailed: why => panel.fail(why)
        }
    }
    // 自动测试用。密码只报有没有填
    function state() { return { login: true, open: open, way: way, stage: stage, checking: checking, other: other, shown: box.shown, busy: busy, note: note, said: said, name: name.text, secret: secret.text.length, peeking: peeking, phone: phone.text, digits: code.text, region: region[0], regions: regions.length, picking: picking, sent: sent, wait: wait, rail: Math.round(rail.x), wide: Math.round(width), tall: Math.round(height) } }
    function run(script) { return box.run(script) }
    function photo(file) { return box.photo(file) }
}
