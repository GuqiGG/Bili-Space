import QtQuick
import QtQuick.Window
import BiliSpace
import BiliSpace.Core

// 播放器：画面、弹幕、控制栏和快捷键。要放什么由 VideoPage 决定
FocusScope {
    id: stage
    property alias view: view
    property alias danmaku: rain
    // normal wide web full
    property string mode: "normal"
    // [{ id, name, vip, locked }]，从高到低
    property var qualities: []
    property int quality: 0
    property var shots: null
    property string title
    property bool hasNext: false
    property bool hasPrev: false
    // 画面在小窗里
    property bool floating: false
    // 缩在页面右下角
    property bool tiny: false
    // 智能防挡的遮罩文件
    property string shadeAddress
    readonly property alias shade: shade
    readonly property bool pipRain: Prefs.pipDanmaku && pip.width >= Prefs.pipDanmakuMinWidth
    readonly property bool big: mode === "web" || mode === "full"
    readonly property real u: big ? 1.28 : 1
    signal pickQuality(int id)
    signal ask(string mode)
    signal next
    signal prev
    // 从小窗回来
    signal home
    signal say(string text)
    signal visit(string url)
    signal send(string text)
    // like coin favorite，对应 Q W E
    signal deed(string what)
    readonly property Item popLayer: pops

    // ---- 控制栏什么时候出现：鼠标动一下就出来，停两秒半收起
    property bool awake: true
    readonly property bool pinned: view.paused || view.ended || bar.busy || bar.hovered || low.over || slipHover.hovered || menus
    readonly property bool menus: rate.menu.open || clarity.menu.open || sound.menu.open || cc.menu.open || pen.menu.open || gear.menu.open || superb.menu.open || smooth.menu.open || style.menu.open || words.editing
    readonly property bool shown: !tiny && (awake || pinned)
    // 设置里让控制条一直留着
    readonly property bool barUp: shown || Prefs.progressAlways && !floating && !tiny
    property alias captions: captions
    property alias thrill: thrill
    function wake() { awake = true; doze.restart() }
    Timer { id: doze; interval: 2500; running: true; onTriggered: if (!stage.pinned) stage.awake = false; else restart() }

    function time(s) { s = Math.max(0, Math.floor(s)); const two = n => String(n).padStart(2, "0"); return (s >= 3600 ? two(Math.floor(s / 3600)) + ":" : "") + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) }
    readonly property alias said: bubble.text
    function hint(text) { bubble.text = text; bubble.opacity = 1; fade.restart() }
    function toggle() { view.paused = view.ended ? false : !view.paused }
    function jump(by) { const to = Math.max(0, Math.min(view.duration, view.position + by)); view.seek(to) }
    // 0 到 200。100 以上是放大，和旧版一样记在「音量增益」里
    readonly property int loud: Prefs.playerMuted ? 0 : Math.round(Prefs.playerVolume * Prefs.volumeBoost / 100)
    function setLoud(value) {
        const v = Math.max(0, Math.min(200, Math.round(value)))
        Prefs.playerVolume = Math.min(100, v)
        Prefs.volumeBoost = Math.max(100, v)
        Prefs.playerMuted = false
        hint("音量 " + v + "%")
    }
    function louder(by) { setLoud(loud + by) }
    function setSpeed(value) { const v = Math.round(value * 100) / 100; Prefs.playerSpeed = Math.round(v * 100); hint("倍速 " + v + "×") }
    // 长按 → 临时加速，松手恢复
    property bool rushing: false
    readonly property real base: Prefs.fixedPlaybackSpeed ? 2 : Prefs.playerSpeed / 100
    Binding { target: view; property: "speed"; value: stage.rushing ? stage.rush : stage.base }
    Binding { target: view; property: "volume"; value: Prefs.playerVolume * Prefs.volumeBoost / 100 }
    Binding { target: view; property: "muted"; value: Prefs.playerMuted }
    Binding { target: view; property: "balanced"; value: Prefs.soundBalance }
    onRushingChanged: if (!rushing) held.stop()
    // 按住 0.3 秒算长按。暂停着就先放起来，松手以后接着放，和官方一样
    Timer { id: held; interval: 300; onTriggered: { stage.rush = Prefs.holdSpeed / 100; rate_.rate = ""; stage.rushing = true; if (view.paused) view.paused = false } }

    // ---- 画质增强：超分和补帧
    // 这个视频是不是动画，「自动识别」时用
    property bool anime: false
    // 左右对比时分割线的位置，0 是没在对比；原尺寸观影
    property real split: 0
    property bool pixels: false
    // 显卡驱动不支持共享画面的（很老的显卡）没有这两项
    readonly property bool boostable: view.facts.shared !== false
    readonly property bool rtx: view.rtx()
    readonly property string superWay: Prefs.srMode === "off" || Prefs.srScale < 2 || pixels ? "off" : (Prefs.srMode === "auto" ? rtx : Prefs.srMode === "nvidia") ? "rtx" : Prefs.srModel === "anime" || Prefs.srModel === "auto" && anime ? "anime" : "general"
    Binding { target: view; property: "enhance"; value: ({ sr: stage.superWay, fine: Prefs.srMode === "quality", scale: stage.superWay === "rtx" ? 4 : Prefs.srScale, fi: stage.pixels ? "off" : Prefs.fiMode, fps: Prefs.fiFps, split: stage.split }) }
    property string lastSuper: "auto"
    function setSuper(mode) {
        if (mode !== "off") { lastSuper = mode; pixels = false; if (Prefs.srScale < 2) Prefs.srScale = 2 } else split = 0
        if (Prefs.srMode !== "off" && mode === "off") lastSuper = Prefs.srMode
        Prefs.srMode = mode
        hint(mode === "off" ? "超分已关闭" : "超分：" + ({ auto: "自动", nvidia: "NVIDIA RTX", performance: "性能", quality: "质量" })[mode])
    }
    function setSmooth(mode) {
        if (mode !== "off") { Prefs.fiEngine = mode; pixels = false }
        Prefs.fiMode = mode
        hint(mode === "off" ? "补帧已关闭" : mode === "flow" ? "补帧：光流" : "补帧已开启（最高 " + Prefs.fiFps + " 帧）")
    }
    onPixelsChanged: if (pixels && !big) ask("full")
    onSuperWayChanged: if (superWay === "off") split = 0

    focus: true
    // Q 按下和松开；发弹幕；复制带时间的地址
    signal holding(bool down)
    signal type
    signal copyAt
    // 按 C：打开、收起评论。chatting 是评论正开在全屏旁边
    signal chat
    property bool chatting: false
    // 多少人正在看
    property string online
    // 键盘还给播放器。输入框也在播放器这个焦点范围里，不先放掉它，键盘又会回到它那儿
    function rest() { words.focus = false; forceActiveFocus() }
    function write() { if (stage.big && words.visible && words.parent.visible && Account.signedIn) words.forceActiveFocus(); else type() }
    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        const once = !event.isAutoRepeat, shift = event.modifiers & Qt.ShiftModifier
        event.accepted = true
        switch (event.key) {
        case Qt.Key_Space: case Qt.Key_K: case Qt.Key_MediaTogglePlayPause: if (once) stage.toggle(); break
        case Qt.Key_MediaPlay: view.paused = false; break
        case Qt.Key_MediaPause: case Qt.Key_MediaStop: view.paused = true; break
        case Qt.Key_Left: stage.jump(-5); break
        case Qt.Key_Right: if (once) held.restart(); break
        // 按住 → 的时候，上下是换倍速
        case Qt.Key_Up: if (stage.rushing) stage.hurry(.5); else stage.louder(5); break
        case Qt.Key_Down: if (stage.rushing) stage.hurry(-.5); else stage.louder(-5); break
        case Qt.Key_F: if (once) stage.ask(stage.mode === "full" ? "normal" : "full"); break
        case Qt.Key_Q: if (once) stage.holding(true); break
        case Qt.Key_W: if (once) stage.deed("coin"); break
        case Qt.Key_E: if (once) stage.deed("favorite"); break
        case Qt.Key_Return: case Qt.Key_Enter: if (once) stage.write(); break
        case Qt.Key_C: if (once) stage.chat(); break
        case Qt.Key_Escape: if (keys.open || stats.open || context.open) keys.open = stats.open = context.open = false; else if (stage.chatting) stage.chat(); else if (stage.big) stage.ask("normal"); else event.accepted = false; break
        case Qt.Key_M: if (once) { Prefs.playerMuted = !Prefs.playerMuted; stage.hint("音量 " + stage.loud + "%") } break
        case Qt.Key_D: if (once) { Prefs.dmOn = !Prefs.dmOn; stage.hint(Prefs.dmOn ? "弹幕已打开" : "弹幕已关闭") } break
        case Qt.Key_BracketLeft: case Qt.Key_MediaPrevious: if (stage.hasPrev) stage.prev(); break
        case Qt.Key_BracketRight: case Qt.Key_MediaNext: if (stage.hasNext) stage.next(); break
        // Shift + 1 和 Shift + 2，不同键盘报的键不一样
        case Qt.Key_Exclam: if (once) stage.setSpeed(1); break
        case Qt.Key_At: if (once) stage.setSpeed(2); break
        default:
            if (once && shift && (event.key === Qt.Key_1 || event.key === Qt.Key_2)) stage.setSpeed(event.key - Qt.Key_0)
            else if (once && !shift && Prefs.speedKeys && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) stage.setSpeed(event.key - Qt.Key_0)
            else event.accepted = false
        }
        if (event.accepted) stage.wake()
    }
    Keys.onReleased: event => {
        if (event.isAutoRepeat) return
        if (event.key === Qt.Key_Q) { event.accepted = true; stage.holding(false) }
        if (event.key !== Qt.Key_Right) return
        event.accepted = true
        const brief = held.running
        held.stop()
        if (rushing) rushing = false; else if (brief) jump(5)
    }
    // 长按 → 时的倍速，0.5 一档
    property real rush: 2
    function hurry(by) { rush = Math.max(.5, Math.min(8, rush + by)); rate_.rate = rush + "×" }
    onActiveFocusChanged: if (!activeFocus) { held.stop(); rushing = false }

    // ---- 画面和弹幕
    Rectangle { anchors.fill: parent; color: "black" }
    Item {
        id: picture
        anchors.fill: parent
        // 原尺寸观影：一个画面像素对一个屏幕像素，放不下才缩小
        readonly property real shrink: Math.min(1, width * Screen.devicePixelRatio / Math.max(1, view.facts.dwidth ?? 1), height * Screen.devicePixelRatio / Math.max(1, view.facts.dheight ?? 1))
        readonly property bool exact: stage.pixels && view.facts.dwidth > 0 && !stage.floating
        VideoView { id: view; onEnhanceLost: stage.say("这块显卡开不了超分和补帧，已经换回原来的画面"); anchors.centerIn: parent; width: picture.exact && parent === picture ? view.facts.dwidth * picture.shrink / Screen.devicePixelRatio : parent.width; height: picture.exact && parent === picture ? view.facts.dheight * picture.shrink / Screen.devicePixelRatio : parent.height; transform: Scale { origin.x: view.width / 2; xScale: Prefs.playerMirror ? -1 : 1 } }
    }
    // 弹幕和遮罩放一起，画中画时整个搬到小窗
    Item {
        id: sky
        anchors.fill: parent
        Item {
            id: cloud
            anchors.fill: parent
            DanmakuMask { id: shade; video: view; address: stage.shadeAddress; on: Prefs.dmShade && rain.on; width: 1; height: 1; visible: false }
            DanmakuLayer {
                id: rain
                anchors.fill: parent
                video: view
                on: Prefs.dmOn && !stage.tiny && (!stage.floating || stage.pipRain)
                opacity: Prefs.dmOpacity / 100
                size: Prefs.dmSize / 100
                area: Prefs.dmArea / 100
                pace: Prefs.dmPace / 100
                density: Prefs.dmDensity
                edge: Prefs.dmEdge
                hidden: Prefs.dmHidden
                words: Prefs.dmWords
                face: Prefs.dmFont
                heavy: Prefs.dmBold
                fitted: Prefs.dmFit
                spared: Prefs.dmSpare
                synced: Prefs.dmSync
                layer.enabled: shade.ready
                layer.effect: ShaderEffect {
                    readonly property var mask: shade
                    readonly property real flip: Prefs.playerMirror ? 1 : 0
                    // 画面在播放器里占哪一块，黑边不遮
                    readonly property vector4d area: {
                        const w = view.facts.width, h = view.facts.height, shape = w > 0 && h > 0 ? w / h : 16 / 9, mine = rain.width / Math.max(1, rain.height)
                        const x = mine > shape ? shape / mine : 1, y = mine > shape ? 1 : mine / shape
                        return Qt.vector4d((1 - x) / 2, (1 - y) / 2, x, y)
                    }
                    fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/dmmask.frag.qsb"
                }
            }
        }
    }

    // 鼠标出了播放器才马上收。不能看下面那层的 onExited：控制栏出来盖住它，它也会以为鼠标走了，于是收了又出、来回闪
    HoverHandler { id: inside; onHoveredChanged: if (!hovered && !stage.pinned) stage.awake = false }
    MouseArea {
        id: glass
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: stage.shown ? Qt.ArrowCursor : Qt.BlankCursor
        onPositionChanged: stage.wake()
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: stage.rest()
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) { context.x = Math.min(mouse.x, stage.width - context.width - 4); context.y = Math.min(mouse.y, stage.height - context.height - 4); context.open = true }
            else if (context.open) context.open = false
            else stage.toggle()
        }
        onDoubleClicked: mouse => { if (mouse.button !== Qt.LeftButton) return; stage.toggle(); stage.ask(stage.mode === "full" ? "normal" : "full") }
        onWheel: wheel => { if (stage.big) stage.louder(wheel.angleDelta.y > 0 ? 5 : -5); else wheel.accepted = false }
    }

    // ---- 代码弹幕。要在接鼠标的那层上面，里面的按钮才点得到
    CodeRain {
        id: code_
        anchors.fill: parent
        view: view
        on: Prefs.dmOn && !stage.floating && !stage.tiny && !Prefs.dmHidden.includes("special")
        visible: on; opacity: Prefs.dmOpacity / 100
        onSeek: at => view.seek(at)
        onVisit: url => stage.visit(url)
    }
    readonly property alias code: code_
    Connections { target: rain; function onCountChanged() { gather.restart() } }
    Timer { id: gather; interval: 300; onTriggered: { const all = rain.codes(); if (all.length || code_.codes.length) code_.codes = all } }

    Column {
        visible: stage.floating
        anchors.centerIn: parent
        spacing: 16
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "画中画"; color: "#b3ffffff"; px: 14 }
        PillButton { objectName: "pipHome"; anchors.horizontalCenter: parent.horizontalCenter; text: "退出画中画"; onClicked: stage.floating = false }
    }

    Captions { id: captions; view: view; visible: !stage.floating && !stage.tiny; lift: stage.barUp ? 66 * stage.u : 0; onSay: text => stage.say(text) }
    Thrill { id: thrill; view: view; rain: rain; u: stage.u; onSay: text => stage.hint(text) }
    // ---- 等数据。pending：地址还没拿到，也算在加载
    property bool pending: false
    LoadMark { id: loader; anchors.centerIn: parent; u: stage.u; on: (view.waiting || stage.pending) && stage.visible && !stage.floating }
    readonly property alias loader: loader
    // ---- 暂停时右下角的播放标志
    PauseMark {
        anchors { right: parent.right; rightMargin: 35 * stage.u; bottom: parent.bottom; bottomMargin: 62 * stage.u }
        width: 64 * stage.u; height: width
        on: view.paused && view.ready && !view.waiting && !stage.tiny
        onClicked: stage.toggle()
    }
    RateHint { id: rate_; objectName: "rateHint"; anchors.horizontalCenter: parent.horizontalCenter; y: 18 * stage.u; u: stage.u; on: stage.rushing }
    readonly property alias rateHint: rate_
    // ---- 操作提示
    Item {
        id: bubble
        property string text
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: parent.height * .12 }
        width: said.implicitWidth + 28; height: 36
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Timer { id: fade; interval: 900; onTriggered: bubble.opacity = 0 }
        Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc141414" }
        Label { id: said; anchors.centerIn: parent; text: bubble.text; color: "white"; px: 14; bold: true }
    }

    // ---- 左下角的提示条，可以带一个能点的词
    property var notice: null
    function tell(text, word, act) { notice = { text: text, word: word ?? "", act: act ?? null }; quiet.restart() }
    Timer { id: quiet; interval: 5000; onTriggered: stage.notice = null }
    Item {
        id: slip
        property var last: null
        readonly property var now: stage.notice ?? last
        Connections { target: stage; function onNoticeChanged() { if (stage.notice) slip.last = stage.notice } }
        x: 12; y: parent.height - (stage.barUp ? 72 * stage.u : 14) - height
        Behavior on y { NumberAnimation { duration: 200 } }
        width: line.width + 24 + 22; height: 32
        HoverHandler { id: slipHover }
        opacity: stage.notice ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "#cc141414" }
        Row {
            id: line
            x: 12; height: parent.height; spacing: 8
            Label { height: 32; text: slip.now?.text ?? ""; color: "white"; px: 13 }
            Label { objectName: "noticeAct"; visible: !!slip.now?.word; height: 32; text: slip.now?.word ?? ""; color: "#00aeec"; px: 13; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: { const act = slip.now.act; stage.notice = null; act?.() } } }
        }
        Icon { anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } size: 12; name: "close"; color: "#b3ffffff"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: stage.notice = null } }
    }

    // ---- 全屏时顶上的标题
    Item {
        width: parent.width; height: 80
        visible: opacity > 0
        opacity: stage.big && stage.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Rectangle { anchors.fill: parent; rotation: 180; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#99000000" } } }
        Label { x: 24; y: 18; width: parent.width - 48; raw: true; text: stage.title; color: "white"; px: 18; bold: true; elide: Text.ElideRight }
        Label { objectName: "bigOnline"; visible: !!stage.online; x: 24; y: 46; height: 20; text: stage.online + "人正在看"; color: "#ccffffff"; px: 13 }
    }

    // ---- 控制栏
    Item {
        id: panel
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 100 * stage.u
        // 鼠标停在控制栏上（渐变上面那截不算）就不收
        HoverHandler { id: low; readonly property bool over: hovered && point.position.y > 34 * stage.u }
        opacity: stage.barUp ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#b3000000" } } }
        MouseArea { anchors { fill: parent; topMargin: 40 * stage.u } hoverEnabled: true; acceptedButtons: Qt.LeftButton; onPositionChanged: stage.wake(); onExited: doze.restart() }

        // 鼠标停在进度条上时控制栏不能收：收了鼠标就落回画面上，它又弹出来，来回闪
        SeekBar { id: bar; objectName: "seekBar"; onHoveredChanged: stage.wake(); view: view; shots: stage.shots; hot: thrill.on ? thrill.points : []; u: stage.u; x: 12 * stage.u; width: parent.width - 24 * stage.u; y: parent.height - 60 * stage.u }
        Row {
            id: lead
            x: 12 * stage.u
            y: parent.height - 35 * stage.u
            StageButton { objectName: "prevPart"; visible: stage.hasPrev; u: stage.u; icon: "back1"; tip: "上一个 ([)"; onClicked: stage.prev() }
            StageButton { objectName: "playToggle"; u: stage.u; icon: view.paused || view.ended ? "playFull" : "pause"; onClicked: stage.toggle() }
            StageButton { visible: stage.hasNext; u: stage.u; icon: "skip"; tip: "下一个 (])"; onClicked: stage.next() }
            Label { id: when; leftPadding: 5; height: 22 * stage.u; text: stage.time(bar.busy ? bar.spot * view.duration : view.position) + " / " + stage.time(view.duration); color: "#ccffffff"; bold: true; px: 13 * (stage.big ? 1.14 : 1) }
        }
        // 网页全屏和全屏时，下面那条发弹幕的看不到了，搬一份进来
        Row {
            id: quill
            // 让开左边的时间和右边那排按钮：超过一小时的视频时间更长，窗口窄时先缩短输入框，再不够就收起来
            readonly property real start: Math.max(12 * stage.u + (36 + (stage.hasNext ? 36 : 0) + (stage.hasPrev ? 36 : 0)) * stage.u + 150, Math.ceil((lead.x + lead.width + 10) / 12) * 12)
            readonly property real spare: tail_.x - 14 - start
            readonly property real knobs: 4 * 36 * stage.u
            visible: stage.big && spare > knobs
            x: start
            y: parent.height - 35 * stage.u
            StageButton { u: stage.u; icon: Prefs.dmOn ? "dmOn" : "dmOff"; tip: Prefs.dmOn ? "关闭弹幕 (d)" : "开启弹幕 (d)"; onClicked: Prefs.dmOn = !Prefs.dmOn }
            StageButton { objectName: "bigThrill"; u: stage.u; icon: "bolt"; lit: thrill.on; tip: thrill.on ? "前方高能提醒：开" : "前方高能提醒：关"; onClicked: thrill.flip() }
            StageButton { id: pen; objectName: "bigDmPen"; u: stage.u; icon: "letter"; menu: DmStyle { button: pen } }
            StageButton { id: style; objectName: "bigDmStyle"; u: stage.u; icon: "dmSet"; menu: DanmakuPanel { button: style; shadeable: !!stage.shadeAddress; onSay: text => stage.say(text); onCalm: stage.rest() } }
            Item {
                objectName: "bigDmBox"
                width: Math.min(420, stage.width * .28, quill.spare - quill.knobs); height: 32
                visible: quill.spare - quill.knobs > 190
                y: -5
                Rectangle { anchors.fill: parent; radius: 8; color: "#33ffffff" }
                TextLine { id: words; name: "bigDmInput"; x: 12; width: parent.width - 74; height: 28; anchors.verticalCenter: parent.verticalCenter; px: 13; maximumLength: 100; color: "white"; hintColor: "#b3ffffff"; hint: Account.signedIn ? "发个友善的弹幕见证当下" : "请先登录"; onAccepted: { shoot.fire(); stage.rest() } onEscaped: stage.rest() }
                Item {
                    id: shoot
                    anchors.right: parent.right
                    width: 58; height: 32
                    function fire() { if (!words.text.trim()) return; stage.send(words.text.trim()); words.text = ""; stage.rest() }
                    Plate { anchors.fill: parent; topLeft: 0; bottomLeft: 0; topRight: 8; bottomRight: 8; plain: true; color: "#00aeec" }
                    Label { anchors.centerIn: parent; text: "发送"; color: "white"; px: 13; bold: true }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: shoot.fire() }
                }
            }
        }
        Row {
            id: tail_
            objectName: "stageTail"
            anchors { right: parent.right; rightMargin: 12 * stage.u }
            y: parent.height - 35 * stage.u
            spacing: 0

            StageButton {
                id: superb
                objectName: "superb"
                visible: stage.boostable
                u: stage.u
                text: "超分"
                lit: stage.superWay !== "off"
                onClicked: stage.setSuper(Prefs.srMode === "off" ? stage.lastSuper : "off")
                menu: StageMenu {
                    button: superb
                    width: 180; height: superList.implicitHeight
                    MenuList {
                        id: superList
                        tag: "super"
                        readonly property bool on: stage.superWay !== "off"
                        readonly property var modes: [["auto", Prefs.srMode === "auto" ? "自动（" + (stage.rtx ? "NVIDIA" : "性能") + "）" : "自动"], ["nvidia", "NVIDIA RTX"], ["performance", "性能"], ["quality", "质量"]]
                        items: [{ name: "toggle", text: "超分", flip: true, on: on, act: () => superb.clicked() }, { line: true }, { title: "模式" }]
                            .concat(modes.map(m => ({ name: m[0], text: m[1], on: on && Prefs.srMode === m[0], act: () => stage.setSuper(m[0]) })),
                                [{ line: true }, { title: stage.superWay === "rtx" ? "模型（用 NVIDIA 时不需要）" : "模型" }].concat([["auto", "自动识别"], ["anime", "动画（Anime4K）"], ["general", "通用"]].map(m => ({ name: "model-" + m[0], text: m[1], on: Prefs.srModel === m[0] && stage.superWay !== "rtx", dim: stage.superWay === "rtx", act: () => { Prefs.srModel = m[0]; stage.hint("超分模型：" + m[1]) } }))),
                                [{ line: true }, { name: "compare", text: "左右对比", on: stage.split > 0, act: () => { if (stage.split > 0) stage.split = 0; else if (on) stage.split = .5; else stage.hint("先打开超分才能对比") } },
                                    { name: "pixels", text: "原尺寸观影", on: stage.pixels, act: () => stage.pixels = !stage.pixels }, { name: "stats", text: "播放信息", on: stats.open, act: () => stats.open = !stats.open }])
                    }
                }
            }
            StageButton {
                id: smooth
                objectName: "smooth"
                visible: stage.boostable
                u: stage.u
                text: "补帧"
                lit: Prefs.fiMode !== "off" && !stage.pixels
                onClicked: stage.setSmooth(Prefs.fiMode === "off" ? (Prefs.fiEngine === "flow" ? "flow" : "rife") : "off")
                menu: StageMenu {
                    button: smooth
                    width: 196; height: smoothList.implicitHeight
                    MenuList {
                        id: smoothList
                        tag: "smooth"
                        readonly property bool on: Prefs.fiMode !== "off"
                        items: [{ name: "toggle", text: "补帧", flip: true, on: on, act: () => smooth.clicked() }, { line: true }, { title: "补帧方式" }]
                            .concat([["rife", "自动（AI 优先）"], ["flow", "光流（省显卡）"]].map(m => ({ name: m[0], text: m[1], on: on && Prefs.fiMode === m[0], act: () => stage.setSmooth(m[0]) })),
                                [{ line: true }, { title: "最高帧率（不超过屏幕刷新率）" }], [60, 120, 144, 240].map(n => ({ name: String(n), text: n + " 帧", on: on && Prefs.fiFps === n, act: () => { Prefs.fiFps = n; stage.setSmooth(on ? Prefs.fiMode : Prefs.fiEngine === "flow" ? "flow" : "rife"); stage.hint("补帧上限 " + n + " 帧") } })))
                    }
                }
            }
            Item { width: stage.boostable ? 7 : 0; height: 1 }
            StageButton {
                id: clarity
                objectName: "clarity"
                visible: stage.qualities.length > 0
                u: stage.u
                text: stage.qualities.find(q => q.id === stage.quality)?.name ?? "清晰度"
                menu: StageMenu {
                    button: clarity
                    width: 169; height: stage.qualities.length * 36
                    Column {
                        Repeater {
                            model: stage.qualities
                            Rectangle {
                                id: choice
                                required property var modelData
                                objectName: "quality-" + modelData.id
                                width: 169; height: 36
                                color: hot.hovered ? "#1affffff" : "transparent"
                                Label { x: 12; anchors.verticalCenter: parent.verticalCenter; text: choice.modelData.name; px: 13; bold: true; color: choice.modelData.id === stage.quality ? "#00aeec" : "white" }
                                Item {
                                    visible: !!choice.modelData.note
                                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    width: note.implicitWidth + 10; height: 16
                                    Rectangle { anchors.fill: parent; radius: 8; color: choice.modelData.note === "大会员" ? "#f25d8e" : "#4dffffff"; antialiasing: true }
                                    Label { id: note; anchors.centerIn: parent; text: choice.modelData.note ?? ""; color: "white"; px: 11 }
                                }
                                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                                Tap { onTapped: { clarity.menu.open = false; stage.pickQuality(choice.modelData.id) } }
                            }
                        }
                    }
                }
            }
            Item { width: 5; height: 1 }
            StageButton {
                id: rate
                objectName: "rate"
                u: stage.u
                text: stage.base === 1 ? "倍速" : stage.base + "x"
                width: 50 * (stage.big ? 1.14 : 1)
                menu: StageMenu {
                    button: rate
                    width: 100; height: 300
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 8; text: stage.base.toFixed(stage.base * 10 % 1 ? 2 : 1) + "x"; color: "white"; px: 13; bold: true }
                    Slider { x: 10; y: 24; width: 80; name: "倍速"; from: 25; to: 400; step: 5; value: Prefs.playerSpeed; onMoved: v => Prefs.playerSpeed = v }
                    Column {
                        y: 48
                        Repeater {
                            model: [3, 2, 1.5, 1.25, 1, .75, .5]
                            Rectangle {
                                id: pace
                                required property real modelData
                                width: 100; height: 36
                                color: warm.hovered ? "#1affffff" : "transparent"
                                Label { anchors.centerIn: parent; text: pace.modelData.toFixed(pace.modelData * 10 % 1 ? 2 : 1) + "x"; px: 14; bold: true; color: Math.abs(stage.base - pace.modelData) < .001 ? "#00aeec" : "white" }
                                HoverHandler { id: warm; cursorShape: Qt.PointingHandCursor }
                                Tap { onTapped: { rate.menu.open = false; stage.setSpeed(pace.modelData) } }
                            }
                        }
                    }
                }
            }
            StageButton {
                id: cc
                objectName: "cc"
                visible: captions.tracks.length > 0
                u: stage.u
                icon: captions.lan ? "words" : "wordsOff"
                lit: !!captions.lan
                onClicked: captions.flip()
                menu: StageMenu {
                    button: cc
                    width: 180; height: ccList.implicitHeight
                    MenuList { id: ccList; tag: "cc"; items: captions.choices.map(c => ({ name: c[0] || "off", text: c[1], on: captions.lan === c[0], act: () => { cc.menu.open = false; captions.pick(c[0]) } })) }
                }
            }
            StageButton {
                id: sound
                objectName: "sound"
                u: stage.u
                icon: stage.loud === 0 ? "hush" : stage.loud < 50 ? "soft" : "loud"
                onClicked: Prefs.playerMuted = !Prefs.playerMuted
                menu: StageMenu {
                    button: sound
                    width: 32; height: 180
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 10; height: 28; text: stage.loud; color: "#e5e9ef"; px: 12; bold: true }
                    MouseArea {
                        id: fader
                        x: 0; y: 34; width: 32; height: 122
                        readonly property real k: stage.loud / 200
                        cursorShape: Qt.PointingHandCursor
                        function move(y) { stage.setLoud((1 - (y - 6) / 110) * 200) }
                        onPressed: mouse => move(mouse.y)
                        onPositionChanged: mouse => { if (pressed) move(mouse.y) }
                        Rectangle { x: 15; y: 6; width: 2; height: 110; radius: 1; color: "#e7e7e7" }
                        Rectangle { x: 15; y: 6 + 110 * (1 - fader.k); width: 2; height: 110 * fader.k; radius: 1; color: "#00aeec" }
                        // 100% 的刻度，再往上就是放大
                        Rectangle { x: 11; y: 60.5; width: 10; height: 1; color: "#66ffffff" }
                        Rectangle { x: 10; y: 110 * (1 - fader.k); width: 12; height: 12; radius: 6; color: "#00aeec"; antialiasing: true }
                    }
                    WheelHandler { onWheel: event => stage.louder(event.angleDelta.y > 0 ? 5 : -5) }
                }
            }
            StageButton {
                id: gear
                objectName: "stageGear"
                u: stage.u
                icon: "gearFull"
                menu: StageMenu {
                    button: gear
                    width: 150; height: 140
                    Column {
                        x: 19; y: 6
                        width: 112
                        Repeater {
                            model: [["镜像画面", "playerMirror"], ["单集循环", ""], ["自动开播", "playerAuto"], ["自动连播", "playerNext"]]
                            Item {
                                id: line
                                required property var modelData
                                width: parent.width; height: 32
                                Label { anchors.verticalCenter: parent.verticalCenter; text: line.modelData[0]; color: "white"; px: 12; bold: true }
                                Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: line.modelData[0]; checked: line.modelData[1] ? Prefs[line.modelData[1]] : view.looping; onToggled: on => { if (line.modelData[1]) Prefs[line.modelData[1]] = on; else view.looping = on } }
                            }
                        }
                    }
                }
            }
            StageButton { objectName: "pipToggle"; u: stage.u; icon: "pip"; tip: stage.floating ? "退出画中画" : "开启画中画"; onClicked: stage.floating = !stage.floating }
            StageButton { objectName: "wide"; visible: !stage.big; u: stage.u; icon: stage.mode === "wide" ? "wideOut" : "wideIn"; tip: stage.mode === "wide" ? "退出宽屏" : "宽屏模式"; onClicked: stage.ask(stage.mode === "wide" ? "normal" : "wide") }
            StageButton { objectName: "web"; u: stage.u; icon: stage.mode === "web" ? "webOut" : "webIn"; tip: stage.mode === "web" ? "退出网页全屏" : "网页全屏"; onClicked: stage.ask(stage.mode === "web" ? "normal" : "web") }
            StageButton { objectName: "full"; u: stage.u; icon: stage.mode === "full" ? "fullOut" : "fullIn"; tip: stage.mode === "full" ? "退出全屏 (f)" : "进入全屏 (f)"; onClicked: stage.ask(stage.mode === "full" ? "normal" : "full") }
        }
    }
    // ---- 控制栏收起后底边那条细细的进度
    Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2
        opacity: !stage.barUp && view.ready ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
        Rectangle { anchors.fill: parent; color: "#33ffffff" }
        Rectangle { height: 2; width: parent.width * Math.min(1, view.buffered / Math.max(.01, view.duration)); color: "#4dffffff" }
        Rectangle { height: 2; width: parent.width * Math.min(1, view.position / Math.max(.01, view.duration)); color: Prefs.progressColor }
    }

    // ---- 左右对比：左边原来的画面，右边超分以后的，中间的线可以拖
    Item {
        id: versus
        readonly property var fit: { const w = view.facts.dwidth || 16, h = view.facts.dheight || 9, k = Math.min(stage.width / w, stage.height / h); return Qt.rect((stage.width - w * k) / 2, (stage.height - h * k) / 2, w * k, h * k) }
        visible: stage.split > 0 && !stage.floating
        x: fit.x; y: fit.y; width: fit.width; height: fit.height
        Rectangle { x: versus.width * stage.split - 1; width: 2; height: parent.height; color: "white" }
        Repeater {
            model: ["原画面", "超分"]
            Item {
                required property string modelData
                required property int index
                x: index ? versus.width * stage.split + 12 : versus.width * stage.split - width - 12
                y: 14; width: side.implicitWidth + 20; height: 26
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#b3141414" }
                Label { id: side; anchors.centerIn: parent; text: parent.modelData; color: "white"; px: 12 }
            }
        }
        MouseArea {
            objectName: "versusGrip"
            x: versus.width * stage.split - 14; width: 28; height: parent.height - 70
            cursorShape: Qt.SplitHCursor
            preventStealing: true
            onPositionChanged: mouse => { if (pressed) stage.split = Math.max(.03, Math.min(.97, mapToItem(versus, mouse.x, 0).x / versus.width)) }
        }
    }

    // ---- 右键菜单、快捷键说明、统计信息
    HotkeyPanel { id: keys }
    StatPanel { id: stats; view: view }
    readonly property alias keysOpen: keys.open
    readonly property alias statsOpen: stats.open
    Item {
        id: context
        property bool open: false
        visible: open
        width: 196; height: 3 * 38
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "#e6212121" }
        Column {
            Repeater {
                model: [["复制视频地址（精准空降）", "copy"], ["快捷键说明", "keys"], ["视频统计信息", "stats"]]
                Item {
                    id: choice
                    required property var modelData
                    objectName: "context-" + modelData[1]
                    width: context.width; height: 38
                    Rectangle { anchors.fill: parent; color: "white"; opacity: lit.hovered ? .12 : 0 }
                    Label { x: 20; height: 38; text: choice.modelData[0]; px: 12; color: "#eeeeee" }
                    HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { context.open = false; if (choice.modelData[1] === "copy") stage.copyAt(); else if (choice.modelData[1] === "keys") keys.open = true; else stats.open = true } }
                }
            }
        }
    }
    onModeChanged: { context.open = false; if (!big) pixels = false }

    // ---- 画中画
    Pip {
        id: pip
        show: view
        title: stage.title
        onBack: { stage.floating = false; stage.home() }
        onShut: { view.paused = true; stage.floating = false }
    }
    onFloatingChanged: {
        if (floating) {
            if (big) ask("normal")
            pip.appear(stage.Screen)
            view.parent = pip.holder
            cloud.parent = pip.holder
        } else {
            view.parent = picture
            cloud.parent = sky
            late.restart()
        }
    }
    // 小窗要等画面搬走了再关，关早了它不会放手
    Connections { target: view; function onLanded() { if (!stage.floating) pip.visible = false } }
    // 主窗口最小化时画面落不了地，小窗放手以后也要关
    Timer { id: late; interval: 1000; onTriggered: if (!stage.floating && pip.visible) { if (view.held()) restart(); else pip.visible = false } }

    // 网页全屏和全屏时小菜单弹到这一层
    Item { id: pops; anchors.fill: parent }
}
