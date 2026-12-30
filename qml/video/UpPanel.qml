import QtQuick
import BiliSpace
import BiliSpace.Core

// 右上角的 UP 主
Item {
    id: up
    property var card: null
    property real fans: 0
    property bool following: false
    property bool own: false
    signal follow
    signal space
    signal talk
    property var charge: null
    signal power
    property string mid
    height: 104
    readonly property bool vip: card?.vip?.status === 1
    readonly property string frame: card?.pendant?.image ?? ""
    function amount(n) { return n >= 1e4 ? (Math.floor(n / 1e3) / 10) + "万" : String(n) }
    Item {
        objectName: "upFace"
        y: up.frame ? 12 : 28; width: up.frame ? 80 : 48; height: width
        Picture { anchors.centerIn: parent; width: up.frame ? 41 : 48; height: width; circle: true; address: up.card?.face ?? "" }
        AnimatedImage { anchors.centerIn: parent; width: 72; height: 72; source: up.frame ? Account.picture(up.card?.pendant?.image_enhance || up.frame) : ""; visible: status === AnimatedImage.Ready; asynchronous: true; mipmap: true; paused: !Application.active || Theme.still }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: up.space() }
    }
    Item {
        x: up.frame ? 92 : 60; y: 14
        width: parent.width - x; height: 80
        visible: !!up.card
        Label { id: name; width: Math.min(implicitWidth, parent.width - (Prefs.blacklistButtons && !up.own ? 125 : 70)); elide: Text.ElideRight; raw: true; text: up.card?.name ?? ""; px: 15; line: 22.5; bold: true; color: up.vip ? "#fb7299" : Theme.text1; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: up.space() } }
        KnockMark { visible: Prefs.blacklistButtons && !up.own && !!up.mid; x: name.width + 86; y: 3; mid: up.mid; name: up.card?.name ?? "" }
        Row { x: name.width + 12; y: 1.6; spacing: 3; Icon { y: 3; size: 14; name: "mail"; color: Theme.text2 } Label { height: 19.5; text: "发消息"; px: 13; color: Theme.text2 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: up.talk() } }
        Label { y: 24.6; width: parent.width; elide: Text.ElideRight; text: (up.card?.sign ?? "").replace(/\s+/g, " "); px: 13; line: 16; color: Theme.text3 }
        Item {
            objectName: "follow"
            visible: !up.own
            y: 45.6; width: parent.width - (elec.visible ? elec.width + 8 : 0); height: 30
            Plate { anchors.fill: parent; radius: 6; plain: true; color: up.following ? Theme.bone : hot.hovered ? "#40c5f1" : "#00aeec"; Behavior on color { ColorAnimation { duration: 200 } } }
            Row {
                anchors.centerIn: parent
                spacing: 4
                Icon { anchors.verticalCenter: parent.verticalCenter; visible: !up.following; size: 16; name: "plus"; color: "white" }
                Label { text: (up.following ? "已关注 " : "关注 ") + up.amount(up.fans); px: 14; bold: true; color: up.following ? Theme.text2 : "white" }
            }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: up.follow() }
        }
        Item {
            id: elec
            objectName: "upPower"
            visible: !!up.charge && !up.own
            x: parent.width - width; y: 45.6; width: 76; height: 30
            Plate { anchors.fill: parent; radius: 6; plain: true; color: bolt.hovered ? "#ff8cb0" : "#ff6699"; Behavior on color { ColorAnimation { duration: 200 } } }
            Row { anchors.centerIn: parent; spacing: 2; Icon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: "bolt"; color: "white" } Label { text: "充电"; px: 14; bold: true; color: "white" } }
            HoverHandler { id: bolt; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: up.power() }
        }
    }
}
