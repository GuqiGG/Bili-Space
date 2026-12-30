import QtQuick
import BiliSpace
import BiliSpace.Core

// 画面下面那条：在看人数、弹幕开关、弹幕设置、发弹幕
Item {
    id: bar
    property string online
    property bool sending: false
    property bool shadeable: false
    property Thrill thrill
    signal send(string text)
    signal login
    signal list
    signal say(string text)
    signal calm
    height: 46
    function focusIn() { if (Account.signedIn) input.forceActiveFocus(); else login() }
    function done(good) { sending = false; if (good) input.text = "" }
    Rectangle { anchors.fill: parent; color: Theme.bg }
    Label { id: watching; x: 12; anchors.verticalCenter: parent.verticalCenter; text: bar.online ? bar.online + "人正在看" : ""; color: Theme.text2; px: 13 }

    component Knob: Item {
        id: knob
        property string icon
        property string tip
        property bool lit: false
        property Item menu: null
        signal clicked
        readonly property bool hovered: over.hovered || (menu?.hovered ?? false)
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 24
        onHoveredChanged: if (menu) { if (hovered) { shut.stop(); menu.open = true } else shut.restart() }
        Timer { id: shut; interval: 200; onTriggered: if (knob.menu) knob.menu.open = false }
        readonly property color ink: knob.lit || over.hovered ? Theme.blue : knob.icon === "list" ? (Theme.dark ? "#dedee2" : Theme.text1) : Theme.text2
        DmIcon { visible: knob.icon.startsWith("dm"); name: knob.icon; color: knob.ink }
        Icon { visible: !knob.icon.startsWith("dm"); anchors.centerIn: parent; size: 20; name: knob.icon; color: knob.ink }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: knob.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: tip
    }
    Row {
        id: tools
        anchors { right: box.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        height: 24
        spacing: 12
        Knob { objectName: "thrillSwitch"; icon: "bolt"; lit: Prefs.highEnergy; tip: Prefs.highEnergy ? "前方高能提醒：开" : "前方高能提醒：关"; onClicked: bar.thrill?.flip() }
        Knob { objectName: "dmListOpen"; icon: "list"; tip: "弹幕列表"; onClicked: bar.list() }
        Knob { objectName: "dmSwitch"; icon: Prefs.dmOn ? "dmOn" : "dmOff"; tip: Prefs.dmOn ? "关闭弹幕 (d)" : "开启弹幕 (d)"; onClicked: Prefs.dmOn = !Prefs.dmOn }
        Knob { id: style; objectName: "dmStyle"; icon: "dmSet"; tip: "弹幕设置"; menu: DanmakuPanel { button: style; shadeable: bar.shadeable; onSay: text => bar.say(text); onCalm: bar.calm() } }
    }
    Item {
        id: box
        readonly property bool nest: true
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        width: Math.min(529, parent.width - 24 - (watching.text ? watching.implicitWidth : 73) - 196.6); height: 32
        Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.bone }
        // 鼠标放上去、点进去都有反应
        Rectangle { anchors.fill: parent; radius: 8; antialiasing: true; color: "transparent"; border { width: 1; color: input.editing ? "#00aeec" : inside.hovered ? "#8000aeec" : "#0000aeec" } Behavior on border.color { ColorAnimation { duration: 200 } } }
        HoverHandler { id: inside }
        Item {
            id: pen
            objectName: "dmPen"
            readonly property Item menu: DmStyle { button: pen }
            readonly property bool hovered: onPen.hovered || menu.hovered
            x: 5; width: 28; height: parent.height
            onHoveredChanged: if (hovered) { penOff.stop(); menu.open = true } else penOff.restart()
            Timer { id: penOff; interval: 200; onTriggered: pen.menu.open = false }
            Icon { anchors.centerIn: parent; size: 20; name: "letter"; color: Prefs.dmSendColor !== "#FFFFFF" ? Prefs.dmSendColor : pen.hovered ? Theme.blue : Theme.text2 }
            HoverHandler { id: onPen; cursorShape: Qt.PointingHandCursor }
        }
        TextLine { id: input; name: "dmInput"; x: 35; width: parent.width - (Account.signedIn ? 180 : 105); height: 28; anchors.verticalCenter: parent.verticalCenter; px: 13; maximumLength: 100; color: Theme.text1; hintColor: Theme.text3; hint: Account.signedIn ? "发个友善的弹幕见证当下" : ""; onAccepted: { go.fire(); bar.calm() } onEscaped: bar.calm() }
        // 没登录：网页是「请先登录或注册」，两个词能点
        Row {
            visible: !Account.signedIn && input.blank
            x: 35; anchors.verticalCenter: parent.verticalCenter
            Label { text: "请先 "; px: 13; color: Theme.text3 }
            Label { text: "登录"; px: 13; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: bar.login() } }
            Label { text: " 或 "; px: 13; color: Theme.text3 }
            Label { text: "注册"; px: 13; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: App.openUrl("https://passport.bilibili.com/register/phone.html") } }
        }
        Label { visible: Account.signedIn; anchors { right: go.left; rightMargin: 22; verticalCenter: parent.verticalCenter } text: "弹幕礼仪"; px: 13; color: Theme.text3 }
        Icon { visible: Account.signedIn; anchors { right: go.left; rightMargin: 8; verticalCenter: parent.verticalCenter } size: 12; name: "right"; color: Theme.text3 }
        Item { visible: Account.signedIn; anchors { right: go.left; rightMargin: 6 } width: 74; height: parent.height; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: App.openUrl("https://www.bilibili.com/blackboard/help.html#/?qid=359&pid=357") } }
        Item {
            id: go
            objectName: "dmSend"
            anchors.right: parent.right
            width: 62; height: 32
            function fire() { if (!Account.signedIn) { bar.login(); return } if (bar.sending || !input.text.trim()) return; bar.sending = true; bar.send(input.text.trim()) }
            Plate { anchors.fill: parent; topLeft: 0; bottomLeft: 0; topRight: 8; bottomRight: 8; plain: true; color: hot.hovered ? "#40c5f1" : "#00aeec"; Behavior on color { ColorAnimation { duration: 200 } } }
            Label { anchors.centerIn: parent; text: bar.sending ? "…" : "发送"; color: "white"; px: 13; bold: true }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            // 发完键盘还给播放器，快捷键马上能用
            Tap { onTapped: { go.fire(); if (Account.signedIn) bar.calm() } }
        }
    }
}
