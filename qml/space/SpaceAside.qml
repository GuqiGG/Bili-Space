import QtQuick
import BiliSpace
import BiliSpace.Core

// 右栏：认证、充电、公告、直播间、个人资料
Column {
    id: aside
    property var desk
    readonly property var info: desk.info
    spacing: 10
    component Box: Item {
        id: box
        default property alias content: inner.data
        property real pad: 16
        width: aside.width; height: inner.childrenRect.height + 44
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#f1f2f3" }
        Item { id: inner; x: box.pad; y: 20; width: parent.width - box.pad * 2 }
    }
    Box {
        visible: !!aside.info?.official?.title
        Icon { y: 3; size: 16; name: "boltBadge"; color: aside.info?.official?.type === 1 ? "#47c1ff" : "#ffcc00" }
        Label { x: 22; height: 22; text: aside.info?.official?.type === 1 ? "bilibili机构认证：" : "bilibili个人认证："; px: 16; bold: true; color: Theme.text1 }
        Label { y: 38; width: parent.width; wrapMode: Text.Wrap; raw: true; text: aside.info?.official?.title ?? ""; px: 14; line: 20; color: Theme.text1 }
    }
    Box {
        visible: aside.desk.mine && !aside.info?.official?.title
        height: 85
        Item {
            width: 168; height: 41; anchors.horizontalCenter: parent.horizontalCenter
            Label { height: 22; text: "点此申请bilibili认证"; px: 16; bold: true; color: apply.hovered ? "#00aeec" : Theme.text1 }
            Nib { x: 144.6; y: 4.5; color: apply.hovered ? "#00aeec" : Theme.text1 }
            Label { y: 24; height: 17; text: "获得认证，享受多重认证福利！"; px: 12; color: Theme.text2 }
            HoverHandler { id: apply; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: aside.desk.web("https://account.bilibili.com/account/official/home") }
        }
    }
    Box {
        visible: aside.desk.mine
        height: 123
        Row { y: 4; anchors.horizontalCenter: parent.horizontalCenter; spacing: 4; Icon { y: 1; size: 20; name: "bulb"; color: "#00aeec" } Label { height: 22; text: "创作中心"; px: 16; color: "#00aeec" } Nib { y: 4.5; color: "#00aeec" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.web("https://member.bilibili.com/platform/home") } }
        Item {
            y: 45; width: parent.width; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: "transparent"; borderWidth: .8; borderColor: Theme.dark ? "#303034" : "#e3e5e7" }
            Rectangle { x: parent.width / 2; y: 7; width: 1; height: 20; color: Theme.dark ? "#303034" : "#e3e5e7" }
            Repeater {
                model: [["视频投稿", "https://member.bilibili.com/platform/upload/video/frame", "sendUp"], ["投稿管理", "https://member.bilibili.com/platform/upload-manager/article", "manage"]]
                Item { id: link; required property var modelData; required property int index; x: index * width; width: parent.width / 2; height: 34; Row { anchors.centerIn: parent; spacing: 4; Icon { y: 1; size: 16; name: link.modelData[2]; color: link.index ? Theme.text3 : named.color } Label { id: named; height: 18; text: link.modelData[0]; px: 12; color: hot.hovered ? "#00aeec" : Theme.text1 } } HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.web(link.modelData[1]) } }
            }
        }
    }
    Box {
        readonly property var charge: aside.info?.elec?.show_info
        visible: charge?.show === true
        height: 108
        Item {
            y: 17; width: 80; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: power.hovered ? "#ff8cb0" : "#ff6699" }
            Row { anchors.centerIn: parent; spacing: 2; Icon { size: 20; name: "bolt"; color: "white"; anchors.verticalCenter: parent.verticalCenter } Label { text: "充电"; px: 16; bold: true; color: "white" } }
            HoverHandler { id: power; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: aside.desk.web(parent.parent.parent.charge?.jump_url_web || aside.desk.home) }
        }
        Icon { x: 84; size: 140; name: "circuit"; color: Theme.dark ? "#303034" : "#e3e5e7" }
        Row { x: 84 + (140 - width) / 2; y: 24; Label { height: 20; text: aside.desk.amount(parent.parent.parent.charge?.total); px: 12; bold: true; color: Theme.text1 } Label { height: 20; text: "人充电"; px: 12; color: Theme.text2 } }
    }
    Box {
        visible: !!aside.desk.notice || aside.desk.mine
        Label { height: 16; text: "公告"; px: 16; bold: true; color: Theme.text1 }
        Row { objectName: "spaceNotice"; visible: aside.desk.mine; anchors.right: parent.right; spacing: 2; Label { height: 16; text: "编辑"; px: 12; color: Theme.text2 } Nib { y: 1.5; color: Theme.text2 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.editNotice() } }
        RichLabel { y: 24; width: parent.width; px: 14; line: 27; html: (aside.desk.notice || Tongue.say("写点什么告诉来的人")).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>") }
    }
    Box {
        id: room
        readonly property var live: aside.info?.live_room
        visible: live?.roomStatus === 1
        Label { height: 22; text: "直播间"; px: 16; bold: true; color: Theme.text1 }
        Loader { active: room.live?.liveStatus === 1; x: 56; y: 2; sourceComponent: Living { px: 12 } }
        Item {
            visible: !aside.desk.mine && aside.desk.bond === 0
            objectName: "roomFollow"
            anchors.right: parent.right; width: 66; height: 27
            Plate { anchors.fill: parent; radius: 6; plain: true; color: wish.hovered ? Theme.dark ? "#15323f" : "#dff6fd" : "transparent"; borderWidth: 1; borderColor: "#00aeec" }
            Row { anchors.centerIn: parent; Icon { y: .5; size: 16; name: "plus"; color: "#00aeec" } Label { height: 17; text: "关注"; px: 12; color: "#00aeec" } }
            HoverHandler { id: wish; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: aside.desk.followHere() }
        }
        Label { id: tip; y: 38; width: parent.width; wrapMode: Text.Wrap; text: room.live?.liveStatus === 1 ? room.live.title : aside.desk.mine ? "欢迎回来！期待你的分享时刻，快来直播吧～" : "主播不在，关注后就能在动态收到开播的通知哦~"; px: 14; line: 20; color: Theme.text2 }
        Row { y: tip.y + tip.height + 8; spacing: 4; Label { height: 20; text: aside.desk.mine ? "前往我的直播间" : "前往TA的直播间"; px: 14; color: "#00aeec" } Nib { y: 3.5; color: "#00aeec" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.web("https://live.bilibili.com/" + room.live.roomid) } }
    }
    Box {
        visible: !!aside.info
        height: 60 + facts.height + 4
        Label { height: 16; text: "个人资料"; px: 16; bold: true; color: Theme.text1 }
        Row { visible: aside.desk.mine; anchors.right: parent.right; spacing: 2; Label { height: 16; text: "编辑"; px: 12; color: Theme.text2 } Nib { y: 1.5; color: Theme.text2 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.web("https://account.bilibili.com/account/setting/home") } }
        Column {
            id: facts
            y: 32; spacing: 8
            Repeater {
                model: { const i = aside.info; if (!i) return []; const list = [["uid", i.mid]]; if (i.birthday) list.push(["cake", i.birthday]); if (i.school?.name) list.push(["school", i.school.name]); for (const t of i.tags ?? []) list.push(["tag", t]); return list }
                Row { id: fact; required property var modelData; spacing: 6; Icon { size: 20; name: fact.modelData[0]; color: Theme.text2 } Label { height: 20; text: fact.modelData[1]; px: 13; bold: true; color: Theme.text1 } }
            }
        }
    }
}
