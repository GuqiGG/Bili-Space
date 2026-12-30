import QtQuick
import BiliSpace
import BiliSpace.Core

// 滚轮：每格走固定距离，中间补上动画；关掉「滚轮惯性」时更干脆。放进 Flickable 或 ListView 里用
WheelHandler {
    id: wheel
    required property Flickable view
    property real goal: view.contentY
    readonly property real top: view.originY
    readonly property real bottom: Math.max(top, view.originY + view.contentHeight - view.height)
    property NumberAnimation move: NumberAnimation { target: wheel.view; property: "contentY"; easing.type: Easing.OutCubic; onStopped: Qt.callLater(wheel.view.returnToBounds) }
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

    function glide(to, ms) {
        goal = Math.max(top, Math.min(bottom, to))
        move.stop()
        if (Theme.still) { view.contentY = goal; return }
        move.from = view.contentY
        move.to = goal
        move.duration = ms || (Prefs.wheelInertia ? 520 : 180)
        move.start()
    }
    onWheel: event => {
        if (view.contentHeight <= view.height) return
        if (event.pixelDelta.y !== 0) {
            move.stop()
            view.contentY = goal = Math.max(top, Math.min(bottom, view.contentY - event.pixelDelta.y))
            return
        }
        glide((move.running ? goal : view.contentY) - event.angleDelta.y / 120 * 100)
    }
}
