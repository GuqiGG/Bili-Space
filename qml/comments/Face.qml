import QtQuick
import BiliSpace
import BiliSpace.Core

// 头像：可能有头像框，右下角可能有认证或大会员标记
Item {
    id: face
    property var member
    property real size: 40
    readonly property string frame: member?.pendant?.image_enhance || member?.pendant?.image || ""
    readonly property int proof: member?.official_verify?.type ?? -1
    readonly property bool vip: member?.vip?.vipStatus === 1 && member?.vip?.vipType === 2
    signal clicked
    width: size; height: size
    Picture { anchors.centerIn: parent; width: face.frame ? face.size * .8 : face.size; height: width; circle: true; address: face.member?.avatar ?? "" }
    AnimatedImage { visible: !!face.frame && status === AnimatedImage.Ready; anchors.centerIn: parent; width: face.size * 1.4; height: width; source: face.frame ? Account.picture(face.frame) : ""; asynchronous: true; mipmap: true; paused: !Application.active || Theme.still }
    Rectangle {
        visible: face.proof >= 0 || face.vip
        readonly property real mark: Math.min(20, face.size * .42)
        x: Math.max(face.size - mark * .9, face.size * .625); y: x; width: mark; height: width; radius: width / 2; antialiasing: true
        color: "white"
        Rectangle { anchors { fill: parent; margins: 1.6 } radius: width / 2; antialiasing: true; color: face.proof === 0 ? "#ffcc00" : face.proof > 0 ? "#00aeec" : "#ff6699"
            Icon { visible: face.proof >= 0; anchors.centerIn: parent; size: parent.width * .9; name: "bolt"; color: "white" }
            Label { visible: face.proof < 0; anchors.centerIn: parent; text: "大"; px: parent.width * .66; bold: true; color: "white" }
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: face.clicked() }
}
