import QtQuick
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core

// 代码弹幕（模式 9，B站叫 BAS）：一段小脚本，定义几个文字、按钮、图形，再写它们怎么动。语法见 github.com/bilibili/bas。
// 每个元素的样子都由「现在放到第几秒」算出来，所以暂停、拖进度、变速都对得上
Item {
    id: rain
    property VideoView view
    property bool on: true
    // [{ id, at, text }]
    property var codes: []
    signal seek(real at)
    signal visit(string url)
    clip: true

    // ---- 读脚本
    function words(text) {
        const out = [], rule = /\s+|\/\/[^\n]*|\/\*[\s\S]*?\*\/|("(?:[^"\\]|\\[\s\S])*"|'(?:[^'\\]|\\[\s\S])*')|((?:\d+(?:\.\d+)?|\.\d+)(?:ms|[smh])(?:(?:\d+(?:\.\d+)?|\.\d+)(?:ms|[smh]))*)(?![\w.])|(-?0[xX][0-9a-fA-F]+)|(-?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][-+]?\d+)?)(%?)|([A-Za-z_$][\w$]*)|([{}\[\]=,;])/y
        while (rule.lastIndex < text.length) {
            const from = rule.lastIndex, hit = rule.exec(text)
            if (!hit) throw "第 " + from + " 个字看不懂"
            if (hit[1] !== undefined) out.push({ kind: "text", value: hit[1].slice(1, -1).replace(/\\([\s\S])/g, (_, c) => ({ n: "\n", t: "\t", r: "" })[c] ?? c) })
            else if (hit[2] !== undefined) { let sum = 0; hit[2].replace(/([\d.]+)(ms|[smh])/g, (_, n, u) => { sum += Number(n) * ({ ms: .001, s: 1, m: 60, h: 3600 })[u]; return "" }); out.push({ kind: "time", value: sum }) }
            else if (hit[3] !== undefined) out.push({ kind: "number", value: Number(hit[3]) })
            else if (hit[4] !== undefined) out.push(hit[5] ? { kind: "part", value: Number(hit[4]) / 100 } : { kind: "number", value: Number(hit[4]) })
            else if (hit[6] !== undefined) out.push({ kind: "name", value: hit[6] })
            else if (hit[7] !== undefined && hit[7] !== ";") out.push({ kind: hit[7], value: hit[7] })
        }
        return out
    }
    // 读成 { parts: { 名字: { type, first, tracks, life } }, total }
    function read(text) {
        if (text.length > 200000) throw "太长"
        const list = words(text), parts = {}, order = []
        let at = 0, props, chain
        const peek = () => list[at]?.kind, is = name => list[at]?.kind === "name" && list[at].value === name
        const take = kind => { const one = list[at++]; if (!one || kind && one.kind !== kind) throw "这里该是 " + kind; return one }
        const value = () => {
            if (peek() === "[") { at++; const v = value(); let ease = ""; if (peek() === ",") { at++; ease = take("text").value } take("]"); return Object.assign({}, v, { ease: ease }) }
            const one = take()
            if (one.kind === "name") return { kind: "object", type: one.value, value: peek() === "{" ? props() : {} }
            if (!["text", "time", "number", "part"].includes(one.kind)) throw "值不对"
            return one
        }
        props = () => { const out = {}; take("{"); while (peek() !== "}") { const name = take("name").value; take("="); out[name] = value(); if (peek() === ",") at++ } at++; return out }
        // 一组动画从 from 开始，返回什么时候结束
        const unit = from => {
            let end = from
            if (peek() === "{") { at++; while (peek() !== "}") end = Math.max(end, chain(from)); at++; return end }
            if (!is("set")) throw "这里该是 set"
            at++
            const who = take("name").value, change = props(), time = take(); let ease = "linear"
            if (time.kind !== "time" && time.kind !== "number") throw "没写多久"
            if (peek() === ",") { at++; ease = take("text").value }
            end = from + Math.max(0, time.value)
            const part = parts[who]
            if (part) {
                part.life = Math.max(part.life, end)
                for (const name in change) { const track = part.tracks[name] = (part.tracks[name] ?? []).filter(s => s.from !== from); track.push({ from: from, to: end, value: change[name], ease: change[name].ease || ease }) }
            }
            return end
        }
        chain = from => { let end = unit(from); while (is("then")) { at++; end = unit(end) } return end }
        while (at < list.length) {
            if (is("def")) {
                at++
                const type = take("name").value, name = take("name").value
                if (!["text", "button", "path"].includes(type)) throw "没有 " + type
                parts[name] = { name: name, type: type, first: props(), tracks: {}, life: 0 }
                order.push(name)
                if (order.length > 400) throw "太多了"
            } else chain(0)
        }
        let total = 0
        for (const name of order) {
            const part = parts[name], set = part.first.duration
            part.life = set && (set.kind === "time" || set.kind === "number") ? set.value : part.life || 4
            for (const track in part.tracks) part.tracks[track].sort((a, b) => a.from - b.from)
            total = Math.max(total, part.life)
        }
        return { parts: order.map(n => parts[n]), total: total }
    }

    // ---- 算样子
    function curve(name, k) {
        const known = { "ease": [.25, .1, .25, 1], "ease-in": [.42, 0, 1, 1], "ease-out": [0, 0, .58, 1], "ease-in-out": [.42, 0, .58, 1] }
        const own = /^cubic-bezier\(([^)]*)\)$/.exec(name), p = known[name] ?? own?.[1].split(",").map(Number)
        if (!p || p.length !== 4 || p.some(isNaN) || k <= 0 || k >= 1) return Math.max(0, Math.min(1, k))
        const at = (a, b, t) => 3 * a * t * (1 - t) * (1 - t) + 3 * b * t * t * (1 - t) + t * t * t
        let low = 0, high = 1
        for (let i = 0; i < 24; i++) { const mid = (low + high) / 2; if (at(p[0], p[2], mid) < k) low = mid; else high = mid }
        return at(p[1], p[3], (low + high) / 2)
    }
    function number(v, base) { return !v ? 0 : v.kind === "part" ? v.value * base : Number(v.value) || 0 }
    // 一个能渐变的数在 t 秒时是多少。base：百分比是相对谁的
    function slide(part, name, other, base, t) {
        let now = part.first[name] ? number(part.first[name], base) : other
        for (const s of part.tracks[name] ?? []) {
            if (t < s.from) break
            const to = number(s.value, base)
            if (t >= s.to) { now = to; continue }
            now += (to - now) * curve(s.ease, (t - s.from) / (s.to - s.from))
            break
        }
        return now
    }
    // 不能渐变的，到点就换
    function jump(part, name, t) { let now = part.first[name]; for (const s of part.tracks[name] ?? []) if (t >= s.from) now = s.value; return now }
    function paint(value, alpha) { const v = Math.max(0, Math.min(0xffffff, Math.round(value))); return Qt.rgba((v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255, alpha) }
    // 颜色按三个通道分别渐变
    function tint(part, name, other, t) {
        const rgb = v => [v >> 16 & 255, v >> 8 & 255, v & 255]
        let now = rgb(part.first[name] ? number(part.first[name], 1) : other)
        for (const s of part.tracks[name] ?? []) {
            if (t < s.from) break
            const to = rgb(number(s.value, 1)), k = t >= s.to ? 1 : curve(s.ease, (t - s.from) / (s.to - s.from))
            now = now.map((v, i) => v + (to[i] - v) * k)
            if (k < 1) break
        }
        return Qt.rgba(now[0] / 255, now[1] / 255, now[2] / 255, 1)
    }

    // ---- 现在该有哪几段
    property var plays: []
    property int broken: 0
    onCodesChanged: {
        const out = []
        broken = 0
        for (const c of codes.slice(0, 500)) try { const plan = read(c.text); if (plan.parts.length) out.push({ id: c.id, at: c.at, plan: plan }) } catch (e) { broken++ }
        plays = out
        pick()
    }
    property real clock: 0
    property var live: []
    function pick() {
        const now = on ? plays.filter(p => clock >= p.at && clock < p.at + p.plan.total) : []
        if (now.length !== live.length || now.some((p, i) => p !== live[i])) live = now
    }
    onOnChanged: pick()
    // 播放位置一秒报不了几十次，中间的自己往前走，差多了再对齐
    FrameAnimation {
        running: rain.on && rain.visible && rain.plays.length > 0 && !!rain.view && rain.view.ready && !rain.view.paused && !rain.view.waiting && !rain.view.ended
        onTriggered: { const real_ = rain.view.position, next = rain.clock + frameTime * rain.view.speed; rain.clock = Math.abs(next - real_) > .12 ? real_ : next; rain.pick() }
    }
    Connections { target: rain.view; enabled: rain.plays.length > 0; function onPositionChanged() { if (rain.view.paused || Math.abs(rain.view.position - rain.clock) > .3) { rain.clock = rain.view.position; rain.pick() } } }

    Repeater {
        id: stages
        model: rain.live
        Item {
            id: stage
            required property var modelData
            readonly property real t: rain.clock - modelData.at
            property var made: ({})
            anchors.fill: parent
            Repeater {
                model: stage.modelData.plan.parts
                Item {
                    id: one
                    required property var modelData
                    readonly property var part: modelData
                    readonly property real t: stage.t
                    readonly property string up: part.first.parent?.value ?? ""
                    readonly property Item home: stage.made[up] ?? stage
                    parent: home
                    Component.onCompleted: { const all = Object.assign({}, stage.made); all[part.name] = one; stage.made = all }
                    visible: t < part.life && (!up || !!stage.made[up])
                    z: rain.number(part.first.zIndex, 1)
                    readonly property real big: { const v = rain.jump(part, "fontSize", t); return Math.max(1, v ? rain.number(v, home.width) : 25) }
                    readonly property real ax: rain.number(part.first.anchorX, 1)
                    readonly property real ay: rain.number(part.first.anchorY, 1)
                    width: body.item?.width ?? 0; height: body.item?.height ?? 0
                    x: rain.slide(part, "x", 0, home.width, t) - ax * width
                    y: rain.slide(part, "y", 0, home.height, t) - ay * height
                    opacity: part.type === "text" ? Math.max(0, Math.min(1, rain.slide(part, "alpha", 1, 1, t))) : 1
                    transform: [
                        Rotation { origin.x: one.ax * one.width; origin.y: one.ay * one.height; axis { x: 0; y: 0; z: 1 } angle: rain.slide(one.part, "rotateZ", 0, 1, one.t) },
                        Rotation { origin.x: one.ax * one.width; origin.y: one.ay * one.height; axis { x: 0; y: 1; z: 0 } angle: rain.slide(one.part, "rotateY", 0, 1, one.t) },
                        Rotation { origin.x: one.ax * one.width; origin.y: one.ay * one.height; axis { x: 1; y: 0; z: 0 } angle: rain.slide(one.part, "rotateX", 0, 1, one.t) },
                        Scale { origin.x: one.ax * one.width; origin.y: one.ay * one.height; xScale: rain.slide(one.part, "scale", 1, 1, one.t); yScale: xScale }
                    ]
                    Loader { id: body; sourceComponent: one.part.type === "text" ? letters : one.part.type === "button" ? knob : figure }
                    Component {
                        id: letters
                        Text {
                            text: String(rain.jump(one.part, "content", one.t)?.value ?? "请输入内容")
                            textFormat: Text.PlainText
                            color: rain.tint(one.part, "color", 0xffffff, one.t)
                            font { family: one.part.first.fontFamily?.value || Prefs.dmFont; pixelSize: one.big; bold: (one.part.first.bold?.value ?? 1) !== 0 }
                            lineHeight: 1.125
                            style: rain.number(one.part.first.strokeWidth, 1) > 0 ? Text.Outline : (one.part.first.textShadow?.value ?? 1) !== 0 ? Text.Raised : Text.Normal
                            styleColor: rain.number(one.part.first.strokeWidth, 1) > 0 ? rain.paint(one.part.first.strokeColor?.value ?? 0xffffff, 1) : "#b3000000"
                        }
                    }
                    Component {
                        id: knob
                        Rectangle {
                            objectName: "codeKnob"
                            width: said.implicitWidth + one.big * 1.2; height: said.implicitHeight + one.big * .5; radius: one.big * .2; antialiasing: true
                            color: rain.paint(one.part.first.fillColor?.value ?? 0xffffff, rain.number(one.part.first.fillAlpha ?? { value: 1 }, 1))
                            Text { id: said; anchors.centerIn: parent; textFormat: Text.PlainText; text: String(rain.jump(one.part, "text", one.t)?.value ?? "请输入内容"); font { family: Prefs.dmFont; pixelSize: one.big } color: rain.paint(one.part.first.textColor?.value ?? 0, rain.number(one.part.first.textAlpha ?? { value: 1 }, 1)) }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rain.press(one.part.first.target) }
                        }
                    }
                    Component {
                        id: figure
                        Item {
                            id: art
                            readonly property var box: { const b = String(one.part.first.viewBox?.value ?? "").trim().split(/[\s,]+/).map(Number); return b.length === 4 && b.every(v => !isNaN(v)) && b[2] > 0 && b[3] > 0 ? b : null }
                            readonly property real askW: rain.number(one.part.first.width, one.home.width)
                            readonly property real askH: rain.number(one.part.first.height, one.home.height)
                            readonly property real k: !box ? 1 : askW > 0 && askH > 0 ? Math.min(askW / box[2], askH / box[3]) : askW > 0 ? askW / box[2] : askH > 0 ? askH / box[3] : 1
                            width: box ? askW > 0 ? askW : box[2] * k : pen.boundingRect.width; height: box ? askH > 0 ? askH : box[3] * k : pen.boundingRect.height
                            Shape {
                                id: pen
                                preferredRendererType: Shape.CurveRenderer
                                x: art.box ? -art.box[0] * art.k : 0; y: art.box ? -art.box[1] * art.k : 0
                                transform: Scale { xScale: art.k; yScale: art.k }
                                ShapePath {
                                    strokeWidth: rain.number(one.part.first.borderWidth, 1) > 0 ? rain.number(one.part.first.borderWidth, 1) / art.k : -1
                                    strokeColor: rain.paint(one.part.first.borderColor?.value ?? 0, rain.number(one.part.first.borderAlpha ?? { value: 1 }, 1))
                                    fillColor: rain.paint(one.part.first.fillColor?.value ?? 0xffffff, rain.number(one.part.first.fillAlpha ?? { value: 1 }, 1))
                                    PathSvg { path: String(one.part.first.d?.value ?? "") }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    // 按钮：跳到这个视频的某一秒，或者去别的视频、番剧
    function press(target) {
        if (target?.kind !== "object") return
        const of = name => Number(target.value[name]?.value) || 0
        if (target.type === "seek") seek(of("time"))
        else if (target.type === "av" && of("av") > 0) visit("https://www.bilibili.com/video/av" + of("av") + "/?p=" + Math.max(1, of("page")) + (of("time") ? "&t=" + of("time") : ""))
        else if (target.type === "bangumi" && (of("episodeId") || of("seasonId"))) visit("https://www.bilibili.com/bangumi/play/" + (of("episodeId") ? "ep" + of("episodeId") : "ss" + of("seasonId")))
    }
    // 测试用：现在画着的每个元素
    function state() {
        const out = []
        for (let i = 0; i < stages.count; i++) { const s = stages.itemAt(i); for (const name in s?.made ?? {}) { const o = s.made[name], p = o.mapToItem(rain, 0, 0); if (o.visible) out.push({ name: name, x: Math.round(o.x), y: Math.round(o.y), w: Math.round(o.width), h: Math.round(o.height), alpha: Math.round(o.opacity * 100) / 100, text: o.part.type === "text" ? String(jump(o.part, "content", o.t)?.value ?? "") : "", at: [Math.round(p.x), Math.round(p.y)] }) } }
        return { code: true, plays: plays.length, broken: broken, live: live.length, parts: out, clock: clock, wide: rain.width, tall: rain.height }
    }
}
