import QtQuick
import BiliSpace

// 点赞、投币、收藏成了的时候，从按钮上炸开一圈。big 是三连用的，满屏的烟花
Item {
    id: burst
    property color color: "#00aeec"
    property bool big: false
    property real t: 1
    readonly property int count: big ? 26 : 9
    readonly property real reach: big ? 190 : 30
    readonly property var tones: ["#00aeec", "#fb7299", "#ffb400", "#5ad8a6", "#ffffff"]
    visible: t < 1
    function go() { if (!Theme.still) fly.restart() }
    NumberAnimation { id: fly; target: burst; property: "t"; from: 0; to: 1; duration: burst.big ? 1100 : 620; easing.type: Easing.OutCubic }
    // 先推出去一个圆圈
    Rectangle { anchors.centerIn: parent; width: burst.reach * 1.5 * burst.t; height: width; radius: width / 2; color: "transparent"; antialiasing: true; border { width: Math.max(0, (burst.big ? 6 : 4) * (1 - burst.t)); color: burst.color } opacity: 1 - burst.t }
    Repeater {
        model: burst.count
        Rectangle {
            required property int index
            readonly property real turn: index / burst.count * 2 * Math.PI + (burst.big ? index % 3 * .12 : 0)
            // 大的分三圈，飞得一样快就不像烟花了
            readonly property real far: burst.reach * (burst.big ? .55 + index % 3 * .24 : .8 + index % 2 * .25) * burst.t
            x: burst.width / 2 + Math.cos(turn) * far - width / 2
            y: burst.height / 2 + Math.sin(turn) * far - height / 2 + (burst.big ? 70 * burst.t * burst.t : 0)
            width: (burst.big ? 9 : 5) * (1 - burst.t * .7); height: width; radius: width / 2
            color: burst.big ? burst.tones[index % burst.tones.length] : burst.color
            opacity: 1 - burst.t * burst.t
            antialiasing: true
        }
    }
}
