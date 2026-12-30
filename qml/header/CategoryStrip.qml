import QtQuick
import QtQuick.Effects
import BiliSpace
import BiliSpace.Core
import "Motion.js" as Motion

// 分区一个个弹出来；收起时被吸回箭头里
Item {
    id: strip
    readonly property var all: ["番剧", "国创", "漫画", "直播", "动画", "游戏", "音乐", "舞蹈", "鬼畜", "知识", "科技", "美食", "生活", "影视", "电影", "电视剧", "纪录片", "专栏"]
    readonly property var chosen: Prefs.categorySelection.map(i => all[i]).filter(Boolean)
    readonly property real u: Theme.ui
    readonly property real rate: 1.14
    property bool open: false
    property Item target
    property real clock: 0
    property real span: 0
    property int snag: -1
    property bool alwaysSnag: false
    readonly property bool busy: runner.running
    signal picked(string name)
    signal chooseSettings

    visible: open || busy
    // 字离开自己那一截就看不见：往右不会露到搜索框下面，收起时从 Logo 后面过去，不会叠在上面
    clip: true

    // 放得下就按原来的间距；差一点放不下就挤一挤，挤到底还放不下才左右滚
    readonly property real letters: { let sum = 0; for (let i = 0; i < links.count; i++) sum += links.itemAt(i)?.wide ?? 0; return sum }
    readonly property real gap: { const each = links.count ? (width - letters) / links.count : 20 * u; return each >= 20 * u || each < 8 * u ? 20 * u : each }
    // 停下来以后会不会露出来。不会露的，动画里也不许露
    function seen(i) { const it = links.itemAt(i); return !!it && it.x + gap / 2 - flick.contentX < width - 18 * u && it.x + it.width - flick.contentX > 0 }

    function show() {
        open = true
        const curve = Theme.springCurve(320, 11), gap = Math.min(32, 420 / Math.max(1, chosen.length))
        plan = { open: true, curve: curve, gap: gap }
        span = curve.duration + gap * chosen.length
        if (Theme.still) return
        // 等原来那几个字快走完了再出来，不然两排字叠在一起
        clock = -170
        runner.restart()
    }
    // 返回主导航可以回来的时刻：最后一个字快被吸进去的时候
    function hide() {
        open = false
        if (Theme.still || !chosen.length) return 0
        const gap = Math.min(24, 160 / Math.max(1, chosen.length))
        snag = chosen.length > 1 && (alwaysSnag || Math.random() < .01) ? Math.floor(Math.random() * chosen.length) : -1
        const aim = target.mapToItem(strip, target.width / 2, target.height / 2), steps = []
        let free = 0, turn = 0
        const turns = []
        span = 0
        for (let i = 0; i < links.count; i++) {
            const it = links.itemAt(i), dx = aim.x - (it.x + it.width / 2 - flick.contentX), dy = aim.y - (it.y + it.height / 2)
            const s = i === snag ? Motion.stuck(dx, dy) : Motion.swallow(dx, dy)
            steps.push(s)
            turns.push(turn)
            if (!seen(i)) continue
            span = Math.max(span, turn * gap + s.ms)
            free = Math.max(free, turn * gap + s.ms * (i === snag ? .97 : .92))
            turn++
        }
        plan = { open: false, steps: steps, turns: turns, gap: gap }
        clock = 0
        runner.restart()
        return free / rate
    }
    property var plan: null
    // 测试用：现在看得见的字，各在哪、多透明
    function words() { const out = []; for (let i = 0; i < links.count; i++) { const it = links.itemAt(i), p = pose(i, clock); if (p.o > .05) out.push({ text: it.modelData, x: Math.round(it.x + gap / 2 - flick.contentX + p.x), rest: Math.round(it.x + gap / 2 - flick.contentX), right: Math.round(it.x + gap / 2 + it.wide - flick.contentX), o: Math.round(p.o * 100) / 100 }) } return out }
    function pose(i, now) {
        if (!plan || !busy) return Motion.REST
        if (!seen(i)) return Object.assign({}, Motion.REST, { o: 0 })
        const t = now - (plan.open ? i : plan.turns[i] ?? i) * plan.gap
        if (plan.open) {
            const at = Math.max(0, t) / plan.curve.duration, v = Theme.sample(plan.curve.step, at), n = plan.curve.kick.length - 1
            const wobble = Theme.sample(plan.curve.kick, Math.min(1, at + 3 / n)) * .12, s = .7 + .3 * v
            return { x: -(1 - v) * 34 * u, y: 0, r: 0, sx: s * (1 + wobble), sy: s * (1 - wobble), o: Math.min(1, Math.max(0, v * 1.8)), b: Math.max(0, 1 - v) * 6 }
        }
        const step = plan.steps[i]
        return step ? Motion.frame(step.frames, t / step.ms) : Motion.REST
    }
    FrameAnimation {
        id: runner
        onTriggered: {
            strip.clock += frameTime * 1000 * strip.rate
            if (strip.clock >= strip.span) stop()
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: row.width
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        Row {
            id: row
            height: parent.height
            Repeater {
                id: links
                model: strip.chosen
                Item {
                    id: link
                    required property int index
                    required property string modelData
                    readonly property var now: strip.pose(index, strip.clock)
                    readonly property real wide: word.implicitWidth
                    width: wide + strip.gap
                    height: row.height
                    Item {
                        id: body
                        width: parent.width
                        height: 32 * strip.u
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: link.now.o
                        scale: tap.pressed ? .92 : Theme.bounce && over.hovered ? 1.16 : Theme.bounce && ((links.count > link.index + 1 && links.itemAt(link.index + 1)?.hot) || (link.index > 0 && links.itemAt(link.index - 1)?.hot)) ? 1.03 : 1
                        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                        transform: [
                            Scale { origin.x: body.width / 2; origin.y: body.height / 2; xScale: link.now.sx; yScale: link.now.sy },
                            Rotation { origin.x: body.width / 2; origin.y: body.height / 2; angle: link.now.r },
                            Translate { x: link.now.x; y: link.now.y }
                        ]
                        layer.enabled: strip.busy && link.now.b > .05
                        layer.effect: MultiEffect { blurEnabled: true; blurMax: 12; blur: Math.min(1, link.now.b / 12); autoPaddingEnabled: true }
                        Label { id: word; anchors.centerIn: parent; text: link.modelData; color: over.hovered ? Theme.accent : Theme.muted; px: 14 * strip.u; line: 20 * strip.u }
                    }
                    readonly property bool hot: over.hovered
                    HoverHandler { id: over; enabled: strip.open; cursorShape: Qt.PointingHandCursor }
                    Tap { id: tap; enabled: strip.open; onTapped: strip.picked(link.modelData) }
                }
            }
            Label { visible: !strip.chosen.length; anchors.verticalCenter: parent.verticalCenter; leftPadding: 6 * strip.u; text: "未选择分区 · 前往设置"; color: Theme.muted; px: 12 * strip.u
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: strip.chooseSettings() } }
        }
        WheelHandler { onWheel: event => flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - (event.angleDelta.y || event.angleDelta.x) / 2)) }
    }
    // 右边渐隐
    Rectangle {
        visible: flick.contentWidth > flick.width + 1
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: 16 * strip.u
        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(Theme.bg, 0) } GradientStop { position: 1; color: Theme.bg } }
    }
}
