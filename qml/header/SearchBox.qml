import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core

// 搜索框。左边能拖着改宽度，拖动时像果冻一样被压扁再弹回来；空着时鼠标放上去会冒出一句话
Item {
    id: box
    readonly property real u: Theme.ui
    property bool sized: Prefs.searchWidth > 0
    property real room: 640
    property alias text: input.text
    readonly property alias editing: input.editing
    readonly property alias hovered: hover.hovered
    property bool busy: false
    // 拖动中的宽度（未放大的像素）；0 表示没在拖
    property real live: 0
    signal submitted(string text)
    signal opened
    signal moveChoice(int by)
    signal escaped

    implicitHeight: 35.04 * u
    scale: Theme.bounce && hovered && !grip.pressed ? 1.03 : 1
    transformOrigin: Item.Right
    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }

    function focusInput() { input.forceActiveFocus() }
    function leave() { box.parent.forceActiveFocus() }

    // ---- 果冻：宽度追着鼠标走，有最高速度；越快压得越扁，停下来带着余波弹回去
    property real goal: 0
    property real speed: 0
    property real squash: 1
    property real squashSpeed: 0
    FrameAnimation {
        id: jelly
        running: false
        onTriggered: {
            const dt = Math.min(.034, frameTime || .016), top = 900
            if (box.goal && box.live) {
                const want = Math.max(-top, Math.min(top, (box.goal - box.live) * 14))
                box.speed += (want - box.speed) * Math.min(1, dt * 18)
                const step = box.speed * dt
                if (Math.abs(box.goal - box.live) < .3 && Math.abs(box.speed) < 6) { box.live = box.goal; box.speed = 0 }
                else box.live += Math.abs(step) > Math.abs(box.goal - box.live) ? box.goal - box.live : step
            }
            const rest = 1 - Math.min(.3, Math.abs(box.speed) / top * .3)
            box.squashSpeed += (-150 * (box.squash - rest) - 4.2 * box.squashSpeed) * dt
            box.squash += box.squashSpeed * dt
            if (!grip.pressed && box.live === box.goal && Math.abs(box.squash - 1) < .002 && Math.abs(box.squashSpeed) < .01) {
                stop()
                box.squash = 1; box.squashSpeed = 0
                box.live = 0
            }
        }
    }

    Item {
        id: plate
        anchors.fill: parent
        transform: Scale { origin.x: plate.width; origin.y: plate.height / 2; yScale: Math.max(.66, Math.min(1.22, box.squash)) }
        Shade { corner: 13.5 * box.u; blur: Theme.liftBlur * box.u; offset: Qt.vector2d(0, 3 * box.u); color: Theme.lift }
        Shade { visible: Theme.dark; corner: 13.5 * box.u; blur: 9 * box.u; color: "#06ffffff" }
        Plate {
            anchors.fill: parent
            radius: 13.5 * box.u
            color: Theme.sheen(Theme.field)
            borderColor: input.editing ? Theme.accent : "transparent"
            borderWidth: input.editing ? 1 : 0
        }
    }

    TextLine {
        id: input
        name: "searchInput"
        anchors { left: parent.left; leftMargin: 13.6 * box.u; right: go.left; rightMargin: 2 * box.u; top: parent.top; bottom: parent.bottom }
        px: 12 * box.u
        maximumLength: 100
        onEditingChanged: if (editing) box.opened()
        onEdited: box.opened()
        onAccepted: box.submitted(text)
        onEscaped: box.escaped()
        onUp: box.moveChoice(-1)
        onDown: box.moveChoice(1)
    }

    // ---- 占位文字和俏皮话
    Item {
        id: words
        anchors { left: parent.left; leftMargin: 13.6 * box.u; right: go.left; rightMargin: 2 * box.u; top: parent.top; bottom: parent.bottom }
        visible: input.blank
        property bool shown: false
        property string line
        readonly property bool want: box.hovered && !input.text
        onWantChanged: {
            if (want && !shown) { line = App.nextQuip(); if (!line) return; shown = true; leaveLine.stop(); enterLine.restart() }
            else if (!want && shown) { shown = false; enterLine.stop(); leaveLine.restart() }
        }
        Label {
            id: plain
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            text: "搜索你感兴趣的内容"
            color: Theme.dark ? "#757575" : "#757575"
            px: 12 * box.u
            elide: Text.ElideRight
            property real gone: 0
            property real shift: 0
            opacity: 1 - gone
            transform: Translate { x: plain.shift * box.u }
        }
        Item {
            id: reveal
            property real part: 0
            property real shift: 0
            property real haze: 0
            clip: true
            width: parent.width * part
            height: parent.height
            visible: part > 0
            Label {
                id: quip
                x: reveal.shift * box.u
                anchors.verticalCenter: parent.verticalCenter
                width: words.width
                text: words.line
                color: Theme.muted
                px: Math.max(10.5, Math.min(12, 12 * words.width / Math.max(1, measure.implicitWidth))) * box.u
                elide: Text.ElideRight
                layer.enabled: reveal.haze > .05
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 8; blur: Math.min(1, reveal.haze / 8) }
            }
            Label { id: measure; visible: false; px: 12 * box.u; text: words.line }
        }
        ParallelAnimation {
            id: enterLine
            NumberAnimation { target: plain; property: "gone"; to: 1; duration: Theme.still ? 1 : 300; easing: Curves.ease }
            NumberAnimation { target: plain; property: "shift"; to: 10; duration: Theme.still ? 1 : 300; easing: Curves.ease }
            SequentialAnimation {
                PropertyAction { target: reveal; property: "part"; value: 0 }
                PauseAnimation { duration: Theme.still ? 0 : 150 }
                ParallelAnimation {
                    NumberAnimation { target: reveal; property: "part"; from: 0; to: 1; duration: Theme.still ? 1 : 560; easing: Curves.sweep }
                    NumberAnimation { target: reveal; property: "shift"; from: -22; to: 0; duration: Theme.still ? 1 : 560; easing: Curves.sweep }
                    NumberAnimation { target: reveal; property: "haze"; from: 3; to: 0; duration: Theme.still ? 1 : 560; easing: Curves.sweep }
                }
            }
        }
        ParallelAnimation {
            id: leaveLine
            NumberAnimation { target: reveal; property: "part"; to: 0; duration: Theme.still ? 1 : 270; easing: Curves.retreat }
            NumberAnimation { target: reveal; property: "shift"; to: -10; duration: Theme.still ? 1 : 270; easing: Curves.retreat }
            SequentialAnimation {
                PropertyAction { target: plain; property: "shift"; value: -8 }
                PauseAnimation { duration: Theme.still ? 0 : 230 }
                ParallelAnimation {
                    NumberAnimation { target: plain; property: "gone"; to: 0; duration: Theme.still ? 1 : 320; easing: Curves.ease }
                    NumberAnimation { target: plain; property: "shift"; to: 0; duration: Theme.still ? 1 : 320; easing: Curves.ease }
                }
            }
        }
    }

    Bounce {
        id: go
        anchors { right: parent.right; rightMargin: 7 * box.u; verticalCenter: parent.verticalCenter }
        width: 28 * box.u
        height: 28 * box.u
        shrink: .92 * .97
        tip: "搜索"
        onClicked: box.submitted(input.text)
        Icon { anchors.centerIn: parent; size: 20 * box.u; name: "search"; color: Theme.muted; opacity: box.busy ? 0 : 1 }
        // 正在搜：一个小圈在转
        Loader {
            anchors.centerIn: parent
            active: box.busy
            sourceComponent: Shape {
                id: ring
                width: 16 * box.u; height: width
                preferredRendererType: Shape.CurveRenderer
                component Arc: ShapePath { property real from; property real sweep; fillColor: "transparent"; strokeWidth: 2 * box.u; capStyle: ShapePath.FlatCap; PathAngleArc { centerX: ring.width / 2; centerY: ring.width / 2; radiusX: 7 * box.u; radiusY: 7 * box.u; startAngle: from; sweepAngle: sweep } }
                Arc { strokeColor: Theme.line; from: -45; sweep: 270 }
                Arc { strokeColor: Theme.accent; from: 225; sweep: 90 }
                RotationAnimator on rotation { from: 0; to: 360; duration: 700; loops: Animation.Infinite; running: !Theme.still }
            }
        }
    }
    HoverHandler { id: hover }

    // ---- 左边的把手
    Item {
        x: -7 * box.u
        width: 12 * box.u
        height: parent.height
        Rectangle {
            id: bar
            x: 5 * box.u
            anchors.verticalCenter: parent.verticalCenter
            width: 3 * box.u
            height: 16 * box.u
            radius: 2 * box.u
            readonly property bool on: grip.containsMouse || grip.pressed
            color: on ? Theme.accent : Theme.muted
            opacity: on ? 1 : 0
            transform: Scale { origin.y: bar.height / 2; yScale: bar.stretch }
            property real stretch: on ? 1.15 : .6
            Behavior on opacity { NumberAnimation { duration: 180; easing: Curves.quick } }
            Behavior on stretch { enabled: !Theme.still; NumberAnimation { duration: 240; easing: Curves.ease } }
        }
        MouseArea {
            id: grip
            objectName: "searchGrip"
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            preventStealing: true
            property real startX: 0
            property real startW: 0
            onPressed: mouse => {
                startX = mapToGlobal(mouse.x, 0).x
                startW = box.width / box.u
                box.goal = box.live = startW
                box.speed = 0
                if (!Theme.still) jelly.start()
            }
            onPositionChanged: mouse => {
                if (!pressed) return
                box.goal = Math.max(140, Math.min(box.room, startW + (startX - mapToGlobal(mouse.x, 0).x) / box.u))
                if (Theme.still) { box.live = box.goal; Prefs.searchWidth = Math.round(box.goal) }
            }
            onReleased: { Prefs.searchWidth = Math.round(box.goal); if (Theme.still) box.live = 0; else box.squashSpeed += 1.2 }
            onDoubleClicked: { box.goal = 0; box.live = 0; Prefs.searchWidth = 0; if (!Theme.still) { box.squashSpeed -= 2; jelly.start() } }
        }
    }
}
