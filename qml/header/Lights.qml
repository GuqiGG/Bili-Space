import QtQuick
import QtQuick.Shapes
import BiliSpace

// 红绿灯样式的窗口按钮：关闭、最小化、最大化
Row {
    id: lights
    readonly property real u: Theme.ui
    signal minimize
    signal toggle
    signal close
    spacing: 9 * u
    component Light: Rectangle {
        id: light
        property string sign
        property string tip
        signal clicked
        width: 14 * lights.u; height: width; radius: width / 2
        antialiasing: true
        scale: press.pressed ? .88 : 1
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 120 } }
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()
        Shape {
            anchors.centerIn: parent
            width: 8 * lights.u; height: width
            preferredRendererType: Shape.CurveRenderer
            ShapePath { scale: Qt.size(lights.u * 8 / 12, lights.u * 8 / 12); strokeColor: "#aa111111"; strokeWidth: 1.4 * lights.u * 8 / 12; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: light.sign } }
        }
        Item { anchors { fill: parent; margins: -4.5 * lights.u } HoverHandler { cursorShape: Qt.ArrowCursor } Tap { id: press; onTapped: light.clicked() } }
    }
    Light { objectName: "lightClose"; color: "#ff5f57"; tip: "关闭"; sign: "M3 3 9 9M9 3 3 9"; onClicked: lights.close() }
    Light { objectName: "lightMin"; color: "#febc2e"; tip: "最小化"; sign: "M2.5 6H9.5"; onClicked: lights.minimize() }
    Light { objectName: "lightMax"; color: "#28c840"; tip: "最大化或还原"; sign: "M2.5 2.5H9.5V9.5H2.5Z"; onClicked: lights.toggle() }
}
