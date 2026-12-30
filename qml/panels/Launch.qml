import QtQuick
import BiliSpace
import BiliSpace.Core

// 播放器换大小时的放大和缩回：全屏、网页全屏、宽屏，视频页和直播间共用。
// 进全屏：先把整个窗口拍一张垫在原处，窗口铺满屏幕，四周透明还看得到桌面，视频从原来的框长到全屏；
// 退出反过来：先缩回去，最后才把窗口换回来。换大小、重新排版都在图下面做，看不到跳动。
// 画面用的是播放器自己的实时纹理，动的时候不改播放器的大小，超分、弹幕都不用重来
Item {
    id: fly
    property Item root
    property var host
    property bool on: false
    property Item target: null
    // 窗口大小变不变
    property bool whole: false
    property bool back: false
    property real k: 0
    // 测试时放慢了看
    property real pace: 1
    // 三个都是屏幕上的位置
    property rect from
    property rect to
    property rect home
    property real corner: 0
    property var picture: null
    // 进全屏前拍的那张，退出还要用
    property var kept: null
    property var change: null
    property int frames: -1
    onOnChanged: if (target?.view) target.view.layered = on
    readonly property bool allowed: Prefs.fullscreenMotion && !Theme.still
    visible: on
    z: 5e6
    function spot(item) { const p = item.mapToGlobal(0, 0); return Qt.rect(p.x, p.y, item.width, item.height) }
    // 屏幕上的位置换成现在窗口里的。窗口一动就重新算
    function here(r) { const watch = [host.x, host.y, host.width, host.height], p = Qt.point(r.x - host.x, r.y - host.y); return Qt.rect(p.x, p.y, r.width, r.height) }
    function box() { return on ? [Math.round(cradle.x), Math.round(cradle.y), Math.round(cradle.width), Math.round(cradle.height)] : [] }
    function mix(a, b) { return a + (b - a) * k }

    // 从 was 换到 want，act 是真正去换
    function go(item, was, want, act) {
        if (on || late.running) { end(); return act() }
        const full = was === "full" || want === "full"
        if (!allowed || !host.visible || item.width < 40 || full && was === "full" && kept?.was !== want) { kept = null; return act() }
        target = item; change = act; whole = full; back = full && was === "full"; k = 0; frames = -1
        from = spot(item)
        if (back) {
            picture = kept.picture; home = kept.home; corner = kept.corner; to = kept.from
            on = true
            grow.restart()
            return
        }
        home = Qt.rect(host.x, host.y, host.width, host.height)
        corner = host.rounded ? 32 : 0
        late.restart()
        const sharp = Screen.devicePixelRatio
        root.grabToImage(got => { if (!late.running) return; late.stop(); begin(got) }, Qt.size(Math.round(root.width * sharp), Math.round(root.height * sharp)))
        // 位置要抄一份：直接放 from 进去，它会一直跟着 from 变
        const still = r => Qt.rect(r.x, r.y, r.width, r.height)
        if (full) kept = { was: was, from: still(from), home: still(home), corner: corner, picture: null }
    }
    // 拍不到就直接换，不能卡住
    Timer { id: late; interval: 250; onTriggered: { const act = fly.change; fly.end(); act?.() } }
    function begin(got) {
        picture = got
        if (whole && kept) kept = Object.assign({}, kept, { picture: got })
        on = true
        // 图先画出来一次，再去换大小
        frames = 1
        steady.restart()
    }
    readonly property bool sized: !whole || !host.veiled && (back ? host.visibility !== Window.FullScreen && Math.abs(host.width - home.width) < 3 : host.visibility === Window.FullScreen && Math.abs(host.width - Screen.width) < 3)
    // 大小换好、又画过两次，才往下走。最多等半秒
    Timer { id: steady; interval: 900; onTriggered: fly.next() }
    Connections {
        target: fly.host
        enabled: fly.on && fly.frames >= 0
        function onFrameSwapped() { if (fly.change === null && !fly.sized) return; if (--fly.frames < 0) fly.next() }
    }
    function next() {
        if (!on) return
        frames = -1; steady.stop()
        if (change) { const act = change; change = null; act(); frames = 2; steady.restart(); return }
        if (back) return end()
        to = spot(target)
        grow.restart()
    }
    NumberAnimation { id: grow; target: fly; property: "k"; from: 0; to: 1; duration: (fly.back ? 340 : fly.whole ? 420 : 340) * fly.pace; easing: Curves.ease; onFinished: if (fly.back) fly.next(); else fly.end() }
    function end() {
        grow.stop(); late.stop(); steady.stop()
        on = false; frames = -1; change = null; target = null; k = 0; picture = null
        if (back) kept = null
        back = false
    }

    Rectangle { anchors.fill: parent; visible: fly.whole; color: "black"; opacity: fly.back ? 1 - fly.k : fly.k }
    Image { id: shot; visible: false; source: fly.picture?.url ?? ""; cache: false; mipmap: false }
    ShaderEffect {
        readonly property rect at: fly.here(fly.home)
        visible: shot.status === Image.Ready
        x: at.x; y: at.y; width: at.width; height: at.height
        // 全屏时视频会盖住它；窗口不变的，慢慢换成新的排版
        opacity: fly.whole ? 1 : 1 - fly.k
        readonly property var source: shot
        readonly property real round_: 0
        readonly property real power: 2.8284271
        readonly property size size: Qt.size(width, height)
        readonly property vector4d radii: Qt.vector4d(fly.corner, fly.corner, fly.corner, fly.corner)
        readonly property size crop: Qt.size(1, 1)
        fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/picture.frag.qsb"
    }
    Item {
        id: cradle
        readonly property rect a: fly.here(fly.from)
        readonly property rect b: fly.here(fly.to)
        x: fly.mix(a.x, b.x); y: fly.mix(a.y, b.y)
        width: fly.mix(a.width, b.width); height: fly.mix(a.height, b.height)
        clip: true
        Rectangle { anchors.fill: parent; color: "black" }
        ShaderEffectSource {
            readonly property real wide: fly.target?.width ?? 1
            readonly property real tall: fly.target?.height ?? 1
            // 视频在框里有黑边，框的形状又在变。按画面本身的宽度来放大，黑边才能接得上
            readonly property real shape: { const f = fly.target?.view?.facts; return f?.dwidth > 0 && f?.dheight > 0 ? f.dwidth / f.dheight : 16 / 9 }
            function film(w, h) { return Math.min(w, h * shape) }
            readonly property real fit: fly.mix(film(cradle.a.width, cradle.a.height), film(cradle.b.width, cradle.b.height)) / Math.max(1, film(wide, tall))
            anchors.centerIn: parent
            width: wide * fit; height: tall * fit
            sourceItem: fly.on ? fly.target : null
            hideSource: fly.on && !fly.whole
            live: true; smooth: true
            // HDR 视频比普通白亮的地方，8 位存不下
            format: Hdr.live ? ShaderEffectSource.RGBA16F : ShaderEffectSource.RGBA8
        }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
}
