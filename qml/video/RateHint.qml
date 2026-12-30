import QtQuick
import QtQuick.Shapes
import BiliSpace

// 按住 → 时上面那条「倍速播放中」。照官方播放器：直接出现、直接消失；三个三角从左到右轮流变亮，一秒一圈
Item {
    id: hint
    property bool on: false
    property real u: 1
    // 换过倍速才写出来是几倍
    property string rate
    visible: on
    width: Math.max(130 * u, row.width + 16 * u); height: 34 * u
    onOnChanged: if (on) wave.restart()
    Plate { anchors.fill: parent; radius: 4 * hint.u; plain: true; color: "#e6212121" }
    property real beat: 0
    NumberAnimation on beat { id: wave; running: hint.on; loops: Animation.Infinite; from: 20; to: 80; duration: 1000 }
    // 第 n 个晚六分之一秒；半秒从 15% 到 80%，半秒回去
    function glow(n) { const t = ((beat - n * 10) % 60 + 60) % 60 / 30; return .15 + .65 * (t < 1 ? t : 2 - t) }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8 * hint.u
        Item {
            width: 30 * hint.u; height: hint.height
            Repeater {
                model: 3
                Shape {
                    required property int index
                    // 三个的中心在 16.5、55.5、94.5，整幅 111 宽
                    x: (16.5 + index * 39) / 111 * 30 * hint.u - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10; height: 12
                    scale: hint.u
                    opacity: hint.glow(index)
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: "white"; fillColor: "white"; strokeWidth: 2.2; joinStyle: ShapePath.RoundJoin; PathSvg { path: "M2.2 2.400V9.600L8 6Z" } }
                }
            }
        }
        Label { height: hint.height; text: "倍速播放中"; px: 14 * hint.u; bold: true; color: "white" }
        Label { visible: !!hint.rate; height: hint.height; raw: true; text: hint.rate; px: 14 * hint.u; bold: true; color: "white" }
    }
}
