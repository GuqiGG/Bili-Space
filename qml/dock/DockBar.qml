import QtQuick
import BiliSpace
import BiliSpace.Core

// 视频坞本身：一条圆角底板，前面是回首页，后面是打开过的视频。
// 大小、弹簧和时间都照旧版（Web_ver/src/dock55.hpp），一样是每一帧自己算，中途改主意也接得上
Item {
    id: bar
    readonly property int tileSide: 44
    readonly property int pad: 8
    readonly property int gap: 8
    property real s: 1
    // 横着放在窗口底边（最大化时），不然是竖着的一条
    property bool island: false
    // 正在看视频：多一个回首页的按钮，鼠标走开一会儿缩成一条细线
    property bool filming: false
    // 该不该露出来，由外面按鼠标位置定
    property bool wanted: false
    signal home
    signal pick(int no)
    signal drop(int no)

    property int hovered: -2
    property int pressed: -2
    property bool onCross: false
    property bool armed: false
    readonly property bool inside: mouse.containsMouse
    readonly property bool holding: pressed !== -2
    property double leftAt: 0

    property real shown: 0
    property real homeShown: 0
    property real homeGrow: 1
    property real homeGrowV: 0
    property real pill: pad * 2 + tileSide
    property real pillV: 0
    property real fold: 0
    property real foldV: 0
    property real tip: 0
    property string tipText
    // 标题该对准哪里（沿着坞的方向）
    readonly property real tipAt: { const t = hovered >= 0 ? tiles.itemAt(hovered) : null; return t ? (t.spot + tileSide / 2) * s : lastTip }
    property real lastTip: 0
    onTipAtChanged: lastTip = tipAt
    readonly property bool moving: beat.running
    readonly property int count: rows.count

    readonly property real length: Math.max(pad * 2 + tileSide * .5, pill) * s
    readonly property real thick: (pad * 2 + tileSide) * s
    width: island ? length : thick
    height: island ? thick : length
    visible: shown > .01

    ListModel { id: rows }
    // 换上现在的单子。关掉的先留在原位，缩小淡出以后才拿走；返回是不是多了新的
    function sync(list) {
        let more = false
        for (let i = 0; i < rows.count; i++) {
            const old = rows.get(i), now = list.find(e => e.no === old.no)
            if (!now) { rows.setProperty(i, "leaving", true); rows.setProperty(i, "active", false); continue }
            for (const key of ["title", "cover", "active"]) if (old[key] !== now[key]) rows.setProperty(i, key, now[key])
        }
        const have = []
        for (let i = 0; i < rows.count; i++) have.push(rows.get(i).no)
        for (const e of list) if (!have.includes(e.no)) { rows.append(Object.assign({ leaving: false }, e)); more = true }
        if (hovered >= 0 && hovered < rows.count) tipText = rows.get(hovered).title
        kick()
        return more
    }
    function kick() { beat.running = true }
    function vanish() { shown = 0; tip = 0; hovered = pressed = -2; armed = onCross = false; beat.running = false }
    onWantedChanged: kick()
    onFilmingChanged: kick()
    onIslandChanged: { fold = foldV = 0; kick() }
    onHoveredChanged: { if (hovered >= 0 && hovered < rows.count) tipText = rows.get(hovered).title; kick() }
    onPressedChanged: kick()
    onOnCrossChanged: kick()
    onArmedChanged: kick()

    FrameAnimation { id: beat; running: false; onTriggered: bar.tick(Math.max(.001, Math.min(.032, frameTime))) }
    // 鼠标离开两秒半以后缩起来
    Timer { id: folding; interval: 2600; onTriggered: bar.kick() }

    function tick(dt) {
        let busy = false
        const calm = Theme.still
        const move = (v, to, tau) => { let n = v + (to - v) * (1 - Math.exp(-dt / tau)); if (Math.abs(n - to) < .002) n = to; if (n !== v) busy = true; return n }
        const spring = (v, speed, to, k, d) => {
            for (let i = 0; i < 2; i++) { speed += (k * (to - v) - d * speed) * dt / 2; v += speed * dt / 2 }
            if (Math.abs(to - v) < .0008 && Math.abs(speed) < .01) { v = to; speed = 0 } else busy = true
            return [v, speed]
        }
        const bounce = (v, speed, to) => calm ? spring(v, speed, to, 300, 2 * Math.sqrt(300)) : spring(v, speed, to, 560, 23)
        const glide = (v, speed, to) => calm ? spring(v, speed, to, 320, 2 * Math.sqrt(320)) : spring(v, speed, to, 420, 31)
        shown = move(shown, wanted ? 1 : 0, .06)
        homeShown = move(homeShown, filming ? 1 : 0, .07);
        [homeGrow, homeGrowV] = bounce(homeGrow, homeGrowV, hovered === -1 ? (pressed === -1 ? .94 : 1.12) : 1)
        let along = pad + homeShown * (tileSide + gap), live = 0
        const gone = []
        for (let i = 0; i < rows.count; i++) {
            const t = tiles.itemAt(i)
            if (!t) continue
            if (t.spot < 0) t.spot = along
            if (t.leaving) {
                [t.grow, t.growV] = bounce(t.grow, t.growV, .55)
                t.alpha = move(t.alpha, 0, .06); t.hover = move(t.hover, 0, .05)
                if (t.alpha < .02) gone.push(i)
                continue
            }
            live++
            // 指着的鼓起来，挨着的也跟着大一点；按住 Alt 指着就缩一点、淡一点，表示点一下就关
            const far = hovered < 0 ? 9 : Math.abs(i - hovered), mine = i === hovered
            let to = (t.active ? 1.08 : 1) + (far === 0 ? .16 : far === 1 ? .03 : 0)
            if (i === pressed) to = .94
            if (armed && mine) to = .86;
            [t.spot, t.spotV] = glide(t.spot, t.spotV, along);
            [t.grow, t.growV] = bounce(t.grow, t.growV, to)
            t.alpha = move(t.alpha, armed && mine ? .62 : 1, .07)
            t.hover = move(t.hover, mine ? 1 : 0, .06)
            along += tileSide + gap
        }
        for (const i of gone.reverse()) { rows.remove(i); if (hovered >= i) hovered = hovered === i ? -2 : hovered - 1 }
        const idle = Date.now() - leftAt
        const small = island && filming && !inside && idle > 2500
        if (island && filming && !inside && !small) folding.restart();
        [fold, foldV] = glide(fold, foldV, small ? 1 : 0)
        const want = pad * 2 + homeShown * (tileSide + gap) + (live ? live * tileSide + (live - 1) * gap : 0);
        [pill, pillV] = glide(pill, pillV, live ? want : Math.max(want - gap * homeShown, pad * 2 + tileSide))
        tip = move(tip, hovered >= 0 ? 1 : 0, .05)
        if (!busy) beat.running = false
    }

    // ---- 画出来
    readonly property real folded: Math.max(0, Math.min(1, fold))
    readonly property real inner: shown * (1 - Math.min(1, folded * 1.6))
    Rectangle {
        id: body
        width: bar.width + (72 * bar.s - bar.width) * bar.folded
        height: bar.height + (6 * bar.s - bar.height) * bar.folded
        x: (bar.width - width) / 2; y: bar.height - height
        radius: Math.min(20 * bar.s, height / 2)
        opacity: bar.shown
        color: Theme.dark ? "#ec202024" : "#f0fcfcfd"
        Shade { z: -1; corner: body.radius * 1.3; blur: 22 * bar.s * (1 - bar.folded * .6); offset: Qt.vector2d(0, 6 * bar.s); color: "#70000000" }
    }
    Item {
        anchors.fill: parent
        opacity: bar.inner
        visible: opacity > .01
        Item {
            id: house
            readonly property real grow: bar.homeGrow * (.6 + .4 * bar.homeShown)
            x: bar.island ? bar.pad * bar.s : (bar.width - width) / 2
            y: bar.island ? (bar.height - height) / 2 : bar.pad * bar.s
            width: bar.tileSide * bar.s; height: width
            scale: grow; opacity: bar.homeShown; visible: opacity > .01
            Shade { corner: 12 * bar.s; blur: 8 * bar.s; offset: Qt.vector2d(0, 3 * bar.s); color: "#48000000" }
            Rectangle { anchors.fill: parent; radius: 12 * bar.s; color: "#fb7299" }
            Icon { anchors.centerIn: parent; size: parent.width * .56; name: "spaceTv"; color: "white" }
            Icon { anchors.centerIn: parent; size: parent.width * .56; name: "spaceEyes"; color: "#fb7299" }
        }
        Rectangle {
            readonly property real at: (bar.pad + bar.tileSide + bar.gap / 2) * bar.s
            x: bar.island ? at - .5 * bar.s : bar.width / 2 - 10 * bar.s
            y: bar.island ? bar.height / 2 - 10 * bar.s : at - .5 * bar.s
            width: (bar.island ? 1 : 20) * bar.s; height: (bar.island ? 20 : 1) * bar.s
            opacity: bar.homeShown
            color: Theme.dark ? "#22ffffff" : "#1a000000"
        }
        Repeater {
            id: tiles
            model: rows
            DockTile {
                s: bar.s
                x: bar.island ? spot * s : (bar.width - width) / 2
                y: bar.island ? (bar.height - height) / 2 : spot * s
                hot: index === bar.hovered && (bar.onCross || bar.armed)
            }
        }
    }

    // ---- 鼠标。关闭标记有一点露在外面，所以范围比底板大一圈
    function hit(x, y) {
        const along = bar.island ? x : y, across = bar.island ? y : x
        const over = hovered >= 0 && fold < .5 ? tiles.itemAt(hovered) : null
        if (over && !over.leaving) {
            const half = 22 * s * over.grow, r = 10 * s, cx = over.x + 22 * s + half - r * .3, cy = over.y + 22 * s - half + r * .3
            if ((x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r * 1.3) return [hovered, true]
        }
        if (across < 0 || across > thick || along < 0 || along > length || fold > .5) return [-2, false]
        if (homeShown > .5 && along >= pad * s && along <= (pad + tileSide) * s) return [-1, false]
        for (let i = 0; i < rows.count; i++) {
            const t = tiles.itemAt(i)
            if (t && !t.leaving && along >= (t.spot - gap / 2) * s && along <= (t.spot + tileSide + gap / 2) * s) return [i, false]
        }
        return [-2, false]
    }
    MouseArea {
        id: mouse
        readonly property real over: 9 * bar.s
        anchors { fill: parent; margins: -over }
        enabled: bar.shown > .3
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: bar.hovered >= -1 ? Qt.PointingHandCursor : undefined
        function look(m) { const [n, cross] = bar.hit(m.x - over, m.y - over); bar.hovered = n; bar.onCross = cross; return n }
        onPositionChanged: m => { look(m); bar.armed = bar.hovered >= 0 && !!(m.modifiers & Qt.AltModifier) }
        onExited: { bar.hovered = bar.pressed = -2; bar.onCross = bar.armed = false; bar.leftAt = Date.now(); bar.kick() }
        onEntered: bar.kick()
        onPressed: m => { look(m); if (m.button === Qt.LeftButton) bar.pressed = bar.onCross ? -4 : bar.hovered }
        onCanceled: bar.pressed = -2
        onReleased: m => {
            const was = bar.pressed, n = look(m)
            bar.pressed = -2
            if (n >= 0 && (m.button === Qt.MiddleButton || (m.modifiers & Qt.AltModifier) || (bar.onCross && was === -4))) return bar.drop(rows.get(n).no)
            if (m.button !== Qt.LeftButton || bar.onCross || n !== was) return
            if (n === -1) bar.home(); else if (n >= 0) bar.pick(rows.get(n).no)
        }
        onWheel: wheel => wheel.accepted = true
    }
    // 坞不拿键盘，所以指着的时候自己看 Alt 按没按
    Timer { interval: 40; repeat: true; running: bar.hovered >= 0 && !App.testing; onTriggered: bar.armed = Shell.alt() }
    // 每个视频在哪儿，测试用
    function state() {
        const out = []
        for (let i = 0; i < rows.count; i++) { const t = tiles.itemAt(i); out.push({ title: t.title, cover: t.cover, active: t.active, leaving: t.leaving, x: t.x + t.width / 2, y: t.y + t.height / 2, grow: t.grow }) }
        return { shown: shown, fold: fold, home: homeShown, tiles: out, hovered: hovered, tip: tip > .5 ? tipText : "", moving: moving, width: width, height: height, s: s }
    }
}
