import QtQuick
import BiliSpace

// 转圈的小电视，和旧版启动页的一样：每 0.7 秒转一圈，中间快两头慢
Item {
    id: tv
    property bool running: true
    property real size: 64
    width: size; height: size
    Item {
        anchors.fill: parent
        Icon { anchors.fill: parent; size: tv.size; name: "spaceTv"; color: Theme.accent }
        Icon { anchors.fill: parent; size: tv.size; name: "spaceEyes"; color: "white" }
        // Animator 在画图的线程里跑，界面忙的时候也不卡
        RotationAnimator on rotation { running: tv.running && tv.visible && !Theme.still; from: 0; to: 360; duration: 700; loops: Animation.Infinite; easing { type: Easing.BezierSpline; bezierCurve: [.77, 0, .175, 1, 1, 1] } }
    }
}
