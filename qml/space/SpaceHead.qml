import QtQuick
import BiliSpace
import BiliSpace.Core

// 头图、头像、名字、关注
Item {
    id: head
    property var desk
    readonly property var info: desk.info
    readonly property var badge: info?.vip?.status === 1 ? info.vip.label : null
    clip: true
    Rectangle { anchors.fill: parent; color: Theme.bone }
    // 整张 200 高，上面 64 藏在顶栏后面，和旧版一样
    Picture { y: -64; width: parent.width; height: 200; plain: true; address: { const p = head.info?.top_photo_v2; return head.desk.skin.preview || p?.l_200h_img || p?.l_img || "" } }
    Rectangle { y: -64; width: parent.width; height: 106; gradient: Gradient { GradientStop { position: 0; color: "#b3000000" } GradientStop { position: 1; color: "#00000000" } } }
    Rectangle { y: 19; width: parent.width; height: 117; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#80000000" } } }

    Item {
        x: head.desk.pad; y: 55; width: 67.2; height: 67.2
        Rectangle { anchors.fill: parent; radius: 33.6; antialiasing: true; color: "#66ffffff" }
        Rectangle { anchors { fill: parent; margins: 1.6 } radius: 32; antialiasing: true; color: Theme.bone }
        Face { x: 1.6; y: 1.6; size: 64; member: ({ avatar: head.info?.face ?? "", official_verify: { type: head.info?.official?.role > 0 ? head.info.official.type ?? -1 : -1 }, vip: { vipStatus: head.info?.vip?.status, vipType: head.info?.vip?.type } }) }
    }
    component Shadowed: Item {
        property alias text: front.text
        property alias px: front.px
        property alias bold: front.bold
        property real most: 0
        width: most > 0 ? Math.min(most, front.implicitWidth) : front.implicitWidth; height: front.implicitHeight
        Label { y: 1.2; width: parent.width; elide: Text.ElideRight; text: front.text; px: front.px; bold: front.bold; color: "#80000000" }
        Label { id: front; width: parent.width; elide: Text.ElideRight; color: "white" }
    }
    Shadowed { id: name; objectName: "spaceName"; x: head.desk.pad + 89; y: 75 - height / 2; most: Math.max(80, buttons.x - x - 200); text: head.info?.name ?? ""; px: 24; bold: true }
    LevelMark { id: level; visible: !!head.info; x: name.x + name.width + 9; y: 68; level: head.info?.level ?? 0; senior: head.info?.is_senior_member === 1 }
    Image { visible: !!source.toString() && status === Image.Ready; x: level.x + level.width + 6; y: 65; height: 20; width: implicitHeight > 0 ? 20 * implicitWidth / implicitHeight : 0; mipmap: true; asynchronous: true; source: head.badge?.img_label_uri_hans_static ? Account.picture(head.badge.img_label_uri_hans_static) : "" }
    Shadowed {
        id: motto
        objectName: "spaceSign"
        x: head.desk.pad + 89; y: 105.5 - height / 2; most: Math.max(80, buttons.x - x - 40)
        text: Words.plain(head.info?.sign ?? "") || (head.desk.mine && head.info ? Tongue.say("编辑个性签名") : ""); px: 12
        HoverHandler { enabled: head.desk.mine; cursorShape: Qt.PointingHandCursor }
        Tap { enabled: head.desk.mine; onTapped: head.desk.editSign() }
    }
    Icon { visible: head.desk.mine && !!head.info; x: motto.x + motto.width + 6; y: 98; size: 14; name: "manage"; color: "white"; opacity: .8 }

    // 自己的主页：换头图
    Item {
        objectName: "spaceSkin"
        visible: head.desk.mine && !!head.info && !head.info.thin
        x: parent.width - head.desk.pad - 34; y: 80; width: 34; height: 34
        Plate { anchors.fill: parent; radius: 6; plain: true; color: skinHot.hovered ? "#66ffffff" : "#24ffffff"; borderWidth: 1; borderColor: "#33ffffff"; Behavior on color { ColorAnimation { duration: 300 } } }
        Icon { anchors.centerIn: parent; size: 20; name: "shirt"; color: "white" }
        HoverHandler { id: skinHot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: head.desk.skin.show() }
    }
    Row {
        id: buttons
        visible: !!head.info && !head.desk.mine
        x: parent.width - head.desk.pad - width; y: 80; spacing: 24
        component Knob: Item {
            id: knob
            property string text
            property string icon
            property bool main: false
            signal clicked
            width: 150; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: knob.main ? hot.hovered ? "#40c5f1" : "#00aeec" : hot.hovered ? "#66ffffff" : "#33ffffff"; borderWidth: knob.main ? 0 : 1; borderColor: "#33ffffff"; Behavior on color { ColorAnimation { duration: 300 } } }
            Row {
                anchors.centerIn: parent; spacing: 4
                Icon { visible: !!knob.icon; size: 16; name: knob.icon; stroke: 2; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                Label { visible: !!knob.text; text: knob.text; px: 14; bold: true; color: "white" }
            }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: knob.clicked() }
        }
        Knob { objectName: "spaceFollow"; main: head.desk.bond === 0 && !head.desk.blocked; icon: main ? "plus" : ""; text: head.desk.blocked ? "已拉黑" : head.desk.bond === 2 ? "已互粉" : head.desk.bond ? "已关注" : "关注"; onClicked: head.desk.blocked ? head.desk.block() : head.desk.followHere() }
        Knob { objectName: "spaceTalk"; text: "发消息"; onClicked: head.desk.web("https://message.bilibili.com/#/whisper/mid" + head.desk.mid) }
        Knob { id: dots; objectName: "spaceDots"; width: 34; icon: "dots"; onClicked: menu.open = !menu.open }
    }
    // 菜单要伸出头图外面，放到整页上
    PopCard {
        id: menu
        parent: head.desk
        x: parent.width - head.desk.pad - width; y: 118 - head.desk.offset
        width: 124; height: 2 * 36 + 12; corner: 6; plain: true; small: .94; originX: width; originY: 0
        color: Theme.dark ? "#29292e" : "#ffffff"
        z: 5
        Column {
            y: 6
            Repeater {
                model: [[head.desk.blocked ? "移除黑名单" : "加入黑名单", "block"], ["举报", "report"]]
                Item {
                    id: line
                    required property var modelData
                    objectName: "space-" + modelData[1]
                    width: menu.width; height: 36
                    Rectangle { anchors.fill: parent; color: Theme.text1; opacity: on.hovered ? .07 : 0 }
                    Label { x: 16; height: 36; text: line.modelData[0]; px: 13; bold: true; color: on.hovered ? "#00aeec" : Theme.text1 }
                    HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { menu.open = false; if (line.modelData[1] === "block") head.desk.block(); else head.desk.web(head.desk.home) } }
                }
            }
        }
        readonly property bool wanted: hovered || !open
        onWantedChanged: if (wanted) away.stop(); else away.restart()
        Timer { id: away; interval: 1200; onTriggered: menu.open = false }
    }
}
