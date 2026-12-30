import QtQuick
import BiliSpace

// 视频在加载：小电视转圈，下面一个颜文字。一闪而过的等待不显示
Item {
    id: mark
    property bool on: false
    property real u: 1
    readonly property var faces: ["(・ω・)", "(｡･ω･｡)", "(⌒▽⌒)", "(￣▽￣)", "(=・ω・=)", "ヽ(✿ﾟ▽ﾟ)ノ", "( ˘•ω•˘ )", "(´・ω・`)"]
    property string face: faces[0]
    property bool shown: false
    width: 220 * u; height: 110 * u
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
    onOnChanged: { if (on) late.restart(); else { late.stop(); shown = false } }
    Component.onCompleted: if (on) late.restart()
    Timer { id: late; interval: 250; onTriggered: { mark.face = mark.faces[Math.floor(Math.random() * mark.faces.length)]; mark.shown = true } }
    LittleTv { anchors.horizontalCenter: parent.horizontalCenter; size: 58 * mark.u; running: mark.visible }
    Label { objectName: "loadWords"; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: mark.face + " 加载中"; px: 14 * mark.u; color: "white"; shadow: true }
}
