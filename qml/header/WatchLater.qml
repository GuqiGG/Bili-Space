import QtQuick
import BiliSpace
import BiliSpace.Core

// 稍后再看：表盘上走的是真实时间。鼠标放上去指针会转，点一下转四圈再回来
Bounce {
    id: button
    readonly property real u: Theme.ui
    property real minute: 0
    property real hour: 0
    property real minuteExtra: 0
    property real hourExtra: 0
    // 分针抢跑四圈，冲过头一点再退回来
    property real race: 0
    onRaceChanged: minuteExtra = race < .8 ? 1452 * race / .8 : race < .92 ? 1452 - 20 * (race - .8) / .12 : 1432 + 8 * (race - .92) / .08
    implicitWidth: 36 * u
    implicitHeight: 36 * u
    tip: "稍后再看"

    function tick() {
        const now = new Date(), m = now.getMinutes() + now.getSeconds() / 60 + now.getMilliseconds() / 60000
        minute = m * 6 - 90
        hour = (now.getHours() % 12 + m / 60) * 30
        timer.interval = 1005 - now.getMilliseconds()
        timer.restart()
    }
    Component.onCompleted: tick()
    Timer { id: timer; onTriggered: button.tick() }

    onCame: { if (Theme.still) return; homeM.stop(); homeH.stop(); flourish.stop(); minuteExtra = 0; hourExtra = 0; sweepM.restart(); sweepH.restart() }
    onWent: {
        if (!sweepM.running) return
        sweepM.stop(); sweepH.stop()
        homeM.duration = Math.max(260, Math.min(700, (360 - minuteExtra) * 2.2))
        homeM.restart(); homeH.restart()
    }
    onClicked: { if (Theme.still) return; sweepM.stop(); sweepH.stop(); homeM.stop(); homeH.stop(); flourish.restart() }

    NumberAnimation { id: sweepM; target: button; property: "minuteExtra"; from: 0; to: 360; duration: 1400; loops: Animation.Infinite }
    NumberAnimation { id: sweepH; target: button; property: "hourExtra"; from: 0; to: 360; duration: 16800; loops: Animation.Infinite }
    NumberAnimation { id: homeM; target: button; property: "minuteExtra"; to: 360; easing: Curves.home }
    NumberAnimation { id: homeH; target: button; property: "hourExtra"; to: 0; duration: 420; easing: Curves.home }
    ParallelAnimation {
        id: flourish
        NumberAnimation { target: button; property: "race"; from: 0; to: 1; duration: 1150; easing: Curves.race }
        NumberAnimation { target: button; property: "hourExtra"; from: 0; to: 360; duration: 1050; easing: Curves.turn }
    }

    Plate { anchors.fill: parent; radius: 12 * button.u; color: button.hovered ? Theme.field : "transparent" }
    Item {
        id: face
        anchors.centerIn: parent
        width: 22 * button.u
        height: width
        readonly property color ink: button.hovered ? Theme.ink : Theme.muted
        Icon { anchors.fill: parent; size: parent.width; name: "watchFace"; color: face.ink }
        Icon { anchors.fill: parent; size: parent.width; name: "watchHour"; color: face.ink; transform: Rotation { origin.x: face.width / 2; origin.y: face.width * 12.5 / 24; angle: button.hour + button.hourExtra } }
        Icon { anchors.fill: parent; size: parent.width; name: "watchMinute"; color: face.ink; transform: Rotation { origin.x: face.width / 2; origin.y: face.width * 12.5 / 24; angle: button.minute + button.minuteExtra } }
    }
}
