import QtQuick
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core
import "Motion.js" as Motion

// 最小化、最大化、关闭。鼠标移开时各有一个小动作
Row {
    id: buttons
    property bool maximized: false
    readonly property real u: Theme.ui
    signal minimize
    signal toggle
    signal close
    spacing: 3 * u

    component Slot: Bounce {
        id: slot
        property bool danger: false
        property point exit
        signal leaving
        width: 28 * buttons.u
        height: 32 * buttons.u
        shrink: .92 * .97
        cursor: Qt.ArrowCursor
        onWent: if (!Theme.still) { exit = watch.last; leaving() }
        HoverHandler { id: watch; property point last; onPointChanged: if (hovered) last = point.position }
        Plate { anchors.fill: parent; radius: 9 * buttons.u; color: slot.hovered ? (slot.danger ? "#e55353" : Theme.field) : "transparent" }
    }

    Slot {
        id: mini
        objectName: "minimize"
        tip: "最小化"
        near: maxi.hovered
        onClicked: buttons.minimize()
        // 一根橡皮筋，被鼠标带走一点再弹回来
        property real pull: 0
        property real ux: 0
        property real uy: 0
        onLeaving: {
            const k = 16 / line.width, mx = (exit.x - line.x) * k - 8, my = (exit.y - line.y) * k - 8, len = Math.hypot(mx, my) || 1
            ux = mx / len; uy = my / len
            twang.restart()
        }
        readonly property var curve: Theme.springCurve(380, 7)
        SequentialAnimation {
            id: twang
            NumberAnimation { target: mini; property: "pull"; from: 0; to: 1; duration: 130; easing: Curves.grab }
            NumberAnimation { target: mini; property: "pull"; from: 1; to: 0; duration: mini.curve.duration; easing: Curves.twang }
        }
        Shape {
            id: line
            anchors.centerIn: parent
            width: 14 * buttons.u
            height: width
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                id: band
                readonly property real k: line.width / 16
                readonly property real p: mini.pull
                strokeColor: Theme.ink
                strokeWidth: 1.5 * k
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                startX: (3 + mini.ux * p * (mini.ux > 0 ? .8 : 2.8)) * k
                startY: (8 + mini.uy * p * .9) * k
                PathQuad { x: (13 + mini.ux * band.p * (mini.ux > 0 ? 2.8 : .8)) * band.k; y: (8 + mini.uy * band.p * .9) * band.k; controlX: (8 + mini.ux * band.p * 1.8) * band.k; controlY: (8 + mini.uy * band.p * 5.5) * band.k }
            }
        }
    }
    Slot {
        id: maxi
        objectName: "maximize"
        tip: buttons.maximized ? "还原" : "最大化"
        near: mini.hovered || shut.hovered
        onClicked: buttons.toggle()
        onLeaving: whirl.restart()
        readonly property var curve: Theme.springCurve(240, 10)
        property real at: 1
        NumberAnimation { id: whirl; target: maxi; property: "at"; from: 0; to: 1; duration: maxi.curve.duration + 120 }
        readonly property real kick: at >= 1 ? 0 : Theme.sample(curve.kick, at)
        readonly property real lead: at >= 1 ? 0 : Theme.sample(curve.kick, Math.min(1, at + 4 / 60))
        Item {
            id: glyph
            anchors.centerIn: parent
            width: 14 * buttons.u
            height: width
            readonly property real k: width / 16
            // 最大化以后前面的方框挪到左下，后面那条边从右上画出来
            property real m: buttons.maximized ? 1 : 0
            property real drawn: buttons.maximized ? 1 : 0
            Behavior on m { enabled: !Theme.still; NumberAnimation { duration: 360; easing: Curves.ease } }
            Behavior on drawn { enabled: !Theme.still; SequentialAnimation { PauseAnimation { duration: buttons.maximized ? 120 : 0 } NumberAnimation { duration: buttons.maximized ? 420 : 260; easing: buttons.maximized ? Curves.ease : Curves.leave } } }
            transform: [
                Scale { origin.x: glyph.width / 2; origin.y: glyph.height / 2; xScale: (1 + maxi.kick * .2) * (1 + maxi.lead * .14); yScale: (1 + maxi.kick * .2) * (1 - maxi.lead * .14) },
                Rotation { origin.x: glyph.width / 2; origin.y: glyph.height / 2; angle: maxi.at >= 1 ? 0 : Theme.sample(maxi.curve.step, maxi.at) * 90 }
            ]
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: glyph.drawn > .001 ? 1 : 0
                ShapePath {
                    scale: Qt.size(glyph.k, glyph.k)
                    strokeColor: Theme.ink
                    strokeWidth: 1.5 * glyph.k
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap
                    trim.end: glyph.drawn
                    PathSvg { path: "M5.5 5V4.5a1.5 1.5 0 0 1 1.5-1.5h5a1.5 1.5 0 0 1 1.5 1.5v5a1.5 1.5 0 0 1-1.5 1.5H11.5" }
                }
            }
            Rectangle {
                readonly property real w: 1.5
                x: (3 - w / 2) * glyph.k
                y: (3 + 2.5 * glyph.m - w / 2) * glyph.k
                width: (10 - 2.5 * glyph.m + w) * glyph.k
                height: width
                radius: (1 + w / 2) * glyph.k
                color: "transparent"
                border.color: Theme.ink
                border.width: w * glyph.k
                antialiasing: true
            }
        }
    }
    Slot {
        id: shut
        objectName: "close"
        tip: "关闭"
        danger: true
        near: maxi.hovered
        onClicked: buttons.close()
        onLeaving: { from = angle % 360; to = from + 1080 + (360 - from % 360) % 360; spin.restart() }
        property real from: 0
        property real to: 0
        property real at: 1
        readonly property real eased: spin.running ? spinEase(at) : 1
        readonly property real angle: from + (to - from) * eased
        property var curve: [.07, .83, .16, 1]
        function spinEase(x) { return Motion.bezier(curve, x) }
        NumberAnimation { id: spin; target: shut; property: "at"; from: 0; to: 1; duration: 1350 }
        Repeater {
            // 拖影：转得快时散开，慢下来就收拢
            model: spin.running ? [[30, .5], [60, .3], [90, .16], [120, .07]] : []
            Icon {
                required property var modelData
                anchors.centerIn: parent
                size: 14 * buttons.u
                name: "winClose"
                rotation: shut.from - modelData[0] + (shut.to - shut.from + modelData[0]) * shut.eased
                opacity: modelData[1] * (shut.eased < .32 ? 1 - .65 * shut.eased / .32 : shut.eased < .62 ? .35 * (1 - (shut.eased - .32) / .3) : 0)
            }
        }
        Icon { anchors.centerIn: parent; size: 14 * buttons.u; name: "winClose"; color: shut.hovered ? "white" : Theme.ink; rotation: shut.angle }
    }
}
