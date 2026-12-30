import QtQuick
import BiliSpace
import BiliSpace.Core

// 头像：脸、挂件、大会员角标。尺寸都按旧版量的，乘上 u
Item {
    id: avatar
    property real u: 1
    property real face: 28
    property real frame: 46
    property real badge: 12
    property real badgeAt: 22
    property bool shaded: true
    // 鼠标停满十秒，脸会越转越快，后面拖着几层残影
    property real turn: 0
    property real speed: 0
    readonly property real smear: Math.min(1, speed / 1080)
    readonly property var me: Account.me

    Shade { anchors { fill: undefined; centerIn: parent } width: avatar.face * avatar.u; height: width; visible: avatar.shaded; corner: width; blur: 3; offset: Qt.vector2d(0, 1); color: "#33000000" }
    Rectangle { anchors.centerIn: parent; width: avatar.face * avatar.u; height: width; radius: width / 2; color: Theme.field; antialiasing: true }
    Repeater {
        model: avatar.smear > 0 ? 4 : 0
        Picture {
            required property int index
            anchors.centerIn: parent
            width: avatar.face * avatar.u; height: width
            circle: true; fade: 0
            address: avatar.me.face ?? ""
            opacity: avatar.smear * .42 / (index + 1)
            rotation: avatar.turn - Math.min(70, avatar.speed * .014 * (index + 1))
        }
    }
    Picture { anchors.centerIn: parent; width: avatar.face * avatar.u; height: width; circle: true; address: avatar.me.face ?? ""; rotation: avatar.turn }
    AnimatedImage {
        anchors.centerIn: parent
        width: avatar.frame * avatar.u; height: width
        fillMode: Image.PreserveAspectFit
        mipmap: true
        asynchronous: true
        source: avatar.me.pendant ?? ""
        visible: status === AnimatedImage.Ready
        paused: Theme.still || !Application.active || !avatar.visible
    }
    Item {
        x: avatar.badgeAt * avatar.u; y: x
        width: avatar.badge * avatar.u; height: width
        visible: avatar.me.vip === true
        Rectangle { anchors.fill: parent; radius: width / 2; color: "white"; antialiasing: true }
        Rectangle { anchors { fill: parent; margins: parent.width * .08 } radius: width / 2; color: "#fb7299"; antialiasing: true }
        Label { anchors.centerIn: parent; text: avatar.me.smallVip ? "小" : "大"; color: "white"; bold: true; px: parent.width * .62 }
    }
}
