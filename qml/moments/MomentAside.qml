import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态页左边：自己的资料、正在直播的人
Item {
    id: aside
    property var desk
    property var me: null
    property var lives: []
    property int liveCount: 0
    // 正在直播那块滚到顶就停住
    property real stick: 0
    height: card.height + 8 + living.height
    Item {
        id: card
        width: parent.width; height: Account.signedIn ? 144 : 104
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#26262b" : "#fafafa" }
        Item {
            visible: !Account.signedIn
            anchors.fill: parent
            Label { y: 22; width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: "登录后看关注的人发了什么"; px: 13; color: Theme.text2 }
            WebButton { objectName: "momentsLogin"; anchors.horizontalCenter: parent.horizontalCenter; y: 54; width: 100; height: 32; text: "登录"; onClicked: aside.desk.login() }
        }
        Item {
            visible: Account.signedIn
            anchors.fill: parent
            Picture { x: 16; y: 20; width: 48; height: 48; circle: true; address: aside.me?.face || (Account.me.face ?? ""); HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.visit("home") } }
            Label { objectName: "momentsMe"; x: 72; y: 24; width: parent.width - 88; height: 20; elide: Text.ElideRight; text: aside.me?.name || (Account.me.name ?? ""); px: 15; bold: true; color: aside.me?.vip?.status === 1 || Account.me.vip === true ? "#ff6699" : Theme.text1; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.visit("home") } }
            Row {
                x: 72; y: 48; spacing: 6
                Item { readonly property string words: aside.me?.vip?.status === 1 ? aside.me.vip.label?.text ?? "" : ""; visible: !!words; width: vip.implicitWidth + 7; height: 16; Rectangle { anchors.fill: parent; radius: 2.4; antialiasing: true; color: "#fb7299" } Label { id: vip; anchors.centerIn: parent; text: parent.words; px: 10; bold: true; color: "white" } }
                LevelMark { y: 2; visible: !!aside.me; level: aside.me?.level_info?.current_level ?? 0 }
            }
            Repeater {
                model: [["关注", aside.me?.following, "follow"], ["粉丝", aside.me?.follower, "fans"], ["动态", aside.me?.dyns, "dynamic"]]
                Item {
                    id: figure
                    required property var modelData
                    required property int index
                    objectName: "momentsMe-" + modelData[2]
                    x: 16 + index * (card.width - 32 - 40) / 2; y: 85; width: 40; height: 39
                    Label { width: 40; height: 20; horizontalAlignment: Text.AlignHCenter; text: figure.modelData[1] === undefined ? "—" : aside.desk.amount(Number(figure.modelData[1])); px: 15; bold: true; color: on.hovered ? "#00aeec" : Theme.text1 }
                    Label { y: 22; width: 40; height: 17; horizontalAlignment: Text.AlignHCenter; text: figure.modelData[0]; px: 13; color: on.hovered ? "#00aeec" : Theme.text3 }
                    HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: aside.desk.visit(figure.modelData[2]) }
                }
            }
        }
    }
    Item {
        id: living
        visible: Account.signedIn
        y: Math.max(card.height + 8, aside.stick)
        width: parent.width; height: 40 + (aside.lives.length ? list.height + 8 : 8)
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#161618" : "#fafafa" }
        Label { x: 16; y: 16; height: 24; text: "正在直播"; px: 17; bold: true; color: Theme.text1 }
        Label { visible: aside.liveCount > 0; x: 88; y: 17; height: 24; text: aside.liveCount; px: 15; color: Theme.text3 }
        Row { anchors { right: parent.right; rightMargin: 14 } y: 19; Label { height: 18; text: "更多关注"; px: 13; color: more.hovered ? "#00aeec" : Theme.text3 } Nib { y: 2.5; color: more.hovered ? "#00aeec" : Theme.text3 } HoverHandler { id: more; cursorShape: Qt.PointingHandCursor } Tap { onTapped: aside.desk.web("https://link.bilibili.com/p/center/index#/user-center/follow/1") } }
        Flickable {
            id: list
            x: 4; y: 40; width: parent.width - 8; height: Math.min(aside.lives.length, 6) * 72
            clip: true; boundsBehavior: Flickable.StopAtBounds; contentHeight: aside.lives.length * 72; acceptedButtons: Qt.NoButton
            Wheel { view: list }
            Repeater {
                model: aside.lives
                Item {
                    id: room
                    required property var modelData
                    required property int index
                    objectName: "live-" + index
                    y: index * 72; width: list.width; height: 72
                    Rectangle { anchors.fill: parent; radius: 6; antialiasing: true; color: Theme.dark ? "#202023" : "#f1f2f3"; visible: over.hovered }
                    Picture { x: 12; y: 12; width: 48; height: 48; circle: true; address: room.modelData.face ?? "" }
                    Item { x: 11; y: 48; width: 50; height: 18; Rectangle { anchors.fill: parent; radius: 9; antialiasing: true; color: "#ff6699"; border { width: 1; color: Theme.page } } Label { anchors.centerIn: parent; text: "直播中"; px: 10; bold: true; color: "white" } }
                    Label { x: 72; y: 14; width: parent.width - 84; height: 20; elide: Text.ElideRight; raw: true; text: room.modelData.uname ?? ""; px: 15; color: who.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: who } }
                    Label { x: 72; y: 36; width: parent.width - 84; height: 18; elide: Text.ElideRight; raw: true; text: room.modelData.title ?? ""; px: 13; color: Theme.text3 }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: aside.desk.web(room.modelData.jump_url ? room.modelData.jump_url.startsWith("//") ? "https:" + room.modelData.jump_url : room.modelData.jump_url : "https://live.bilibili.com/" + room.modelData.room_id) }
                }
            }
        }
    }
}
