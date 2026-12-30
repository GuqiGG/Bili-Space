import QtQuick
import BiliSpace
import BiliSpace.Core

// 这一集看不了，盖在播放器上说清楚为什么。地区限制、大会员都照 B站给的说法
Rectangle {
    id: card
    property var limit: null
    signal web
    signal login
    signal again
    color: "#333333"
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true }
    Column {
        anchors.centerIn: parent
        spacing: 12
        Image { visible: card.limit?.kind === "area" && card.height > 300; anchors.horizontalCenter: parent.horizontalCenter; width: 172; height: 152; mipmap: true; asynchronous: true; fillMode: Image.PreserveAspectFit; source: card.visible ? Account.picture("https://i0.hdslb.com/bfs/activity-plat/static/e803d998c2d355f34ad8c36a6a729045/PyB0oUIyR2.png") : "" }
        Label { objectName: "limitWords"; width: Math.min(560, card.width - 60); anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: card.limit?.title ?? ""; px: 15; line: 22; bold: true; color: "white" }
        Label { visible: !!text; width: Math.min(560, card.width - 60); anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: card.limit?.sub ?? ""; px: 13; line: 20; color: "#b3ffffff" }
        Row {
            visible: card.limit?.kind !== "area"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            PillButton { objectName: "limitWeb"; primary: true; text: card.limit?.kind === "drm" ? "用浏览器看" : "去 B站开通或购买"; onClicked: card.web() }
            PillButton { visible: !Account.signedIn; text: "登录"; onClicked: card.login() }
            PillButton { visible: card.limit?.kind === "trial"; text: "重新试看"; onClicked: card.again() }
        }
    }
}
