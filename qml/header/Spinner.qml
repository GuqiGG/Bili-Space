import QtQuick
import BiliSpace

// 头像的彩蛋：鼠标停满十秒开始转，越转越快，最快一秒三圈；移开以后顺着同一个方向慢慢停正
Item {
    id: spin
    property bool hovered: false
    property real turn: 0
    property real speed: 0
    property real spun: 0
    property bool braking: false
    onHoveredChanged: {
        away.stop()
        if (!hovered) { away.start(); return }
        if (!Theme.still && !braking && !drive.running) wait.start()
    }
    // 顶栏重画时会短暂报一次离开，离开满 180 毫秒才算
    Timer { id: away; interval: 180; onTriggered: { wait.stop(); if (drive.running) spin.brake() } }
    Timer { id: wait; interval: 10000; onTriggered: { spin.spun = 0; drive.start() } }
    FrameAnimation {
        id: drive
        onTriggered: {
            const dt = Math.min(.05, frameTime)
            spin.spun += dt
            spin.speed = Math.min(1080, 18 + 40 * spin.spun + 32 * spin.spun * spin.spun)
            spin.turn += spin.speed * dt
        }
    }
    function brake() {
        drive.stop()
        braking = true
        const from = turn, to = Math.ceil((from + speed * .6) / 360) * 360, ms = Math.min(3200, Math.max(450, 2000 * (to - from) / Math.max(speed, 1)))
        stopTurn.from = from; stopTurn.to = to; stopTurn.duration = ms
        stopSpeed.from = speed; stopSpeed.duration = ms
        halt.restart()
    }
    ParallelAnimation {
        id: halt
        NumberAnimation { id: stopTurn; target: spin; property: "turn"; easing.type: Easing.OutQuad }
        NumberAnimation { id: stopSpeed; target: spin; property: "speed"; to: 0 }
        onFinished: { spin.braking = false; spin.turn = 0; spin.speed = 0; if (spin.hovered) wait.restart() }
    }
}
