import QtQuick
import BiliSpace
import BiliSpace.Core

// 礼物的全屏特效。一个一个放，自己送的排在前面；太多了就丢掉后来的
Item {
    id: fx
    property bool on: false
    property var queue: []
    // 正在放的：{ video, plan, mine, name }
    property var now: null
    property var plan: null
    property int played: 0
    onOnChanged: if (!on) clear()
    function clear() { queue = []; now = plan = null }
    function add(gift, effect, mine) {
        if (!on) return
        const found = Fx.find(String(gift ?? ""), String(effect ?? ""))
        if (!found.video) return
        const one = Object.assign({ mine: mine }, found), at = mine ? queue.filter(q => q.mine).length : queue.length
        if (!mine && queue.length >= 6) return
        queue = queue.slice(0, at).concat([one], queue.slice(at))
        if (!now) next()
    }
    function next() {
        plan = null
        now = queue[0] ?? null
        queue = queue.slice(1)
        if (now) { guard.restart(); Fx.plan(now.plan) } else guard.stop()
    }
    Connections { target: Fx; function onPlanned(address, plan) { if (!fx.now || fx.plan || address !== fx.now.plan) return; if (plan.width > 0) fx.plan = plan; else fx.next() } }
    // 卡住了不能一直等
    Timer { id: guard; interval: 25000; onTriggered: fx.next() }
    // 播放器放完留半分钟，后面还有就不用重开
    Timer { id: idle; interval: 30000; running: !fx.now }
    Loader {
        id: stage
        active: fx.on && (!!fx.now || idle.running && fx.played > 0)
        anchors.fill: parent
        sourceComponent: Item {
            id: floor
            readonly property var plan: fx.plan
            readonly property real k: plan ? Math.min(width / plan.width, height / plan.height) : 1
            function begin() { if (plan && fx.now) film.open(fx.now.video, "", 0) }
            onPlanChanged: if (plan) begin(); else film.close()
            Component.onCompleted: begin()
            VideoView {
                id: film
                muted: true
                layered: true
                width: Math.max(1, Math.round((floor.plan?.videoW ?? 2) * floor.k)); height: Math.max(1, Math.round((floor.plan?.videoH ?? 2) * floor.k))
                onEndedChanged: if (ended && fx.plan) { fx.played++; fx.next() }
                onFailed: fx.next()
            }
            ShaderEffectSource { id: sheet; sourceItem: film; hideSource: true; live: true; visible: false; width: film.width; height: film.height }
            ShaderEffect {
                anchors.centerIn: parent
                width: (floor.plan?.width ?? 0) * floor.k; height: (floor.plan?.height ?? 0) * floor.k
                visible: !!floor.plan && film.ready && !film.ended
                function box(r) { return Qt.vector4d(r?.[0] ?? 0, r?.[1] ?? 0, r?.[2] ?? 1, r?.[3] ?? 1) }
                readonly property var source: sheet
                readonly property vector4d paint: box(floor.plan?.paint)
                readonly property vector4d clear: box(floor.plan?.clear)
                fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/fx.frag.qsb"
            }
        }
    }
    readonly property bool showing: !!stage.item && !!plan
}
