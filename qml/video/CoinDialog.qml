import QtQuick
import BiliSpace
import BiliSpace.Core

// 投币。原创最多两枚，转载最多一枚
Modal {
    id: dialog
    property int most: 2
    property int count: 2
    property bool liking: true
    property int earned: 0
    // 第一次打开才去取图
    property bool used: false
    signal give(int count, bool liking)
    boxWidth: 400; boxHeight: 443
    function ask(room) {
        most = room
        count = room
        liking = true
        used = open = true
        Account.get("/x/web-interface/coin/today/exp", {}, (data, error) => { if (!error) dialog.earned = Number(data) || 0 })
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 27; height: 34; spacing: 5
        Label { height: 34; topPadding: 6; text: "给UP主投上"; px: 16; bold: true; color: Theme.text1 }
        Label { height: 34; text: dialog.count; px: 28; bold: true; color: "#00aeec" }
        Label { height: 34; topPadding: 6; text: "枚硬币"; px: 16; bold: true; color: Theme.text1 }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 93; spacing: 31
        Repeater {
            model: dialog.most
            Item {
                id: choice
                required property int index
                readonly property bool chosen: dialog.count === index + 1
                objectName: "coin-" + (index + 1)
                width: 152; height: 216
                Canvas {
                    anchors.fill: parent
                    readonly property bool on: choice.chosen
                    readonly property color ink: Theme.text2
                    onOnChanged: requestPaint()
                    onInkChanged: requestPaint()
                    onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = on ? "#00aeec" : ink; c.lineWidth = 1.5; c.setLineDash(on ? [] : [4, 3]); c.beginPath(); c.roundedRect(1, 1, width - 2, height - 2, 4, 4); c.stroke() }
                }
                Label { x: 15; y: 12; text: (choice.index + 1) + "硬币"; px: 14; bold: true; color: choice.chosen ? "#00aeec" : Theme.text3 }
                // 22 娘和 33 娘。图从 B站的服务器取，不放进安装包；选中时换成会动的那张，24 格一排
                Item {
                    id: girl
                    readonly property string name: "https://i0.hdslb.com/bfs/static/jinkela/video/asserts/" + (choice.index ? "33" : "22") + "-coin"
                    readonly property bool moving: choice.chosen && run.status === Image.Ready
                    property real frame: 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 18; width: 112; height: 179.6
                    clip: true
                    Image { visible: !girl.moving; anchors.fill: parent; source: dialog.used ? Account.picture(girl.name + ".png") : ""; asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit }
                    Image { id: run; visible: girl.moving; x: -Math.floor(girl.frame) * girl.width; width: girl.width * 24; height: girl.height; source: dialog.used ? Account.picture(girl.name + "-ani.png") : ""; asynchronous: true; mipmap: true }
                    NumberAnimation on frame { running: girl.moving && dialog.open && !Theme.still; from: 0; to: 23; duration: 2000; loops: Animation.Infinite }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: dialog.count = choice.index + 1 }
            }
        }
    }
    Tick { x: 35; y: 325; text: "同时点赞内容"; ink: Theme.text1; rim: Theme.text3; checked: dialog.liking; onToggled: on => dialog.liking = on }
    WebButton { objectName: "coinGive"; anchors.horizontalCenter: parent.horizontalCenter; y: 365; width: 61; height: 29; text: "确定"; onClicked: { dialog.open = false; dialog.give(dialog.count, dialog.liking) } }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 403; text: "经验值+" + dialog.count * 10 + "（今日" + dialog.earned + "/50）"; px: 12; color: Theme.text3 }
}
